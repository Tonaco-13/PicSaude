#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# copiar-lista-espera.sh: copia as inscrições da lista de espera da Render
# para a Magalu. Roda no SERVIDOR da Magalu; quem roda é o Fabiano.
#
#   sudo /opt/picsaude/repo/deploy/magalu/copiar-lista-espera.sh --simular
#   sudo /opt/picsaude/repo/deploy/magalu/copiar-lista-espera.sh
#
# Pede a "External Database URL" da Render sem mostrar na tela (não fica no
# histórico do shell, nem em log, nem em arquivo). Imprime SÓ contagens.
# Pode rodar quantas vezes quiser: não duplica. Rode uma vez antes da virada
# do DNS e outra depois.
#
# Antes da cópia de verdade, faz um backup da lista da Magalu (se o backup
# estiver configurado).
# ─────────────────────────────────────────────────────────────────────────────
PICSAUDE_SCRIPT=copiar-lista-espera
# shellcheck source=deploy/magalu/lib.sh
. "$(dirname "$(readlink -f "$0")")/lib.sh"

carregar_env

simular=""
[ "${1:-}" = "--simular" ] && simular="--simular"

if [ -z "${ORIGEM_DATABASE_URL:-}" ]; then
  printf 'Cole a External Database URL da Render (não aparece na tela) e tecle Enter: ' >&2
  IFS= read -rs ORIGEM_DATABASE_URL
  printf '\n' >&2
fi
[ -n "$ORIGEM_DATABASE_URL" ] || { log "URL vazia; nada feito"; exit 2; }
export ORIGEM_DATABASE_URL
export DESTINO_DATABASE_URL="postgresql://picsaude:${POSTGRES_PASSWORD}@db:5432/picsaude"

imagem="$(imagem_atual || true)"
[ -n "$imagem" ] || morrer "nenhuma imagem publicada; publique antes (publicar.sh)"

if [ -z "$simular" ] && [ -n "${PICSAUDE_BACKUP_AGE_RECIPIENT:-}" ]; then
  log "backup da lista da Magalu antes da cópia"
  "$PICSAUDE_SCRIPTS/backup-lista-espera.sh" || morrer "o backup falhou; cópia não iniciada"
fi

com_trava
# docker run -e VAR (sem valor) repassa a variável do ambiente sem que o
# valor apareça na linha de comando (ps) nem no log.
docker run --rm --network picsaude_interna \
  -e ORIGEM_DATABASE_URL -e DESTINO_DATABASE_URL \
  -v "$PICSAUDE_SCRIPTS/lista_espera:/ops:ro" \
  --entrypoint python3 "$imagem" /ops/copiar_inscricoes.py $simular
