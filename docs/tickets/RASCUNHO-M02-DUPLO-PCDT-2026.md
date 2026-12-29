# RASCUNHO M02.3 DUPLO — semáforo + posologia, do PCDT da Artrite Reativa 2021 (para revisão e assinatura)

| Campo | Valor |
|---|---|
| **Origem** | Super-intensivo PCDT 28–29/09, R4 (28/09 21:01 BRT), regra (b) — EpA periférica pós-infecciosa, elenco pequeno e citável |
| **Rascunhista** | Arquiteto (Z, automação) — **nunca flipa `validado`/`exaustivo`** |
| **Assinante** | **Fabiano** |
| **Fonte canônica** | **PCDT da Artrite Reativa — Portaria Conjunta SCTIE/SAES nº 06, de 22/04/2021** (revoga a Portaria 1.150/SAS/2015; 29 págs.), corpus `20210428_pcdt_artrite_reativa.pdf` |
| **Idade da fonte** | **2021 — IDADE DECLARADA** |
| **Estado** | 🟡 Rascunho — aguardando caneta. SEM FLIP |

## §1 O elenco oficial — §7 Tratamento (p. 9-10), com doses citáveis

- **AINE — 1ª linha** (p. 9): "nas suas doses máximas e de forma contínua por
  pelo menos duas semanas" — o naproxeno é o AINE do texto (56 menções);
  ibuprofeno também presente.
- **Glicocorticoide intra/periarticular** (p. 9): "de forma segura e eficaz"
  para articulação única incapacitante e entesites; **sistêmico raramente**
  indicado (doença grave prolongada/sistêmica resistente a AINE).
- **Prednisona** (p. 10): 5 a 20 mg, 1-2×/dia, **pelo menor tempo necessário**.
- **Acetato de betametasona + fosfatodissódico de betametasona** (p. 10):
  1 ampola IM a cada 4 semanas; ou 1 periarticular em dose única.
- **Acetato de metilprednisolona** (p. 10): 1-2 mL intra-articular, dose única.
- **Sulfassalazina** (p. 9-10): o MMCD — "a mais estudada, bem tolerada, segura
  e eficaz para a doença articular periférica em doses de até 3.000 mg/dia";
  500 a 3.000 mg/dia, 1-3×/dia, por 3-6 meses **ou até a remissão** (p. 10).

## §1a Ressalvas citadas

1. AINE não alteram o curso da doença nem VHS/PCR (p. 9) — sintomático.
2. Glicocorticoide sistêmico = exceção citada (p. 9).
3. Sem biológico no protocolo da ARe (2021) — anti-TNF não aparecem.
4. Artrites pós-estreptocócicas/virais/borrelia/chikungunya **fora** do grupo
   ARe (p. 2) — delimitação de escopo citada.

## §2 Rows propostas — `decisao_semaforo.csv` (proposta; SEM gesto)

**Cruzamento RENAME 2024 (executado na lavratura, aproveitando o da R2)**:
naproxeno (p. 92/206) · ibuprofeno (p. 91/139) · prednisona (p. 56/143) ·
metilprednisolona (p. 216) · sulfassalazina (p. 33/216) — **🟢-prontos**.
**Betametasona: sonda não executada nesta rodada** (declarado; conferir na
assinatura — uma linha de grep).

## §3 Rows propostas — `posologia_sugerida.csv` (proposta; SEM gesto)

| Ativo | posologia_usual (citável, p. 9-10) |
|---|---|
| naproxeno / ibuprofeno | Dose máxima contínua ≥2 semanas (fase aguda) — 1ª linha |
| prednisona | 5-20 mg 1-2×/dia, menor tempo possível |
| betametasona (dupla) | 1 ampola IM 4/4 semanas ou periarticular única |
| metilprednisolona (IA) | 1-2 mL intra-articular, dose única |
| sulfassalazina | 500-3.000 mg/dia, 1-3×/dia, 3-6 meses ou até remissão |

## §4 Pontos de decisão — a mesa do Fabiano

1. **Chave M02.3** (reativa NE × pós-entérica M02.0 × pós-GU M02.1 × outras
   M02.8): o PCDT cobre o espectto; chave única M02.3 ou espelhos? (família
   P-6 — recomendo M02.3 única, como o PCDT trata o grupo).
2. **Idade 2021** declarada no campo fonte de cada row.
3. **Betametasona**: cross RENAME na assinatura (pendência de 1 linha).
4. Colisões: naproxeno/ibuprofeno/prednisona/SSZ já multidomain — chave
   `(ativo, CID)` resolve.

---

**SELF-CHECK (R4, 28/09 ~21:0x BRT):** 3 citações conferidas contra o texto
extraído com marcadores de página: **3/3 ✅** — AINE 1ª linha dose máxima ≥2
sem (p. 9) · doses de prednisona/SSZ (p. 10) · delimitação pós-infecciosa do
grupo ARe (p. 2).
