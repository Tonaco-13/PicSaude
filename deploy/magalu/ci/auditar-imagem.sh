#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# auditar-imagem.sh <imagem>: falha se a imagem levar segredo ou dado pessoal.
# Roda no CI antes de publicar no GHCR (e no teste da stack).
#
#   · nenhum arquivo de segredo/banco: .env, *.pem, *.key, *.p12, *.pfx, *.db,
#     *.sqlite*, *.dump, .instance_id, id_rsa/id_ed25519;
#   · nenhuma variável de ambiente da imagem com cara de segredo (SECRET,
#     PASSWORD, TOKEN, DATABASE_URL, KEY=);
#   · nenhum histórico de camada com ARG/ENV de segredo.
# Os CSV de referência (DEF, CID-10, CMED, semáforo, posologia) e o JSON do
# Anexo I são públicos e entram de propósito.
# ─────────────────────────────────────────────────────────────────────────────
set -Eeuo pipefail
img="${1:?uso: $0 <imagem>}"
falhas=0

echo "== arquivos proibidos dentro da imagem"
achados="$(docker run --rm --entrypoint sh "$img" -c '
  find / -xdev \( -path /proc -o -path /sys -o -path /usr/lib -o -path /usr/share \
                 -o -path /usr/local/lib -o -path /etc/ssl -o -path /usr/include \) -prune -o \
       -type f \( -name ".env" -o -name ".env.*" -o -name "*.pem" -o -name "*.key" \
                  -o -name "*.p12" -o -name "*.pfx" -o -name "*.db" -o -name "*.sqlite" \
                  -o -name "*.sqlite3" -o -name "*.dump" -o -name ".instance_id*" \
                  -o -name "id_rsa*" -o -name "id_ed25519*" \) -print 2>/dev/null' || true)"
if [ -n "$achados" ]; then
  echo "::error::arquivos proibidos na imagem:"; echo "$achados"; falhas=1
else
  echo "ok: nenhum"
fi

echo "== variáveis de ambiente da imagem"
envs="$(docker image inspect --format '{{range .Config.Env}}{{println .}}{{end}}' "$img")"
echo "$envs" | sed 's/=.*/=…/'
if echo "$envs" | grep -iE '^[A-Z_]*(SECRET|PASSWORD|PASSWD|TOKEN|DATABASE_URL|API_KEY|ACCESS_KEY)[A-Z_]*=' ; then
  echo "::error::variável com cara de segredo embutida na imagem"; falhas=1
fi

echo "== histórico de camadas"
if docker history --no-trunc --format '{{.CreatedBy}}' "$img" \
   | grep -iE '(SECRET|PASSWORD|TOKEN|DATABASE_URL)=[^$ ]' ; then
  echo "::error::segredo aparente no histórico de camadas"; falhas=1
else
  echo "ok"
fi

echo "== conteúdo de /app (topo)"
docker run --rm --entrypoint sh "$img" -c 'ls -1 /app /app/reference /app/frontend | head -80'

exit "$falhas"
