"""tests/unit/test_semaforo_flip_k21.py — caneta do K21 (refluxo).

Assinada pelo Fabiano ponto a ponto em 29 e 30/12/2026. Fechamento, verbatim:
**"Fecho e espero o texto"**. As palavras dele em cada ponto estão na seção
"Canetas" de `docs/tickets/RASCUNHO-K21-DUPLO-PCDT-2026.md`.

O QUE ESTE ARQUIVO PROVA
------------------------
1. K21 está EXAUSTIVO, e K21.0 e K21.9 herdam dele.
2. Omeprazol acende verde nos três códigos.
3. Hidróxido de alumínio acende verde SÓ em K21.0: a Conitec o incorporou para
   "esofagite de refluxo", e o Fabiano aceitou essa ligação só com K21.0.
4. Todo o resto acende amarelo, inclusive o pantoprazol, cuja linha-semente saiu.
5. Nenhuma dose é sugerida no K21: a diretriz diz "dose padrão", sem miligrama.

O QUE ELE NÃO PROVA
-------------------
O texto do amarelo. Hoje ele diz "fora do protocolo", o que está ERRADO para os
fármacos de `_NA_DIRETRIZ_FORA_DA_RENAME`. Por isso a guarda confere o sinal e
a causa, e não a frase: travar a frase aqui seria assinar o erro.
"""
from __future__ import annotations

from pathlib import Path

import pytest

from app.domain.posologia_sugerida import carregar_posologias
from app.domain.semaforo_decisao import (
    SINAL_AMARELO,
    SINAL_VERDE,
    avaliar_semaforo,
    canon_ativo,
    carregar_regras,
)

_DATA = Path(__file__).resolve().parents[3] / "data"
_CSV = _DATA / "decisao_semaforo.csv"
_POS = _DATA / "posologia_sugerida.csv"

_CIDS = ("K21", "K21.0", "K21.9")

_NA_DIRETRIZ_FORA_DA_RENAME = (
    "pantoprazol", "esomeprazol", "lansoprazol", "rabeprazol",
    "dexlansoprazol", "vonoprazana", "alginato de sódio", "baclofeno",
    "buspirona",
)
_NAO_INDICADOS_PELA_DIRETRIZ = ("bromoprida", "domperidona", "metoclopramida")


def _av(cid: str, ativo: str):
    aprovados, cids, cond_prov = carregar_regras(str(_CSV))
    return avaliar_semaforo(cid, ativo, aprovados, cids, cond_prov)


def test_elenco_e_exatamente_o_assinado():
    aprovados, cids, _ = carregar_regras(str(_CSV))
    assert {k for k in aprovados if k[0].startswith("K21")} == {
        ("K21", canon_ativo("omeprazol")),
        ("K21.0", canon_ativo("hidróxido de alumínio")),
    }
    # K21.0 herda a exaustividade; não a declara por conta própria.
    assert {c for c in cids if c.startswith("K21")} == {"K21"}


@pytest.mark.parametrize("cid", _CIDS)
def test_omeprazol_verde_em_todo_o_k21(cid):
    assert _av(cid, "omeprazol").sinal == SINAL_VERDE


@pytest.mark.parametrize(
    "cid, sinal",
    [("K21", SINAL_AMARELO), ("K21.0", SINAL_VERDE), ("K21.9", SINAL_AMARELO)],
)
def test_hidroxido_de_aluminio_verde_so_na_esofagite(cid, sinal):
    assert _av(cid, "hidróxido de alumínio").sinal == sinal


@pytest.mark.parametrize("cid", _CIDS)
@pytest.mark.parametrize(
    "ativo", _NA_DIRETRIZ_FORA_DA_RENAME + _NAO_INDICADOS_PELA_DIRETRIZ
)
def test_fora_do_elenco_amarelo(cid, ativo):
    a = _av(cid, ativo)
    assert a.sinal == SINAL_AMARELO
    assert a.causa == "ausente_lista_exaustiva"
    # A ficha do amarelo mostra a base da condição, também em K21.0.
    assert "Diretriz FBG DRGE 2024" in a.proveniencia.fonte


def test_proveniencia_assinada():
    aprovados, _, _ = carregar_regras(str(_CSV))
    ome = aprovados[("K21", canon_ativo("omeprazol"))]
    hid = aprovados[("K21.0", canon_ativo("hidróxido de alumínio"))]
    for prov in (ome, hid):
        assert prov.validado_por == "Fabiano Tonaco Borges"
        assert prov.versao == "semaforo_k21_exaustiva_v1_2026-12"
        assert "RENAME 2024 (p." in prov.fonte
    assert "10.1590/S0004-2803.24612023-154" in ome.fonte
    assert "a Conitec não tem PCDT de refluxo" in ome.fonte
    assert "Relatório nº 833" in hid.fonte
    assert "Port. SECTICS/MS 43/2023" in hid.fonte


def test_k21_nao_sugere_dose():
    """Ponto 6: sem miligrama na fonte, não se escreve row."""
    assert not [k for k in carregar_posologias(str(_POS)) if k[1].startswith("K21")]
