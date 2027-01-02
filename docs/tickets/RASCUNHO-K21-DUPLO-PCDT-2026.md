# RASCUNHO K21 DUPLO — semáforo + posologia, da Diretriz FBG de Conduta Terapêutica na DRGE 2024 (para revisão e assinatura)

| Campo | Valor |
|---|---|
| **Origem** | Super-intensivo PCDT 28–29/09, R1 (28/09 12:01 BRT), regra (a) — a primeira condição da caneta *"K21 por diretriz"* (P-1 decidido, `PENDENCIAS-CANETA-EM-LOTE-2026-09.md`; padrão F32/F41) |
| **Rascunhista** | Arquiteto (Z, automação) — **nunca flipa `validado`/`exaustivo`** |
| **Assinante** | **Fabiano** — único gesto que fecha esta levantura |
| **Fonte canônica** | **Diretriz brasileira de conduta terapêutica na DRGE — FBG 2024** (Moraes-Filho, Domingues, Chinzon + Conselheiros DRGE Brasil; Arq Gastroenterol 2024;61:e23154, DOI 10.1590/S0004-2803.24612023-154). Estagiada: `data/fontes-oficiais/diretrizes/fbg-drge-conduta-terapeutica-2024.pdf` (sha256 `cd6159fe…`, espelho declarado — ver MANIFEST) |
| **Idade da fonte** | **2024 — FRESCA** (não é o caso ITU-2003/AMB-2008; a diretriz mais nova já usada pela casa em curadoria de condição) |
| **Formato de citação** | E-artigo **sem paginação** — citação por **QUESTÃO (Q1–Q12)**, a estrutura numerada da própria diretriz, + DOI. O espelho é impressão sem camada de texto; o conteúdo foi colhido do texto integral oficial. **Desvio do "com página" DECLARADO — sanção é da caneta (§4.5)** |
| **Estado** | 🟡 Rascunho — aguardando caneta do Fabiano. SEM FLIP |

---

## §1 O elenco oficial — citado por questão

**As drogas de escolha (Q1)**: *"PPIs and competitive potassium-competitive acid
blockers (PCABs) are the drugs of choice in the treatment of acid reflux"* —
e o tratamento **não difere entre as formas erosiva e não-erosiva** (sustenta
o flip de K21 genérico, sem espelhamento de K21.0/K21.9 — §4.3).

**Os seis IBPs, equiparados (Q3)**: omeprazol, lansoprazol, pantoprazol,
rabeprazol, esomeprazol, dexlansoprazol — *"the difference in clinical
response between PPIs is not significant"*. Notas: esomeprazol com vantagem
relativa ~5% de cicatrização (NNT 25 — não significativa); dexlansoprazol com
liberação dupla e horário flexível.

**Vonoprazan, o PCAB (Q4)**: *"more suitable therapeutic option for the
treatment of erosive GERD"* — 10 ou 20 mg, 4–8 semanas, 1×/dia independente
de refeições; +19,6% de cicatrização vs lansoprazol em LA C/D. Nos refratários
(Q6): cicatrizou 60% dos erosivos refratários a IBP.

**Alginato (Q11)**: *"Alginate is beneficial in symptom control (heartburn and
regurgitation)"* — +14% de controle sintomático vs IBP isolado/placebo;
medicamento de resgate, neutraliza o bolso ácido pós-prandial; 4×/dia (Q9).

**Baclofeno (Q6/Q9)**: agonista GABA-B para refluxo documentado após IBP
otimizado — limitado pelos efeitos adversos.

**Manutenção (Q7)**: contínua (dose plena ou **metade**) OU sob demanda, IBP
ou PCAB — sem diferença entre as estratégias; individualizar.

**Otimização do IBP (Q6)**: 30–60 min **antes das refeições**; 2×/dia se
necessário (melhora >50% dos sintomas em 11–35% dos casos).

## §1a Exclusões explícitas citadas (insumo para o 🟡 honesto)

1. **Procinéticos (Q5)**: *"Prokinetics are not indicated for the treatment of
   GERD"* — **recomendação FORTE** apesar de evidência baixa; nomeia
   **bromoprida, domperidona, metoclopramida**; cisaprida, o único com
   eficácia provada, foi retirado (cardiotoxicidade).
2. **Teste empírico rotineiro de IBP por 8 semanas (Q12)**: só casos
   selecionados; **contraindicado como via para sintomas extraesofágicos**
   (tosse, disfonia, globus — investigar fora da medicação).
3. **Anti-H2**: só aparecem como comparadores, **inferiores aos IBP** (Q1).
4. **Sucralfato**: ausente da diretriz inteira.
5. **Cirurgia para sintomas extraesofágicos** (Q10) e dieta low-FODMAP (Q6):
   não estabelecidas.

## §2 Rows propostas — `data/decisao_semaforo.csv` (proposta; SEM gesto)

O **cruzamento com a RENAME 2024 foi executado NA LAVRATURA** (lição do lote —
não se adia mais para a sessão de assinatura), contra o PDF estagiado
(`rename-2024.pdf`, 254 págs., extração pypdf):

| Ativo | Diretriz | RENAME 2024 (extraível) | Row proposta |
|---|---|---|---|
| **omeprazol** | Q1/Q3 — droga de escolha | **PRESENTE — básico, 10/20 mg cáps., p. 32 e 142, ATC a02bc01** | 🟢 pronta |
| pantoprazol · esomeprazol · lansoprazol · rabeprazol · dexlansoprazol | Q3 — equiparados | **AUSENTES** do texto extraível | condicional — §4.1 |
| vonoprazan | Q4 — "more suitable" (erosiva) | AUSENTE | condicional — §4.2 |
| alginato | Q11 — benéfico (resgate) | AUSENTE | condicional — §4.1 |
| baclofeno | Q6/Q9 — refratário | AUSENTE | condicional — §4.1 |
| bromoprida · domperidona · metoclopramida | **Q5 — NÃO indicados** | — | **sem row** (o portão da exaustividade acende o amarelo com causa) |

> **Limitação declarada do cruzamento**: extração pypdf de tabelas é
> eventualmente cega (lição fiocruz no próprio MANIFEST). O achado "só
> omeprazol" vem do componente básico (contexto verificado: p. 32/142 listam
> "omeprazol 10 mg cápsula básico a02bc01 · 20 mg cápsula básico"); o
> **componente ESPECIALIZADO da RENAME é documento separado, não estagiado** —
> é onde IBPs injetáveis/outros podem morar. §4.1 depende disso.

## §3 Rows propostas — `data/posologia_sugerida.csv` (proposta; SEM gesto)

| Ativo | posologia_usual (citável) | Observação |
|---|---|---|
| omeprazol | Dose padrão 1×/dia por 4–8 semanas (Q1); sem resposta em 4 semanas → 2×/dia; até 12 semanas e repensar o diagnóstico. Tomar 30–60 min antes das refeições (Q6). | Manutenção: contínua (plena ou metade da dose) OU sob demanda (Q7). |
| vonoprazan *(se flipar §4.2)* | 10 ou 20 mg, 1×/dia, por 4–8 semanas — independente de refeições (Q4). | Erosiva; 60% de cicatrização nos refratários a IBP (Q6). |
| alginato *(se flipar §4.1)* | 4×/dia como resgate sintomático (Q9/Q11). | Neutraliza o bolso ácido pós-prandial (Q11). |

## §4 Pontos de decisão — a mesa do Fabiano

1. **A família IBP além do omeprazol** — a régua refinada (DESPACHO-ENG-026 §1:
   🟢 = protocolo **E** (RENAME ∨ incorporação que nomeie o fármaco)) deixa só
   o omeprazol pronto. Opções: **(a)** 🟢 só omeprazol, os outros cinco 🟡
   honesto (padrão fluticasona/J44) — *recomendo, é a régua aplicada com
   fidelidade*; **(b)** courier antes da caneta: estagiar o **componente
   especializado da RENAME** e re-cruzar (pequeno, resolve com dado em vez de
   opção); (c) todos verdes "por equiparância da diretriz" — **viola a régua,
   não recomendo**.
2. **Vonoprazan** — recomendado pela diretriz sem RENAME nem incorporação SUS
   conhecida: 🟡 até incorporação. A régua já diz isso sozinha; fica escrito
   para a caneta não esquecer.
3. **K21 genérico × K21.0/K21.9** — a diretriz não diferencia o tratamento
   entre formas (Q1) → flip de **K21 genérico** é fiel; não há dilema F00
   aqui (o seletor oferece K21).
4. **Procinéticos** — exclusão explícita com recomendação FORTE (Q5). Sem row;
   o amarelo vem do portão. Este § é o registro da razão.
5. **Formato de citação** — Q1–Q12 + DOI no lugar de página (e-artigo; espelho
   sem camada de texto, conteúdo do texto integral oficial). A caneta sanciona
   o formato ao assinar — ou manda courier atrás de um PDF com texto/paginação.

---

**SELF-CHECK (R1, 28/09 12:0x BRT):** 4 citações reabertas e conferidas contra
o texto integral oficial (segunda leitura independente): **4/4 ✅** — Q1
drogas de escolha (IBP+PCAB) · Q3 equivalência dos seis IBPs · Q5 procinéticos
não indicados (recomendação forte) · Q11 alginato benéfico. Cruzamento RENAME
executado com contexto verificado (p. 32/142). Nenhuma citação foi colada sem
reabrir a fonte.

---

## Canetas

> Seção acrescentada em 29/12/2026. Tudo acima é a cópia fiel do rascunho de
> 28/09, anterior à regra da conexão exata (`REGRA-CONEXAO-EXATA-SEMAFORO.md`).

| Ponto | Decisão | Palavras do Fabiano | Data | Razão |
|---|---|---|---|---|
| 1. Omeprazol | ⏳ **PENDENTE**, SEM CONEXÃO | "C: deixe pendente" | 29/12/2026 | Falta a bula profissional: a busca do Bulário Eletrônico da Anvisa não trouxe resultado. Protocolo (Q1/Q3) e RENAME 2024 (p. 32 e 142 do PDF) conferidos |
| 2. Pantoprazol | ✔️ **AMARELO**, "não consta na RENAME 2024" | "A" (opção "A: aprovo o amarelo") | 29/12/2026 | Na diretriz (Q3, comentário); ausente das 254 páginas da RENAME 2024 e da lista de recomendações da CONITEC de 17/12/2026. Bula não conferida (busca da Anvisa falhou); o amarelo não depende dela |
| 1. Omeprazol (reapresentado sob a v4) | ✔️ **VERDE** | "A" (opção "A: aprovo os dois. Mantenho o K21 pela diretriz e aprovo o omeprazol verde") | 29/12/2026 | Diretriz FBG 2024 (Q1/Q3, DOI 10.1590/S0004-2803.24612023-154) + RENAME 2024 (p. 32 e 142 do PDF). Bula não conferida |
| 3. Esomeprazol, lansoprazol, rabeprazol e dexlansoprazol | ✔️ **AMARELO** para os quatro, "não consta na RENAME 2024" | "A" (opção "A: aprovo os quatro em amarelo") | 29/12/2026 | Na diretriz (Q3, comentário); os quatro ausentes das 254 páginas da RENAME 2024 e da lista de recomendações da CONITEC de 17/12/2026. Bula não conferida. Sem linha-semente a retirar |
| 4. Vonoprazana, alginato, baclofeno e buspirona | ✔️ **AMARELO** para os quatro, "não consta na RENAME 2024" | "Aprovo os quatro. Registro os três e a buspirona em amarelo, 'não consta na RENAME 2024'; trago o Ponto 5" | 30/12/2026 | Na diretriz: vonoprazana (Q4), alginato (Q11), baclofeno (Q6/Q9), buspirona (Q9, condicional, evidência fraca; não estava no rascunho). Os quatro ausentes da RENAME 2024. Lista da CONITEC de 17/12/2026: só o baclofeno oral aparece, "Não incorporar", para espasticidade (Port. SCTIE/MS 25/2022). Bula não conferida. Sem linha-semente a retirar |
| 5. Bromoprida, domperidona e metoclopramida | ✔️ **SEM LINHA** (amarelos no fechamento, "fora do protocolo") | "Aprovo sem linha. Registro os três sem linha no K21, amarelos no fechamento, e trago só o Ponto 6" | 30/12/2026 | Diretriz Q5: "Prokinetics are not indicated for the treatment of GERD" (recomendação forte, evidência baixa). Ressalva mostrada a ele: a Q9 cita a classe no refluxo não ácido, caso a caso (condicional, evidência fraca). Metoclopramida está na RENAME 2024 (p. 28 e 132 do PDF); as outras duas, não. Bula não conferida |
| 6. Dose do omeprazol | ✔️ **SEM SUGESTÃO DE DOSE** (nenhuma linha K21 em `posologia_sugerida.csv`) | "Sem sugestão de dose. Não gravo dose no K21; o campo segue vazio para o prescritor. Trago o Ponto 7" | 30/12/2026 | A diretriz diz "a standard dose of PPI administered once daily for a period of 4 to 8 weeks" (Q1), sem miligrama. A RENAME 2024 traz cápsulas de 10 e 20 mg, sem dizer a dose para refluxo. Precedente: `REGISTRO-J44-NONA-ROW-SEM-DOSE.md` |
| 7, parte 1. Hidróxido de alumínio | ✔️ **VERDE só em K21.0**; amarelo em K21 e K21.9 | "Verde só em K21.0. Registro verde só no refluxo com esofagite; no K21 e K21.9, amarelo. Trago a parte 2" | 30/12/2026 | Conitec, Relatório nº 833 (maio/2023, p. 8): "Tratamento de gastrite, úlceras gástricas e duodenais e esofagite de refluxo"; Port. SECTICS/MS 43/2023; RENAME 2024 (p. 30 e 239 do PDF), suspensão oral 60 mg/mL. Bula não conferida |
| 7, parte 2. Fechar o K21 | ✔️ **FECHADO**; o merge espera a correção do texto do amarelo | "Fecho e espero o texto. Gravo o K21 em um PR em rascunho; o merge espera o Z corrigir o texto do amarelo" | 30/12/2026 | Inclui, como mostrado no cartão: retirar a linha-semente do pantoprazol; citar a diretriz por questão e DOI; declarar que a base é da FBG, porque a Conitec não tem protocolo de refluxo; fármaco não analisado também fica amarelo. O texto do amarelo está errado para nove fármacos (cinco do Ponto 2/3 e quatro do Ponto 4) |

Ponto 7 aprovado em 30/12/2026: o K21 está fechado. Os dados vão em outro PR.

**Mudança de regra (Fabiano, 29/12/2026):** "a base volta ser CID + Conitec. Bula é
só alarme." (despacho v4). A falta da bula deixa de travar o Ponto 1, que será
reapresentado. O registro acima fica como foi feito, sob a v3. O Ponto 2 não muda:
o amarelo não dependia da bula.

**Base do K21, confirmada no Ponto 1:** a diretriz brasileira da especialidade (FBG
2024), porque a Conitec não tem protocolo de refluxo. A coluna `fonte` deve declarar
isso. Foi aceita a ligação pelo nome da doença: CID-10 K21, "Doença de refluxo
gastroesofágico" = diretriz, "doença do refluxo gastroesofágico".

**Condições do Ponto 2, a cumprir só no fechamento (Etapa C):** retirar a
linha-semente `K21 × pantoprazol` (se ficar, acende verde) e levar ao Ponto 7 o
texto do amarelo, que hoje diria "fora do protocolo".

**Achado para o Ponto 7:** o hidróxido de alumínio 60 mg/mL, suspensão oral, foi
incorporado para "gastrite, úlceras gástricas e duodenais e esofagite de refluxo"
(Port. SECTICS/MS 43/2023, Rel. 833; RENAME 2024, p. 239 do PDF). A diretriz não o
cita no texto. Decidido em 30/12/2026 (tabela acima).

**Equivalência aceita no Ponto 7, parte 1:** "esofagite de refluxo" (Conitec) =
"Doença de refluxo gastroesofágico com esofagite" (CID-10, K21.0). Só esse código.
Limites mostrados a ele: o relatório o descreve como coadjuvante (p. 15), e o motor
não separa a suspensão, que foi a incorporada, dos comprimidos.

**Fonte CONITEC consultada:** `recomendacoesdaconitec_20261217.xlsx` (gov.br),
sha256 `09258f74e2422c96755e63df7753578be1a0b371e084bf264a3b6980d9a45810`,
1.308 registros, 2012 a 2026.
