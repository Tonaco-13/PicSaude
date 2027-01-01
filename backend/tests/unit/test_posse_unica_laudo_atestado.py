"""Posse única do laudo e do atestado: migração `c5f2a9d81e64` em SQLite.

O par em PostgreSQL está em `tests/integration/test_posse_unica_laudo_atestado.py`
(CLAUDE.md §9: invariante afirmado como do banco se prova nos dois dialetos).

Vive em `tests/unit` de propósito: é a pasta que o `gates.yml` roda em todo PR.
Roda a migração REAL (`alembic upgrade`), não uma cópia do DDL: sobe até a
revisão anterior, planta a dupla posse e só então aplica a nova.
"""
from __future__ import annotations

import json
import os
import sqlite3
import subprocess
import sys
import uuid
from pathlib import Path

import pytest

from app.domain.states_atestado import EVENTOS_ATESTADO
from app.domain.states_laudo import EVENTOS_LAUDO
from app.routers.atestados import transferir_posse_atestado
from app.routers.laudos import transferir_posse_laudo

_BACKEND = Path(__file__).resolve().parents[2]
_ANTES, _DEPOIS = "598f8273be73", "c5f2a9d81e64"
_LAB_A, _LAB_B = "11111111000111", "22222222000122"
_T1, _T2, _T3 = "2026-01-01 10:00:00", "2026-02-01 10:00:00", "2026-03-01 10:00:00"
_DATA_FIX = "custodia_reconciliada_data_fix"


def _alembic(db: Path, *args: str) -> None:
    env = {k: v for k, v in os.environ.items()
           if k not in ("DATABASE_URL", "PICSAUDE_DEMO_MODE")}
    env["PIX_SAUDE_DB"] = str(db)
    proc = subprocess.run([sys.executable, "-m", "alembic", *args],
                          cwd=_BACKEND, env=env, capture_output=True, text=True)
    assert proc.returncode == 0, proc.stdout + proc.stderr


def _abrir(db: Path) -> sqlite3.Connection:
    conn = sqlite3.connect(db)
    conn.row_factory = sqlite3.Row
    return conn


def _laudo(conn, laudo_id, de, quando, item_id=None):
    conn.execute(
        "INSERT INTO laudo_custodia (laudo_id, item_id, de, para, transferido_em) "
        "VALUES (?, ?, ?, 'paciente', ?)", (laudo_id, item_id, de, quando))


def _atestado(conn, atestado_id, para, quando):
    conn.execute(
        "INSERT INTO atestado_custodia (atestado_id, de, para, transferido_em) "
        "VALUES (?, 'prescritor', ?, ?)", (atestado_id, para, quando))


@pytest.fixture(scope="module")
def migrado(tmp_path_factory) -> Path:
    db = tmp_path_factory.mktemp("posse") / "posse.db"
    _alembic(db, "upgrade", _ANTES)
    conn = _abrir(db)
    for quando, de in ((_T1, "L1"), (_T2, "L2"), (_T3, "L3")):
        _laudo(conn, 1, de, quando)          # três posses: sobra a de _T3
    _laudo(conn, 1, "ITEM", _T1, item_id=5)  # outro nível: não entra no grupo
    _laudo(conn, 2, "SO", _T1)               # caso normal: não pode mudar
    _atestado(conn, 1, "A1", _T1)
    _atestado(conn, 1, "A2", _T1)            # empate na data: decide o id
    _atestado(conn, 2, "SO", _T1)
    conn.commit()
    conn.close()
    _alembic(db, "upgrade", _DEPOIS)
    return db


@pytest.fixture
def conn(migrado):
    """Cada teste desfaz o que escreveu."""
    c = _abrir(migrado)
    yield c
    c.rollback()
    c.close()


# --- data-fix ---------------------------------------------------------------

def test_data_fix_mantem_a_mais_recente_e_encadeia_as_datas(conn):
    linhas = conn.execute(
        "SELECT de, encerrada_em FROM laudo_custodia "
        "WHERE laudo_id = 1 AND item_id IS NULL ORDER BY id").fetchall()
    assert [(r["de"], r["encerrada_em"]) for r in linhas] == [
        ("L1", _T2), ("L2", _T3), ("L3", None)]

    linhas = conn.execute(
        "SELECT para, encerrada_em FROM atestado_custodia "
        "WHERE atestado_id = 1 ORDER BY id").fetchall()
    assert [(r["para"], r["encerrada_em"]) for r in linhas] == [
        ("A1", _T1), ("A2", None)]


def test_data_fix_nao_toca_em_quem_ja_tinha_uma_posse(conn):
    for sql in (
        "SELECT encerrada_em FROM laudo_custodia WHERE laudo_id = 2",
        "SELECT encerrada_em FROM laudo_custodia WHERE item_id = 5",
        "SELECT encerrada_em FROM atestado_custodia WHERE atestado_id = 2",
    ):
        assert [r[0] for r in conn.execute(sql)] == [None], sql


def test_data_fix_registra_um_evento_por_linha_fechada_com_a_hora_da_migracao(conn):
    """Data retroativa no ledger mudaria o conteúdo de período fechado (R1)."""
    laudo = conn.execute(
        "SELECT laudo_id, dados_json, criado_em FROM laudo_eventos "
        "WHERE tipo_evento = ?", (_DATA_FIX,)).fetchall()
    atestado = conn.execute(
        "SELECT atestado_id, payload, created_at, ator_tipo FROM atestado_eventos "
        "WHERE tipo_evento = ?", (_DATA_FIX,)).fetchall()
    assert [r["laudo_id"] for r in laudo] == [1, 1]
    assert [(r["atestado_id"], r["ator_tipo"]) for r in atestado] == [(1, "sistema")]

    for bruto, hora in ((laudo[0][1], laudo[0][2]), (atestado[0][1], atestado[0][2])):
        assert json.loads(bruto)["origem"] == "migracao_posse_unica_laudo_atestado"
        assert str(hora) > _T3


# --- a trava ----------------------------------------------------------------

def test_o_banco_recusa_segunda_posse_ativa(conn):
    with pytest.raises(sqlite3.IntegrityError):
        _laudo(conn, 2, "OUTRO", _T2)
    with pytest.raises(sqlite3.IntegrityError):
        _laudo(conn, 1, "OUTRO", _T2, item_id=5)
    with pytest.raises(sqlite3.IntegrityError):
        _atestado(conn, 2, "OUTRO", _T2)


# --- choke-points -----------------------------------------------------------

def _ativas(conn, tabela, coluna, obj_id):
    return [r["para"] for r in conn.execute(
        f"SELECT para FROM {tabela} WHERE {coluna} = ? AND encerrada_em IS NULL",
        (obj_id,))]


def test_chokepoint_do_laudo_fecha_abre_e_registra(conn):
    iid = str(uuid.uuid4())
    for lab, quando in ((_LAB_A, _T1), (_LAB_B, _T2)):
        transferir_posse_laudo(
            conn, 90, "prestador_exame", lab, "paciente", "12345678901",
            "liberacao", quando, instance_id=iid, cedente=lab, detentor="paciente",
            extra_payload={"cnpj_prestador": lab, "motivo": "texto livre"})

    assert _ativas(conn, "laudo_custodia", "laudo_id", 90) == ["paciente"]
    eventos = [json.loads(r[0]) for r in conn.execute(
        "SELECT dados_json FROM laudo_eventos WHERE laudo_id = 90 "
        "AND tipo_evento = 'custodia_transferida' ORDER BY id")]
    assert [e["de_id"] for e in eventos] == [_LAB_A, _LAB_B]
    assert {e["motivo"] for e in eventos} == {"liberacao"}, "o canônico vence"


def test_chokepoint_do_atestado_fecha_abre_e_registra(conn):
    iid = str(uuid.uuid4())
    for cpf, quando in (("111", _T1), ("222", _T2)):
        transferir_posse_atestado(
            conn, 90, "prescritor", "700", "paciente", cpf,
            "emissao", quando, instance_id=iid)

    assert _ativas(conn, "atestado_custodia", "atestado_id", 90) == ["paciente"]
    eventos = conn.execute(
        "SELECT ator_tipo, ator_id FROM atestado_eventos WHERE atestado_id = 90 "
        "AND tipo_evento = 'custodia_transferida'").fetchall()
    assert [tuple(e) for e in eventos] == [("prescritor", "700")] * 2


def test_motivo_fora_do_vocabulario_e_recusado(conn):
    with pytest.raises(ValueError, match="não é canônico"):
        transferir_posse_laudo(
            conn, 91, "a", None, "b", None, "inventado", _T1,
            instance_id="x", cedente="a", detentor="b")
    with pytest.raises(ValueError, match="não é canônico"):
        transferir_posse_atestado(
            conn, 91, "a", None, "b", None, "inventado", _T1, instance_id="x")


@pytest.mark.parametrize("tabela,arquivo", [
    ("laudo_custodia", "laudos.py"), ("atestado_custodia", "atestados.py")])
def test_so_o_chokepoint_insere_custodia(tabela, arquivo):
    achados = []
    for arq in (_BACKEND / "app").rglob("*.py"):
        achados += [arq.name] * arq.read_text(encoding="utf-8").count(
            f"INSERT INTO {tabela}")
    assert achados == [arquivo], f"INSERT de {tabela} fora do choke-point: {achados}"


def test_os_dois_eventos_estao_no_vocabulario():
    for vocabulario in (EVENTOS_LAUDO, EVENTOS_ATESTADO):
        assert {"custodia_transferida", _DATA_FIX} <= set(vocabulario)


# --- reversão ---------------------------------------------------------------

def test_downgrade_e_novo_upgrade(tmp_path):
    db = tmp_path / "volta.db"
    _alembic(db, "upgrade", _DEPOIS)
    _alembic(db, "downgrade", _ANTES)
    c = _abrir(db)
    for tabela in ("laudo_custodia", "atestado_custodia"):
        colunas = {r["name"] for r in c.execute(f"PRAGMA table_info({tabela})")}
        assert "encerrada_em" not in colunas
    c.close()
    _alembic(db, "upgrade", "head")
