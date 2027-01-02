"""Integridade da receita × nomes do cadastro (`core`, decisão do Fabiano, 02/01/2027).

O DEFEITO QUE ESTE ARQUIVO TRAVA
--------------------------------
Receita recém-emitida voltava com `integro: false` em `/documento` e
"pode ter sido alterado após emissão" em `/validacao`. Ninguém alterou nada: a
emissão fazia o hash com um nome e a conferência lia outro.

- Caso 1: médico cadastrado em caixa mista ("Dra. Demo Maria Souza"). A emissão
  usava o nome cru; a conferência, `normalize_nome`.
- Caso 2: nome do paciente digitado diferente do cadastro, com o mesmo CPF. A
  emissão usava o digitado; a conferência lê `pacientes.nome`.

POR QUE O TESTE DO J.2 NÃO VIU
------------------------------
`test_documento_canonico_integridade.py` usa o médico do conftest, que já está
em maiúsculas, e o paciente digitado igual ao cadastro. Aqui os dois nomes são
diferentes de propósito.

Os hashes "antigos" são montados por `_hash_v2`, escrito à mão: se alguém mudar
o documento canônico, receita já emitida deixaria de conferir, e este arquivo
acusa.

O nome do arquivo casa com `integridade` no `-k` do gates.yml. Requer PostgreSQL.
"""
from __future__ import annotations

import hashlib
import json

import pytest

from app.auth.jwt import hash_senha
from tests.integration.conftest import obter_token_prescritor

_CNS = "980001112220001"
_SENHA = "SenhaTest123!"
_MEDICO = "Dra. Demo  Maria Souza"            # caixa mista + espaço duplo
_MEDICO_NORM = "DRA. DEMO MARIA SOUZA"
_CPF = "32165498700"
_PACIENTE = "João Demo da Silva"
_PACIENTE_NORM = "JOÃO DEMO DA SILVA"
_DIGITADO = "João D. Silva"                   # mesmo CPF, outro nome
_AVISO = "O conteúdo da prescrição pode ter sido alterado após emissão."


@pytest.fixture
def token(client, outer_conn) -> str:
    """Médico e paciente cadastrados como o seed da demo cadastra: sem normalizar."""
    with outer_conn.cursor() as cur:
        cur.execute(
            "INSERT INTO usuarios (role, identificador, nome, senha_hash, ativo, "
            "created_at, updated_at) VALUES ('prescritor', %s, %s, %s, true, NOW(), NOW())",
            (_CNS, _MEDICO, hash_senha(_SENHA)))
        cur.execute(
            "INSERT INTO prescritores (cns, nome, ativo, created_at, updated_at) "
            "VALUES (%s, %s, true, NOW(), NOW())", (_CNS, _MEDICO))
        cur.execute(
            "INSERT INTO pacientes (cpf, nome, ativo, created_at, updated_at) "
            "VALUES (%s, %s, true, NOW(), NOW())", (_CPF, _PACIENTE))
    return obter_token_prescritor(client, {"cns": _CNS, "senha": _SENHA})


def _emitir(client, token: str, nome_paciente: str = _PACIENTE) -> str:
    r = client.post("/prescricoes", headers={"Authorization": f"Bearer {token}"}, json={
        "cns_prescritor": _CNS,
        "nome_prescritor": _MEDICO,
        "cpf_paciente": _CPF,
        "nome_paciente": nome_paciente,
        "tipo_emissao": "nova",
        "assinatura_modo": "gov_br_nuvem",
        "itens": [
            {"nome_medicamento": "LOSARTANA", "concentracao": "50mg", "quantidade": 30,
             "unidade_quantidade": "comprimido", "posologia": "1 comprimido ao dia"},
            {"nome_medicamento": "DIPIRONA", "concentracao": "500mg", "quantidade": 10,
             "unidade_quantidade": "comprimido", "posologia": "1 comprimido se dor"},
        ],
    })
    assert r.status_code == 201, r.text
    return r.json()["protocolo"]


def _conferir(client, token: str, proto: str) -> tuple[dict, dict]:
    """Lê as duas superfícies e exige que concordem. Devolve (documento, validacao)."""
    h = {"Authorization": f"Bearer {token}"}
    doc = client.get(f"/prescricoes/{proto}/documento", headers=h)
    val = client.get(f"/prescricoes/{proto}/validacao", headers=h)
    assert doc.status_code == val.status_code == 200, doc.text + val.text
    doc, val = doc.json(), val.json()
    assert doc["integro"] is val["camadas"]["integridade"]["hash_integro"]["ok"], (
        "/documento e /validacao discordam sobre a mesma receita")
    assert doc["integro"] is (doc["hash_recomputado"] == doc["hash_armazenado"])
    return doc, val


def _assert_integra(client, token: str, proto: str) -> dict:
    doc, val = _conferir(client, token, proto)
    assert doc["integro"] is True, doc["documento"]
    assert val["resultado_geral"] != "invalido", val
    assert "alterado após emissão" not in json.dumps(val, ensure_ascii=False)
    return doc


def _assert_reprovada(client, token: str, proto: str) -> None:
    doc, val = _conferir(client, token, proto)
    assert doc["integro"] is False
    assert val["resultado_geral"] == "invalido"
    assert _AVISO in val["camadas"]["integridade"]["hash_integro"]["detalhe"]


def _hash_v2(outer_conn, proto: str, medico: str, paciente: str) -> str:
    """Documento canônico v2 escrito à mão, com os nomes que o teste escolher."""
    with outer_conn.cursor() as cur:
        cur.execute("SELECT id, data_emissao FROM prescricoes WHERE protocolo = %s", (proto,))
        pid, emissao = cur.fetchone()
        cur.execute(
            "SELECT nome_medicamento, concentracao, quantidade, unidade_quantidade, posologia "
            "FROM prescricao_itens WHERE prescricao_id = %s ORDER BY id", (pid,))
        itens = [
            {"concentracao": c, "nome_medicamento": n, "ordem": i, "posologia": p,
             "quantidade": q, "unidade_quantidade": u}
            for i, (n, c, q, u, p) in enumerate(cur.fetchall(), start=1)]
    texto = json.dumps({
        "assinatura_modo": "gov_br_nuvem",
        "data_emissao": emissao if isinstance(emissao, str) else emissao.isoformat(),
        "itens": itens,
        "paciente": {"cpf": _CPF, "nome": paciente},
        "prescritor": {"cns": _CNS, "nome": medico},
        "protocolo": proto,
        "tipo_emissao": "nova",
        "versao_esquema": "2",
    }, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(texto.encode("utf-8")).hexdigest()


def _envelhecer(outer_conn, proto: str, medico: str, paciente: str) -> str:
    """Troca o hash pelo que a emissão ANTIGA teria gravado (só no teste)."""
    antigo = _hash_v2(outer_conn, proto, medico, paciente)
    with outer_conn.cursor() as cur:
        cur.execute("UPDATE prescricoes SET assinatura_hash = %s WHERE protocolo = %s",
                    (antigo, proto))
    return antigo


# --- Receita nova -----------------------------------------------------------

def test_caso1_medico_em_caixa_mista_no_cadastro(client, token):
    _assert_integra(client, token, _emitir(client, token))


def test_caso2_paciente_digitado_diferente_do_cadastro(client, outer_conn, token):
    """O médico do caso 2 vai a maiúsculas para isolar o nome do paciente."""
    with outer_conn.cursor() as cur:
        cur.execute("UPDATE prescritores SET nome = %s WHERE cns = %s", (_MEDICO_NORM, _CNS))
    doc = _assert_integra(client, token, _emitir(client, token, _DIGITADO))
    assert doc["documento"]["paciente"]["nome"] == _PACIENTE_NORM


def test_hash_novo_usa_os_nomes_do_cadastro_normalizados(client, outer_conn, token):
    proto = _emitir(client, token, _DIGITADO)
    doc = _assert_integra(client, token, proto)
    assert doc["hash_armazenado"] == _hash_v2(outer_conn, proto, _MEDICO_NORM, _PACIENTE_NORM)


# --- Receita antiga ---------------------------------------------------------

def test_antiga_com_medico_na_forma_crua_aprova(client, outer_conn, token):
    proto = _emitir(client, token)
    antigo = _envelhecer(outer_conn, proto, _MEDICO, _PACIENTE_NORM)

    doc = _assert_integra(client, token, proto)
    assert doc["hash_armazenado"] == antigo, "a conferência não pode regravar o hash"
    # O documento exibido é o que foi hasheado, não outro com o mesmo veredito.
    assert doc["documento"]["prescritor"]["nome"] == _MEDICO
    assert hashlib.sha256(doc["serializado"].encode()).hexdigest() == antigo


def test_antiga_com_paciente_digitado_diferente_segue_reprovada(client, outer_conn, token):
    """Caso 2 antigo: o nome digitado não foi guardado. Não há o que conferir, e
    aprovar sem prova seria pior que o aviso (pedido do Fabiano: não forçar)."""
    proto = _emitir(client, token)
    _envelhecer(outer_conn, proto, _MEDICO, _DIGITADO.upper())
    _assert_reprovada(client, token, proto)


@pytest.mark.parametrize("medico, paciente", [
    (_MEDICO.lower(), _PACIENTE_NORM),    # terceira grafia do médico
    (_MEDICO, _PACIENTE),                 # paciente cru
    (_MEDICO_NORM, _PACIENTE),
])
def test_so_duas_formas_sao_aceitas(client, outer_conn, token, medico, paciente):
    proto = _emitir(client, token)
    _envelhecer(outer_conn, proto, medico, paciente)
    _assert_reprovada(client, token, proto)


# --- Adulteração real -------------------------------------------------------

@pytest.mark.parametrize("antiga", [False, True], ids=["nova", "antiga"])
@pytest.mark.parametrize("sql", [
    "UPDATE prescricao_itens SET nome_medicamento = 'CLONAZEPAM' WHERE nome_medicamento = 'DIPIRONA' AND prescricao_id = {id}",
    "UPDATE prescricao_itens SET quantidade = 300 WHERE nome_medicamento = 'LOSARTANA' AND prescricao_id = {id}",
    "UPDATE prescricao_itens SET posologia = '5 comprimidos ao dia' WHERE nome_medicamento = 'LOSARTANA' AND prescricao_id = {id}",
    "UPDATE prescritores SET nome = 'Dr. Outro Médico' WHERE id = (SELECT prescritor_id FROM prescricoes WHERE id = {id})",
], ids=["remedio", "quantidade", "posologia", "outro_medico"])
def test_adulteracao_real_reprova(client, outer_conn, token, sql, antiga):
    proto = _emitir(client, token)
    if antiga:
        _envelhecer(outer_conn, proto, _MEDICO, _PACIENTE_NORM)
    _assert_integra(client, token, proto)     # íntegra antes de mexer

    with outer_conn.cursor() as cur:
        cur.execute("SELECT id FROM prescricoes WHERE protocolo = %s", (proto,))
        cur.execute(sql.format(id=cur.fetchone()[0]))
        assert cur.rowcount == 1
    _assert_reprovada(client, token, proto)
