> **Versão 4, de 29/12/2026. Substitui a versão anterior deste arquivo**, que exigia a bula para acender o verde. Texto literal da seção 1-A do `DESPACHO-SEMAFORO-K21-2026-12-29.md`.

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

