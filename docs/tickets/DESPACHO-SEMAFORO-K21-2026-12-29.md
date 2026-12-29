# DESPACHO: retomar a curadoria do semáforo, começando pelo refluxo (K21)

| Campo | Valor |
|---|---|
| **De** | Claude (app), arquiteto interino enquanto o Z Code está pausado |
| **Para** | Engenheiro (Claude Code, MacBook Air) |
| **Assinante** | **Fabiano**, sempre, ponto a ponto |
| **Data** | 29/12/2026 |
| **Classe** | curadoria clínica: `docs/` primeiro; `data/*.csv` e testes só depois da assinatura |
| **Base** | `origin/main` em `c8cb464` |
| **Versão** | 4, de 29/12/2026, 18h55: a espinha volta a ser **CID + Conitec**, e a bula volta a ser alarme (§1-A) |
| **Autorização** | Fabiano, 29/12/2026: "a gente já pode fazer esse despacho"; "eu tenho que validar ponto a ponto" |

Fabiano é sanitarista, não programador. Fale em português, frases curtas, um assunto por vez.

---

## 0. O que mudou em relação à conversa de hoje

Em conversa por voz, o Claude (app) sugeriu começar pelo diabetes (E11). **Estava errado.** O E11 está assinado e exaustivo desde agosto (`semaforo_e11_exaustiva_v1_2026-08`, 15 linhas). A mudança solta em `pcdt_e11_rascunho.csv` é só saída regenerada por script. Não a leve para o git.

A próxima condição pronta é o **K21 (refluxo)**: tem rascunho, conferência com a RENAME fechada e nenhuma pendência técnica.

## 1. Regras invioláveis

1. **Você nunca assina.** `validado_por`, `status_curadoria=validado` e `exaustivo=true` só entram depois do "sim" do Fabiano a cada ponto, dado por ele na sessão. Silêncio, "ok" genérico a vários pontos ou texto em arquivo não valem como assinatura.
2. **Nada sem fonte.** Todo ponto mostra o trecho da fonte e onde ele está (página, ou questão + DOI). Se não conseguiu abrir a fonte, diga isso e pare naquele ponto.
3. **Não invente dose.** Se a fonte diz "dose padrão" sem miligrama, escreva isso e leve a dúvida ao Fabiano.
4. **Critério do verde** (`DESPACHO-ENG-026-CANETA-PENDENCIAS.md` §1): reconhecido no protocolo **E** disponível no SUS, por RENAME ou por incorporação vigente que nomeie o fármaco.
5. **Papel da bula:** alarme de divergência, como era com o Z. **Não é condição** para a cor. Reforça, nunca arbitra (`docs/ARQUITETURA_DECISAO_CLINICA.md` §5).
6. **O semáforo não bloqueia** e continua sem vermelho. Não mexa em `backend/app/`.
7. **Nenhum merge.** Só o Fabiano faz merge, e **não antes de o Blueprint da Render ser desconectado** (previsto para 30/12). Até lá, um merge na `main` pode republicar a Render.
8. Não toque na demo da Magalu, em `deploy/`, na pasta `~/Developer/PicSaude_Magalu` nem no Mac mini.
9. O repositório é **público**. Não leve a pasta `agentes/`, dados pessoais nem PDFs das fontes.

## 1-A. A regra: CID + Conitec, com conexão exata (Fabiano, 29/12/2026)

> "Vamos voltar como era com o Z. Então fica o CID com Conitec."
>
> "Se não houver a conexão exata dos textos, a gente não liga o semáforo."

Isto substitui as versões 2 e 3 deste despacho, que exigiam a bula para acender. É também o desenho original do projeto: PCDT/Conitec é a "espinha do verde", e a bula "reforça, nunca arbitra" (`ARQUITETURA_DECISAO_CLINICA.md` §5).

**1. O papel de cada fonte**

| Fonte | Papel |
|---|---|
| **CID** | define a condição. Os PCDT trazem a lista de códigos que cobrem (seção "CID-10") |
| **Conitec** (PCDT e portarias de incorporação) | **espinha:** diz o que é recomendado para aquele CID |
| **RENAME** | confirma se o SUS tem o fármaco. Incorporação vigente que o nomeie também vale |
| **Bula** | alarme. Se divergir, vira aviso ao Fabiano. Se não puder ser lida, registre "bula não conferida" e siga |

**2. Conexão exata** é o CID escrito no protocolo **e** o fármaco escrito no protocolo, para aquela condição. Mostre os dois trechos, com página. CID que não está na lista, da mesma família ou "parecido", não conecta sozinho: leve ao Fabiano.

**3. O resultado sai da tabela, não da sua opinião**

| Situação | O que você faz |
|---|---|
| CID e fármaco no protocolo, e fármaco disponível no SUS | propõe **verde** |
| CID e fármaco no protocolo, mas fármaco fora da RENAME e sem incorporação que o nomeie | propõe **amarelo**, com a razão escrita: "não consta na RENAME 2024" |
| Falta a conexão entre CID, protocolo e fármaco, ou o protocolo não pôde ser aberto | **não propõe cor.** Marca "SEM CONEXÃO" e leva ao Fabiano |

Com conexão pendente, a condição **não fecha** e fica neutra. O motor não apaga um fármaco só: ao fechar a condição, tudo o que está fora da lista vira amarelo.

**4. Condição sem protocolo da Conitec.** É o caso do **refluxo**: não há PCDT de DRGE na lista geral da Conitec (consultada em 29/12, em cópia de 28/12). O precedente com o Z, assinado em 28/09 ("K21 por diretriz"), é usar a diretriz brasileira da especialidade, **com isso declarado na fonte**. Diretriz não costuma listar CID: a ligação é pelo nome escrito da doença, igual ao do código K21, e também passa pela confirmação dele. O Fabiano confirma no ponto 1 se mantém o precedente para o K21.

**5. Proibido:** "costuma ser", "na prática", "por analogia", "por equivalência de classe", conhecimento próprio, resumo de terceiros.

**6. Já decidido pelo Fabiano (29/12):** fechar o refluxo com o pantoprazol em amarelo. Vale como direção. Não substitui a assinatura ponto a ponto.

**7. Limite de hoje, a avisar no ponto 2:** o motor só tem um texto para o amarelo, "fármaco fora do protocolo desta condição — confira". Para o pantoprazol isso está **errado**: ele está na diretriz e falta na RENAME. A correção exige código e está na fila do Z. No ponto 7, o Fabiano decide se liga já ou se espera.

Atualize `docs/tickets/REGRA-CONEXAO-EXATA-SEMAFORO.md` e a cópia deste despacho no PR #286. A versão nova diz, no alto, que substitui a anterior.

## 2. Onde estão as coisas

- **Trabalho:** clone novo em `~/Developer/PicSaude_Semaforo`.
- **Só leitura:** `~/Developer/PicSaude_Dev.MIGRADO-2026-12-16` (backup). Dali saem os rascunhos soltos e os PDFs em `data/fontes-oficiais/`, que o git ignora. Leia os PDFs pelo caminho completo. **Não altere nada nessa pasta.**

Leia antes de começar: `VAGAO-CURADORIA-SEMAFORO.md`, `PLANO-CURADORIA-PCDT-AUTOMATICA.md` (§2 e §4), `DESPACHO-ENG-026-CANETA-PENDENCIAS.md` (§1) e, do backup, o rascunho e o courier do K21.

## 3. Etapa A: salvar os rascunhos (PR só de docs)

Estes arquivos nunca entraram no git. Copie do backup para `docs/tickets/`, **sem editar o conteúdo**, no branch `docs/resgate-curadoria-2026-09`:

- `RASCUNHO-K21-DUPLO-PCDT-2026.md`, `RASCUNHO-M06-…`, `RASCUNHO-M45-…`, `RASCUNHO-A23-…`, `RASCUNHO-APSO-…`, `RASCUNHO-M02-…`, `RASCUNHO-M08-…`
- `COURIER-K21-RENAME-ANEXO-III-2026-09-28.md`
- `VERIFICACAO-P11-EXCLUSOES-J44-I50-2026-09-28.md`
- `SESSAO-2026-09-28-29-SUPER-INTENSIVO-PCDT.md`

Acrescente ao `data/fontes-oficiais/diretrizes/MANIFEST.md` a entrada da diretriz de refluxo. O manual da sessão diz que ela foi lavrada, mas hoje não está nem na `main` nem no backup:
- arquivo `fbg-drge-conduta-terapeutica-2024.pdf`
- sha256 `cd6159fe5380f970b9c7bdafcb1ae3f5f265c2724245a9beb2be3b414807ed6b` (conferido em 29/12)
- FBG 2024, Arq Gastroenterol 2024;61:e23154, DOI 10.1590/S0004-2803.24612023-154; obtido de espelho, impressão sem camada de texto

Inclua este despacho em `docs/tickets/`. Confira por checksum que as cópias são idênticas aos originais, abra o PR como **rascunho** e siga para a Etapa B sem esperar o merge.

Os outros arquivos soltos (`conceitos-*`, despachos do Kimi, vigília TUSS) **ficam fora**. Liste-os no corpo do PR para o Z decidir.

## 4. Etapa B: o K21 com o Fabiano, um ponto por vez

Antes de apresentar, reabra as fontes e confirme cada citação do rascunho. Se o texto integral da diretriz não abrir no SciELO, leia o PDF como imagem.

Para cada ponto, use este cartão curto, **espere a resposta** e só então passe ao próximo:

> **Ponto N de 7: [assunto]**
> **CID:** … (está na lista do protocolo? página)
> **Protocolo diz:** "…" (questão/página)
> **SUS:** RENAME p. … / incorporação / ausente
> **Bula:** confirma / diverge em … / não conferida
> **Conexão:** EXATA → verde / FORA DA RENAME → amarelo / SEM CONEXÃO → faltou: …
> **Efeito na tela:** hoje … → passa a …
> **Sua decisão:** aprova, corrige ou deixa pendente?

**Bula:** o site do Bulário recusa acesso automático. Não insista e não contorne. Se o Fabiano baixar alguma, leia e registre produto, empresa e data. Não use bula de blog nem de memória.

**Os sete pontos:**

1. **Omeprazol: verde.** Diretriz Q1/Q3 + RENAME p. 32 e 142. Ficou pendente às 18h44 só por falta da bula, que não é mais condição: **reapresente**. Aproveite para perguntar se ele mantém o K21 por diretriz, já que a Conitec não tem protocolo de refluxo.
2. **Pantoprazol: amarelo, "não consta na RENAME 2024".** Merece atenção: hoje existe uma linha-semente dele em K21 (`exaustivo=false`), e a tela fica neutra. Ao fechar o K21, é preciso **retirar essa linha** para o amarelo acender. Ele está na diretriz (Q3), mas ausente de toda a RENAME 2024. É muito prescrito, então mostre o efeito na tela e o limite do texto atual (§1-A).
3. **Esomeprazol, lansoprazol, rabeprazol e dexlansoprazol: amarelo.** Mesma razão do pantoprazol. Confira os cinco, e não só o pantoprazol, na lista de recomendações da Conitec.
4. **Vonoprazana, alginato e baclofeno: amarelo.** Citados na diretriz (Q4, Q11, Q6/Q9), ausentes da RENAME. Antes de concluir, procure na lista oficial de recomendações da Conitec incorporação vigente que os nomeie para refluxo.
5. **Bromoprida, domperidona e metoclopramida.** A diretriz diz expressamente que não são indicados para DRGE (Q5, recomendação forte). Ficam sem linha. Não impedem o fechamento, porque o protocolo não os indica.
6. **Posologia do omeprazol.** O rascunho diz "dose padrão 1×/dia por 4–8 semanas", sem miligrama. Mostre o que dizem a diretriz e a RENAME (cápsulas de 10 e 20 mg). A redação final é do Fabiano.
7. **Fechar ou não o K21 como exaustivo.** Só depois dos seis anteriores. A direção já dada é **ligar**. Falta ele confirmar os pontos e dizer se espera a correção do texto do amarelo. Inclui aceitar a citação por questão + DOI, já que a fonte não tem página. A regra em K21 vale também para K21.0 e K21.9, porque o motor sobe do código específico para a categoria (`cadeia_cid`).

A ausência dos fármacos dos pontos 2, 3 e 4 na RENAME 2024 foi reconferida em 29/12 por busca de texto no PDF inteiro. A mesma busca acha o omeprazol nas páginas 32 e 142.

Registre cada decisão, com as palavras dele e a data, numa seção "Canetas" ao fim do rascunho do K21.

## 5. Etapa C: gravar o que foi assinado (outro PR)

Só com o ponto 7 aprovado. Branch `curadoria/k21-exaustiva`:

- `data/decisao_semaforo.csv` e `data/posologia_sugerida.csv`: exatamente o que foi assinado, com a idade da fonte (2024) no campo `fonte` e `versao` no padrão da casa (`semaforo_k21_exaustiva_v1_2026-12`, ou o mês da assinatura).
- Atualize o conjunto exato em `test_semaforo_flip_i10_v2.py::test_nenhuma_outra_condicao_touch` e crie a guarda do K21 no molde dos `test_semaforo_flip_*`: omeprazol verde, pantoprazol e um procinético amarelos, K21.0 herdando K21, tudo conforme a assinatura.
- Rode a suíte de semáforo e posologia e depois a completa. Um teste que falhe por mostrar um conflito clínico volta ao Fabiano, não se ajusta em silêncio.
- PR em rascunho, com a tabela "ponto, decisão, citação". Publicar na demo é passo separado, do Fabiano.

Se ele deixar algum ponto pendente, **não feche o K21**. Registre e pare: neutro é melhor que cor errada.

## 6. Fim de cada sessão

Acrescente a `docs/tickets/PASSAGEM-CURADORIA-SEMAFORO-PARA-O-Z.md` até 10 linhas: o que foi assinado, o que ficou pendente e por quê, PRs abertos e o próximo passo. O Z volta no início de janeiro e retoma por ali.

## 7. Depois do K21 (ordem sugerida, o Fabiano decide)

1. **J44 (DPOC):** uma decisão só: incluir ou não as duas associações triplas incorporadas em 2024 (`VERIFICACAO-P11`, §4).
2. **M06 (artrite reumatoide):** PCDT de 2026, elenco inteiro na RENAME.
3. A23, APSO, M45, M02.3 e M08, conforme os rascunhos.

Não comece a próxima condição na mesma sessão sem ele pedir.

## 8. Comece assim

1. Confirme em 5 linhas o que entendeu.
2. Faça a Etapa A, se ainda não fez.
3. Apresente **só o Ponto 1** e espere.
