# Passagem da curadoria do semáforo para o Z

## 29/12/2026: K21 (refluxo), Pontos 1 a 3 de 7

- **Assinado pelo Fabiano:** omeprazol verde; pantoprazol, esomeprazol, lansoprazol, rabeprazol e dexlansoprazol amarelos ("não consta na RENAME 2024"). Base: diretriz FBG 2024, porque a Conitec não tem protocolo de refluxo.
- **Em aberto:** Pontos 4 a 7. O K21 **não está fechado**; nenhum CSV ou teste mudou, e a tela segue neutra.
- **Regra vigente:** despacho v4, CID + Conitec, bula só como alarme (`REGRA-CONEXAO-EXATA-SEMAFORO.md`).
- **Para o Ponto 7:** o texto do amarelo diz "fora do protocolo", errado para os cinco; a linha-semente do pantoprazol precisa sair; o hidróxido de alumínio (Port. 43/2023, esofagite de refluxo) ficaria amarelo.
- **PR aberto:** #286, rascunho, só docs. Sem merge antes de desconectar o Blueprint da Render.
- **Próximo passo:** apresentar só o Ponto 4 (vonoprazana, alginato, baclofeno). Decisões na seção "Canetas" do `RASCUNHO-K21-DUPLO-PCDT-2026.md`.

## 30/12/2026: K21 (refluxo) fechado, Pontos 4 a 7

- **Assinado pelo Fabiano:** vonoprazana, alginato, baclofeno e buspirona amarelos ("não consta na RENAME 2024"); procinéticos sem linha; omeprazol sem sugestão de dose; hidróxido de alumínio verde só em K21.0; K21 fechado.
- **PRs em rascunho:** #286 (docs, entra primeiro) e #287 (dados e testes do K21).
- **Trava do merge do #287 (tarefa do Z):** o motor só tem um texto para o amarelo, "fora do protocolo". Está errado para nove fármacos, que estão na diretriz e faltam na RENAME. Fabiano: "Fecho e espero o texto".
- **Render:** encerrada em 30/12, às 8h03. Mesmo assim, "ainda sem merge" até o Fabiano dizer.
- **Testes:** unitários, 927 passaram. Em `backend/tests/test_*.py` há 55 falhas, as mesmas 55 na `main` (c8cb464); a maioria é 409 `item_nao_retido`.
- **Próximo passo:** corrigir o texto do amarelo e levar ao Fabiano. Próxima condição só quando ele pedir.
