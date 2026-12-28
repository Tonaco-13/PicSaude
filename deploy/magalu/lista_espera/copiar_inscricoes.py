"""
copiar_inscricoes.py: copia lista_espera.inscricoes de um PostgreSQL de
ORIGEM (a Render, ou um banco restaurado de backup) para o de DESTINO (a
Magalu), sem duplicar.

Roda dentro de um contêiner da imagem da aplicação (que já tem psycopg2),
chamado por copiar-lista-espera.sh ou restaurar-lista-espera.sh. Não rode à mão.

Regras
------
* Dados REAIS. Este script NUNCA imprime nome, e-mail ou origem; só contagens.
  Erros saem só com a classe e o código SQLSTATE, porque a mensagem de um erro
  do PostgreSQL pode citar valores.
* Idempotente: rodar 2, 3, N vezes dá o mesmo resultado. A comparação é pelo
  CONTEÚDO (nome, email, origem, created_at), não pelo id. Os ids da origem e
  do destino são sequências independentes: entre a 1ª cópia e a virada do
  DNS, os dois lados podem receber inscrições novas com o MESMO id. Copiar por
  id perderia a inscrição real da Render. Por conteúdo, nada se perde.
* Multiconjunto: se a origem tiver duas linhas idênticas, o destino fica com
  duas, não com uma nem com quatro.
* Tudo numa transação, com a tabela de destino travada contra inserções
  concorrentes. Antes do COMMIT, confere que TODA linha da origem está no
  destino. Se faltar alguma, desfaz tudo (ROLLBACK) e sai com erro.
* --simular faz tudo e desfaz no final: mostra o que faria.

Variáveis: ORIGEM_DATABASE_URL, DESTINO_DATABASE_URL.
Na origem, sem `sslmode` na URL, usa sslmode=require (a Render exige TLS).
"""
from __future__ import annotations

import argparse
import os
import sys
from urllib.parse import parse_qsl, urlencode, urlsplit, urlunsplit

import psycopg2
import psycopg2.extras

TABELA = "lista_espera.inscricoes"
CHAVE = ("nome", "email", "origem", "created_at")


def _com_ssl(url: str) -> str:
    if url.startswith("postgres://"):
        url = "postgresql://" + url[len("postgres://"):]
    partes = urlsplit(url)
    q = dict(parse_qsl(partes.query))
    q.setdefault("sslmode", "require")
    return urlunsplit(partes._replace(query=urlencode(q)))


def _normalizar(url: str) -> str:
    if url.startswith("postgres://"):
        url = "postgresql://" + url[len("postgres://"):]
    return url


def _erro(etapa: str, e: Exception) -> None:
    codigo = getattr(e, "pgcode", None) or "-"
    print(f"[copia] ERRO em {etapa}: {type(e).__name__} (SQLSTATE {codigo})", file=sys.stderr)


def _contar(cur) -> int:
    cur.execute(f"SELECT count(*) FROM {TABELA}")
    return cur.fetchone()[0]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--simular", action="store_true", help="faz tudo e desfaz no final")
    args = ap.parse_args()

    origem_url = os.environ.get("ORIGEM_DATABASE_URL", "")
    destino_url = os.environ.get("DESTINO_DATABASE_URL", "")
    if not origem_url or not destino_url:
        print("[copia] ERRO: defina ORIGEM_DATABASE_URL e DESTINO_DATABASE_URL", file=sys.stderr)
        return 2

    # ── 1. Ler a origem (só leitura) ────────────────────────────────────────
    try:
        with psycopg2.connect(_com_ssl(origem_url), connect_timeout=15) as co:
            co.set_session(readonly=True)
            with co.cursor() as cur:
                cur.execute(
                    f"SELECT nome, email, origem, created_at FROM {TABELA} ORDER BY id"
                )
                linhas = cur.fetchall()
        co.close()
    except Exception as e:  # noqa: BLE001
        _erro("leitura da origem", e)
        return 1
    print(f"[copia] origem: {len(linhas)} inscrições")

    # ── 2. Mesclar no destino, numa transação ───────────────────────────────
    try:
        cd = psycopg2.connect(_normalizar(destino_url), connect_timeout=15)
    except Exception as e:  # noqa: BLE001
        _erro("conexão ao destino", e)
        return 1

    try:
        with cd.cursor() as cur:
            cur.execute("SET LOCAL lock_timeout = '30s'")
            # Bloqueia INSERT concorrente (o site continua lendo; ele não lê).
            cur.execute(f"LOCK TABLE {TABELA} IN SHARE ROW EXCLUSIVE MODE")
            antes = _contar(cur)

            cur.execute(
                """
                CREATE TEMP TABLE _origem (
                    ordem int, nome text, email text, origem text, created_at timestamptz
                ) ON COMMIT DROP
                """
            )
            psycopg2.extras.execute_values(
                cur,
                "INSERT INTO _origem (ordem, nome, email, origem, created_at) VALUES %s",
                [(i, *row) for i, row in enumerate(linhas)],
                page_size=1000,
            )

            # Numeração por conteúdo dos dois lados: a k-ésima cópia de uma
            # linha na origem casa com a k-ésima cópia no destino.
            cur.execute(
                f"""
                WITH o AS (
                    SELECT *, row_number() OVER (
                        PARTITION BY nome, email, origem, created_at ORDER BY ordem) AS k
                    FROM _origem
                ), d AS (
                    SELECT nome, email, origem, created_at, row_number() OVER (
                        PARTITION BY nome, email, origem, created_at ORDER BY id) AS k
                    FROM {TABELA}
                )
                INSERT INTO {TABELA} (nome, email, origem, created_at)
                SELECT o.nome, o.email, o.origem, o.created_at
                FROM o
                WHERE NOT EXISTS (
                    SELECT 1 FROM d
                    WHERE d.nome = o.nome AND d.email = o.email
                      AND d.origem IS NOT DISTINCT FROM o.origem
                      AND d.created_at = o.created_at AND d.k = o.k
                )
                ORDER BY o.ordem
                """
            )
            inseridas = cur.rowcount

            # Conferência antes do COMMIT: faltando = linhas da origem que
            # não estão no destino (tem de ser 0).
            cur.execute(
                f"""
                WITH o AS (
                    SELECT nome, email, origem, created_at, count(*) AS n
                    FROM _origem GROUP BY 1, 2, 3, 4
                ), d AS (
                    SELECT nome, email, origem, created_at, count(*) AS n
                    FROM {TABELA} GROUP BY 1, 2, 3, 4
                )
                SELECT
                  coalesce(sum(greatest(o.n - coalesce(d.n, 0), 0)), 0)
                FROM o LEFT JOIN d
                  ON d.nome = o.nome AND d.email = o.email
                 AND d.origem IS NOT DISTINCT FROM o.origem AND d.created_at = o.created_at
                """
            )
            faltando = int(cur.fetchone()[0])
            depois = _contar(cur)
            so_no_destino = depois - len(linhas) + faltando

        print(f"[copia] destino antes : {antes}")
        print(f"[copia] inseridas agora: {inseridas}")
        print(f"[copia] destino depois: {depois}")
        print(f"[copia] faltando no destino (tem de ser 0): {faltando}")
        print(f"[copia] só no destino (inscrições feitas direto na Magalu): {so_no_destino}")

        if faltando != 0:
            cd.rollback()
            print("[copia] ERRO: a conferência falhou; NADA foi gravado (ROLLBACK).", file=sys.stderr)
            return 1
        if args.simular:
            cd.rollback()
            print("[copia] --simular: nada foi gravado (ROLLBACK).")
            return 0
        cd.commit()
        print("[copia] OK: gravado (COMMIT).")
        return 0
    except Exception as e:  # noqa: BLE001
        cd.rollback()
        _erro("mescla no destino", e)
        return 1
    finally:
        cd.close()


if __name__ == "__main__":
    sys.exit(main())
