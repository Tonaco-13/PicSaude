# RASCUNHO APSO DUPLO (L40.5/M07) — semáforo + posologia, do PCDT da Artrite Psoriásica 2026 (para revisão e assinatura)

| Campo | Valor |
|---|---|
| **Origem** | Super-intensivo PCDT 28–29/09, R3 (28/09 18:01 BRT), regra (b) — PDF no corpus desde 30/08, sem rascunho; compartilha seguimento com M06/M45 |
| **Rascunhista** | Arquiteto (Z, automação) — **nunca flipa `validado`/`exaustivo`** |
| **Assinante** | **Fabiano** |
| **Fonte canônica** | **PCDT da Artrite Psoriásica — Portaria Conjunta SAES/SCTIE nº 37, de 21/01/2026** (Rel. CONITEC 1023/2025; 46 págs.), corpus `pcdt-da-artrite-psoriasica.pdf` |
| **Idade da fonte** | **2026 — FRESCA** (junto com AR 33/2026 e DM2 13/2026, o trio de janeiro) |
| **Estado** | 🟡 Rascunho — aguardando caneta. SEM FLIP |

## §1 O elenco oficial — estratégia terapêutica (p. 9), citado

**MMCDs (periférica, §6.4.1 p. 9):**
- **metotrexato — primeira escolha** ("Preconiza-se o uso de um MMCDs, sendo o
  MTX a primeira escolha"); se persistir, **associar LEF ou SSZ**.

**MMCDbio 1ª linha (p. 9):** adalimumabe · etanercepte · golimumabe · infliximabe.
**MMCDbio 2ª linha (p. 9):** secuquinumabe · certolizumabe pegol · **ixequizumabe**.
**MMCDsae:** tofacitinibe (p. 9).

**Axial/entesite (p. 9):** 2ª linha (certolizumabe, secukinumabe, ixequizumabe)
ou tofacitinibe **somente após falha de ≥1 biológico de 1ª linha** (12 semanas
/ mínimo 3 meses de tratamento); "poucas evidências" do tofacitinibe na AP
axial — ressalva citada.

**Sintomático:** AINE (ibuprofeno/naproxeno presentes no texto) e
glicocorticoide (prednisona) — apresentações na seção de medicamentos do
protocolo (p. ~14-16), **pendência de extração complementar (§4.4)**.

## §1a Exclusões/ressalvas explícitas citadas

1. **Tofacitinibe na AP axial**: "poucas evidências do benefício" (p. 9) —
   observação obrigatória na row.
2. **2ª linha sem passar por 1ª linha**: não preconizado (p. 9).
3. Sem JAK novo (upadacitinibe/baricitinibe) na AP — o texto não os traz.

## §2 Rows propostas — `decisao_semaforo.csv` (proposta; SEM gesto)

**Cruzamento RENAME 2024 na lavratura**: MTX (p. 88/203) · SSZ (p. 33/216) ·
LEF (p. 88/201) · ibuprofeno (p. 91/139) · naproxeno (p. 92/206) · prednisona
(p. 56/143) · adalimumabe (p. 84/166) · etanercepte (p. 87/189) · infliximabe
(p. 88/199) · golimumabe (p. 88/194) · certolizumabe (p. 86/176) ·
tofacitinibe (p. 89/219) — **todos 🟢-prontos**.

**Os dois casos finos (a régua refinada trabalhando):**
- **secukinumabe**: AUSENTE da RENAME 2024 — mas o **próprio PCDT 37/2026 o
  nomeia na 2ª linha** (Rel. 1023/2025). Pelo critério refinado (🟢 =
  protocolo **E** (RENAME ∨ incorporação vigente que nomeie o fármaco)):
  **🟢-elegível com fonte decorada** — o padrão A6/dupilumabe. A caneta
  confirma que a portaria constitui incorporação (§4.2).
- **ixequizumabe**: mesmo raciocínio — incorporado pelo PCDT de 2026 (mais
  novo que a RENAME). **🟢-elegível com fonte decorada**. *Sonda RENAME não
  executada nesta rodada — declarado; pela data (Rel. 1023/2025) o snapshot
  2024 não o alcança.*

## §3 Rows propostas — `posologia_sugerida.csv` (proposta; SEM gesto)

| Ativo | posologia_usual (citável) | Observação |
|---|---|---|
| metotrexato | 1ª escolha na AP periférica; persistência → associar LEF ou SSZ (p. 9) | Colide com M06/L20/M45 — chave `(ativo, CID)` resolve |
| adalimumabe · etanercepte · golimumabe · infliximabe | 1ª linha bio (p. 9) | — |
| secuquinumabe · certolizumabe · ixequizumabe · tofacitinibe | 2ª linha: após falha de ≥1 bio 1ª linha por 12 sem/3 meses (p. 9); na axial/entesite, idem | Tofa na axial: "poucas evidências" (p. 9) |

*Doses por substância: seção de medicamentos do PCDT (p. ~14-16) — extração
complementar na assinatura (§4.4).*

## §4 Pontos de decisão — a mesa do Fabiano

1. **Chave L40.5 × M07** (família P-6): a CID-10 codifica artrite psoriásica
   em ambos os ramos; o seletor da casa oferece o que oferecer — decidir como
   no F00/A53. *Recomendo flip na chave que o seletor usa, espelho como
   pendência nomeada.*
2. **Secukinumabe e ixequizumabe 🟢-elegíveis pela incorporação-vigente** (o
   inverso do amarelo da EA-2018, onde a incorporação é velha/não-nomeante) —
   a caneta sanciona a aplicação do critério refinado aqui, com fonte
   decorada.
3. **Idade/graça**: PCDT 2026 fresco — sem ressalva de idade.
4. **Extrações complementares** (apresentações + doses, p. ~14-16) antes das
   rows de posologia — não bloqueia o semáforo.

---

**SELF-CHECK (R3, 28/09 ~18:0x BRT):** 3 citações conferidas contra o texto
extraído com marcadores de página: **3/3 ✅** — bio 1ª/2ª linha e regra das 12
semanas (p. 9) · MTX primeira escolha + LEF/SSZ (p. 9) · ressalva do
tofacitinibe axial (p. 9).
