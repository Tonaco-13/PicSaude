#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# reset-demo.sh: reset diário da demo (timer picsaude-reset, 04:00 de Brasília).
#
# Equivale ao cron da Render (`python3 scripts/reset_demo_db.py --sim-eu-quero`),
# com quatro acréscimos:
#   · guarda-reset.sh aborta se DATABASE_URL estiver vazia, se não for
#     PostgreSQL ou se o schema a dropar não for "public";
#   · o web é parado antes do DROP (sem disputa de lock) e religado depois;
#   · /health e /health/db são conferidos depois;
#   · a lista de espera (dados reais) tem de sair IDÊNTICA.
# Falha → aviso (PICSAUDE_ALERTA_URL) + /fail no vigia externo.
# ─────────────────────────────────────────────────────────────────────────────
PICSAUDE_SCRIPT=reset
# shellcheck source=deploy/magalu/lib.sh
. "$(dirname "$(readlink -f "$0")")/lib.sh"

carregar_env
pingar "${PICSAUDE_PING_RESET_URL:-}" /start
com_trava

if ! exigir_env_aplicado; then
  pingar "${PICSAUDE_PING_RESET_URL:-}" /fail
  exit 1
fi

atual="$(imagem_atual || true)"
if [ -z "$atual" ]; then
  pingar "${PICSAUDE_PING_RESET_URL:-}" /fail
  morrer "nenhuma imagem publicada ainda; nada para resetar"
fi

if resetar_com_imagem "$atual"; then
  log "reset concluído; sentinelas conferidas pelo próprio reset_demo_db.py"
  pingar "${PICSAUDE_PING_RESET_URL:-}"
else
  pingar "${PICSAUDE_PING_RESET_URL:-}" /fail
  morrer "o reset diário falhou. Veja: sudo journalctl -u picsaude-reset --since today"
fi
