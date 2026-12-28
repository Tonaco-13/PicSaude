#!/usr/bin/env bash
# dc.sh: `docker compose` da demo, já com o projeto, o .env e a imagem atual.
#   sudo /opt/picsaude/repo/deploy/magalu/dc.sh ps
#   sudo /opt/picsaude/repo/deploy/magalu/dc.sh logs --tail 100 web
# ⚠️ Nunca: `dc.sh down -v` (apagaria a lista de espera, que tem dados reais).
PICSAUDE_SCRIPT=dc
# shellcheck source=deploy/magalu/lib.sh
. "$(dirname "$(readlink -f "$0")")/lib.sh"
for a in "$@"; do
  case "$a" in -v|--volumes|--volumes=*) log "RECUSO: '$a' apagaria o volume do banco (lista de espera real)"; exit 1 ;; esac
done
carregar_env
dc "$@"
