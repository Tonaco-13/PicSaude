#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# backup-lista-espera.sh: backup diário do schema lista_espera (dados REAIS).
# Timer picsaude-backup, 03:30 de Brasília.
#
#   pg_dump -n lista_espera  →  age (chave PÚBLICA)  →  Object Storage Magalu
#
# · Só o schema lista_espera entra no backup. O resto do banco é demo
#   reconstruível.
# · Criptografado no servidor com a chave PÚBLICA age. O servidor não tem a
#   chave privada: nem quem o invadir abre os backups antigos.
# · Guardado fora do servidor, no armazenamento de objetos da Magalu Cloud
#   (região br-se1, no Brasil, outra região que a da máquina, br-ne1), via rclone.
# · O arquivo em texto claro nunca toca o disco: o dump vai direto pelo pipe
#   para o age.
# ─────────────────────────────────────────────────────────────────────────────
PICSAUDE_SCRIPT=backup
# shellcheck source=deploy/magalu/lib.sh
. "$(dirname "$(readlink -f "$0")")/lib.sh"

carregar_env
# Rede ruim vira falha rápida (e aviso), nunca um processo pendurado.
export RCLONE_CONTIMEOUT="${RCLONE_CONTIMEOUT:-15s}" RCLONE_TIMEOUT="${RCLONE_TIMEOUT:-120s}" \
       RCLONE_RETRIES="${RCLONE_RETRIES:-3}" RCLONE_LOW_LEVEL_RETRIES="${RCLONE_LOW_LEVEL_RETRIES:-3}"  # RCLONE_TIMEOUTS
pingar "${PICSAUDE_PING_BACKUP_URL:-}" /start

falhar() { pingar "${PICSAUDE_PING_BACKUP_URL:-}" /fail; morrer "$*"; }

[ -n "${PICSAUDE_BACKUP_AGE_RECIPIENT:-}" ] || falhar "PICSAUDE_BACKUP_AGE_RECIPIENT vazia no .env"
[ -n "${PICSAUDE_BACKUP_DESTINO:-}" ]       || falhar "PICSAUDE_BACKUP_DESTINO vazia no .env"
command -v age >/dev/null    || falhar "age não instalado (sudo apt install age)"
command -v rclone >/dev/null || falhar "rclone não instalado (sudo apt install rclone)"

com_trava

umask 077
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

carimbo="$(date -u +%Y%m%dT%H%M%SZ)"
nome="lista-espera-$carimbo.pgdump.age"
arquivo="$tmp/$nome"

impressao="$(impressao_lista_espera)"
case "$impressao" in sem-tabela|indisponivel) falhar "lista de espera $impressao; backup não feito" ;; esac

if ! dc exec -T db pg_dump -U picsaude -d picsaude \
       --schema=lista_espera --format=custom --no-owner --no-privileges \
     | age -r "$PICSAUDE_BACKUP_AGE_RECIPIENT" -o "$arquivo"; then
  falhar "pg_dump ou age falhou"
fi

tamanho="$(stat -c %s "$arquivo")"
[ "$tamanho" -gt 200 ] || falhar "backup suspeito: só $tamanho bytes"
head -c 64 "$arquivo" | grep -q 'age-encryption.org' || falhar "o arquivo não parece criptografado pelo age"

rclone copyto --s3-no-check-bucket "$arquivo" "$PICSAUDE_BACKUP_DESTINO/$nome" \
  || falhar "envio ao armazenamento de objetos falhou"

remoto="$(rclone size --json "$PICSAUDE_BACKUP_DESTINO/$nome" 2>/dev/null | tr -dc '0-9,:a-z' | sed -E 's/.*bytes:([0-9]+).*/\1/')"
[ "$remoto" = "$tamanho" ] || falhar "o tamanho no destino ($remoto) difere do local ($tamanho)"

log "backup enviado: $nome ($tamanho bytes; lista: $impressao)"

if [ -n "${PICSAUDE_BACKUP_RETENCAO_DIAS:-}" ]; then
  rclone delete --min-age "${PICSAUDE_BACKUP_RETENCAO_DIAS}d" "$PICSAUDE_BACKUP_DESTINO" \
    || log "não consegui apagar backups antigos (sem permissão? use a regra de ciclo de vida do bucket)"
fi

pingar "${PICSAUDE_PING_BACKUP_URL:-}"
