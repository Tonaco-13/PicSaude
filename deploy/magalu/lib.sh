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
  PICSAUDE_IMAGE_REF="${ref:-nenhuma-imagem-publicada}" \
    docker compose --project-name picsaude -f "$PICSAUDE_COMPOSE_FILE" \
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
  local a="${PICSAUDE_SITE_ADDRESS:-localhost}"
  a="${a%%,*}"; a="${a#"${a%%[![:space:]]*}"}"; a="${a%"${a##*[![:space:]]}"}"
  printf '%s\n' "$a"
}

saude_borda() {
  # Pela borda (Caddy) no próprio servidor. -k: aqui só confere o caminho;
  # a validade do certificado é papel do vigia externo.
  local a esquema host porta
  a="$(endereco_principal)"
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

esperar_saude() {
  local tentativas="${1:-${PICSAUDE_SAUDE_TENTATIVAS:-90}}" i
  for ((i = 1; i <= tentativas; i++)); do
    if saude_interna && saude_borda; then return 0; fi
    sleep 2
  done
  return 1
}

# ── Lista de espera (dados REAIS) ───────────────────────────────────────────
# Impressão digital: contagem + md5 do conteúdo (sem o id, que muda numa
# restauração). Nenhum nome ou e-mail sai daqui; só a contagem e o hash.
impressao_lista_espera() {
  # Duas consultas, não um CASE: o PostgreSQL analisa a subconsulta mesmo no
  # ramo não usado, e falharia com "relation does not exist" antes da 1ª
  # migração. Repete a CONSULTA (não só o pg_isready): na primeira subida o
  # PostgreSQL responde durante o initdb e reinicia logo depois.
  local i existe saida
  for ((i = 0; i < 30; i++)); do
    if existe="$(dc exec -T db psql -U picsaude -d picsaude -AtX -v ON_ERROR_STOP=1 -c \
          "SELECT EXISTS (SELECT 1 FROM pg_tables WHERE schemaname = 'lista_espera' AND tablename = 'inscricoes')" 2>/dev/null)"; then
      if [ "$existe" = f ]; then printf 'sem-tabela\n'; return 0; fi
      if saida="$(dc exec -T db psql -U picsaude -d picsaude -AtX -v ON_ERROR_STOP=1 -c "
            SELECT count(*) || ':' || coalesce(left(md5(string_agg(
                     md5(nome) || md5(email) || md5(coalesce(origem, '∅')) || created_at::text,
                     ',' ORDER BY nome, email, origem, created_at)), 16), '-')
            FROM lista_espera.inscricoes" 2>/dev/null)" && [ -n "$saida" ]; then
        printf '%s\n' "$saida"; return 0
      fi
    fi
    sleep 2
  done
  printf 'indisponivel\n'
}

contagem_de_impressao() { printf '%s\n' "${1%%:*}"; }

conferir_lista_preservada() {
  # conferir_lista_preservada <antes> <depois> <exata|nao-diminui>
  local antes="$1" depois="$2" modo="$3"
  case "$antes" in
    sem-tabela) log "lista de espera: antes=$antes (primeira publicação) depois=$depois"; return 0 ;;
    indisponivel)
      alertar "não consegui ler a lista de espera ANTES de $PICSAUDE_SCRIPT; confira à mão (depois=$depois)"
      return 1 ;;
  esac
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
  antes="$(impressao_lista_espera)"
  log "reset com a imagem $ref (lista de espera antes: $antes)"
  dc_img "$ref" up -d db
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
