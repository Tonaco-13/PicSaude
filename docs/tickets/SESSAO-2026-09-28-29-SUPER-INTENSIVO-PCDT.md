# SUPER-INTENSIVO PCDT — sessão automática do arquiteto, 28/09 (tarde) → 29/09 (manhã)

| Campo | Valor |
|---|---|
| **Janela** | seg 28/09 12:01 → ter 29/09 09:01 BRT (automação `automation-d4a0972b-658b-4a37-95e6-5e9e5aabffb9`, finita, maxRuns 5) |
| **Autorização** | Fabiano, 28/09/2026, verbatim: **"Agora, faça um super intensivo das PCDTs entre hoje e amanhã de manhã."** |
| **Papel do agente** | RASCUNHISTA assistido — prepara levanturas, **NUNCA assina** |
| **Manual** | Este arquivo. **R1 o criou**; toda rodada lê antes e acrescenta sua seção ao final |
| **Plano-mestre** | `PLANO-CURADORIA-PCDT-AUTOMATICA.md` (§2 régua inviolável); seleção atualizada pelas canetas de 28/09 (K21 por diretriz · E03 semente — PENDENCIAS-CANETA-EM-LOTE) |
| **Não colidir** | ENG-026 (CSVs de semáforo/posologia + guardas — engenheiro) · ENG-027 (bases TUSS/SIGTAP — engenheiro). Este intensivo é SÓ docs |

## Mapa das 5 rodadas

| Rodada | Dia/hora | Papel |
|---|---|---|
| R1 | seg 28/09 12:01 | Cria o manual · sanidade · **K21 por diretriz** (staging + rascunho) |
| R2 | seg 28/09 15:01 | Auto-resgate R1 · 2 condições (regra (b)) |
| R3 | seg 28/09 18:01 | Auto-resgate R2 · 2 condições (regra (b)) |
| R4 | seg 28/09 21:01 | Auto-resgate R3 · 2 condições (regra (b)) · reserva: P-11 |
| R5 | ter 29/09 09:01 | **FECHO**: relatório + pilha para a caneta + nota no FILA-VIVA |

## Regras (limites invioláveis, toda rodada)

1. **NUNCA flipa `exaustivo`/`validado`** — a caneta é do Fabiano.
2. SEM PR, SEM código, SEM CSV — só docs. Nada em `data/*.csv` ou `backend/`.
3. Fonte é o documento estagiado com citação verificável (página — ou o
   equivalente declarado, ex. Q1–Q12 + DOI em e-artigos). Sem âncora, não é citação.
4. Padrão E11/J45: elenco completo + exclusões explícitas + `posologia_usual`
   citável + pontos de decisão (§4).
5. **Cruzamento RENAME na lavratura** (lição do lote: não se adia para a
   assinatura), com limitações de extração declaradas.
6. SELF-CHECK na mesma rodada: 3+ citações reabertas; conferido no rodapé.
7. AUTO-RESGATE antes de tudo (cron já falhou calado em 06/09, 16/09, 18/09).
8. Sanidade: `curl -s https://picsaude.com.br/health` — falha vira 🚨 no topo.
9. FILA-VIVA: reler do disco antes; colisão → registra só aqui.
10. Dúvida vira pendência escrita, nunca pergunta.

## Pilha de assinatura (a mesa do Fabiano)

| Rascunho | Rodada | Estado |
|---|---|---|
| RASCUNHO-K21-DUPLO-PCDT-2026.md (FBG 2024, diretriz) | R1 | ⏳ aguardando caneta (self-check 4/4 ✅; cruzamento RENAME executado) |

> P-9 não trava mais nada (#269 mergeado 22/09). A mesa de decisões de K21
> está no §4 do rascunho (a família IBP além do omeprazol é a principal).

---

## Rodada 1 — 2026-09-28 12:01 BRT

**Sanidade:** `/health` → `{"ok":true}` ✅ (12:02 BRT).

**Terreno:** árvore com ENG-026 em voo (engenheiro ativo — FILA-VIVA intocado
desde 11:23, janela desempatada; nota curta lavrada). Sem colisões: só docs
novos + MANIFEST de diretrizes.

**Seleção — regra (a), K21 por diretriz estagiada** (consumiu a rodada, como
previsto no mapa):

1. **Diretriz localizada e estagiada**: *"Diretriz brasileira de conduta
   terapêutica na DRGE"* — **FBG 2024** (Moraes-Filho, Domingues, Chinzon +
   Conselheiros; Arq Gastroenterol 2024;61:e23154, DOI
   10.1590/S0004-2803.24612023-154). **Idade FRESCA (2024)** — a mais nova já
   usada pela casa em curadoria. Estagiada como
   `fbg-drge-conduta-terapeutica-2024.pdf`, sha256 `cd6159fe…`, entrada no
   MANIFEST de diretrizes.
2. **Rito de espelho declarado (padrão DPOC-2021)**: SciELO geo-bloqueou a
   vantage (interstitial "Brasil"); PDF obtido de espelho (CEFIDI) — uma
   **impressão sem camada de texto** (15 págs., pypdf 186 chars). Identidade
   corroborada pela página oficial lida de vantage independente (título,
   autores, volume, DOI, abstract). **Conteúdo citável = texto integral
   oficial do SciELO; citação por QUESTÃO (Q1–Q12) + DOI** — e-artigo não tem
   paginação; desvio do "com página" DECLARADO no rascunho §4.5.
3. **Rascunho lavrado**: `RASCUNHO-K21-DUPLO-PCDT-2026.md` — elenco citado por
   questão (IBPs ×6 equiparados Q3 · vonoprazan Q4 · alginato Q11 · baclofeno
   Q6/Q9 · manutenção Q7), exclusões explícitas (procinéticos Q5 — recomendação
   FORTE · teste empírico rotineiro Q12 · H2RA comparador · sucralfato ausente),
   posologia citável, pontos de decisão.
4. **Cruzamento RENAME executado NA LAVRATURA** (lição do lote): dos IBPs, só
   **omeprazol** consta do texto extraível (básico, 10/20 mg cáps., p. 32/142,
   a02bc01) — os outros 5, vonoprazan, alginato e baclofeno ausentes.
   **Limitação declarada**: pypdf é eventualmente cego em tabelas (lição
   fiocruz) e o **componente especializado da RENAME não está estagiado** —
   virou o ponto de decisão §4.1 (opção (b): courier pequeno antes da caneta).

**SELF-CHECK:** 4 citações reabertas contra o texto integral oficial (segunda
leitura independente) — **4/4 ✅** (Q1 · Q3 · Q5 · Q11).

**Arquivos criados/alterados nesta rodada (somente docs + staging):**
- `data/fontes-oficiais/diretrizes/fbg-drge-conduta-terapeutica-2024.pdf` (binário local, fora do git)
- `data/fontes-oficiais/diretrizes/MANIFEST.md` (+1 entrada)
- `docs/tickets/RASCUNHO-K21-DUPLO-PCDT-2026.md`
- este manual · nota curta no FILA-VIVA

**Próxima (R2, 15:01):** auto-resgate R1 (K21 no disco?) · regra (b): sondar
espondiloartrite axial (M45) e artrite reumatoide (M06) — metotrexato já sem
gate — ou glaucoma/brucelose, conforme frescor e elenco na hora.

---

## Rodada 2 — 2026-09-28 15:01 BRT

**Sanidade:** `/health` → `{"ok":true}` ✅ (15:02 BRT).

**Auto-resgate R1:** RASCUNHO-K21 + manual + PDF FBG no disco ✅ (a varredura
de árvore da tarde levou a nota do FILA-VIVA e a entrada do MANIFEST —
**7ª perda**, re-lavradas às 14:52/14:53 pelo arquiteto com a causa atribuída:
escrita em janela ocupada; a regra "manual primeiro" volta a valer — e foi
seguida nesta rodada).

**Terreno da rodada:** #279 TUSS/SIGTAP mergeada às **14:51 BRT** (`55e549c`)
e **#280 (docs: medição retroativo + registro do teste-que-escreve) MERGEADA**
— o arquiteto processa o relatório do engenheiro fora deste manual (achados:
terceira fonte de código TUSS no seed_demo; mecanismo do teste que suja a
árvore; endorse do desenho main(saida)+tmp_path fica no parecer da vigília).

**Slot 1 — M06 Artrite Reumatoide:** PCDT — **Portaria Conjunta SAES/SCTIE nº
33, de 19/01/2026** (180 págs., FRESQUÍSSIMO). Elenco §6.2.4 (p. 13) com
apresentações: 2 AINE · 4 glicocorticoides · 5 MMCDs · 8 biológicos · 3 JAK ·
3 imunossupressores. Exclusões citadas (abatacepte-pó Nota 1; bio/JAK não na
1ª etapa; rituximabe reservado). **Cruzamento RENAME: elenco INTEIRO
🟢-pronto** (24 substâncias, todas com página). Pontos: chave M05×M06 (P-6),
ácido fólico fora do elenco, doses dos bio no Material Suplementar.

**Slot 2 — M45 Espondilite Ancilosante:** PCDT — **Portaria Conjunta nº 25,
de 22/10/2018** (idade declarada; prefixo do arquivo era data da página).
Elenco §7.2 (p. 5): AINE 1ª linha (70-80%) · glicocorticoide IA · SSZ · MTX
(axial questionável — meta-análise citada) · anti-TNF ×5 · **secukinumabe**.
**Cruzamento RENAME: tudo 🟢 exceto secukinumabe (AUSENTE)** → 🟡 honesto
padrão fluticasona, salvo incorporação que o nomeie (checagem P-11-style).
Fluxos A/B citados com gatilhos (2 AINE ×3 m; anti-TNF 6 m → troca).

**SELF-CHECK:** M06 4/4 ✅ · M45 3/3 ✅ (contra os textos extraídos com
marcadores de página dos PDFs do corpus).

**Arquivos criados (somente docs):**
- `docs/tickets/RASCUNHO-M06-DUPLO-PCDT-2026.md`
- `docs/tickets/RASCUNHO-M45-DUPLO-PCDT-2026.md`

**Pilha do Fabiano: agora 3 rascunhos** (K21 · M06 · M45) + as decisões §4 de
cada um.

**Próxima (R3, 18:01):** auto-resgate R2 (M06+M45 no disco?) · regra (b):
candidatas restantes — brucelose, glaucoma (escopo), artrite psoriásica (já
tem PDF no corpus), AR juvenil — sondar frescor e elenco na hora.

---

## Rodada 3 — 2026-09-28 18:01 BRT

**Sanidade:** `/health` → `{"ok":true}` ✅ (18:01 BRT).

**Auto-resgate R2:** RASCUNHO-M06 e RASCUNHO-M45 no disco ✅ — nada a resgatar.

**Sonda:** glaucoma ADIADO com causa registrada — PCDT existe no corpus
(`portaria-conjunta-no-28-pcdt-do-glaucoma.pdf`) mas o elenco é tópico ocular
puro (prostaglandinas/bloqueadores tópicos), prescrição de especialista — fora
do perfil do prescritor da vitrine hoje; reabrir quando houver persona
oftalmo. Escolhidas: **brucelose** e **artrite psoriásica**.

**Slot 1 — A23 Brucelose Humana:** PCDT — **Portaria SECTICS/MS nº 22, de
12/05/2025** (216 págs. com anexos). Elenco §9.4 (p. 16): doxiciclina ·
rifampicina · SMZ+TMP (row composta) · estreptomicina · gentamicina. Esquema
adulto doxi+aminoglicosídeo (p. 14); <10a = SMZ-TMP+rifampicina (p. 15);
ressalvas de gestante (p. 16). **Cruzamento RENAME: elenco inteiro 🟢-pronto.**

**Slot 2 — APSO Artrite Psoriásica:** PCDT — **Portaria Conjunta SAES/SCTIE nº
37, de 21/01/2026** (Rel. 1023/2025 — o trio de janeiro ganhou mais um). MTX
1ª escolha + LEF/SSZ; bio 1ª linha ×4; 2ª linha secuquinumabe/certo/IXEQUIZUMABE
+ tofacitinibe com regra de 12 semanas (p. 9). **O achado da régua refinada:
secukinumabe e ixequizumabe são 🟢-elegíveis pela incorporação-vigente-que-nomeia**
(o PCDT 2026 os traz) — o inverso exato do amarelo da EA-2018. Chave L40.5×M07
na mesa (P-6).

**SELF-CHECK:** A23 3/3 ✅ · APSO 3/3 ✅ (contra textos extraídos com
marcadores de página dos PDFs do corpus).

**Arquivos criados (somente docs):**
- `docs/tickets/RASCUNHO-A23-DUPLO-PCDT-2026.md`
- `docs/tickets/RASCUNHO-APSO-DUPLO-PCDT-2026.md`

**Pilha do Fabiano: agora 5 rascunhos** (K21 · M06 · M45 · A23 · APSO).

**Próxima (R4, 21:01):** auto-resgate R3 · regra (b) — candidatas restantes
sondáveis: artrite reativa (Reiter, PDF no corpus), artrite idiopática
juvenil (M08, pediátrica — pesar), acne/rosácea (dermato, se houver PDF) —
sondar na hora; se faltar, **P-11** (portarias de incorporação fluticasona/
glicopirrônio/bisoprolol/ivabradina) como tarefa reserva do prompt.

---

## Rodada 4 — 2026-09-28 21:01 BRT

**Sanidade:** `/health` → `{"ok":true}` ✅ (21:01 BRT).

**Auto-resgate R3:** RASCUNHO-A23 e RASCUNHO-APSO no disco ✅.

**Slot 1 — M02.3 Artrite Reativa:** PCDT — **Portaria Conjunta nº 06, de
22/04/2021** (revoga 1.150/SAS/2015; idade declarada). Elenco pequeno e
INTEIRO com doses citáveis (p. 9-10): AINE 1ª linha (máx, ≥2 sem) →
glicocorticoide IA/periarticular (sistêmico = exceção) → **sulfassalazina até
3.000 mg/dia** (o único MMCD). Sem biológico no protocolo. RENAME-cross 🟢
(naproxeno/ibuprofeno/prednisona/metilprednisolona/SSZ); betametasona com
sonda pendente de 1 linha.

**Slot 2 — M08 AIJ:** PCDT — **Portaria Conjunta nº 34, de 19/01/2026** (Rel.
1022/2025 — janeiro rendeu: 33 AR · 34 AIJ · 37 APSO). Tocilizumabe
protagonista na sistêmica (anti-IL-6); poliarticular = MTX + anti-TNF ou
abatacepte; **anakinra AUSENTE da RENAME 2024** → 🟢-elegível via
incorporação-vigente (padrão A6). Chave M08-genérico proposta com observações
por fenótipo (§4.1).

**SELF-CHECK:** ARe 3/3 ✅ · AIJ 3/3 ✅.

**Arquivos criados (somente docs):**
- `docs/tickets/RASCUNHO-M02-DUPLO-PCDT-2026.md`
- `docs/tickets/RASCUNHO-M08-DUPLO-PCDT-2026.md`

**Pilha do Fabiano: 7 rascunhos** (K21 · M06 · M45 · A23 · APSO · M02 · M08) —
a família reumática do dia fecha completa, do adulto à criança.

**R5 (ter 29/09 09:01, FECHO):** relatório final + pilha + pendências
acumuladas (P-11 NÃO executada — sobrou condição em todas as rodadas;
betametasona-cross e extrações complementares de apresentações como pendências
de assinatura).

---

## Rodada 5 — FECHO — 2026-09-29 09:01 BRT

**Sanidade:** `/health` → `{"ok":true}` ✅. **Auto-resgate geral:** R1–R4
conferridas no disco — **nenhuma rodada perdida, nenhum resgate necessário**
(5 disparos, 5 execuções — o primeiro intensivo da casa com 100% de rodadas).

### Relatório final

| Rodada | Condição | Fonte (idade) | Self-check | RENAME-cross na lavratura |
|---|---|---|---|---|
| R1 | **K21** DRGE | Diretriz FBG **2024** (espelho declarado) | 4/4 ✅ | só omeprazol 🟢 — §4.1 decide o resto |
| R2 | **M06** AR | PCDT **33/2026** | 4/4 ✅ | elenco inteiro 🟢 (24 subst.) |
| R2 | **M45** EA | PCDT **25/2018** (idade decl.) | 3/3 ✅ | tudo 🟢 exceto secukinumabe 🟡 |
| R3 | **A23** brucelose | PCDT **22/2025** | 3/3 ✅ | elenco inteiro 🟢 |
| R3 | **APSO** | PCDT **37/2026** | 3/3 ✅ | 11 ✓ + secukinumabe/ixequizumabe 🟢 via incorporação-vigente |
| R4 | **M02.3** ARe | PCDT **06/2021** (idade decl.) | 3/3 ✅ | 🟢 (betametasona: 1 linha pendente) |
| R4 | **M08** AIJ | PCDT **34/2026** | 3/3 ✅ | 🟢 + anakinra 🟢 via incorporação-vigente |

**A pilha que espera a caneta do Fabiano: 7 rascunhos** — K21 · M06 · M45 ·
A23 · APSO · M02.3 · M08. Frescor: três fontes de 2026, duas de 2025, uma
2024, duas com idade declarada (2021/2018). Fora do intensivo, a mesma mesa
carrega a **caneta dos 38 códigos TUSS (5 itens)** e o **K21 §4.1**
(componente especializado da RENAME).

**Pendências acumuladas (registro, sem execução — a caneta decide):**
1. **P-11** (DES PACHO-ENG-026 §3) NÃO executada — condição draftável nunca
   faltou; portarias de incorporação p/ fluticasona/glicopirrônio/bisoprolol/
   ivabradina seguem como tarefa de reserva da próxima onda.
2. **Betametasona** (M02.3): cross RENAME na assinatura.
3. **Extrações complementares** de apresentações/doses (Material Suplementar
   AR; seções de medicamentos APSO/A23/M08; anexo EA) — não bloqueiam
   semáforo; bloqueiam rows de posologia de dose.
4. **Decisões §4** de cada rascunho (chaves P-6: M05×M06, L40.5×M07, M08×sub,
   M02.3; sanções da régua refinada: secukinumabe×2, ixequizumabe, anakinra,
   ácido fólico).

**Estado da automação:** intensivo FINDO (5/5 disparos consumidos) — nada de
zumbi; registro viaja na próxima PR de docs da curadoria, que recolhe os 7
rascunhos + este manual + as notas do FILA-VIVA.

*Fecho lavrado pelo arquiteto (Z) em 29/09/2026 09:0x BRT. O rascunhista é
automático; a caneta nunca é.*
