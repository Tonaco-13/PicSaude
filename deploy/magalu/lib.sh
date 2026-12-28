#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# deploy/magalu/lib.sh: funções comuns aos scripts da demo na Magalu Cloud.
# Não é executado sozinho; os outros scripts fazem `source` dele.
#
# Diretórios (no servidor):
#   /opt/picsaude/.env      segredos e configuração (600, root)
#   /opt/picsaude/estado/   imagem atual e anterior, travas, situação do vigia
#   /opt/picsaude/repo/     clone deste repositório (compose, Caddyfile, scripts)
# ─────────────────────────────────────────────────────────────────────────────
set -Eeuo pipefail

PICSAUDE_HOME="${PICSAUDE_HOME:-/opt/picsaude}"
PICSAUDE_REPO="${PICSAUDE_REPO:-$PICSAUDE_HOME/repo}"
PICSAUDE_ENV_FILE="${PICSAUDE_ENV_FILE:-$PICSAUDE_HOME/.env}"
PICSAUDE_ESTADO="${PICSAUDE_ESTADO:-$PICSAUDE_HOME/estado}"
PICSAUDE_COMPOSE_FILE="$PICSAUDE_REPO/docker-compose.magalu.yml"
PICSAUDE_SCRIPTS="$PICSAUDE_REPO/deploy/magalu"
PICSAUDE_SCRIPT="${PICSAUDE_SCRIPT:-picsaude}"

# ── Registro ─────────────────────────────────────────────────────────────────
log() { printf '%s [%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S%z')" "$PICSAUDE_SCRIPT" "$*" >&2; }

alertar() {
  # Aviso ao Fabiano. NUNCA coloque dado pessoal na mensagem.
  local msg="$*"
  log "AVISO: $msg"
  if [ -z "${PICSAUDE_ALERTA_URL:-}" ]; then
    log "(PICSAUDE_ALERTA_URL vazia: o aviso ficou só neste log)"
    return 0
  fi
  curl -fsS --max-time 15 --retry 2 \
       -H "Title: PicSaude demo ($(hostname -s))" \
       --data-binary "$msg" "$PICSAUDE_ALERTA_URL" >/dev/null \
    || log "não consegui enviar o aviso para PICSAUDE_ALERTA_URL"
}

pingar() {
  # pingar <url> [sufixo]. Vigia externo (healthchecks.io ou compatível).
  local url="${1:-}" sufixo="${2:-}"
  [ -n "$url" ] || return 0
  curl -fsS --max-time 15 --retry 3 "${url}${sufixo}" >/dev/null 2>&1 \
    || log "não consegui pingar o vigia externo"
}

morrer() { alertar "$PICSAUDE_SCRIPT falhou: $*"; exit 1; }

# ── Configuração ─────────────────────────────────────────────────────────────
carregar_env() {
  [ -f "$PICSAUDE_ENV_FILE" ] || { log "não achei $PICSAUDE_ENV_FILE (rode instalar.sh)"; exit 1; }
  local perm
  perm="$(stat -c '%a' "$PICSAUDE_ENV_FILE")"
  if [ "$perm" != "600" ] && [ "$perm" != "400" ]; then
    log "RECUSO: $PICSAUDE_ENV_FILE tem permissão $perm; precisa ser 600 (sudo chmod 600 $PICSAUDE_ENV_FILE)"
    exit 1
  fi
  set -a
  # shellcheck disable=SC1090
  . "$PICSAUDE_ENV_FILE"
  set +a
  : "${PICSAUDE_IMAGE:=ghcr.io/tonaco-13/picsaude}"
  : "${POSTGRES_MAJOR:=18}"
  if ! [ "$POSTGRES_MAJOR" -ge 18 ] 2>/dev/null; then
    log "RECUSO: POSTGRES_MAJOR=$POSTGRES_MAJOR. O volume está montado em /var/lib/postgresql (caminho do 18+);"
    log "        numa versão anterior os dados iriam para um volume anônimo e se perderiam."
    exit 1
  fi
  mkdir -p "$PICSAUDE_ESTADO"
  chmod 700 "$PICSAUDE_ESTADO"
}

# ── Imagem atual / anterior ─────────────────────────────────────────────────
imagem_atual()    { [ -s "$PICSAUDE_ESTADO/atual" ]    && cat "$PICSAUDE_ESTADO/atual"; }
imagem_anterior() { [ -s "$PICSAUDE_ESTADO/anterior" ] && cat "$PICSAUDE_ESTADO/anterior"; }

gravar_estado() {
  # gravar_estado <nova-atual> <nova-anterior>
  printf '%s\n' "$1" > "$PICSAUDE_ESTADO/atual.tmp" && mv "$PICSAUDE_ESTADO/atual.tmp" "$PICSAUDE_ESTADO/atual"
  if [ -n "${2:-}" ]; then
    printf '%s\n' "$2" > "$PICSAUDE_ESTADO/anterior.tmp" && mv "$PICSAUDE_ESTADO/anterior.tmp" "$PICSAUDE_ESTADO/anterior"
  fi
  printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" >> "$PICSAUDE_ESTADO/historico"
}

resolver_ref() {
  # Aceita uma etiqueta ("sha-abc1234", "main") ou uma referência completa
  # ("ghcr.io/...:tag", "...@sha256:...", "imagem-local:tag").
  # Devolve a referência IMUTÁVEL (com digest) quando a imagem veio de um
  # registro; para imagem só local (CI), devolve a própria referência.
  local alvo="$1" digest
  case "$alvo" in */*|*:*|*@*) ;; *) alvo="$PICSAUDE_IMAGE:$alvo" ;; esac
  if [ "${PICSAUDE_PULL:-1}" != "0" ]; then
    log "baixando $alvo"
    docker pull --quiet "$alvo" >/dev/null
  fi
  digest="$(docker image inspect --format '{{if .RepoDigests}}{{index .RepoDigests 0}}{{end}}' "$alvo" 2>/dev/null || true)"
  if [ -n "$digest" ] && [ "${PICSAUDE_PULL:-1}" != "0" ]; then
    printf '%s\n' "$digest"
  else
    docker image inspect "$alvo" >/dev/null 2>&1 || { log "imagem $alvo não existe"; return 1; }
    printf '%s\n' "$alvo"
  fi
}

# ── Compose ─────────────────────────────────────────────────────────────────
dc() {
  # Usa a imagem de PICSAUDE_IMAGE_REF se definida; senão a atual do estado.
  local ref="${PICSAUDE_IMAGE_REF:-}"
  [ -n "$ref" ] || ref="$(imagem_atual || true)"
  local extra=()
  # PICSAUDE_COMPOSE_EXTRA: arquivo de compose adicional, só para o CI.
  [ -z "${PICSAUDE_COMPOSE_EXTRA:-}" ] || extra=(-f "$PICSAUDE_COMPOSE_EXTRA")
  PICSAUDE_IMAGE_REF="${ref:-nenhuma-imagem-publicada}" \
    docker compose --project-name picsaude -f "$PICSAUDE_COMPOSE_FILE" "${extra[@]}" \
                   --env-file "$PICSAUDE_ENV_FILE" "$@"
}

dc_img() { local ref="$1"; shift; PICSAUDE_IMAGE_REF="$ref" dc "$@"; }

# ── Trava: publicar, voltar, reset e backup nunca rodam ao mesmo tempo ──────
com_trava() {
  exec 9>"$PICSAUDE_ESTADO/.trava"
  if ! flock -w "${PICSAUDE_TRAVA_ESPERA:-900}" 9; then
    morrer "outra operação (publicar/voltar/reset/backup) segurou a trava por tempo demais"
  fi
}

# ── Saúde ───────────────────────────────────────────────────────────────────
saude_interna() {
  # /health e /health/db de dentro do contêiner web (não depende do Caddy).
  dc exec -T web python3 -c '
import sys, urllib.request
for p in ("/health", "/health/db"):
    r = urllib.request.urlopen("http://127.0.0.1:8000" + p, timeout=5)
    if r.status != 200:
        sys.exit(1)
' >/dev/null 2>&1
}

endereco_principal() {
  # endereco_principal [lista]: o PRIMEIRO endereço da lista (padrão: o .env).
  local a="${1:-${PICSAUDE_SITE_ADDRESS:-localhost}}"
  a="${a%%,*}"; a="${a#"${a%%[![:space:]]*}"}"; a="${a%"${a##*[![:space:]]}"}"
  printf '%s\n' "$a"
}

enderecos() {
  # enderecos [lista]: um endereço por linha (padrão: PICSAUDE_SITE_ADDRESS).
  local a
  tr ',' '\n' <<<"${1:-${PICSAUDE_SITE_ADDRESS:-localhost}}" | while IFS= read -r a; do
    a="${a#"${a%%[![:space:]]*}"}"; a="${a%"${a##*[![:space:]]}"}"
    [ -z "$a" ] || printf '%s\n' "$a"
  done
}

host_de() {
  # host_de <endereço>: só o nome (sem esquema, porta ou caminho).
  local h="${1#http://}"; h="${h#https://}"; h="${h%%/*}"
  case "$h" in \[*) ;; *:*) h="${h%:*}" ;; esac
  printf '%s\n' "$h"
}

saude_borda() {
  # saude_borda [endereço]: /health/db pela borda (Caddy), no próprio servidor.
  # -k: aqui só confere o caminho; a validade do certificado é papel do vigia
  # externo. ATENÇÃO: -k não salva um nome SEM certificado. Sem certificado o
  # Caddy recusa o aperto de mão TLS e isto falha. Por isso o DNS do endereço
  # tem de responder ANTES de o .env apontar para ele (ver aplicar-env.sh).
  local a esquema host porta
  a="${1:-$(endereco_principal)}"
  case "$a" in
    http://*)  esquema=http;  host="${a#http://}";  porta=80 ;;
    https://*) esquema=https; host="${a#https://}"; porta=443 ;;
    *)         esquema=https; host="$a";            porta=443 ;;
  esac
  host="${host%%/*}"
  case "$host" in *:*) porta="${host##*:}"; host="${host%:*}" ;; esac
  [ -n "$host" ] || host=localhost
  curl -fsS -k --max-time 10 --resolve "$host:$porta:127.0.0.1" \
       "$esquema://$host:$porta/health/db" >/dev/null 2>&1
}

# ── Endereço, DNS e .env aplicado ───────────────────────────────────────────
# estado/env.ok = o último .env que FUNCIONOU (gravado por publicar.sh e por
# aplicar-env.sh quando a saúde passa). Publicar, reset e voltar recusam um
# .env editado e não aplicado: eles recriam contêineres e conferem a saúde pelo
# PRIMEIRO endereço do .env. Um endereço novo sem DNS/certificado faria a
# publicação falhar, e o retorno automático falhar junto.
PICSAUDE_ENV_OK="$PICSAUDE_ESTADO/env.ok"

env_aplicado() { [ ! -f "$PICSAUDE_ENV_OK" ] || cmp -s "$PICSAUDE_ENV_FILE" "$PICSAUDE_ENV_OK"; }

exigir_env_aplicado() {
  env_aplicado && return 0
  alertar "$PICSAUDE_SCRIPT ABORTADO sem mudar nada: o .env foi editado e ainda não foi aplicado. Rode aplicar-env.sh (ou aplicar-env.sh --desfazer)."
  return 1
}

guardar_env_ok() { install -m 600 "$PICSAUDE_ENV_FILE" "$PICSAUDE_ENV_OK"; }

var_de_arquivo() {
  # var_de_arquivo <arquivo-env> <VAR>: o valor de VAR naquele arquivo.
  # shellcheck disable=SC1090
  ( set -a; . "$1"; set +a; printf '%s' "${!2:-}" )
}

_host_local() {
  case "$1" in
    localhost|*.localhost|\[*|*:*) return 0 ;;
    *[!0-9.]*) return 1 ;;
    *) return 0 ;;   # IPv4 literal
  esac
}

conferir_dns() {
  # Cada nome de PICSAUDE_SITE_ADDRESS tem de apontar para ESTE servidor
  # antes de o Caddy tentar o certificado: A = PICSAUDE_IP_PUBLICO, e nenhum
  # AAAA apontando para outro lugar (o Let's Encrypt prefere IPv6).
  local a host v4 v6 outros ruim=()
  while IFS= read -r a; do
    host="$(host_de "$a")"
    _host_local "$host" && continue
    if [ -z "${PICSAUDE_IP_PUBLICO:-}" ]; then
      ruim+=("PICSAUDE_IP_PUBLICO vazio no .env (o IP público da máquina, do painel da Magalu); sem ele não confiro o DNS de $host")
      continue
    fi
    v4="$(getent ahostsv4 "$host" 2>/dev/null | awk '{print $1}' | sort -u || true)"
    v6="$(getent ahosts "$host" 2>/dev/null | awk '{print $1}' | grep ':' | grep -v '^::ffff:' | sort -u || true)"
    if [ -z "$v4" ]; then
      ruim+=("$host não resolve (o registro A ainda não existe ou não propagou)")
      continue
    fi
    outros="$(grep -vxF "$PICSAUDE_IP_PUBLICO" <<<"$v4" | tr '\n' ' ' || true)"
    [ -z "$outros" ] || ruim+=("$host aponta para ${outros% }, não para $PICSAUDE_IP_PUBLICO")
    if [ -n "$v6" ] && { [ -z "${PICSAUDE_IP6_PUBLICO:-}" ] || grep -qvxF "$PICSAUDE_IP6_PUBLICO" <<<"$v6"; }; then
      ruim+=("$host tem registro AAAA (IPv6) que não aponta para este servidor; o certificado falharia")
    fi
  done < <(enderecos)
  [ ${#ruim[@]} -eq 0 ] && return 0
  local r; for r in "${ruim[@]}"; do log "DNS: $r"; done
  return 1
}

conferir_base_url() {
  # Os QR Codes levam PICSAUDE_BASE_URL: ela tem de ser https:// e apontar
  # para um nome que este Caddy serve.
  local u="${PICSAUDE_BASE_URL:-}" h a
  case "$u" in
    https://*) ;;
    *) log "PICSAUDE_BASE_URL tem de começar com https:// (está: '${u}')"; return 1 ;;
  esac
  h="$(host_de "$u")"
  while IFS= read -r a; do [ "$(host_de "$a")" = "$h" ] && return 0; done < <(enderecos)
  log "PICSAUDE_BASE_URL aponta para $h, que não está em PICSAUDE_SITE_ADDRESS; os QR Codes levariam a outro lugar"
  return 1
}

esperar_saude() {
  local tentativas="${1:-${PICSAUDE_SAUDE_TENTATIVAS:-90}}" i
  for ((i = 1; i <= tentativas; i++)); do
    if saude_interna && saude_borda; then return 0; fi
    sleep 2
  done
  return 1
}

# ── Lista de espera (dados REAIS) ───────────────────────────────────────────
# impressao_lista_espera devolve UM de três resultados, nunca confundidos:
#
#   "N:hash"       a lista foi lida (contagem + md5 do conteúdo, sem o id, que
#                  muda numa restauração; nenhum nome ou e-mail sai daqui);
#   "sem-tabela"   a consulta FUNCIONOU e a tabela não existe. Só é aceitável
#                  antes da primeira migração (primeira publicação);
#   "indisponivel" a consulta NÃO funcionou (banco fora, lock, timeout…).
#                  Aborta SEMPRE: publicar, reset e voltar não seguem.
#
# Duas consultas, não um CASE: o PostgreSQL analisa a subconsulta mesmo no
# ramo não usado, e falharia com "relation does not exist" antes da 1ª
# migração. Repete a CONSULTA (não só o pg_isready): na primeira subida o
# PostgreSQL responde durante o initdb e reinicia logo depois. Cada consulta
# tem statement_timeout: um lock preso vira "indisponivel", não um travamento.
_psql_lista() {
  dc exec -T -e PGOPTIONS="-c statement_timeout=${PICSAUDE_LISTA_TIMEOUT_MS:-10000}" db \
    psql -U picsaude -d picsaude -AtX -v ON_ERROR_STOP=1 -c "$1" 2>/dev/null
}

impressao_lista_espera() {
  local i existe saida
  for ((i = 0; i < ${PICSAUDE_LISTA_TENTATIVAS:-30}; i++)); do
    if existe="$(_psql_lista "SELECT EXISTS (SELECT 1 FROM pg_tables
                   WHERE schemaname = 'lista_espera' AND tablename = 'inscricoes')")"; then
      case "$existe" in
        f) printf 'sem-tabela\n'; return 0 ;;
        t)
          if saida="$(_psql_lista "
                SELECT count(*) || ':' || coalesce(left(md5(string_agg(
                         md5(nome) || md5(email) || md5(coalesce(origem, '∅')) || created_at::text,
                         ',' ORDER BY nome, email, origem, created_at)), 16), '-')
                FROM lista_espera.inscricoes")" && [ -n "$saida" ]; then
            printf '%s\n' "$saida"; return 0
          fi ;;
      esac
    fi
    sleep 2
  done
  printf 'indisponivel\n'
}

contagem_de_impressao() { printf '%s\n' "${1%%:*}"; }

exigir_lista_legivel() {
  # exigir_lista_legivel <impressão> <primeira-publicação: sim|nao>
  # Chamada ANTES de qualquer mudança. Falhou → nada foi tocado.
  local imp="$1" primeira="$2"
  case "$imp" in
    indisponivel)
      alertar "$PICSAUDE_SCRIPT ABORTADO sem mudar nada: não consegui consultar a lista de espera (banco fora, lock ou timeout)."
      return 1 ;;
    sem-tabela)
      if [ "$primeira" = sim ]; then
        log "lista de espera: sem-tabela (aceitável: primeira publicação, antes da 1ª migração)"
        return 0
      fi
      alertar "$PICSAUDE_SCRIPT ABORTADO sem mudar nada: a tabela lista_espera.inscricoes NÃO EXISTE, mas já há versão publicada. Confira o backup."
      return 1 ;;
  esac
  log "lista de espera antes: $imp"
}

conferir_lista_preservada() {
  # conferir_lista_preservada <antes> <depois> <exata|nao-diminui>
  # Depois de uma mudança, a lista tem de ser LIDA (nunca sem-tabela nem
  # indisponivel) e estar igual (exata) ou maior (nao-diminui).
  local antes="$1" depois="$2" modo="$3"
  case "$depois" in
    indisponivel|sem-tabela)
      alertar "LISTA DE ESPERA $depois DEPOIS de $PICSAUDE_SCRIPT (antes=$antes). Pare tudo e confira o backup."
      return 1 ;;
  esac
  if [ "$antes" = sem-tabela ]; then
    log "lista de espera criada pela primeira migração: $depois"
    return 0
  fi
  if [ "$modo" = exata ]; then
    if [ "$antes" != "$depois" ]; then
      alertar "LISTA DE ESPERA ALTERADA ($PICSAUDE_SCRIPT): antes=$antes depois=$depois. Pare tudo e confira o backup."
      return 1
    fi
  else
    local a d
    a="$(contagem_de_impressao "$antes")"; d="$(contagem_de_impressao "$depois")"
    if ! [ "$d" -ge "$a" ] 2>/dev/null; then
      alertar "LISTA DE ESPERA PERDEU LINHAS ($PICSAUDE_SCRIPT): antes=$a depois=$d. Pare tudo e confira o backup."
      return 1
    fi
  fi
  log "lista de espera preservada: $depois"
}

# ── Reset do schema public com uma imagem específica ───────────────────────
# Usado pelo reset diário, pelo voltar.sh e pelo retorno automático do
# publicar.sh. O reset usa as migrações DA PRÓPRIA imagem: assim uma imagem
# antiga nunca encontra uma migração que não conhece. O schema lista_espera
# fica fora do DROP (o reset só dropa current_schema(), que a guarda confere
# ser "public").
resetar_com_imagem() {
  local ref="$1" antes depois
  dc_img "$ref" up -d db
  antes="$(impressao_lista_espera)"
  # Reset só existe depois da primeira publicação: sem-tabela aqui é alarme.
  exigir_lista_legivel "$antes" nao || return 1
  log "reset com a imagem $ref"
  dc_img "$ref" stop web || true
  if ! dc_img "$ref" run --rm --no-TTY \
         -v "$PICSAUDE_SCRIPTS/guarda-reset.sh:/ops/guarda-reset.sh:ro" \
         web sh /ops/guarda-reset.sh; then
    log "o reset falhou; tento subir o web assim mesmo para diagnóstico"
    dc_img "$ref" up -d web || true
    return 1
  fi
  dc_img "$ref" up -d web
  esperar_saude || { log "web não ficou saudável depois do reset"; return 1; }
  depois="$(impressao_lista_espera)"
  conferir_lista_preservada "$antes" "$depois" exata
}
