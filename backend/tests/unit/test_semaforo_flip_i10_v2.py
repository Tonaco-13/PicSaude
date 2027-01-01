"""tests/unit/test_semaforo_flip_i10_v2.py — o flip de 05/09 (sinal verde Fabiano).

O QUE ESTE ARQUIVO GUARDA
-------------------------
Sinal verde do Fabiano em 04/09/2026, verbatim: **"sinal verde I10 estrito"**.
O elenco fundador do semáforo (I10, 61 fármacos de maio) foi re-conferido
contra a RENAME 2024 estagiada (sha256 no MANIFEST): **44 não constavam**.
A decisão assinada alinha o I10 ao princípio já vigente em F32/N39.0:

  🟢 significa *reconhecido E disponível no SUS* — em TODAS as condições.

O que mudou (v2):
  · elenco: 61 → 17, cada row com página da RENAME 2024 na fonte
    (diretriz SBC 2020 permanece como fonte coadjuvante);
  · as 44 excomungadas viram 🟡 com causa ("não consta da RENAME 2024"),
    o que é orientação CORRETA para prescritor de APS no SUS (ex.: ramipril
    → 🟡 redireciona ao enalapril);
  · posologia: a row de clortalidona sai (ausente da RENAME);
  · casos de demo PRESERVADOS: I10×sinvastatina segue 🟡 (nunca foi do
    elenco); I10×dapagliflozina segue 🟡 (o contraste didático E11🟢 vive).

Varredura e listas completas: SESSAO-2026-09-05-06-AGENDA-WEEKEND.md
(sementes da R1) e o corpo da PR.

v3 — DECISÃO DO FABIANO, 30/12/2026: a valsartana isolada sai do verde
----------------------------------------------------------------------
Elenco: 17 → 16. O PCDT de Hipertensão (Port. SECTICS/MS 49/2025) não lista a
valsartana no Quadro 13 (p. 41); o nome só aparece em "sacubitril valsartana"
(p. 54 e 73). As páginas da RENAME 2024 que a row citava (46 e 212) também são
só dessa associação, para insuficiência cardíaca — a row emprestava à molécula
isolada a página de outro produto. A associação segue 🟢 em I50.

Fonte das 16 rows, também por decisão do Fabiano: passa a citar o PCDT de 2025
(Quadro 13, p. 41) + a página da RENAME, no lugar da diretriz SBC 2020.
"""
from __future__ import annotations

import csv
from pathlib import Path

from app.domain.semaforo_decisao import (
    SINAL_AMARELO,
    SINAL_VERDE,
    avaliar_semaforo,
    carregar_regras,
    canon_ativo,
    canon_cid,
)

_CSV = Path(__file__).resolve().parents[3] / "data" / "decisao_semaforo.csv"
_POS = Path(__file__).resolve().parents[3] / "data" / "posologia_sugerida.csv"
_V = "semaforo_i10_exaustiva_v3_2026-12"

_ELENCO = [
    "hidroclorotiazida", "furosemida", "espironolactona", "captopril",
    "enalapril", "losartana", "anlodipino", "nifedipino", "verapamil",
    "atenolol", "propranolol", "metoprolol", "carvedilol",
    "metildopa", "hidralazina", "doxazosina",
]


def _av(cid: str, ativo: str):
    aprovados, cids, cond_prov = carregar_regras(str(_CSV))
    return avaliar_semaforo(cid, ativo, aprovados, cids, cond_prov)


def test_elenco_estrito_acende_verde():
    for ativo in _ELENCO:
        assert _av("I10", ativo).sinal == SINAL_VERDE, ativo


def test_elenco_i10_tem_exatamente_16_farmacos():
    """O CSV e o elenco assinado são o mesmo conjunto, todo ele na v3."""
    with _CSV.open(encoding="utf-8") as f:
        i10 = [r for r in csv.DictReader(f) if r["codigo_cid"] == "I10"]
    assert len(i10) == 16
    assert {r["principio_ativo"] for r in i10} == set(_ELENCO)
    assert {r["versao"] for r in i10} == {_V}


def test_valsartana_isolada_amarela_em_i10_e_associacao_verde_em_i50():
    """Decisão de 30/12/2026: a página da associação não vale para a isolada."""
    a = _av("I10", "valsartana")
    assert a.sinal == SINAL_AMARELO
    assert a.causa == "ausente_lista_exaustiva"
    assert _av("I10", "Valsartana 160 mg").sinal == SINAL_AMARELO
    assert _av("I50", "sacubitril + valsartana").sinal == SINAL_VERDE


def test_elenco_cita_pcdt_2025_e_pagina_da_rename_na_fonte():
    aprovados, _, _ = carregar_regras(str(_CSV))
    for ativo in _ELENCO:
        fonte = aprovados[(canon_cid("I10"), canon_ativo(ativo))].fonte
        assert "RENAME 2024 (p." in fonte, ativo
        assert "Port. SECTICS/MS 49/2025, Quadro 13, p. 41" in fonte, ativo
        assert "SBC" not in fonte, ativo  # a diretriz de 2020 saiu na v3


def test_excomungadas_amarelo_com_causa():
    """As 44 que citavam RENAME sem constar: agora 🟡 honesto."""
    for ativo in ("ramipril", "clortalidona", "telmisartana", "diltiazem",
                  "bisoprolol", "clonidina", "minoxidil"):
        a = _av("I10", ativo)
        assert a.sinal == SINAL_AMARELO, ativo
        assert a.causa == "ausente_lista_exaustiva", ativo


def test_casos_de_demo_preservados():
    """O contraste didático da vitrina não pode quebrar com a curadoria."""
    assert _av("I10", "sinvastatina").sinal == SINAL_AMARELO
    assert _av("I10", "dapagliflozina").sinal == SINAL_AMARELO
    assert _av("E11", "dapagliflozina").sinal == SINAL_VERDE


def test_proveniencia_v3_assinada():
    aprovados, _, _ = carregar_regras(str(_CSV))
    prov = aprovados[(canon_cid("I10"), canon_ativo("losartana"))]
    assert prov.versao == _V
    assert prov.validado_por == "Fabiano Tonaco Borges"


def test_posologia_perdeu_clortalidona_e_ganhou_v2():
    with _POS.open(encoding="utf-8") as f:
        i10 = [r for r in csv.DictReader(f) if r["codigo_cid"] == "I10"]
    ativos = {r["principio_ativo"] for r in i10}
    assert "clortalidona" not in ativos
    assert len(i10) == 5
    assert all(r["versao"] == "posologia_has_v2_2026-09" for r in i10)
    assert all("RENAME 2024 (p." in r["fonte"] for r in i10)


def test_nenhuma_outra_condicao_touch():
    """A cirurgia é só no I10: os outros CIDs intocados.

    O conjunto é literal de propósito — CID exaustivo novo aparecendo sem
    alguém declarar aqui é o alarme que este teste existe para dar. Cada
    caneta nova ATUALIZA esta linha, e a atualização é o ato declarado.

    13/09 (canetas J44 + I50, autorização verbal do Fabiano "Merge e canetas
    autorizados"): de cinco para SETE. O núcleo cardiorrespiratório crônico
    da APS ficou completo — I10 · E11 · J45 · J44 · I50 · F32 · N39.0.

    13/09 (caneta F41, "Concordo com o elenco: clonazepam e clomipramina 🟢
    … Vira flip"): de sete para OITO. Com F32 e F41 juntos, a dupla de saúde
    mental da APS — depressão e ansiedade — fica exaustiva.

    24/09 (CANETA EM LOTE, ENG-025 §C, autorização do Fabiano "Vamos lá
    prosseguir com 1, 2 e 3"): de oito para TRINTA E TRÊS. Os 14 rascunhos
    maduros no disco viraram 25 CIDs novos de uma vez — 13 condições mais a
    família IST, que sozinha se reparte em doze códigos. É a maior atualização
    desta linha desde que ela existe, e continua sendo o MESMO ato declarado:
    quem acrescenta CID exaustivo escreve o nome dele aqui.

    Os dois CIDs que o lote acrescentou SEM exaustividade (M16 e M17, onde só
    o naproxeno entrou, por escopo da Portaria SCTIE 53/2017) NÃO aparecem
    neste conjunto — e é de propósito: ter row não é ser exaustivo, e o
    portão da exaustividade é o que mantém o silêncio honesto na osteoartrite.
    Guarda em `test_semaforo_flip_lote_2026_09.py`.

    28/09 (CANETA DAS PENDÊNCIAS, ENG-026, martelo do Fabiano: "A2 espelha
    F00 … A4 espelha A52 em A53"): de trinta e três para TRINTA E CINCO. Os
    dois entrantes são ESPELHOS, não condições novas — o mesmo elenco de G30
    e de A52 escrito sob o código irmão, porque a cadeia do semáforo sobe de
    subcategoria para categoria mas não atravessa categorias, e quem codifica
    F00 ou A53 ficaria mudo. A prova de que os espelhos não derivam está em
    `test_semaforo_espelhos_2026_09.py`.

    As três decisões da mesma caneta que NÃO mexem em dado (A1 B92 fora, A3
    valproato mantém, A5 romosozumabe mantém) não aparecem aqui por não terem
    o que aparecer — estão resolvidas no PENDENCIAS.

    30/12 (CANETA K21, decisão do Fabiano "Fecho e espero o texto"): de trinta
    e cinco para TRINTA E SEIS. O refluxo deixa de ser semente. `K21.0` tem uma
    row (hidróxido de alumínio) e NÃO aparece aqui: ele herda a exaustividade
    de K21. Guarda em `test_semaforo_flip_k21.py`.
    """
    _, cids, _ = carregar_regras(str(_CSV))
    assert cids == {
        # as oito de antes
        "I10", "E11", "J45", "J44", "I50", "F32", "F41", "N39.0",
        # a caneta em lote de 24/09 (ENG-025 §C) — 13 condições…
        "A30", "D50", "D57", "E28.2", "E78", "F17", "G20", "G30", "G40",
        "L20", "L40", "M81", "R52.2",
        # …e a família IST, um PCDT só repartido em doze CIDs
        "A51", "A52", "A54", "A55", "A56", "A57", "A58", "A59", "A60",
        "B37.3", "N73", "N76.0",
        # os dois espelhos da caneta de 28/09 (ENG-026 A2 e A4)
        "F00", "A53",
        # a caneta de 30/12 (refluxo)
        "K21",
    }
    assert _av("E11", "metformina").sinal == SINAL_VERDE
    assert _av("J45", "beclometasona").sinal == SINAL_VERDE
    assert _av("F32", "fluoxetina").sinal == SINAL_VERDE
    assert _av("N39.0", "fosfomicina").sinal == SINAL_VERDE
