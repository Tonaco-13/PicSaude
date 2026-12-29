# RASCUNHO M08 DUPLO — semáforo + posologia, do PCDT da Artrite Idiopática Juvenil 2026 (para revisão e assinatura)

| Campo | Valor |
|---|---|
| **Origem** | Super-intensivo PCDT 28–29/09, R4 (28/09 21:01 BRT), regra (b) — pediátrica, mas elenco sobrepõe o adulto e fecha a família reumática do dia (M06 · M45 · APSO · ARe · AIJ) |
| **Rascunhista** | Arquiteto (Z, automação) — **nunca flipa `validado`/`exaustivo`** |
| **Assinante** | **Fabiano** |
| **Fonte canônica** | **PCDT da Artrite Idiopática Juvenil — Portaria Conjunta SAES/SCTIE nº 34, de 19/01/2026** (Rel. CONITEC 1022/2025; 71 págs.), corpus `pcdt-da-artrite-idiopatica-juvenil.pdf` |
| **Idade da fonte** | **2026 — FRESCA** (o quarto do "trio" de janeiro: 33 AR · 34 AIJ · 37 APSO) |
| **Estado** | 🟡 Rascunho — aguardando caneta. SEM FLIP |

## §1 O elenco oficial — fluxogramas de tratamento (p. 6-16), citado

- **AINE** (naproxeno · ibuprofeno) e **glicocorticoides** (prednisona ·
  metilprednisolona) — base sintomática/indução.
- **MMCDs**: **metotrexato** (âncora) · sulfassalazina.
- **MMCDbio anti-TNF**: adalimumabe · etanercepte · infliximabe.
- **Abatacepte** (29 menções) — via alternativa na poliarticular.
- **Tocilizumabe (anti-IL-6)** — **o protagonista na AIJ sistêmica** (88
  menções; p. 13: "iniciar ou manter o anti-IL6 que oferece boa resposta").
- **Anakinra (anti-IL-1)** — presença no protocolo (14 menções), via da
  sistêmica refratária.

**Fluxo citado (p. 13):** na sistêmica sem resposta ao anti-IL-6, conduzir
como poliarticular — "MTX e anti-TNF-alfa ou abatacepte"; imunossupressores
em casos excepcionais refratários/mau prognóstico.

## §1a Ressalvas citadas

1. Sem resposta satisfatória ao anti-IL-6 na sistêmica → muda de eixo, não
   empilha (p. 13).
2. Imunossupressores = "prescrições excepcionais" (p. 13).
3. Subtipos ILAR com condutas distintas (sistêmica × poliarticular × demais) —
   o PCDT ramifica por fenótipo, não por fármaco.

## §2 Rows propostas — `decisao_semaforo.csv` (proposta; SEM gesto)

**Cruzamento RENAME 2024 (R2 + sondas desta rodada)**: naproxeno ✓ ibuprofeno ✓
prednisona ✓ metilprednisolona ✓ MTX ✓ SSZ ✓ adalimumabe ✓ etanercepte ✓
infliximabe ✓ abatacepte ✓ tocilizumabe ✓ — **todos com página (ver RASCUNHO-M06
§2)**. **Anakinra: AUSENTE da RENAME 2024** (sondado nesta rodada) → pelo
critério refinado, **🟢-elegível via incorporação-vigente-que-nomeia** (o PCDT
34/2026, Rel. 1022/2025, mais novo que o snapshot) — o padrão A6/secukinumabe,
para a caneta sancionar.

## §3 Rows propostas — `posologia_sugerida.csv` (proposta; SEM gesto)

| Ativo | posologia_usual (citável) |
|---|---|
| tocilizumabe | AIJ **sistêmica**: anti-IL-6 de escolha — "oferece boa resposta para a artrite" (p. 13); sem resposta → eixo poliarticular |
| metotrexato | Base MMCDs da poliarticular; com anti-TNF ou abatacepte (p. 13) |
| adalimumabe · etanercepte · infliximabe · abatacepte | Poliarticular: MTX + anti-TNF **ou** abatacepte (p. 13) |
| anakinra | Sistêmica refratária (presença no protocolo) — dose na seção de medicamentos |
| corticoide/AINE | Indução/sintomático, com retirada programada do glicocorticoide (p. 13) |

*Doses por peso/idade e apresentações: seção de medicamentos do PCDT (p. ~14-16)
— extração complementar na assinatura (pediatria: doses mg/kg, morar na
observação).*

## §4 Pontos de decisão — a mesa do Fabiano

1. **Chave M08 × subtipos** (M08.2 sistêmica · M08.3 poliarticular · …): o
   PCDT ramifica por fenótipo. Proposta: flip **M08 genérico** com
   observações por subtipo nas rows de posologia (a decisão terapêutica mora
   no fluxograma, não no CID) — ou subchaves se o seletor um dia oferecer.
2. **Anakinra 🟢 via incorporação-vigente** (padrão A6) — sanção da caneta.
3. **População pediátrica**: doses mg/kg — metadado de população continua
   pendente (a pendência A3); observações carregam.
4. Escopo: o prescritor da vitrine é adulto-hoje — o flip serve ao semáforo
   (dado), não à tela (produto). Registrar para não estranhar depois.

---

**SELF-CHECK (R4, 28/09 ~21:0x BRT):** 3 citações conferidas contra o texto
extraído com marcadores de página: **3/3 ✅** — anti-IL6 na sistêmica (p. 13) ·
condução poliarticular MTX+anti-TNF/abatacepte (p. 13) · definição ILAR <16
anos (p. 2).
