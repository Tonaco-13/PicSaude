#!/bin/sh
# ─────────────────────────────────────────────────────────────────────────────
# Roda DENTRO do contêiner (imagem da aplicação, WORKDIR /app), montado só para
# leitura por lib.sh::resetar_com_imagem. Guardas ANTES de chamar o reset:
#
#  1. DATABASE_URL vazia → aborta. Sem ela, reset_demo_db.py cairia no SQLite
#     do contêiner, "resetaria" um arquivo qualquer e terminaria com sucesso
#     falso, com o PostgreSQL intacto e ninguém avisado.
#  2. DATABASE_URL que não é PostgreSQL → aborta.
#  3. O schema que o reset vai dropar (current_schema()) tem de ser "public".
#     Qualquer outro, e em especial "lista_espera", que guarda dados REAIS,
#     → aborta.
#
# As guardas do próprio script (PICSAUDE_ENV≠prod, DEMO_MODE=true, sentinelas
# pós-seed) continuam valendo; estas se somam a elas.
# ─────────────────────────────────────────────────────────────────────────────
set -eu

case "${DATABASE_URL:-}" in
  "")
    echo "[guarda-reset] ABORTANDO: DATABASE_URL vazia; o reset cairia num SQLite e daria sucesso falso." >&2
    exit 3 ;;
  postgresql://*|postgres://*) ;;
  *)
    echo "[guarda-reset] ABORTANDO: DATABASE_URL não é PostgreSQL." >&2
    exit 3 ;;
esac

python3 - <<'PY'
import os, sys
from sqlalchemy import create_engine, text
url = os.environ["DATABASE_URL"]
if url.startswith("postgres://"):
    url = "postgresql://" + url[len("postgres://"):]
eng = create_engine(url)
with eng.connect() as c:
    schema = c.execute(text("SELECT current_schema()")).scalar()
eng.dispose()
print(f"[guarda-reset] schema que o reset vai dropar: {schema}")
if schema != "public":
    print("[guarda-reset] ABORTANDO: só o schema public pode ser dropado.", file=sys.stderr)
    sys.exit(4)
PY

exec python3 scripts/reset_demo_db.py --sim-eu-quero
