"""Posse única do laudo e do atestado: dialeto PostgreSQL, pelos endpoints reais.

O par em SQLite, com o data-fix da migração, está em
`tests/unit/test_posse_unica_laudo_atestado.py`.

A segunda posse é injetada por SQL cru de propósito: prova que o BANCO recusa,
não que o código evita. Sem `NULLS NOT DISTINCT`, dois `(laudo, NULL)` não
colidiriam e a trava do laudo seria decorativa.
"""
from __future__ import annotations

import json

import psycopg2
import pytest

from tests.integration.conftest import (
    SEED_PACIENTE_CPF,
    SEED_PACIENTE_NOME,
    SEED_PRESCRITOR_CNS,
    obter_token_prescritor,
)
from tests.integration.test_laudo_abertura import _LAB, _h, _laudo_liberado


def _um(outer_conn, sql: str, params: tuple):
    with outer_conn.cursor() as cur:
        cur.execute(sql, params)
        linhas = cur.fetchall()
    assert len(linhas) == 1, f"esperava 1 linha, vieram {len(linhas)}: {linhas}"
    return linhas[0]


def _espera_recusa(outer_conn, sql: str, params: tuple) -> None:
    """SAVEPOINT: a violação não pode abortar a transação externa do teste."""
    with outer_conn.cursor() as cur:
        cur.execute("SAVEPOINT sp_posse")
        with pytest.raises(psycopg2.errors.UniqueViolation):
            cur.execute(sql, params)
        cur.execute("ROLLBACK TO SAVEPOINT sp_posse")


def test_laudo_liberado_tem_uma_posse_e_o_banco_recusa_a_segunda(
    client, outer_conn, seed_usuario, seed_paciente
):
    lp = _laudo_liberado(client, obter_token_prescritor(client, seed_usuario))
    laudo_id = _um(outer_conn, "SELECT id FROM laudos WHERE protocolo = %s", (lp,))[0]

    assert _um(
        outer_conn,
        "SELECT de, para FROM laudo_custodia "
        "WHERE laudo_id = %s AND encerrada_em IS NULL", (laudo_id,),
    ) == (_LAB, "paciente")

    _espera_recusa(
        outer_conn,
        "INSERT INTO laudo_custodia (laudo_id, item_id, de, para, transferido_em) "
        "VALUES (%s, NULL, 'x', 'outro', NOW())", (laudo_id,))

    # Encerrada a posse, a próxima entra: exclusividade, não imobilidade.
    with outer_conn.cursor() as cur:
        cur.execute("UPDATE laudo_custodia SET encerrada_em = NOW() "
                    "WHERE laudo_id = %s", (laudo_id,))
        cur.execute(
            "INSERT INTO laudo_custodia (laudo_id, item_id, de, para, transferido_em) "
            "VALUES (%s, NULL, 'paciente', 'outro', NOW())", (laudo_id,))


def test_liberar_laudo_registra_a_transferencia_no_ledger(
    client, outer_conn, seed_usuario, seed_paciente
):
    """CLAUDE.md §2: abrir custódia sem `custodia_transferida` é bug. Era."""
    lp = _laudo_liberado(client, obter_token_prescritor(client, seed_usuario))
    bruto = _um(
        outer_conn,
        "SELECT e.dados_json FROM laudo_eventos e JOIN laudos l ON l.id = e.laudo_id "
        "WHERE l.protocolo = %s AND e.tipo_evento = 'custodia_transferida'", (lp,))[0]
    dados = json.loads(bruto)
    assert (dados["de_id"], dados["para_id"], dados["motivo"]) == (
        _LAB, SEED_PACIENTE_CPF, "liberacao")


def test_atestado_emitido_tem_uma_posse_e_o_banco_recusa_a_segunda(
    client, outer_conn, seed_usuario, seed_paciente
):
    r = client.post("/atestados", json={
        "cns_prescritor": SEED_PRESCRITOR_CNS, "nome_prescritor": "DR",
        "cpf_paciente": SEED_PACIENTE_CPF, "nome_paciente": SEED_PACIENTE_NOME,
        "finalidade": "Afastamento do trabalho", "municipio_emissao": "Recife",
        "dias_afastamento": 3,
    }, headers=_h(obter_token_prescritor(client, seed_usuario)))
    assert r.status_code == 201, r.text
    atestado_id = _um(outer_conn, "SELECT id FROM atestados WHERE protocolo = %s",
                      (r.json()["protocolo"],))[0]

    assert _um(
        outer_conn,
        "SELECT para FROM atestado_custodia "
        "WHERE atestado_id = %s AND encerrada_em IS NULL", (atestado_id,),
    ) == ("paciente",)

    _espera_recusa(
        outer_conn,
        "INSERT INTO atestado_custodia (atestado_id, de, para, transferido_em) "
        "VALUES (%s, 'x', 'outro', NOW())", (atestado_id,))
