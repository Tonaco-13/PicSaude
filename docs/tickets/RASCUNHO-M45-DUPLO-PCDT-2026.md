# RASCUNHO M45 DUPLO — semáforo + posologia, do PCDT da Espondilite Ancilosante 2018 (para revisão e assinatura)

| Campo | Valor |
|---|---|
| **Origem** | Super-intensivo PCDT 28–29/09, R2 (28/09 15:01 BRT), regra (b) — espondiloartrite axial, candidata sondada desde 22/09 |
| **Rascunhista** | Arquiteto (Z, automação) — **nunca flipa `validado`/`exaustivo`** |
| **Fonte canônica** | **PCDT da Espondilite Ancilosante — Portaria Conjunta nº 25, de 22/10/2018** (24 págs. + apêndices; deliberações CONITEC 299-300/2017, 376/2018), corpus `20210428_pcdt-espondilite-ancilosante-1.pdf` (prefixo do arquivo = data da página de download, não do documento) |
| **Idade da fonte** | **2018 — IDADE DECLARADA** (a régua da casa: entra no campo `fonte` de qualquer row) |
| **Estado** | 🟡 Rascunho — aguardando caneta. SEM FLIP |

---

## §1 O elenco oficial — §7.2 Tratamento Medicamentoso (p. 5), citado

> "O tratamento medicamentoso inclui anti-inflamatórios não esteroidais -
> AINE, glicocorticoides e medicamentos modificadores do curso da doença –
> MMCD (sulfassalazina - SSZ, metotrexato – MTX e adalimumabe, etanercepte,
> infliximabe, golimumabe, certolizumabe pegol ou secuquinumabe)."

- **AINE — 1ª linha** (p. 5): 70–80% dos pacientes melhoram só com AINE
  (dor e rigidez axial). PCDT não restringe por nome nesta seção (o Quadro de
  monitorização cobre SSZ; apresentações por substância estão em tabela
  própria do Anexo — **pendência de extração complementar, §4.5**).
- **Glicocorticoides**: infiltração intra-articular ao longo do
  acompanhamento (Fluxo B, artrite periférica, p. 8).
- **MMCD sintéticos**: sulfassalazina (preferencial na periférica, p. 8) e
  metotrexato ("pode ser considerado na contraindicação" à SSZ, p. 8) — com as
  ressalvas de evidência da §1a.
- **MMCD biológicos — anti-TNF ×5**: adalimumabe · etanercepte · infliximabe ·
  golimumabe · certolizumabe pegol (doença ativa grave: ASDAS >2,1 ou
  BASDAI ≥4 + dor na coluna >4 EVA, após falha de AINE — p. 6).
- **Secukinumabe** (IL-17): substituição após falha/hipersensibilidade a
  anti-TNF por 6 meses (p. 8); 3ª linha (p. 9).

## §1a Ressalvas e negativas explícitas citadas

1. **Metotrexato na forma AXIAL: benefício "questionável"** (p. 6 —
   meta-análise de 3 ECRs, n=116: sem significância nos desfechos primários;
   e não acrescenta benefício a anti-TNF na axial). Entra com observação.
2. **Sulfassalazina**: beneficia sobretudo doença de menor tempo, artrite
   **periférica** e VHS mais alta (p. 6).
3. **Sem JAK/MMCDsae** no protocolo (é de 2018 — tofacitinibe & cia entraram
   na AR depois; aqui não existem).
4. Sem critérios de interrupção estabelecidos (p. 9); após 3ª linha sem
   resposta por ≥6 meses, **suspender** (p. 9).

## §2 Rows propostas — `decisao_semaforo.csv` (proposta; SEM gesto)

**Cruzamento RENAME 2024 na lavratura**: ibuprofeno (p. 91/139) · naproxeno
(p. 92/206) · prednisona (p. 56/143) · sulfassalazina (p. 33/216) ·
metotrexato (p. 88/203) · adalimumabe (p. 84/166) · etanercepte (p. 87/189) ·
infliximabe (p. 88/199) · golimumabe (p. 88/194) · certolizumabe (p. 86/176) —
todos 🟢-prontos.

> **⚠️ Secukinumabe: AUSENTE da RENAME 2024** (254 págs., extração pypdf com a
> limitação declarada de tabelas). Pelo critério refinado → **🟡 honesto**
> ("recomendado pelo protocolo, ausente da RENAME" — o padrão fluticasona/J44),
> SALVO se a caneta achar portaria de incorporação que o nomeie para EA
> (checagem da família P-11 — recomendado antes de decidir).

## §3 Rows propostas — `posologia_sugerida.csv` (proposta; SEM gesto)

| Ativo | posologia_usual (citável) | Observação |
|---|---|---|
| AINE (classe) | 1ª linha na axial ativa; **falha = 2 AINE diferentes em doses adequadas por 3 meses no total** (1-2 m com o 1º + 1-2 m com o 2º) (p. 8) | Falha = ASDAS sem queda ≥1,1 ou BASDAI sem queda ≥50%/2 pontos (nota a, p. 8) |
| anti-TNF (5) | Axial: após falha de 2 AINE (p. 8); periférica: após falha de infiltração + 2 AINE (Fluxo B, p. 8). **Falha de anti-TNF por 6 meses → substituir por outro anti-TNF ou secukinumabe** (p. 8) | Resposta avaliada a partir de 12 semanas (p. 9) |
| secukinumabe | Substituto após falha de anti-TNF (p. 8); 3ª linha (p. 9); sem resposta ao 3º por ≥6 meses → suspender (p. 9) | Row 🟡-condicionada (§2) |
| sulfassalazina | Periférica: preferencial após falha de infiltração + 2 AINE (p. 8) | Hemograma + AST/ALT a cada 3 meses (p. 10) |
| metotrexato | Periférica: considerar na contraindicação à SSZ (p. 8) | **Forma axial: benefício questionável (p. 6)** — observação obrigatória |
| glicocorticoide (IA) | Infiltração intra-articular no acompanhamento da periférica (p. 8) | — |

## §4 Pontos de decisão — a mesa do Fabiano

1. **Idade da fonte (2018)**: a régua da ITU-2003/AMB-2008 — idade declarada
   no campo fonte. Flipar mesmo assim, ou aguardar atualização CONITEC (o
   catálogo aberto lista "Em atualização" para EA)? *Recomendo flipar com
   idade declarada — o protocolo é o vigente.*
2. **Secukinumabe 🟡** até checagem P-11-style de incorporação que o nomeie.
3. **MTX com observação axial-questionável** — verde com obs. (leitura
   literal) ou 🟡? *Recomendo verde com observação forte; o amarelo.systema
   já exists por exaustividade em quem não está no elenco.*
4. **Colisão metotrexato** M45 × M06 × L20 — a chave `(ativo, CID)` resolve;
   registro apenas.
5. **Apresentações por substância** (Anexo do PCDT) não extraídas nesta
   rodada — extração complementar ANTES da caneta (não bloqueia o semáforo,
   bloqueia as rows de posologia específicas de dose).

---

**SELF-CHECK (R2, 28/09 ~15:0x BRT):** 3 citações conferidas contra o texto
extraído com marcadores de página do PDF do corpus: **3/3 ✅** — elenco §7.2
(p. 5) · gatilho de falha de 2 AINE por 3 meses + substituição por
secukinumabe (p. 8) · MTX axial questionável (meta-análise, p. 6).
