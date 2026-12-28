#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# aplicar-env.sh: aplica aos contêineres um .env editado (endereço do site,
# PICSAUDE_BASE_URL, avisos…), sem trocar a versão no ar.
#
#   sudo /opt/picsaude/repo/deploy/magalu/aplicar-env.sh             # aplica o .env
#   sudo /opt/picsaude/repo/deploy/magalu/aplicar-env.sh --desfazer  # volta ao último que funcionou
#
# Antes de mexer em qualquer coisa, confere:
#   · que cada nome de PICSAUDE_SITE_ADDRESS já aponta para ESTE servidor
#     (A = PICSAUDE_IP_PUBLICO; nenhum AAAA apontando para outro lugar).
#     Sem isso o Caddy não obtém o certificado, e a checagem pela borda falha;
#   · que PICSAUDE_BASE_URL (QR Codes) é https:// e aponta para um desses nomes;
#   · que a senha e a versão do banco não mudaram (isso não se troca por .env).
# Depois recria o que mudou (caddy, web) e espera HTTPS em TODOS os endereços.
# Deu certo → o .env vira estado/env.ok. Não deu → avisa e NÃO desfaz sozinho:
# na virada, o conserto costuma ser o DNS, e desfazer o .env não o resolve.
# ─────────────────────────────────────────────────────────────────────────────
PICSAUDE_SCRIPT=aplicar-env
# shellcheck source=deploy/magalu/lib.sh
. "$(dirname "$(readlink -f "$0")")/lib.sh"

modo="${1:-aplicar}"
case "$modo" in aplicar|--desfazer) ;; *) echo "uso: $0 [--desfazer]" >&2; exit 2 ;; esac

carregar_env
com_trava

atual="$(imagem_atual || true)"
[ -n "$atual" ] || morrer "nenhuma versão publicada ainda: na primeira vez, use publicar.sh (ele aplica o .env)"
[ -f "$PICSAUDE_ENV_OK" ] || morrer "não há $PICSAUDE_ENV_OK (o .env da última publicação). Publique uma vez com publicar.sh."

if [ "$modo" = --desfazer ]; then
  if env_aplicado; then log "o .env já é o último que funcionou; nada a desfazer"; exit 0; fi
  install -m 600 "$PICSAUDE_ENV_FILE" "$PICSAUDE_ESTADO/env.desfeito"
  install -m 600 "$PICSAUDE_ENV_OK" "$PICSAUDE_ENV_FILE"
  log "o .env voltou ao último que funcionou (o editado ficou em $PICSAUDE_ESTADO/env.desfeito)"
  carregar_env
fi

if env_aplicado; then
  log "o .env é o mesmo que está aplicado; confiro a saúde mesmo assim"
fi

# ── Conferências: nada muda se alguma falhar ────────────────────────────────
for v in POSTGRES_PASSWORD POSTGRES_MAJOR; do
  if [ "$(var_de_arquivo "$PICSAUDE_ENV_OK" "$v")" != "${!v:-}" ]; then
    morrer "ABORTADO sem mudar nada: $v mudou no .env. O banco existente não muda por aqui (senha e versão ficam no volume). Desfaça: aplicar-env.sh --desfazer"
  fi
done
conferir_base_url || morrer "ABORTADO sem mudar nada: PICSAUDE_BASE_URL inválida (ver log)."
conferir_dns || morrer "ABORTADO sem mudar nada: o DNS ainda não aponta para este servidor (ver log). Espere propagar e rode de novo."

# ── Aplicar: recria só o que mudou (caddy, web); o banco fica ──────────────
log "aplicando o .env: endereços '${PICSAUDE_SITE_ADDRESS:-}'; QR Codes em '${PICSAUDE_BASE_URL:-}'"
dc_img "$atual" up -d --no-deps caddy web

tentativas="${PICSAUDE_CERT_TENTATIVAS:-150}"   # × 2 s = 5 min para o certificado
faltando=()
while IFS= read -r a; do
  ok_endereco=""
  for _ in $(seq 1 "$tentativas"); do
    if saude_borda "$a"; then ok_endereco=1; break; fi
    sleep 2
  done
  [ -n "$ok_endereco" ] || faltando+=("$a")
done < <(enderecos)
saude_interna || faltando+=("web por dentro (/health, /health/db)")

base_no_web="$(dc exec -T web printenv PICSAUDE_BASE_URL 2>/dev/null || true)"
[ "$base_no_web" = "${PICSAUDE_BASE_URL:-}" ] || faltando+=("PICSAUDE_BASE_URL no web ('$base_no_web')")

if [ ${#faltando[@]} -gt 0 ]; then
  alertar "aplicar-env: sem resposta HTTPS em: ${faltando[*]}. Confira DNS e 'docker logs picsaude-caddy-1'. Para voltar ao .env anterior: aplicar-env.sh --desfazer"
  exit 1
fi

guardar_env_ok
log "aplicado: HTTPS respondendo em todos os endereços; este .env virou o 'último que funcionou'"
