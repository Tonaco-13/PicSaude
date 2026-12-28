#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# testar-stack.sh: teste ponta a ponta da stack da Magalu, num runner do
# GitHub Actions (Docker real, PostgreSQL ${POSTGRES_MAJOR:-18}). Usa os
# MESMOS scripts que o servidor vai usar; só os diretórios mudam
# (PICSAUDE_HOME num diretório temporário).
#
# Dados da lista de espera: TODOS INVENTADOS (domínio .invalid).
# ─────────────────────────────────────────────────────────────────────────────
set -Eeuo pipefail

REPO="${GITHUB_WORKSPACE:-$(git rev-parse --show-toplevel)}"
S="$REPO/deploy/magalu"
export PICSAUDE_REPO="$REPO"
export PICSAUDE_HOME="${RUNNER_TEMP:-/tmp}/picsaude-ci"
export PICSAUDE_PULL=0
export PICSAUDE_COMPOSE_EXTRA="$REPO/deploy/magalu/ci/compose.ci.yml"
export PICSAUDE_TRAVA_ESPERA=120
export PICSAUDE_SAUDE_TENTATIVAS=60
export POSTGRES_MAJOR="${POSTGRES_MAJOR:-18}"
RESUMO="${GITHUB_STEP_SUMMARY:-/dev/null}"

rm -rf "$PICSAUDE_HOME"; mkdir -p "$PICSAUDE_HOME/estado"; chmod 700 "$PICSAUDE_HOME"
ALERTAS="$PICSAUDE_HOME/alertas.log"; : > "$ALERTAS"

passo() { printf '\n════════ %s\n' "$*"; echo "### $*" >> "$RESUMO"; }
ok()    { printf '✅ %s\n' "$*"; echo "- ✅ $*" >> "$RESUMO"; }
falha() { printf '❌ %s\n' "$*"; echo "- ❌ **$***" >> "$RESUMO"; exit 1; }
info()  { printf '   %s\n' "$*"; }

# Portas que o runner já tinha abertas ANTES da stack (para o vigia).
PICSAUDE_VIGIA_PORTAS_OK="80 443 $(ss -H -tuln | awk '{print $5}' | sed -E 's/.*:([0-9]+)$/\1/' | sort -un | tr '\n' ' ')"
export PICSAUDE_VIGIA_PORTAS_OK

# ── Receptor de avisos (simula o ntfy) ──────────────────────────────────────
python3 - "$ALERTAS" <<'PY' &
import http.server, sys
arq = sys.argv[1]
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        n = int(self.headers.get("Content-Length", 0))
        with open(arq, "ab") as f:
            f.write(self.rfile.read(n) + b"\n")
        self.send_response(200); self.end_headers()
    def log_message(self, *a): pass
http.server.HTTPServer(("127.0.0.1", 8765), H).serve_forever()
PY
RECEPTOR_PID=$!
trap 'kill $RECEPTOR_PID 2>/dev/null || true' EXIT

# ── .env de teste ───────────────────────────────────────────────────────────
age-keygen -o "$PICSAUDE_HOME/chave-ci.txt" 2>/dev/null
AGE_PUB="$(age-keygen -y "$PICSAUDE_HOME/chave-ci.txt")"
umask 077
cat > "$PICSAUDE_HOME/.env" <<EOF
PICSAUDE_SITE_ADDRESS="localhost"
PICSAUDE_BASE_URL="https://localhost"
PICSAUDE_JWT_SECRET="$(openssl rand -hex 32)"
PICSAUDE_INSTANCE_ID="$(python3 -c 'import uuid; print(uuid.uuid4())')"
PICSAUDE_DEMO_ADMIN="true"   # o CI testa o PIOR caso (admin ligado); o servidor usa false
POSTGRES_PASSWORD="$(openssl rand -hex 24)"
POSTGRES_MAJOR="$POSTGRES_MAJOR"
PICSAUDE_IMAGE="picsaude-ci"
PICSAUDE_ALERTA_URL="http://127.0.0.1:8765/alerta"
PICSAUDE_BACKUP_AGE_RECIPIENT="$AGE_PUB"
PICSAUDE_BACKUP_DESTINO="s3teste:backup-lista/diario"
RCLONE_CONFIG_S3TESTE_TYPE="s3"
RCLONE_CONFIG_S3TESTE_PROVIDER="Rclone"
RCLONE_CONFIG_S3TESTE_ENDPOINT="http://127.0.0.1:9000"
RCLONE_CONFIG_S3TESTE_ACCESS_KEY_ID="ciminio"
RCLONE_CONFIG_S3TESTE_SECRET_ACCESS_KEY="ciminio-segredo"
RCLONE_CONFIG_S3TESTE_FORCE_PATH_STYLE="true"
EOF
chmod 600 "$PICSAUDE_HOME/.env"
umask 022

# shellcheck source=deploy/magalu/lib.sh
. "$S/lib.sh"
carregar_env

psql_db() { dc exec -T db psql -U picsaude -d picsaude -AtX -v ON_ERROR_STOP=1 -c "$1"; }
alembic_ver() { psql_db "SELECT version_num FROM alembic_version"; }
tabela_existe() { [ "$(psql_db "SELECT to_regclass('public.$1') IS NOT NULL")" = t ]; }
borda() { curl -sS -k --max-time 20 --resolve localhost:443:127.0.0.1 "$@"; }
status_borda() { borda -o /dev/null -w '%{http_code}' "https://localhost$1"; }
atual_e() { [ "$(imagem_atual)" = "$1" ] || falha "estado/atual = $(imagem_atual), esperado $1"; }
mesma_lista() {
  local agora; agora="$(impressao_lista_espera)"
  [ "$agora" = "$1" ] || falha "lista de espera mudou ($2): esperado $1, ficou $agora"
  ok "lista de espera intacta depois de: $2 ($agora)"
}

# ════════════════════════════════════════════════════════════════════════════
passo "Imagens A (código do PR), B (A + migração M1), C (B + migração M2 + web quebrado)"
docker build -q -t picsaude-ci:a "$REPO" >/dev/null
bash "$S/ci/auditar-imagem.sh" picsaude-ci:a > "$PICSAUDE_HOME/auditoria.txt" || { cat "$PICSAUDE_HOME/auditoria.txt"; falha "auditoria da imagem"; }
ok "imagem A sem segredos nem bancos (auditar-imagem.sh)"
HEAD_A="$(docker run --rm --entrypoint alembic picsaude-ci:a heads | awk '{print $1}')"
[ "$(wc -w <<<"$HEAD_A")" -eq 1 ] || falha "esperava 1 head alembic, achei: $HEAD_A"
info "head da imagem A: $HEAD_A"
T="$PICSAUDE_HOME/build"; mkdir -p "$T/b" "$T/c"
cat > "$T/b/ci_m1.py" <<EOF
"""CI: migração M1 do teste de retorno de versão (só existe no CI)."""
from alembic import op
import sqlalchemy as sa
revision = "ci00retorno1"
down_revision = "$HEAD_A"
branch_labels = None
depends_on = None
def upgrade():
    op.create_table("ci_retorno_m1", sa.Column("id", sa.Integer, primary_key=True))
def downgrade():
    op.drop_table("ci_retorno_m1")
EOF
printf 'FROM picsaude-ci:a\nCOPY ci_m1.py /app/alembic/versions/ci_m1.py\n' > "$T/b/Dockerfile"
docker build -q -t picsaude-ci:b "$T/b" >/dev/null
sed -e 's/ci00retorno1/ci00retorno2/; s/"'"$HEAD_A"'"/"ci00retorno1"/; s/ci_retorno_m1/ci_retorno_m2/g; s/M1/M2/' "$T/b/ci_m1.py" > "$T/c/ci_m2.py"
printf 'FROM picsaude-ci:b\nCOPY ci_m2.py /app/alembic/versions/ci_m2.py\nCMD ["sh","-c","echo web quebrado de proposito no CI; exit 1"]\n' > "$T/c/Dockerfile"
docker build -q -t picsaude-ci:c "$T/c" >/dev/null
ok "imagens A, B e C construídas"

# ════════════════════════════════════════════════════════════════════════════
passo "Compose: só o caddy publica portas; banco montado no caminho do PostgreSQL 18+"
# A regra vale para o arquivo de PRODUÇÃO, sem o ajuste de CI.
PICSAUDE_IMAGE_REF=picsaude-ci:a PICSAUDE_COMPOSE_EXTRA="" dc config --format json > "$PICSAUDE_HOME/compose.json"
python3 - "$PICSAUDE_HOME/compose.json" <<'PY' || falha "regra de portas/volume do compose"
import json, sys
c = json.load(open(sys.argv[1]))
com_portas = sorted(n for n, s in c["services"].items() if s.get("ports"))
assert com_portas == ["caddy"], f"serviços com porta publicada: {com_portas}"
alvos = [v["target"] for v in c["services"]["db"]["volumes"]]
assert alvos == ["/var/lib/postgresql"], f"volume do db: {alvos}"
print("ok", com_portas, alvos)
PY
ok "só o caddy publica portas; db em /var/lib/postgresql"
if PICSAUDE_IMAGE_REF="" docker compose -f "$PICSAUDE_COMPOSE_FILE" --env-file "$PICSAUDE_ENV_FILE" config >/dev/null 2>&1; then
  falha "compose aceitou subir sem imagem definida"
fi
ok "compose recusa subir sem a imagem vinda do estado"

# ════════════════════════════════════════════════════════════════════════════
passo "Primeira publicação (imagem A)"
"$S/publicar.sh" picsaude-ci:a 2>&1 | tee "$PICSAUDE_HOME/pub-a.txt" || falha "publicar A"
atual_e picsaude-ci:a
grep -q "sem-tabela (aceitável: primeira publicação" "$PICSAUDE_HOME/pub-a.txt" \
  || falha "a primeira publicação não reconheceu 'sem-tabela' como o caso aceitável"
grep -q "lista de espera criada pela primeira migração: 0:-" "$PICSAUDE_HOME/pub-a.txt" \
  || falha "depois da 1ª migração a lista deveria existir e estar vazia"
ok "caso 'sem-tabela' ACEITO só aqui: primeira publicação, antes da 1ª migração"
cmp -s "$PICSAUDE_HOME/.env" "$PICSAUDE_HOME/estado/env.ok" || falha "a 1ª publicação não gravou estado/env.ok"
ok "1ª publicação gravou o .env que funcionou (estado/env.ok)"
[ "$(alembic_ver)" = "$HEAD_A" ] || falha "alembic depois de A: $(alembic_ver)"
ok "A no ar; alembic em $HEAD_A; /health e /health/db 200 por dentro e pela borda HTTPS"

# ════════════════════════════════════════════════════════════════════════════
passo "Portas fechadas e PostgreSQL 18 gravando no volume nomeado"
for p in 5432 8000; do
  if timeout 3 bash -c "</dev/tcp/127.0.0.1/$p" 2>/dev/null; then falha "porta $p aberta no host"; fi
done
[ -z "$(docker port picsaude-web-1)" ] && [ -z "$(docker port picsaude-db-1)" ] || falha "web/db com porta publicada"
ok "5432 e 8000 fechadas no host; web e db sem porta publicada"
dd="$(psql_db 'SHOW data_directory')"; ver="$(psql_db 'SHOW server_version_num')"
info "data_directory=$dd server_version_num=$ver"
[ "${ver:0:2}" = "$POSTGRES_MAJOR" ] || falha "versão do PostgreSQL: $ver"
[ "$dd" = "/var/lib/postgresql/$POSTGRES_MAJOR/docker" ] || falha "data_directory inesperado: $dd"
montagens="$(docker inspect picsaude-db-1 --format '{{range .Mounts}}{{.Type}}:{{.Name}}:{{.Destination}} {{end}}')"
info "montagens do db: $montagens"
[ "$(echo $montagens)" = "volume:picsaude_pgdata:/var/lib/postgresql" ] || falha "o db tem montagem extra ou anônima: $montagens"
ok "PostgreSQL $POSTGRES_MAJOR em $dd, dentro do volume picsaude_pgdata, sem volume anônimo"

# ════════════════════════════════════════════════════════════════════════════
passo "Lista de espera com dados INVENTADOS (3 pelo formulário público, 2 direto)"
for i in um dois tres; do
  c="$(borda -o /dev/null -w '%{http_code}' -H 'content-type: application/json' \
       -d "{\"nome\":\"Pessoa Inventada $i\",\"email\":\"$i@exemplo.invalid\",\"origem\":\"ci\"}" \
       https://localhost/lista-espera)"
  [ "$c" = 201 ] || falha "POST /lista-espera devolveu $c"
done
psql_db "INSERT INTO lista_espera.inscricoes (nome, email, origem) VALUES
         ('Inventada Sem Origem', 'sem-origem@exemplo.invalid', NULL),
         ('Conceição Açaí Inventada', 'acento@exemplo.invalid', 'ci-direto')" >/dev/null
F0="$(impressao_lista_espera)"
[ "$(contagem_de_impressao "$F0")" = 5 ] || falha "esperava 5 inscrições, impressão $F0"
ok "5 inscrições inventadas; impressão digital $F0"

# ════════════════════════════════════════════════════════════════════════════
passo "/metrics bloqueado na borda"
for p in /metrics /metrics/ /METRICS //metrics '/metrics?x=1' /%6detrics /./metrics /metrics/../metrics; do
  c="$(status_borda "$p")"
  info "$p → $c"
  [ "$c" != 200 ] || falha "$p respondeu 200 pela borda"
done
ok "nenhuma variação de /metrics responde 200 pela borda"

# ════════════════════════════════════════════════════════════════════════════
passo "X-Forwarded-For: o Caddy sobrescreve o valor forjado"
dc stop web >/dev/null
docker run -d --name ci-eco --network picsaude_interna --network-alias web python:3.11-slim python3 -c '
import http.server
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        b = (self.headers.get("X-Forwarded-For", "") + "|" + self.headers.get("X-Real-IP", "")).encode()
        self.send_response(200); self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)
    def log_message(self, *a): pass
http.server.HTTPServer(("0.0.0.0", 8000), H).serve_forever()' >/dev/null
sleep 3
visto=""
for _ in $(seq 1 10); do
  visto="$(borda -H 'X-Forwarded-For: 6.6.6.6, 7.7.7.7' -H 'X-Real-IP: 6.6.6.6' https://localhost/qualquer || true)"
  [ -n "$visto" ] && break; sleep 1
done
docker rm -f ci-eco >/dev/null
info "o backend recebeu X-Forwarded-For|X-Real-IP = $visto"
case "$visto" in *6.6.6.6*|*7.7.7.7*|"") falha "valor forjado chegou ao backend (ou eco vazio): $visto" ;; esac
[ "${visto%%|*}" = "${visto##*|}" ] || falha "XFF e X-Real-IP divergem: $visto"
dc up -d web >/dev/null; esperar_saude || falha "web não voltou depois do eco"
ok "backend recebe o IP real da conexão; o valor forjado some"

passo "Rate limit não se contorna trocando o X-Forwarded-For"
viu429=""
for i in $(seq 1 70); do
  c="$(borda -o /dev/null -w '%{http_code}' -H "X-Forwarded-For: 10.9.$((i/250)).$((i%250))" \
       -H 'content-type: application/json' \
       -d '{"nome":"Robo Honeypot","email":"robo@exemplo.invalid","empresa":"isca"}' \
       https://localhost/lista-espera)"
  if [ "$c" = 429 ]; then viu429="na tentativa $i"; break; fi
done
[ -n "$viu429" ] || falha "70 POSTs com XFF diferentes e nenhum 429: o rate limit foi contornado"
ok "429 $viu429 mesmo trocando o XFF a cada pedido (honeypot: nada gravado)"
mesma_lista "$F0" "teste de rate limit (honeypot)"
info "aguardando a janela do rate limit (61 s)"; sleep 61

# ════════════════════════════════════════════════════════════════════════════
passo "PICSAUDE_BASE_URL e QR Code"
borda -o "$PICSAUDE_HOME/qr.png" https://localhost/prescricoes/DEMO-FILA-0001/qr
qr="$(zbarimg --raw -q "$PICSAUDE_HOME/qr.png")"
info "QR Code lido: $qr"
[ "$qr" = "https://localhost/public/prescricoes/DEMO-FILA-0001" ] || falha "QR aponta para: $qr"
[ "$(status_borda /public/prescricoes/DEMO-FILA-0001)" = 200 ] || falha "URL do QR não abre"
ok "QR Code aponta para PICSAUDE_BASE_URL e a URL abre (200)"

# ════════════════════════════════════════════════════════════════════════════
passo "Persona admin: varredura de todas as rotas GET e a lista de espera"
TOKEN="$(borda -H 'content-type: application/json' -d '{"role":"admin"}' https://localhost/demo/login \
         | python3 -c 'import json,sys; print(json.load(sys.stdin)["access_token"])')"
borda https://localhost/openapi.json > "$PICSAUDE_HOME/openapi.json"
python3 - "$PICSAUDE_HOME/openapi.json" "$TOKEN" <<'PY' || falha "varredura admin"
import json, ssl, sys, time, urllib.request, urllib.error
spec = json.load(open(sys.argv[1])); tok = sys.argv[2]
ctx = ssl._create_unverified_context()
marcas = [b"exemplo.invalid", b"Pessoa Inventada", "Conceição Açaí".encode()]
rotas = sorted(p for p, m in spec["paths"].items() if "get" in m and "{" not in p)
contagem, vazou = {}, []
for p in rotas:
    for tentativa in range(3):
        req = urllib.request.Request("https://localhost" + p, headers={"Authorization": f"Bearer {tok}"})
        try:
            r = urllib.request.urlopen(req, context=ctx, timeout=20); cod, corpo = r.status, r.read()
        except urllib.error.HTTPError as e:
            cod, corpo = e.code, e.read()
        if cod != 429: break
        time.sleep(15)
    contagem[cod] = contagem.get(cod, 0) + 1
    if cod >= 500: print(f"   (pré-existente, fora do escopo) {p} → {cod}")
    if any(m in corpo for m in marcas): vazou.append(p)
    time.sleep(0.1)
print(f"rotas GET sem parâmetro varridas como admin: {len(rotas)}; status: {contagem}")
metodos = sorted(spec["paths"].get("/lista-espera", {}).keys())
print(f"/lista-espera no OpenAPI: {metodos}")
assert metodos == ["post"], metodos
assert not vazou, f"dado da lista de espera apareceu em: {vazou}"
print("nenhuma rota devolveu dado da lista de espera")
PY
c="$(borda -o /dev/null -w '%{http_code}' -H "Authorization: Bearer $TOKEN" https://localhost/lista-espera)"
case "$c" in 404|405) ;; *) falha "GET /lista-espera como admin devolveu $c" ;; esac
ok "admin não alcança a lista de espera (só POST existe; GET → $c; nenhuma rota GET devolve os dados)"

# ════════════════════════════════════════════════════════════════════════════
passo "instance_id: reset → reiniciar o web → site no ar"
psql_db "CREATE TABLE public.ci_marcador (x int)" >/dev/null
"$S/reset-demo.sh" || falha "reset-demo.sh"
tabela_existe ci_marcador && falha "o reset não apagou o schema public (marcador sobreviveu)"
ok "reset diário: public recriado (marcador sumiu), sentinelas conferidas, site no ar"
mesma_lista "$F0" "reset diário"
dc restart web >/dev/null; esperar_saude || falha "site fora depois de reiniciar o web"
ok "web reiniciado depois do reset: site no ar"
dc up -d --force-recreate web >/dev/null; esperar_saude || falha "site fora depois de recriar o web"
ok "web recriado depois do reset: site no ar"
if dc logs web 2>&1 | grep -q "DIVERGÊNCIA detectada no instance_id"; then falha "divergência de instance_id no log"; fi
ok "nenhuma divergência de instance_id nos logs"

# ════════════════════════════════════════════════════════════════════════════
passo "Guardas do reset"
psql_db "CREATE TABLE public.ci_marcador2 (x int)" >/dev/null
set +e
dc run --rm --no-TTY -e DATABASE_URL= -v "$S/guarda-reset.sh:/ops/guarda-reset.sh:ro" web sh /ops/guarda-reset.sh > "$PICSAUDE_HOME/g1.txt" 2>&1; rc1=$?
dc run --rm --no-TTY -e PGOPTIONS='-c search_path=lista_espera' -v "$S/guarda-reset.sh:/ops/guarda-reset.sh:ro" web sh /ops/guarda-reset.sh > "$PICSAUDE_HOME/g2.txt" 2>&1; rc2=$?
set -e
info "DATABASE_URL vazia → saída $rc1: $(grep -h ABORTANDO "$PICSAUDE_HOME/g1.txt" | head -1)"
info "search_path=lista_espera → saída $rc2: $(grep -h -e ABORTANDO -e 'schema que' "$PICSAUDE_HOME/g2.txt" | tr '\n' ' ')"
[ "$rc1" = 3 ] || falha "guarda de DATABASE_URL vazia saiu com $rc1"
[ "$rc2" = 4 ] || falha "guarda de schema saiu com $rc2"
tabela_existe ci_marcador2 || falha "uma guarda deixou o reset rodar"
ok "DATABASE_URL vazia aborta (3); schema ≠ public aborta (4); nada foi dropado"
mesma_lista "$F0" "guardas do reset"
psql_db "DROP TABLE public.ci_marcador2" >/dev/null

# ════════════════════════════════════════════════════════════════════════════
# "sem-tabela" ≠ "indisponivel": com versão já publicada, os dois abortam
# publicar, reset e voltar ANTES de mudar qualquer coisa.
web_marca() { docker inspect -f '{{.Id}} {{.State.StartedAt}}' picsaude-web-1; }
deve_abortar() {
  # deve_abortar <trecho-da-mensagem> <script> [args…]
  local msg="$1"; shift
  local saida="$PICSAUDE_HOME/aborto.txt" rc web_antes
  web_antes="$(web_marca)"
  set +e; "$S/$1" "${@:2}" > "$saida" 2>&1; rc=$?; set -e
  [ "$rc" -ne 0 ] || { cat "$saida"; falha "$1 ${*:2} deveria abortar"; }
  grep -qF "$msg" "$saida" || { cat "$saida"; falha "$1 abortou, mas sem a mensagem esperada: $msg"; }
  grep -q "predeploy (alembic" "$saida" && falha "$1 chegou a rodar o predeploy"
  atual_e picsaude-ci:a
  [ "$(alembic_ver)" = "$HEAD_A" ] || falha "$1 mexeu no alembic: $(alembic_ver)"
  tabela_existe ci_marcador3 || falha "$1 resetou o schema public"
  [ "$(web_marca)" = "$web_antes" ] || falha "$1 parou ou recriou o web"
  ok "$1 ${*:2} abortou sem mudar nada (web, estado, alembic e public intactos)"
}

passo "Lista de espera ILEGÍVEL (lock preso → timeout) → publicar, reset e voltar abortam"
psql_db "CREATE TABLE public.ci_marcador3 (x int)" >/dev/null
docker exec -d picsaude-db-1 psql -U picsaude -d picsaude -c \
  "BEGIN; LOCK TABLE lista_espera.inscricoes IN ACCESS EXCLUSIVE MODE; SELECT pg_sleep(900);"
for _ in $(seq 1 20); do
  [ "$(psql_db "SELECT count(*) FROM pg_locks l JOIN pg_class c ON c.oid = l.relation
                WHERE c.relname = 'inscricoes' AND l.mode = 'AccessExclusiveLock' AND l.granted")" = 1 ] && break
  sleep 1
done
export PICSAUDE_LISTA_TENTATIVAS=2 PICSAUDE_LISTA_TIMEOUT_MS=2000
[ "$(impressao_lista_espera)" = indisponivel ] || falha "com o lock preso, a impressão deveria ser 'indisponivel'"
ok "lock preso na tabela: a impressão sai 'indisponivel' (não 'sem-tabela')"
MSG_ILEGIVEL="ABORTADO sem mudar nada: não consegui consultar a lista de espera"
deve_abortar "$MSG_ILEGIVEL" reset-demo.sh
deve_abortar "$MSG_ILEGIVEL" publicar.sh picsaude-ci:b
deve_abortar "$MSG_ILEGIVEL" voltar.sh picsaude-ci:a
unset PICSAUDE_LISTA_TENTATIVAS PICSAUDE_LISTA_TIMEOUT_MS
psql_db "SELECT count(pg_terminate_backend(pid)) FROM pg_stat_activity
         WHERE query LIKE '%pg_sleep(900)%' AND pid <> pg_backend_pid()" >/dev/null
mesma_lista "$F0" "lock preso e solto"

passo "Tabela da lista AUSENTE com versão já publicada → publicar, reset e voltar abortam"
psql_db "ALTER TABLE lista_espera.inscricoes RENAME TO inscricoes_ci_escondida" >/dev/null
[ "$(impressao_lista_espera)" = sem-tabela ] || falha "sem a tabela, a impressão deveria ser 'sem-tabela'"
ok "tabela ausente: a impressão sai 'sem-tabela' (não 'indisponivel')"
MSG_SEM_TABELA="NÃO EXISTE, mas já há versão publicada"
deve_abortar "$MSG_SEM_TABELA" reset-demo.sh
deve_abortar "$MSG_SEM_TABELA" publicar.sh picsaude-ci:b
deve_abortar "$MSG_SEM_TABELA" voltar.sh picsaude-ci:a
psql_db "ALTER TABLE lista_espera.inscricoes_ci_escondida RENAME TO inscricoes" >/dev/null
psql_db "DROP TABLE public.ci_marcador3" >/dev/null
mesma_lista "$F0" "tabela escondida e devolvida"

# ════════════════════════════════════════════════════════════════════════════
passo "Publicar B (migração M1)"
"$S/publicar.sh" picsaude-ci:b || falha "publicar B"
atual_e picsaude-ci:b
[ "$(alembic_ver)" = ci00retorno1 ] || falha "alembic depois de B: $(alembic_ver)"
tabela_existe ci_retorno_m1 || falha "M1 não criou ci_retorno_m1"
ok "B no ar; alembic em ci00retorno1 (M1)"
mesma_lista "$F0" "publicar B"

# ════════════════════════════════════════════════════════════════════════════
passo "Publicar C (aplica M2 e quebra o web) → retorno AUTOMÁTICO a B com reset"
set +e; "$S/publicar.sh" picsaude-ci:c; rc=$?; set -e
[ "$rc" -ne 0 ] || falha "publicar C deveria falhar"
atual_e picsaude-ci:b
[ "$(alembic_ver)" = ci00retorno1 ] || falha "depois do retorno, alembic = $(alembic_ver) (esperado ci00retorno1)"
tabela_existe ci_retorno_m2 && falha "M2 sobreviveu ao retorno"
esperar_saude || falha "site fora depois do retorno automático"
grep -q "Voltei sozinho" "$ALERTAS" || falha "aviso do retorno automático não chegou"
ok "C falhou; voltou sozinho a B; banco reconstruído pelas migrações de B (M2 sumiu); aviso enviado"
mesma_lista "$F0" "retorno automático"

# ════════════════════════════════════════════════════════════════════════════
passo "voltar.sh (manual) → A, com M1 no meio"
"$S/voltar.sh" || falha "voltar.sh"
atual_e picsaude-ci:a
[ "$(imagem_anterior)" = picsaude-ci:b ] || falha "anterior deveria ser B"
[ "$(alembic_ver)" = "$HEAD_A" ] || falha "alembic depois de voltar: $(alembic_ver)"
tabela_existe ci_retorno_m1 && falha "M1 sobreviveu ao voltar"
ok "voltou para A: alembic em $HEAD_A, M1 sumiu, site no ar"
mesma_lista "$F0" "voltar.sh"

# ════════════════════════════════════════════════════════════════════════════
passo "Dados sobrevivem a recriar o contêiner do banco e a derrubar tudo"
psql_db "SELECT 1 FROM prescricoes WHERE protocolo = 'DEMO-FILA-0001'" | grep -q 1 || falha "sentinela ausente"
dc up -d --force-recreate db >/dev/null
esperar_saude || { dc restart web >/dev/null; esperar_saude || falha "site fora depois de recriar o db"; }
psql_db "SELECT 1 FROM prescricoes WHERE protocolo = 'DEMO-FILA-0001'" | grep -q 1 || falha "o banco perdeu dados ao recriar o contêiner"
ok "db recriado: banco inteiro preservado (sentinela DEMO-FILA-0001 presente)"
mesma_lista "$F0" "recriar o contêiner do banco"
dc down >/dev/null
"$S/subir.sh" || falha "subir.sh depois de docker compose down"
ok "compose down (SEM -v) + subir.sh: tudo de volta"
mesma_lista "$F0" "compose down + subir.sh"

# ════════════════════════════════════════════════════════════════════════════
passo "Reinício do Docker (simula o reboot do servidor)"
sudo systemctl restart docker
sleep 5
esperar_saude || falha "site não voltou sozinho depois de reiniciar o Docker"
ok "Docker reiniciado: os três contêineres voltaram sozinhos (restart: unless-stopped)"
mesma_lista "$F0" "reinício do Docker"

# ════════════════════════════════════════════════════════════════════════════
passo "Virada do endereço: .env não aplicado bloqueia; aplicar-env.sh troca; guardas; --desfazer"
ENVF="$PICSAUDE_HOME/.env"; ENV_OK="$PICSAUDE_HOME/estado/env.ok"
cp "$ENVF" "$PICSAUDE_HOME/env.original"
troca_env() {
  python3 - "$ENVF" "$1" "$2" <<'PY'
import re, sys
p, k, v = sys.argv[1:]
s = open(p).read()
linha = f'{k}="{v}"'
if re.search(rf"^{k}=", s, re.M):
    s = re.sub(rf"^{k}=.*$", lambda m: linha, s, flags=re.M)
else:
    s += linha + "\n"
open(p, "w").write(s)
PY
}
caddy_marca() { docker inspect -f '{{.Id}}' picsaude-caddy-1; }
borda_em() { curl -sS -k --max-time 20 -o /dev/null -w '%{http_code}' --resolve "$1:443:127.0.0.1" "https://$1$2"; }
aplicar_deve_abortar() {
  # aplicar_deve_abortar <trecho-da-mensagem>
  local saida="$PICSAUDE_HOME/aplicar.txt" rc c_antes ok_antes
  c_antes="$(caddy_marca)"; ok_antes="$(sha256sum < "$ENV_OK")"
  set +e; "$S/aplicar-env.sh" > "$saida" 2>&1; rc=$?; set -e
  [ "$rc" -ne 0 ] || { cat "$saida"; falha "aplicar-env.sh deveria abortar ($1)"; }
  grep -qF "$1" "$saida" || { cat "$saida"; falha "aplicar-env.sh abortou sem a mensagem: $1"; }
  [ "$(caddy_marca)" = "$c_antes" ] || falha "aplicar-env.sh recriou o caddy antes de abortar"
  [ "$(sha256sum < "$ENV_OK")" = "$ok_antes" ] || falha "aplicar-env.sh mexeu em estado/env.ok ao abortar"
  ok "aplicar-env.sh abortou sem mudar nada: $1"
}

psql_db "CREATE TABLE public.ci_marcador3 (x int)" >/dev/null
troca_env PICSAUDE_SITE_ADDRESS "localhost, virada.localhost"
troca_env PICSAUDE_BASE_URL "https://virada.localhost"
MSG_ENV="o .env foi editado e ainda não foi aplicado"
deve_abortar "$MSG_ENV" reset-demo.sh
deve_abortar "$MSG_ENV" publicar.sh picsaude-ci:b
deve_abortar "$MSG_ENV" voltar.sh picsaude-ci:b
set +e; "$S/vigia.sh" > "$PICSAUDE_HOME/vigia-env.txt" 2>&1; rc=$?; set -e
[ "$rc" -ne 0 ] && grep -q "editado e não aplicado" "$PICSAUDE_HOME/vigia-env.txt" || { cat "$PICSAUDE_HOME/vigia-env.txt"; falha "vigia não acusou o .env não aplicado"; }
grep -q "site fora" "$PICSAUDE_HOME/vigia-env.txt" && falha "vigia confundiu .env não aplicado com site fora"
ok "vigia acusa o .env não aplicado (e não o confunde com site fora)"

c_antes="$(caddy_marca)"
"$S/aplicar-env.sh" || falha "aplicar-env.sh com endereço novo"
[ "$(caddy_marca)" != "$c_antes" ] || falha "o caddy não foi recriado com o endereço novo"
[ "$(borda_em virada.localhost /health/db)" = 200 ] || falha "virada.localhost sem HTTPS"
[ "$(borda_em localhost /health/db)" = 200 ] || falha "localhost parou de responder"
cmp -s "$ENVF" "$ENV_OK" || falha "estado/env.ok não foi atualizado"
curl -sS -k --resolve virada.localhost:443:127.0.0.1 -o "$PICSAUDE_HOME/qr2.png" \
  https://virada.localhost/prescricoes/DEMO-FILA-0001/qr
qr="$(zbarimg --raw -q "$PICSAUDE_HOME/qr2.png")"
[ "$qr" = "https://virada.localhost/public/prescricoes/DEMO-FILA-0001" ] || falha "QR depois da virada: $qr"
tabela_existe ci_marcador3 || falha "aplicar-env.sh resetou o banco"
"$S/vigia.sh" || falha "vigia depois de aplicar"
ok "aplicar-env.sh: caddy e web recriados, HTTPS nos dois nomes, QR Code no endereço novo, banco intacto"
mesma_lista "$F0" "aplicar-env.sh"

troca_env PICSAUDE_SITE_ADDRESS "localhost, virada.localhost, nao-existe.picsaude-ci.invalid"
troca_env PICSAUDE_IP_PUBLICO "203.0.113.10"
aplicar_deve_abortar "nao-existe.picsaude-ci.invalid não resolve"
troca_env PICSAUDE_SITE_ADDRESS "localhost, virada.localhost"
troca_env PICSAUDE_BASE_URL "https://outro.localhost"
aplicar_deve_abortar "não está em PICSAUDE_SITE_ADDRESS"
troca_env PICSAUDE_BASE_URL "https://virada.localhost"
troca_env POSTGRES_PASSWORD "outra-senha-qualquer"
aplicar_deve_abortar "POSTGRES_PASSWORD mudou"

"$S/aplicar-env.sh" --desfazer || falha "aplicar-env.sh --desfazer"
cmp -s "$ENVF" "$ENV_OK" || falha "--desfazer não devolveu o último .env que funcionou"
grep -q "outra-senha-qualquer" "$PICSAUDE_HOME/estado/env.desfeito" || falha "--desfazer não guardou o .env editado"
ok "--desfazer: voltou ao último .env que funcionou e guardou o editado"

cp "$PICSAUDE_HOME/env.original" "$ENVF"; chmod 600 "$ENVF"
"$S/aplicar-env.sh" || falha "aplicar-env.sh de volta ao endereço original"
[ "$(borda_em localhost /health/db)" = 200 ] || falha "localhost sem HTTPS depois de voltar"
[ "$(dc exec -T web printenv PICSAUDE_BASE_URL)" = "https://localhost" ] || falha "BASE_URL não voltou"
ok "de volta ao endereço original pelo mesmo caminho"
psql_db "DROP TABLE public.ci_marcador3" >/dev/null
mesma_lista "$F0" "virada de endereço e volta"

# ════════════════════════════════════════════════════════════════════════════
passo "Backup criptografado da lista de espera + ensaio de restauração"
# Servidor S3 local para o teste: o próprio rclone (`rclone serve s3`), no
# papel do Object Storage da Magalu. (A imagem minio/minio saiu do Docker Hub.)
rclone version | head -1
mkdir -p "$PICSAUDE_HOME/s3/backup-lista"
rclone serve s3 --addr 127.0.0.1:9000 --auth-key ciminio,ciminio-segredo \
  "$PICSAUDE_HOME/s3" > "$PICSAUDE_HOME/s3.log" 2>&1 &
S3_PID=$!
trap 'kill $RECEPTOR_PID $S3_PID 2>/dev/null || true' EXIT
s3_ok=""
for _ in $(seq 1 30); do
  kill -0 "$S3_PID" 2>/dev/null || { cat "$PICSAUDE_HOME/s3.log"; falha "rclone serve s3 morreu"; }
  rclone lsd s3teste: >/dev/null 2>&1 && { s3_ok=1; break; }
  sleep 1
done
[ -n "$s3_ok" ] || { cat "$PICSAUDE_HOME/s3.log"; falha "servidor S3 de teste não respondeu"; }
"$S/backup-lista-espera.sh" || falha "backup-lista-espera.sh"
obj="$(rclone lsf --files-only s3teste:backup-lista/diario | tail -1)"
[ -n "$obj" ] || falha "nenhum objeto no destino"
rclone copyto "s3teste:backup-lista/diario/$obj" "$PICSAUDE_HOME/baixado.age"
head -c 64 "$PICSAUDE_HOME/baixado.age" | grep -q age-encryption.org || falha "objeto não está criptografado"
if grep -a -q -e exemplo.invalid -e 'Pessoa Inventada' "$PICSAUDE_HOME/baixado.age"; then falha "texto claro no backup"; fi
ok "backup no armazenamento de objetos ($obj), criptografado com age, sem texto claro"
export PICSAUDE_BACKUP_CHAVE_ARQUIVO="$PICSAUDE_HOME/chave-ci.txt"
"$S/restaurar-lista-espera.sh" --verificar 2>&1 | tee "$PICSAUDE_HOME/rest.txt"
grep -q "linhas no backup: 5 · linhas na lista no ar: 5" "$PICSAUDE_HOME/rest.txt" || falha "ensaio de restauração não bateu"
ok "ensaio de restauração: 5 linhas no backup = 5 no ar"
age-keygen -o "$PICSAUDE_HOME/chave-errada.txt" 2>/dev/null
if PICSAUDE_BACKUP_CHAVE_ARQUIVO="$PICSAUDE_HOME/chave-errada.txt" "$S/restaurar-lista-espera.sh" --verificar >/dev/null 2>&1; then
  falha "restaurou com a chave errada"
fi
ok "com a chave errada, a restauração recusa"
psql_db "TRUNCATE lista_espera.inscricoes" >/dev/null   # perda simulada (só no CI)
[ "$(contagem_de_impressao "$(impressao_lista_espera)")" = 0 ] || falha "truncate"
"$S/restaurar-lista-espera.sh" --aplicar >/dev/null 2>&1 || falha "restaurar --aplicar"
mesma_lista "$F0" "perda total simulada + restauração do backup"
unset PICSAUDE_BACKUP_CHAVE_ARQUIVO

# ════════════════════════════════════════════════════════════════════════════
passo "Cópia da lista de espera de uma 'Render' inventada (PostgreSQL 18 separado)"
docker run -d --name ci-origem --network picsaude_interna -e POSTGRES_PASSWORD=origem postgres:18 >/dev/null
for _ in $(seq 1 60); do docker exec ci-origem pg_isready -U postgres >/dev/null 2>&1 && break; sleep 1; done
sleep 2
origem_sql() { docker exec -i ci-origem psql -U postgres -AtX -v ON_ERROR_STOP=1 -c "$1"; }
origem_sql "CREATE SCHEMA lista_espera;
  CREATE TABLE lista_espera.inscricoes (id serial PRIMARY KEY, nome varchar(200) NOT NULL,
    email varchar(254) NOT NULL, origem varchar(100), created_at timestamptz NOT NULL DEFAULT now());
  INSERT INTO lista_espera.inscricoes (nome, email, origem, created_at) VALUES
    ('Render Inventada A', 'a@exemplo.invalid', 'entrar', '2026-11-01 10:00:00.123456+00'),
    ('Render Inventada B', 'b@exemplo.invalid', NULL,     '2026-11-02 11:00:00+00'),
    ('Render Inventada B', 'b@exemplo.invalid', NULL,     '2026-11-02 11:00:00+00'),
    ('João Ação Inventado', 'joao@exemplo.invalid', 'entrar', '2026-11-03 12:00:00+00')" >/dev/null
export ORIGEM_DATABASE_URL="postgresql://postgres:origem@ci-origem:5432/postgres?sslmode=disable"
copiar() { "$S/copiar-lista-espera.sh" "$@" 2>&1 | tee "$PICSAUDE_HOME/copia.txt"; }
valor() { grep -F "$1" "$PICSAUDE_HOME/copia.txt" | sed -E 's/.*: *//' | tail -1; }
base="$(contagem_de_impressao "$(impressao_lista_espera)")"
copiar --simular
[ "$(valor 'inseridas agora')" = 4 ] || falha "simulação deveria inserir 4"
[ "$(contagem_de_impressao "$(impressao_lista_espera)")" = "$base" ] || falha "--simular gravou"
ok "--simular: inseriria 4 (duplicata exata incluída) e não gravou nada"
copiar
[ "$(valor 'inseridas agora')" = 4 ] && [ "$(valor 'tem de ser 0')" = 0 ] || falha "1ª cópia"
ok "1ª cópia: 4 inseridas, 0 faltando"
copiar
[ "$(valor 'inseridas agora')" = 0 ] && [ "$(valor 'tem de ser 0')" = 0 ] || falha "2ª cópia duplicou"
[ "$(contagem_de_impressao "$(impressao_lista_espera)")" = "$((base + 4))" ] || falha "contagem depois da 2ª cópia"
ok "2ª cópia seguida: 0 inseridas (idempotente)"
# Entre as cópias, os DOIS lados recebem inscrições novas, com ids que colidem.
origem_sql "INSERT INTO lista_espera.inscricoes (nome, email, origem) VALUES
            ('Render Nova Pos Copia', 'nova@exemplo.invalid', 'entrar')" >/dev/null
c="$(borda -o /dev/null -w '%{http_code}' -H 'content-type: application/json' \
     -d '{"nome":"Magalu Nova Inventada","email":"magalu@exemplo.invalid","origem":"ci"}' https://localhost/lista-espera)"
[ "$c" = 201 ] || falha "POST na Magalu: $c"
copiar
[ "$(valor 'inseridas agora')" = 1 ] && [ "$(valor 'tem de ser 0')" = 0 ] || falha "cópia pós-virada"
[ "$(contagem_de_impressao "$(impressao_lista_espera)")" = "$((base + 6))" ] || falha "contagem final"
ok "cópia pós-virada: só a inscrição nova da Render entrou; a da Magalu ficou; nada perdido"
if grep -q -e exemplo.invalid -e Inventad "$PICSAUDE_HOME/copia.txt"; then falha "a saída da cópia mostrou dado"; fi
ok "a saída da cópia só tem contagens (nenhum nome ou e-mail)"
docker rm -f ci-origem >/dev/null

# ════════════════════════════════════════════════════════════════════════════
passo "Vigia local: avisa ao cair e ao voltar"
"$S/vigia.sh" || falha "vigia com tudo no ar"
ok "vigia: tudo ok"
dc stop web >/dev/null
set +e; "$S/vigia.sh"; rc=$?; set -e
[ "$rc" -ne 0 ] && grep -q "problema na demo" "$ALERTAS" || falha "vigia não avisou a queda"
ok "web parado → vigia avisou a queda"
dc up -d web >/dev/null; esperar_saude
"$S/vigia.sh" || falha "vigia depois da volta"
grep -q "voltou ao normal" "$ALERTAS" || falha "vigia não avisou a volta"
ok "web de volta → vigia avisou a volta"

voltas() { grep -c "voltou ao normal" "$ALERTAS" || true; }
v0="$(voltas)"
set +e; PICSAUDE_VIGIA_MEM_CONTEINER_MAX=1 "$S/vigia.sh"; rc=$?; set -e
[ "$rc" -ne 0 ] && grep -q "do limite de memória" "$ALERTAS" || falha "vigia não avisou contêiner perto do limite de memória"
"$S/vigia.sh" || falha "vigia depois do teste de memória"
[ "$(voltas)" -gt "$v0" ] || falha "vigia não avisou a volta depois da memória"
ok "contêiner perto do limite de memória → aviso; normal → aviso de volta"
set +e; PICSAUDE_VIGIA_MEM_LIVRE_MIN=101 "$S/vigia.sh"; rc=$?; set -e
[ "$rc" -ne 0 ] && grep -q "memória do servidor quase no fim" "$ALERTAS" || falha "vigia não avisou memória do servidor"
"$S/vigia.sh" || falha "vigia depois do teste de memória do servidor"
ok "memória do servidor quase no fim → aviso"

passo "Avisos recebidos (nenhum leva dado pessoal)"
cat "$ALERTAS"
if grep -q -e exemplo.invalid -e Inventad "$ALERTAS"; then falha "aviso com dado"; fi
ok "fim: todos os passos passaram"
