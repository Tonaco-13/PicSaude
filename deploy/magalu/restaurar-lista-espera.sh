#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# restaurar-lista-espera.sh: abre um backup da lista de espera e
#   --verificar  restaura num banco TEMPORÁRIO, conta as linhas, compara com a
#                lista no ar e apaga o banco temporário (ensaio; não muda nada);
#   --aplicar    restaura no temporário e MESCLA na lista no ar, sem duplicar
#                (mesmo copiar_inscricoes.py da migração da Render).
#
#   sudo .../restaurar-lista-espera.sh --verificar               # o mais recente
#   sudo .../restaurar-lista-espera.sh --verificar <nome-do-arquivo.age>
#   sudo .../restaurar-lista-espera.sh --aplicar   [<nome>]
#
# A chave PRIVADA age (AGE-SECRET-KEY-1...) é pedida sem eco na tela e fica só
# na memória, nunca no disco. Em teste automatizado: PICSAUDE_BACKUP_CHAVE_ARQUIVO.
# Imprime só contagens.
# ─────────────────────────────────────────────────────────────────────────────
PICSAUDE_SCRIPT=restaurar
# shellcheck source=deploy/magalu/lib.sh
. "$(dirname "$(readlink -f "$0")")/lib.sh"

modo="${1:-}"; escolhido="${2:-}"
case "$modo" in --verificar|--aplicar) ;; *) echo "uso: $0 --verificar|--aplicar [arquivo.age]" >&2; exit 2 ;; esac

carregar_env
# Rede ruim vira falha rápida (e aviso), nunca um processo pendurado.
export RCLONE_CONTIMEOUT="${RCLONE_CONTIMEOUT:-15s}" RCLONE_TIMEOUT="${RCLONE_TIMEOUT:-120s}" \
       RCLONE_RETRIES="${RCLONE_RETRIES:-3}" RCLONE_LOW_LEVEL_RETRIES="${RCLONE_LOW_LEVEL_RETRIES:-3}"  # RCLONE_TIMEOUTS
command -v age >/dev/null    || morrer "age não instalado"
command -v rclone >/dev/null || morrer "rclone não instalado"

umask 077
tmp="$(mktemp -d)"
banco_tmp="restauracao_$(date +%s)"
limpar() {
  dc exec -T db dropdb -U picsaude --if-exists "$banco_tmp" >/dev/null 2>&1 || true
  rm -rf "$tmp"
}
trap limpar EXIT

# 1. Qual arquivo
if [ -z "$escolhido" ]; then
  escolhido="$(rclone lsf --files-only "$PICSAUDE_BACKUP_DESTINO" | grep '\.pgdump\.age$' | sort | tail -1)"
  [ -n "$escolhido" ] || morrer "nenhum backup encontrado em $PICSAUDE_BACKUP_DESTINO"
fi
log "backup: $escolhido"
rclone copyto "$PICSAUDE_BACKUP_DESTINO/$escolhido" "$tmp/backup.age" || morrer "download falhou"

# 2. Chave privada (memória) e decifragem
if [ -n "${PICSAUDE_BACKUP_CHAVE_ARQUIVO:-}" ]; then
  chave="$(cat "$PICSAUDE_BACKUP_CHAVE_ARQUIVO")"
else
  printf 'Cole a chave PRIVADA age (AGE-SECRET-KEY-1...; não aparece na tela) e tecle Enter: ' >&2
  IFS= read -rs chave
  printf '\n' >&2
fi
case "$chave" in *AGE-SECRET-KEY-1*) ;; *) morrer "isso não parece uma chave privada age" ;; esac
age -d -i <(printf '%s\n' "$chave") -o "$tmp/backup.pgdump" "$tmp/backup.age" \
  || morrer "não consegui decifrar (chave errada?)"
unset chave

# 3. Restaurar num banco temporário (no mesmo PostgreSQL, fora do banco no ar)
dc exec -T db createdb -U picsaude "$banco_tmp"
dc exec -T db pg_restore -U picsaude -d "$banco_tmp" --no-owner --no-privileges \
  < "$tmp/backup.pgdump" || morrer "pg_restore falhou"
rm -f "$tmp/backup.pgdump"

restauradas="$(dc exec -T db psql -U picsaude -d "$banco_tmp" -AtX -c 'SELECT count(*) FROM lista_espera.inscricoes')"
no_ar="$(contagem_de_impressao "$(impressao_lista_espera)")"
log "linhas no backup: $restauradas · linhas na lista no ar: $no_ar"

if [ "$modo" = --verificar ]; then
  log "ensaio de restauração OK (nada foi alterado; o banco temporário será apagado)"
  exit 0
fi

# 4. --aplicar: mescla do temporário na lista no ar
imagem="$(imagem_atual || true)"
[ -n "$imagem" ] || morrer "nenhuma imagem publicada"
export ORIGEM_DATABASE_URL="postgresql://picsaude:${POSTGRES_PASSWORD}@db:5432/${banco_tmp}?sslmode=disable"
export DESTINO_DATABASE_URL="postgresql://picsaude:${POSTGRES_PASSWORD}@db:5432/picsaude"
com_trava
docker run --rm --network picsaude_interna \
  -e ORIGEM_DATABASE_URL -e DESTINO_DATABASE_URL \
  -v "$PICSAUDE_SCRIPTS/lista_espera:/ops:ro" \
  --entrypoint python3 "$imagem" /ops/copiar_inscricoes.py \
  || morrer "a mescla falhou; a lista no ar não foi alterada (ROLLBACK)"
log "restauração aplicada: $(impressao_lista_espera)"
