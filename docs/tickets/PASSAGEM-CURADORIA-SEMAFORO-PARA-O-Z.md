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

## 30/12/2026: valsartana fora do I10, e os 55 testes que falham na `main`

- **Assinado pelo Fabiano:** a valsartana isolada sai do verde no I10; as 16 linhas restantes citam o PCDT de 2025 e a RENAME. PR em rascunho: #288. Ainda sem merge.

**Os 55 testes: só registro, nada foi consertado.** Falham igual na `main` (c8cb464) e nas branches do #287 e do #288. Não é falta de PostgreSQL: usam SQLite. O CI não roda estes arquivos, todos em `backend/tests/`.

| Arquivo | Falhas | O que aparece |
|---|---|---|
| `test_dispensacao_atomizada.py` | 20 | 409 `item_nao_retido`: o teste dispensa sem reter antes, regra que entrou em julho (T1.5) |
| `test_integration.py` | 11 | idem |
| `test_dispensacao_hospitalar.py` | 3 | idem; uma delas é consequência (201 no lugar de 409) |
| `test_binding_icp.py` | 7 | CPF lido do certificado com um dígito de deslocamento (ver abaixo) |
| `test_string_validacao.py` | 1 | idem |
| `test_g4b.py` | 5 | erro no próprio teste: usa `patches[1]`, e a tupla só tem um item |
| `test_demo_mode.py` | 2 | listas fixas da demo não acompanharam as identidades novas |
| `test_auth_paciente.py` | 1 | `KeyError: 'cpf'` na resposta de validar código; causa não investigada |
| `test_coer2_chokepoint_guard.py` | 1 | procura uma linha literal de import em `dispensacoes.py` e não acha; não verifiquei se é só o texto |
| `test_guardrail_sem_exportacao_massa.py` | 1 | cinco rotas sem revisão registrada (ver abaixo) |
| `test_guardrail_sem_monetizacao.py` | 1 | acusa a pergunta "Dados clínicos são vendidos ou monetizados?" do `index.html`, cuja resposta é "Não" |
| `test_health.py` | 1 | espera versão 9.9.9 e recebe 1.0.0; causa não investigada |
| `test_migration_4b_instance_id.py` | 1 | espera uma migração antiga como a última da cadeia |

**Olhar primeiro, pode ser defeito:**
- **CPF em certificados digitais (8 testes).** `_extrair_cpf_oid`, em `backend/app/domain/icp_identity.py`, tenta duas posições. Sem um CPF no nome do titular para desempatar, fica com a primeira (8 a 19). O teste monta o certificado com um dígito a mais antes do CPF, e o resultado sai deslocado: `01234567890` no lugar de `12345678900`. Falta decidir, com a norma DOC-ICP-04 e certificados reais, qual formato vale. Não abri a norma.
- **Cinco rotas de relatório sem revisão de privacidade registrada:** `/clinicas/faturamento.csv`, `/clinicas/relatorio.csv`, `/clinicas/relatorio.pdf`, `/dispensadores/relatorio.csv` e `/dispensadores/relatorio.pdf`. Não estão em `_ROTAS_EXPORT_PERMITIDAS`. Falta alguém revisar e justificar, ou restringir.

**À parte, também quebrado na `main`:** `backend/tests/integration/test_concorrencia.py` importa `DATABASE_URL_TEST`, que não existe no `conftest.py`. O teste nem carrega, e o CI o ignora de propósito (`--ignore` em `gates.yml`).
