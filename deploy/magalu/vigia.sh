#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# vigia.sh: checagem LOCAL a cada 5 minutos (timer picsaude-vigia).
#
#   · site pela borda (Caddy → web → banco): /health/db;
#   · disco abaixo de 90%;
#   · nenhuma porta escutando para fora além de 22, 80 e 443. Uma porta
#     publicada pelo Docker passaria por fora do ufw, e aqui ela aparece.
#
# Avisa ao CAIR e ao VOLTAR (não repete a cada 5 minutos). Quando está tudo
# bem, pinga o vigia externo (PICSAUDE_PING_VIGIA_URL). Se o servidor inteiro
# cair, os pings param e é o serviço externo que avisa.
# ─────────────────────────────────────────────────────────────────────────────
PICSAUDE_SCRIPT=vigia
# shellcheck source=deploy/magalu/lib.sh
. "$(dirname "$(readlink -f "$0")")/lib.sh"

carregar_env

# Publicação, reset ou backup em andamento: o site pode estar fora de
# propósito. Pula esta rodada sem pingar; o vigia externo tem folga.
exec 9>"$PICSAUDE_ESTADO/.trava"
if ! flock -n 9; then
  log "operação em andamento; pulando esta rodada"
  exit 0
fi

problemas=()

if ! saude_borda; then
  sleep 20
  saude_borda || problemas+=("site fora: /health/db não respondeu 200 pela borda")
fi

uso_disco="$(df --output=pcent / | tail -1 | tr -dc '0-9')"
[ "${uso_disco:-0}" -lt 90 ] || problemas+=("disco em ${uso_disco}%")

# Portas TCP/UDP escutando em endereços NÃO-loopback, fora da lista esperada.
# 68 e 546 = cliente DHCP (v4/v6) da própria máquina, que não aceita conexão.
portas_ok="${PICSAUDE_VIGIA_PORTAS_OK:-22 80 443 68 546}"
portas_estranhas="$(ss -H -tuln 2>/dev/null | awk '{print $5}' \
  | grep -vE '^(127\.|\[::1\]|::1|\[?fe80)' \
  | sed -E 's/.*:([0-9]+)$/\1/' | sort -un \
  | grep -vxF -f <(tr ' ' '\n' <<<"$portas_ok") | tr '\n' ' ' || true)"
[ -z "$portas_estranhas" ] || problemas+=("portas inesperadas abertas para fora: $portas_estranhas")

situacao_anterior="$(cat "$PICSAUDE_ESTADO/vigia" 2>/dev/null || echo ok)"

if [ ${#problemas[@]} -eq 0 ]; then
  if [ "$situacao_anterior" != ok ]; then
    alertar "a demo voltou ao normal."
  fi
  echo ok > "$PICSAUDE_ESTADO/vigia"
  pingar "${PICSAUDE_PING_VIGIA_URL:-}"
  exit 0
fi

msg="$(IFS='; '; echo "${problemas[*]}")"
if [ "$situacao_anterior" = ok ]; then
  alertar "problema na demo: $msg"
else
  log "problema continua: $msg"
fi
echo falha > "$PICSAUDE_ESTADO/vigia"
pingar "${PICSAUDE_PING_VIGIA_URL:-}" /fail
exit 1
