#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# subir.sh: no boot (picsaude-subir.service), garante os três contêineres no
# ar com a imagem ATUAL do estado. O `restart: unless-stopped` já faz isso;
# este serviço cobre o caso de a máquina reiniciar no meio de um reset ou de
# uma publicação (web parado de propósito, que o Docker não religa sozinho).
# ─────────────────────────────────────────────────────────────────────────────
PICSAUDE_SCRIPT=subir
# shellcheck source=deploy/magalu/lib.sh
. "$(dirname "$(readlink -f "$0")")/lib.sh"

carregar_env
atual="$(imagem_atual || true)"
[ -n "$atual" ] || { log "nenhuma imagem publicada ainda; nada a subir"; exit 0; }
dc_img "$atual" up -d
if esperar_saude 90; then
  log "demo no ar após o boot"
else
  alertar "a demo não voltou sozinha depois do boot do servidor"
  exit 1
fi
