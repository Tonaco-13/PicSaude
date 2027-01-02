# FILA-VIVA — o que não pode se perder

| Campo | Valor |
|---|---|
| **O que é** | Lista viva de pendências: bugs confirmados, decisões pendentes, backlog anotado |
| **Ordem geral** | Fases GP primeiro, bugs depois — martelo do Fabiano, 26/08 ("Vamos fazer as fases GP e depois voltamos aos bugs") |
| **Quem mantém** | Arquiteto (Z). Engenheiro retira daqui; item concluído ganha ✔️ e link do PR |
| **Criada** | 2026-08-27 |

> Regra da casa que este arquivo obedece: ticket descreve **sintoma**;
> hipótese de causa é marcada como hipótese até o diagnóstico fechar.

---

## A. Bugs confirmados na vitrine (executar pós-Go Public)

| # | Item | Classe | Status |
|---|---|---|---|
| A1 | "Enviar à bancada" morre em silêncio | `module` | ✔️ efeito-colateral (#207–#211) — não reproduz, ver abaixo |
| A2 | Disciplina de entrada numérica (ticket da Júlia) | `local-extension` | ✔️ PR #219 (`536b7fc`) |
| A3 | Pílula "Exames 0" na carteira com a aba cheia | `module` | ✔️ #221 (`e96b697`, 29/08) |
| A4 | `GET /dispensadores/busca` devolve 500 na demo | `module` | 🔴 aberto (anotado 28/12, achado do PR #285) |
| A5 | A receita não guarda os nomes do momento da emissão | `core` | 🔴 aberto, decisão do Arquiteto (anotado 02/01/2027) |

### A1 — "Enviar à bancada" morre em silêncio

**Sintoma** (walkthrough do arquiteto, 27/08, pedido `13f7f491`, item GLICEMIA):
na aba Bancada da clínica, item `coletado` com botão "Enviar à bancada"
habilitado; dois cliques sem efeito algum — sem diálogo, sem toast, sem mudança
de estado.

**Isolamento já feito:** o mesmo gesto pela API responde **200** e promove
`coletado → em_analise` corretamente. O backend está são; o defeito está no
caminho do clique na tela.

**Âncoras no código (27/08, HOJE MORTAS):** `clinica.html:452` / `:2799-2805` /
`:3324` — defasadas pela onda de circulação (#207–#211, que reorganizou as abas e
dissolveu a Realização).

**Diagnóstico FECHADO (arquiteto, 28/08, contra `origin/main` pós-#219):** o
caminho atual está **correto por leitura** — render do botão em `clinica.html:2931`
(`onclick="registrarBancada(${item.id})"` inline) e handler `registrarBancada`
(`:3597`) bem-formado: `prompt` de setor → fetch POST `/em-analise` → 401 tratado →
`!resp.ok` com alerta → sucesso atualiza UI e **recarrega do backend** → catch com
alerta de rede. **Nenhum caminho silencioso existe no código atual.** Hipótese
revisada: o sintoma de 27/08 morava no caminho **pré-redesenho** (a aba extinta);
a onda de circulação reescreveu render+handler — **provável conserto como efeito
colateral**.

**Fechado (fila 5-bis, engenheiro, 29/08) — NÃO REPRODUZ.** `test_bancada_
clinica.py` (TICKET-F, já existente, pré-datava esta rodada) cobre exatamente
o gesto do sintoma: item `coletado` → clique em "Enviar à bancada" → dialog
de setor aceito → `expect(item).to_contain_text("Em Análise")` (atualização
em tela SEM `page.reload()` explícito no teste — a promessa de "recarrega do
backend" do diagnóstico do arquiteto se confirma) → backend concorda
(`status_item == "em_analise"`, evento `pedido_em_analise` no ledger). 3/3
testes verdes (`test_enviar_a_bancada_muda_o_item_na_tela_e_no_ledger`,
`test_cancelar_o_prompt_de_setor_nao_envia_nada`,
`test_pedido_na_bancada_continua_na_fila_do_laboratorio`). Confirma a
hipótese: o sintoma de 27/08 morava no caminho pré-redesenho (aba extinta);
a onda de circulação (#207–#211) já resolveu de carona. Arquivado — nenhuma
PR necessária.

**Nota de higiene da vitrine:** no walkthrough, o item 23 foi movido a
`em_analise` por chamada API do arquiteto — estado legítimo; HEMOGRAMA segue
`pendente`. Não é defeito, é resíduo do teste.

### A2 — Disciplina de entrada numérica (ticket da Júlia)

**Sintoma** (nota de Júlia, estudante, 26/08): campos numéricos dos
formulários — Idade, CPF, CEP — aceitam letras; o erro só aparece no submit
(422). Backend é fail-closed (normaliza e rejeita): defeito de higiene de
entrada, não de integridade — nada sujo persiste.

**Solução cirúrgica, só frontend:** `inputmode="numeric"` + bloqueio de
não-dígitos + máscara ao digitar (CPF `000.000.000-00`, CEP `00000-000`) +
validação antes do submit. Zero mudança em API, estados, ledger.

**Guarda mínima:** um teste de browser digitando letras e afirmando que elas
não entram.

### A3 — Pílula "Exames 0" na carteira com a aba cheia

**Sintoma** (walkthrough, 27/08): a pílula de Exames da carteira exibe **0**
com a aba de exames cheia de pedidos.

**Hipótese original — DESCARTADA por leitura (29/08):** "contador lê bucket
diferente do que a aba lista". Falso: `_contagemCarteira.pedidos =
ativos.length` e `renderizarPedidosExame(ativos)` (`cidadao.html`) usam o
MESMO array `ativos`, na MESMA função (`carregarPedidosExame`) — não há dois
buckets para divergir.

**Diagnóstico real, provado (engenheiro, 29/08) — DOIS bugs empilhados:**

1. **Placeholder `0` indistinguível de "carregando".** `_SUBMODULOS_CARTEIRA`
   (config estática da barra) e `_contagemCarteira` (estado runtime)
   nasciam com `contador: 0` / `pedidos: 0` etc. — um valor que É um
   resultado válido real, não "ainda não sei". `_sincronizarContadoresCarteira()`
   repinta as SEIS pílulas toda vez que QUALQUER UM dos seis loaders
   (receita/exames/laudos/atestados/agendamentos/encaminhamentos, que correm
   em paralelo) termina — então o loader mais rápido pinta "0" nas pílulas
   dos loaders ainda em voo, inclusive Exames.
2. **Bug de especificidade CSS — mesma família do `.tac-painel[hidden]`
   (#216).** Corrigido o bug 1 (pílula nasce com `contador: null` →
   `submodulos.js` marca `hidden`), a pílula continuava VISUALMENTE visível:
   `.submod-contador { display: inline-flex; }` tem a MESMA especificidade
   que `[hidden] { display: none }` da UA stylesheet e carrega DEPOIS —
   vence, e o atributo `hidden` vira decoração morta no HTML.

**Prova, com rede deliberadamente atrasada** (`page.route`, sem race contra
localhost): a pílula nasce com o `<span>` presente e `hidden=""`, e só
aparece — com o valor real, nunca `0` — depois que o fetch (atrasado de
propósito) resolve. Vermelho-antes-do-verde confirmado nos dois bugs
isoladamente (removendo cada fix, o teste falha de forma diferente:
sem o 1, mostra `0` cedo; sem o 2, mostra `hidden=""` mas visualmente
visível).

**Fix:** `contador: 0` → `contador: null` em `_SUBMODULOS_CARTEIRA` e nos
seis campos de `_contagemCarteira` (`cidadao.html`); `submodulos.js::render()`
marca `hidden` quando `contador === null`; `submodulos.css` ganha
`.submod-contador[hidden] { display: none; }`. `Submodulos.contador()` já
sabia desesconder — não mudou. Zero mudança em API/estados/ledger.

Guarda: `backend/tests/browser/test_a3_pilula_exames_sem_flash_zero.py`.

### A4 — `GET /dispensadores/busca` devolve 500 na demo

**Sintoma** (achado de carona no CI do PR #285, Magalu, 28/12): na demo
(`PICSAUDE_ENV=stg` + `DEMO_MODE`, banco PostgreSQL 18), a varredura das rotas
GET como admin pegou `GET /dispensadores/busca?nome=...` → **500**. Log do `web`:

```
sqlite3.OperationalError: no such column: e.NO_RAZAO_SOCIAL
```

Pré-existente: o PR #285 não toca em `backend/`. Provavelmente acontece também
na Render, que usa a mesma configuração.

**Hipótese de causa (não fechada):** a rota lê o CNES pelo SQLite dedicado
(`_get_cnes_conn`, `routers/dispensadores.py:36-83`). Na demo esse arquivo é o
snapshot mínimo de `app/cnes_demo.py` (`DDL_CNES_DEMO`). A tabela
`estabelecimentos_cnes` desse snapshot só tem `CO_UNIDADE, CO_CNES, NU_CNPJ,
TP_UNIDADE, NO_FANTASIA, CO_MUNICIPIO`. A query pede `NO_RAZAO_SOCIAL` e
`CO_MUNICIPIO_GESTOR`, que não existem lá. O comentário do próprio
`cnes_demo.py` diz que as colunas são "a UNIÃO do que as queries de produção
leem", e esta query ficou de fora dessa união. É a mesma família do
`no such column: e.CO_UNIDADE` que o snapshot já corrigiu antes.

**Alcance:** nenhuma tela chama essa rota (grep em `*.html`/`*.js` sem
resultado), então a vitrine não mostra o erro. Ele aparece para quem usa a API
direto.

**Duas saídas para o diagnóstico decidir:** (a) incluir as colunas que faltam
no `DDL_CNES_DEMO` e no espelhamento; (b) a query degradar quando a coluna não
existir. Guarda sugerida: um teste que chame `/dispensadores/busca` com o
snapshot demo. A varredura de `deploy/magalu/ci/testar-stack.sh` só imprime a
rota como "pré-existente, fora do escopo". Não reprova nem acusa quando a rota
volta a funcionar, então não serve de guarda.

### A5 — A receita não guarda os nomes do momento da emissão

**Risco futuro:** nenhuma rota do app muda nomes no cadastro hoje (só o
`seed_demo.py`, com valor fixo). No dia em que uma mudar (casamento, correção,
nome social), o hash das receitas já emitidas quebra: `/documento` volta `integro: false` e `/validacao` avisa que o conteúdo "pode
ter sido alterado após emissão", sem que ninguém tenha mexido na receita.

**Causa:** `prescricoes` só guarda `prescritor_id` e `paciente_id`. O hash leva
os nomes, e a conferência os lê do cadastro de hoje. A correção de 02/01/2027
fez a emissão e a conferência lerem o mesmo nome, mas não congela o nome.

**Pendência para o Arquiteto:** guardar na receita os nomes do momento da
emissão (snapshot, na linha do R4, CLAUDE.md §2a). Pede migração e decisão sobre
as receitas antigas, por isso ficou fora daquela correção.

**Para decidir junto:** quando o nome digitado difere do cadastro, ele é
descartado em silêncio e o documento sai com o nome do cadastro. Inclui o caso
em que o cidadão entrou por código antes da primeira receita: o cadastro dele
nasce com o nome literal "PACIENTE" (`auth.py`, `login.py`), e nada o atualiza.

---

## B. Decisões que travam o Go Public (só o Fabiano decide)

| # | Decisão | Recomendação do arquiteto |
|---|---|---|
| B1 ✔ **FECHADA 31/08** | **§3 do GP-3** — CNS de aparência real (`980001112223336` / DRA. DEMO MARINA SOUZA / USF DEMONSTRACAO), no `BASE_CNES_MOCK` do `prescritor.html` **+ cópias em docs** (HARDENING_MVP.md, GP3-AUDITORIA) | Substituído por sintético no padrão demo: `cns: "980001112223336"`, `nome: "DRA. DEMO MARINA SOUZA"`, `cnes_nome: "USF DEMONSTRACAO"` — 3 arquivos (`prescritor.html`, `HARDENING_MVP.md`, `GP3-AUDITORIA...`; citação original do achado preservada no GP-3 como registro histórico, marcada RESOLVIDO). PR `ops` #235, merge `7754895`. **Interlock com B2**: a árvore atual está limpa; o valor antigo permanece no histórico git até B2 |
| B2 ✔ **EXECUTADO 31/08** | **§4 do GP-3** — histórico COMO × O QUE (o que vai a público no git) | **Intermediário** (recomendado): `git filter-repo` removeu `planejamento/` do histórico + filtrou a string do CNS antigo — histórico de commits/tickets PRESERVADO, shas mudaram (confirmado: `main` pós-B2 não tem ancestralidade comum com o `main` pré-B2; CNS antigo e `planejamento/` ausentes de `git log --all`). Engenheiro re-clonou no aviso do arquiteto. **Verdade honesta**: force-push limpa a main, mas blobs antigos podem seguir acessíveis nas páginas de PR do GitHub — purga total exige suporte do GitHub ou recriação do repo. GP-2 (curadoria da fachada) é o próximo passo |

Fonte: `GP3-AUDITORIA-SEGREDOS-PII-2026-08-26.md` (GP-3 entregue — zero
segredos reais em 85 refs / 507 commits / 3.105 blobs).

**GO PUBLIC CONCLUÍDO — flip executado por Fabiano em 01/09/2026.** Repo `Tonaco-13/PicSaude` PÚBLICO (verificado anônimo: HTTP 200, frase-matadora na descrição). Primeiro objeto consultado publicamente na lente: `320fbe88…aac0` (metformina 850mg — 1ª linha do E11 assinado 31/08). As fases: GP-1 ✔ · GP-3 ✔ · B1 ✔ · B2 ✔ · GP-2 ✔ (#244/#245) · flip ✔.

---

## C. Backlog anotado (sem data, sem dono)

- ✔️ **Remarcação de encaminhamento** — já entregue ANTES da criação deste arquivo:
  PR **#194** (`e3ea403`, 24/08) — re-ato de agendar, sem estado/aresta/evento novo,
  teste dedicado (entrada estava desatualizada; corrigida 28/08 a pedido do
  "fila 4" do Fabiano)

### C.0 Fila do engenheiro — o referente do "fila N" (criada 28/08 para matar a deriva)

> O Fabiano comanda o engenheiro por "fila N"; este bloco é onde o número ganha
> nome. Mantido pelo arquiteto; ordem pode ser trocada por martelo.

| Fila | Item | Estado |
|---|---|---|
| 3 | A2 — entrada numérica | ✔️ #219 (`536b7fc`) |
| 4 | **Strip de dose no `canon_ativo`** (`TICKET-CANON-ATIVO-DOSE-SUFFIX`) — slot reservado no vagão §8 ("logo após a PR 2 do typeahead" — momento chegou); destrava o flip E11 | ✔️ **#220** (`6dcbc19`, squash — martelo do Fabiano 29/08); errata do ticket commitada em `adad1ae` |
| 5 | A3 — pílula "Exames 0" na carteira (diagnosticar + corrigir) | ✔️ **#221** (`e96b697`, squash — martelo do Fabiano 29/08) |
| 5-bis | **Carona (10 min):** verificação browser do A1 (diagnóstico fechado acima) | ✔️ não reproduz — `test_bancada_clinica.py` 3/3 verde, efeito-colateral #207–#211 |
| 6 | CID-10 completo (onda das bases) — desenho 29/08 (`TICKET-FILA-6-CID10-COMPLETO.md`); execução achou beco real (§6): sem fonte oficial baixável pós-2008. **Martelo do Fabiano 29/08 ("martelado e despachado"): opção 1 refinada** — teto acessível (V2008+remendos declarados, manifest sha256, remendos re-citados no PDF oficial MS, gap medido por espelho sem importar), gatilhos de reabertura no §6 | ✔️ **#222** (`754b5ac`, squash — martelo do Fabiano 29/08). Ticket fecha como TETO ACESSÍVEL. Verificação própria (vigília R3, 29/08 15:01): header com `versao_snapshot` (`V2008+remendos-2026`); importador sem nenhuma chamada de rede; guardas "não importado por app / não chamado por predeploy-Dockerfile"; RELATORIO-DIFF honesto (nenhum novo/removido/alterado); RNDS reproduz 303→auth; DATASUS não reproduzível do posto (parcial, registrado). Auditoria pós-CI achou defeito no `.gitignore` de `data/fontes-oficiais/` (`*/` excluía os próprios diretórios) — corrigido (`*` + `!*/`) e os dois manifestos (cid10, pcdt) commitados no mesmo squash |
| 7 | SIGTAP-exames (onda das bases) — desenho 29/08 (`TICKET-FILA-7-SIGTAP-EXAMES.md`): tabela oficial mensal DATASUS por competência + `sigtap_exames.csv` + typeahead que sugere e nunca bloqueia. **Ratificação pós-merge do arquiteto (29/08, auditada em `e69a3ab`):** fonte honesta nos 3 estados (fusão/só-TUSS/só-SIGTAP — guarda `test_match_so_sigtap_nao_afirma_tuss_base_local`), Regra Zero guardada (`test_nome_inedito_nao_bloqueia`), faturamento intocado, 58 testes re-rodados por conta própria. Errata do §4 lançada (mapeamento TUSS↔SIGTAP TEM canal oficial, vazio nesta competência). Nota de rito: merge ocorreu antes da auditoria final (a condição era CI + auditoria) — sem dano neste caso, registrado para o rito | ✔️ **#223** (`e69a3ab`, squash — martelo do Fabiano 29/08) |
| 8 | G2 talão digital — ✔️ **#226** (`8e1241e`, 30/08) → G3 talões na vitrine — ✔️ **#228** (`f747cf1`, 30/08) | ✔️ fechada |
- **Posologia diabetes / saúde mental** — pré-digitação ampliada (anotação do Fabiano,
  25/08). **Precisão do arquiteto (28/08):** o bulário NÃO é fonte da tabela de
  posologia — ela é dado clínico **curado e assinado** (`posologia_sugerida.csv`, mesma
  família do semáforo; cresce pela curadoria por condição, ritmo do vagão). Bulário,
  quando pousar, faz **ponte**: apoio à curadoria + tela de bula + tripwire de
  divergência — nunca fonte
- **"Treinar a IA do sinal"** — 🅿️ parqueado por martelo do Fabiano (28/08: "anote
  somente; vamos ver depois das bases"). Nota de direção com 4 trilhas no §7 do
  `VAGAO-CURADORIA-SEMAFORO.md` — inclui o achado de que a camada 3 já grava no ledger,
  na emissão, os tuplas (sinal × item emitido × versão de regra): a fundação de dados
  para um futuro modelo nasce capturada por desenho
- **Onda das bases de referência** — martelada 28/08 ("desenrolamos agora", desdobrando
  o "depois das bases"): **CID-10 completo → SIGTAP-exames → listas RDC 1.000/2025 (G1
  do talão digital)**; bulário e TUSS com gatilho declarado. Disciplina única:
  importação offline versionada, nunca ao vivo. Ticket próprio da onda a desenhar;
  consumo plug-and-play no typeahead agnóstico (#216). **G1 andou por fora da onda**
  (mecânica entregue via Opção 2, ver linha abaixo) — CID-10 completo e SIGTAP-exames
  seguem sem ticket, não iniciados
- 🟡 **Talão Digital SNCR (motor regulatório)** — martelado 28/08
  (`DESENHO-TALAO-DIGITAL-SNCR.md`, G1–G4). **G1 (Opção 2, mecânica) entregue**:
  migração `2fb9182a0846` (versao/data_snapshot + `catalogo_regulatorio_carimbo`),
  `validar_classificacao` com modo completo gated, `aplicar_snapshot_carimbado`,
  `backend/scripts/importar_snapshot_rdc_substancias.py` — tudo contra as 56 atuais,
  **carimbo explicitamente pendente** (AC5 aguarda a fonte real, §1.1/§1.2). Pesquisa
  web se mostrou inviável para as ~500+ substâncias do Anexo I completo — mesmo
  limite já documentado; segue dependendo do gesto do Fabiano (Anvisa Legis, PDF).
  **Ratificação do arquiteto (28/08)**: #218 verificado MERGED (`8711896`); o gate é
  real, não decorativo — `buscar_carimbo_ativo` devolve `None` no estado pendente
  (versão NULL nasce da migração) e `afirmacao_nao_controlado` só nasce com carimbo
  E ausência; colunas nullable; comportamento byte-idêntico até a fonte chegar,
  como o desenho mandava.
  G2 (modo lote/talão no stub) tem **peça `core`-flaggada** — extensão da interface
  SNCR exige revisão central; G3 (talões na vitrine) `module`; G4 (escrituração
  externa) **parqueado até piloto**. A ponte já existe (contrato+stub+fábrica+fiação,
  §0); guardas de honestidade tripla intocáveis.
  ✔️ **G2 — #226 RATIFICADA pelo arquiteto + martelo do Fabiano (30/08),
  mergeada (`8e1241e`, squash).** Revisão central completa (interface
  aditiva limpa; as 3 decisões de projeto adjudicadas: conn-injection
  atômico ✓ — mesmo banco local, sem acoplamento externo novo; endpoint
  `/receituarios/lotes` ✓ — lote é do par prescritor×tipo, RBAC ok; tabela única
  `sncr_lotes` ✓ com nota — o número EMBUTE o lote, procedência reconstruível,
  tabela de consumo fica para o dia de G4 se o ledger explícito for pedido);
  ACs 1–4 cobertos, AC3 com concorrência REAL (threads+commits); CI gates+smokes
  verde. Protocolo core reforçado respeitado (merge só após RATIFICADO escrito
  + martelo). **Próxima: G3 — os talões na vitrine** (§3 do desenho, `module`,
  PR separada): painel "Talões" no prescritor (lotes ativos, próximo número e
  consumo), número impresso na receita com o selo honesto de stub, leitura
  apenas — nenhum gesto clínico novo.
  ✔️ **G3 — #228 RATIFICADA pelo arquiteto + martelo do Fabiano (30/08),
  mergeada (`f747cf1`, squash).** Três frentes fechadas: ACs do §3 com browser tests (painel A/B com
  cor/tipo/consumo/selo condicionado a `adapter_usado=="stub"`; nº SNCR + selo
  honesto extraídos do **PDF real** via pypdf; leitura apenas, sem botão de
  aquisição); **bug carona do PDF sob SQLite** com causa precisa (`data_validade`
  sai TEXT do SQLite vs datetime do PG) e coerção na fronteira, 4 guardas
  unitárias **re-rodadas pelo arquiteto** (worktree, 4 passed), browser test
  novo como prova vermelha; corpo da PR com as duas histórias separadas.
  **Julgamento extra ratificado**: o GET lista `sncr_lotes` direto SEM estender
  a ABC do SNCRAdapter ("listagem não é operação do contrato") — disciplina
  core ao contrário: saber quando NÃO tocar a interface. Depois do martelo:
  **flip da abertura** (já despachado)
  ✔️ **Flip da abertura — #230 RATIFICADA pelo arquiteto + martelo do
  Fabiano (30/08), mergeada (`281a500`, squash).** O conceito (Kimi/
  arquiteto) virou `index.html` de produção; a fachada de serviço
  anterior moveu-se inteira para `entrar.html`. Achado ao rodar a suíte
  completa (não só o escopo declarado): todo "← Portal" nas 5 telas do
  app apontava para `index.html` — corrigido — e **9 testes
  pré-existentes** assumiam literalmente "index.html = portal"
  (redirecionados para `entrar.html`, regra intacta). Vermelho-antes-
  do-verde nas duas guardas novas (Dockerfile `fonts/`, Cache-Control
  `.woff2`). Verificação ao vivo pós-deploy: picsaude.com.br servindo a
  abertura em `/` e a fachada completa em `/entrar.html`, headers de
  cache conferidos por curl (Chrome não disponível na sessão — checagem
  técnica completa, sem o par de olhos visual literal).
  ✔️ **Lente real na abertura — #231 mergeada (`2fb4665`, squash),
  30/08.** A busca da lente em `/` passou de canned para real, via o
  MESMO componente compartilhado (`lente.js`, sem duplicar). Estado de
  repouso mostra o cartão ilustrativo ("exemplo ilustrativo"); qualquer
  busca de verdade consulta `/public/*` sem token (anônimo por
  desenho) e substitui pelo resultado real, achado ou não. Fila do
  engenheiro fica limpa — próximo item depende do menu do Fabiano
  (assinatura E11+J45, B1/B2, GP-2).
- ✅ **Curadoria F32+N39.0 — ASSINADA e FECHADA 02/09** — ✔️ **#249**
  (`d4509e4`, squash — martelo do Fabiano "Estou de acordo... com suas
  recomendações") + **#250** (`5d3b66f`, docs, manifests/rascunhos, merge
  junto). Cinco CIDs exaustivos na vitrine: I10, E11, J45, F32, N39.0.
  As sementes acabaram — todo CID com rows na base está assinado; os
  exemplos de silêncio nos testes migraram para CIDs nunca curados
  (M54.5), como as leis contam nos próprios docstrings.
  (rascunhos com recomendações aprovadas inteiras). Decisões originais:
  fontes estagiadas com sha256 — **RENAME 2024** (espelho
  governamental AL; BVS canônico recusou download programático, registrado) +
  AMB/ABP 2009 + Fiocruz APS 2022 + RAMB ITU 2003 (`fontes-oficiais/diretrizes/`
  e `rename/`). **Achado transversal**: 3 das 8 seeds citam "RENAME" sem
  constar na RENAME 2024 (sertralina, escitalopram, **fosfomicina**) —
  `RASCUNHO-F32-DEPRESSAO-2026.md` §2 e `RASCUNHO-N39-ITU-2026.md` §3 carregam
  os pontos de decisão com recomendação. Nota-ops no N39 §5: re-conferir as 61
  rows do I10 contra o RENAME estagiado (mesmo defeito pode estar lá).
- ✔️ **Reset diário da vitrine** — **entregue completo**: PR #212 mergeado 27/08 (`8202f5a`); Blueprint **aplicado** por Fabiano na noite de 27/08; primeiro run automático **28/08 04:00 BRT com sucesso** (dashboard: "Successful run" — verde que, com a sentinela pós-seed, agora é prova, não silêncio)
- ✔️ **Higiene do campo de paciente — M-B → M-C → M-D (28/08)**: M-B (chips, #213,
  `b0ef413`) e M-C (padrão + atestado, #214, `8b714fa`) **REVOGADOS** pelo M-D —
  martelo direto do Fabiano ao engenheiro ("fixar, sem possibilidade de edição";
  o problema original ainda acontecia). M-D trava (readonly) os 4 campos no
  cidadão canônico, retira o quick-pick e os 2 cidadãos extras. Adendo §8 do
  `DESENHO-VITRINE-HIGIENE-VISITANTE.md`. Limite declarado: lock é só de
  frontend, backend não valida `nome_paciente`/`cpf_paciente` em DEMO_MODE.
- ✔️ **Typeahead unificado no encaminhamento — PR 1 + PR 2 completos**. PR 1
  (painel, `module`) — PR **#216** mergeado 28/08 (`98c100d`), ratificada pelo
  arquiteto. **PR 2 (base CBO, `adapter`)** — `especialidades` cresce de 15
  para 21 (as médicas + odontologia/enfermagem/fisioterapia/nutrição/
  fonoaudiologia/psicologia), cada uma com código+família,
  `backend/scripts/importar_snapshot_cbo_encaminhamento.py` como fonte única
  verificada. **Guarda-chave confirmada**: psicologia = CBO 2515, fora do
  subgrupo 22, presente na base (browser test "PSI → 2515"). **Achado na
  conferência**: 4 erros no rascunho da whitelist do §2 do desenho (2252 não
  é odontologia — é cirúrgicas; 2232 não é enfermagem — é odontologia;
  fisioterapia não é 2231 — é 2236; fonoaudiologia não é 2236 — é 2238) —
  detalhado no §7 do `DESENHO-TYPEAHEAD-ENCAMINHAMENTO-CBO.md`, junto com um
  achado fora de escopo (mesmo tipo de erro na glosa do `CBO_PREFIXES` de
  `config.py:13`, valores intocados, só a legenda estava errada).
  **Ratificação do arquiteto (28/08)**: #217 verificado MERGED (`36072a0`);
  2515 conferido de forma independente contra fontes externas (MTE/Fiocruz —
  2235=Enfermeiros, 2232=Cirurgiões-dentistas); provenância lida do dado;
  `typeahead-catalogo.js` com diff **zero** contra a #216 — o AC "a troca de
  base não reabre o painel" provado em diff
- **CBEB v11** — conferir pontos A/B quando o Kimi voltar com a revisão (CBEB
  v12/v13 + Response R2 já pousaram, untracked, na raiz do repo — conferência
  pendente)
- 🟡 **Onda PCDT (montagem das bases)** — martelo 29/08: **importar, nunca
  ponte viva** (régua da onda das bases reafirmada). Desenho lavrado
  (`DESENHO-ONDA-PCDT.md`: corpus estagiado → extração assistida → curadoria
  assinada). Catálogo aberto do MS já estagiado com sha256
  (`data/fontes-oficiais/pcdt/aberto-2025-08-13/` — é ÍNDICE de 83 condições,
  sem CID/fármaco/portaria, e defasado vs portarias 2026; PDF é o canônico).
- ✅ **Onda PCDT — camada 0 (corpus) ENTREGUE 30/08** pelo arquiteto em sessão
  (cron de 09:00 não disparou; assumido às 10:11): **240 PDFs, 373 MB, 0
  falhas** da família `/midias/protocolos/` da CONITEC (duas vagas: 191 + 49;
  âncora sha256 do `SHA256SUMS.txt` no MANIFEST). Reconciliação:
  `RELATORIO-RECONCILIACAO-PCDT.md` — catálogo×corpus 52/83 diretos (matcher
  grosseiro, limite inferior); **catálogo 08/2025 confirmado defasado**: Asma
  2026, DM2-2026 completo, resumidos 2026 (incl. HAS) e portarias ago/2026 já
  estão na página. **E11 e J45 podem assinar sobre fonte 2026.** Lições da
  execução no §4 do relatório (`@@display-file` obrigatório; URLs sem
  extensão escondem o mais novo)
- ✅ **Onda PCDT — camada 1 (extrator) ENTREGUE 30/08** — ✔️ **#224**
  (`8a33eed`, squash — martelo do Fabiano 30/08). `extrair_snapshot_pcdt.py`
  lê offline os PDFs estagiados (nunca a rede); E11 por âncora de dicionário
  (`decisao_semaforo.csv`, read-only) no Quadro 15; J45 por bullets de
  "7.4.1. Esquemas de administração" (primeira leitura pura de máquina, sem
  levantura humana anterior). `status_curadoria` nasce e fica `rascunho`
  sempre; falhas de extração listadas em `RELATORIO-EXTRACAO-PCDT.md`, nunca
  escondidas. Auditoria do arquiteto (30/08, verificação própria: CI, CSVs
  byte-idênticos a `origin/main`, idempotência re-rodada, citação J45
  conferida no PDF) — **duas precisões registradas**: (1) a divergência do 8º
  item do elenco E11 se **inverteu** — o PDF diz literalmente "Insulina
  Humana Regular" (p.37/Quadro 15 p.39); era a extração que perdera o
  qualificador "humana", não o rascunho humano propondo rename. Lição de
  processo: nomear divergência máquina×humano pelo PDF como juiz, não supor
  a direção. Rascunho E11 emendado pelo arquiteto com a adjudicação +
  recomendação de rows-alias (as duas grafias, incl. o par NPH). Nenhuma
  mudança de código — a máquina flagrou corretamente, a cura é da curadoria.
  (2) coluna `linha` do E11 está pior do que o relatório descreve — carrega
  também o rabo da posologia da linha anterior, não só rótulo de classe;
  precisão do relatório fica para commit `docs` futuro, opcional. Ver
  [[pcdt-camada1-extrator-fechado]]
- ✅ **Onda PCDT — camada 2 (curadoria assinada) ENTREGUE 31/08** — ✔️
  **#233** (`694c538`, squash — martelo do Fabiano "Martelado. Estou
  contigo. Vamos nessa.", executada pelo arquiteto no canal de
  curadoria, exceção de papel registrada como na #170). E11 e J45 viram
  CIDs **exaustivos**: `decisao_semaforo.csv` (109→105 rows — E11 15
  rows do elenco Quadros 15/18 com aliases ancorados no próprio PDF,
  J45 11 rows do §7.4.1, 21 rascunhos da era 2022 retirados);
  `posologia_sugerida.csv` (11→25 rows, `validado_por=Fabiano Tonaco
  Borges`). Guarda nova (`test_semaforo_flip_e11_j45.py`, 10 testes) —
  **a demonstração acendeu de verdade: E11×dapagliflozina 🟢**,
  contraste com I10×dapagliflozina 🟡 preservado; F32/N39.0 seguem
  neutros (a lei da exaustividade só vale pra quem assinou). **Achado
  do dia, ticketado fora da PR de curadoria**: `canon_ativo` engole
  "Insulina Humana Regular 100 UI/ml" com sufixo de concentração órfão
  (mesma peça do #220) → `TICKET-CANON-CONCENTRACAO-SLASH.md`, `core`.
  ✔️ **FECHADO 31/08 — #239** (`b57b6a2`, squash — RATIFICADA pelo
  arquiteto + martelo do Fabiano). `_DOSE_RE` ganha sufixo de
  concentração opcional (com/sem número); "200/6 mcg" (dois números,
  sem dose isolada antes) declarado fora de escopo com teste do
  comportamento atual. Invariante: zero-diff 130/130 canônicos
  (`decisao_semaforo.csv` + `posologia_sugerida.csv`) antes×depois;
  #220 intacto. Loop fechado na própria guarda que achou o gap
  (`test_semaforo_flip_e11_j45.py`, novo teste via `avaliar_semaforo`
  real). 620 unit tests verdes.
- ✅ **Abertura pública (conceito) — ENTREGUE 30/08, FLIPADA 30/08.**
  `conceitos-landing/`: duas lentes completas (domínio pelo arquiteto,
  engenharia pelo engenheiro — ambos os pareceres aplicados 1:1; relógio único
  implementado com `chegadas` DERIVADA da tabela `quadros`; contraste 4.96:1;
  320px renderizado de verdade). Errata do docstring de `publico.py:19`
  lavrada pelo arquiteto (item que ficou com a casa). **Decisão do Fabiano
  concretizada**: opção (a) — abertura em `/`, fachada de serviço movida
  inteira para `/entrar.html`. Fecho completo (flip #230 + lente real #231)
  registrado junto do G3, acima.
- ✅ **Despacho Entrar — ENTREGUE e FECHADO 31/08** — ✔️ **#241**
  (`f95948b`, squash — RATIFICADA pelo arquiteto ["as seis lentes
  fecharam com verificação própria"] + martelo do Fabiano). Conceito
  validado (`conceitos-landing/entrar.html`) virou o `entrar.html` de
  produção: "esta estação está em obras", mini-trilho (Vitrine no ar ·
  Lista de espera · Plataforma), formulário nome+email que monta
  `mailto:` para `contato@picsaude.com.br` — nada server-side, por
  desenho. O `entrar.html` anterior (seletor de personas + lente real +
  estado da instância) mudou de endereço INTEIRO para `demo.html`, sem
  perda de nada. Repoint dos cinco "← Portal" das estações + `index.html`
  ganhou o link discreto "Lista de espera" no rodapé. Opcional aprovado:
  "Vitrine no ar" virou link real para `demo.html`. Os 9 arquivos de
  teste que assumiam "entrar.html = portal" migraram para "demo.html =
  portal"; `test_entrar_em_obras.py` novo (6 testes) — **achado técnico
  registrado no módulo**: `location.href` é *unforgeable* no Chromium
  (nem redefinir `window.location` nem sobrescrever
  `Location.prototype.href` intercepta a atribuição — testado
  empiricamente), prova por duas pernas (runtime + inspeção de fonte).
  620 unit + 220 browser tests verdes. **Próxima: Lente da abertura
  (foto exata, `module`)**, em cima desta — as duas tocam `index.html`.
- ✅ **Lente da abertura — foto exata — ENTREGUE e FECHADO 01/09** — ✔️
  **#243** (`176074c`, squash — merge direto). O cartão real de
  `lente.js::_cartaoPublico`/`_cartaoCirculacao` reescrito para as
  QUATRO linhas do exemplo estático: Protocolo (mascarado — seis,
  reticências, quatro), Tipo de objeto, Estado cru + frase humana, e a
  linha fixa "Dados clínicos: não exibidos. Visão de auditoria." em
  todo resultado. Dicionário de frases (`LENTE_FRASES`/
  `LENTE_FRASES_CIRCULACAO`) nasce dos contratos — cada chave conferida
  linha a linha contra `ESTADOS_TERMINAIS_*` do `states*.py`
  correspondente; estado sem entrada aparece cru, sozinho (`assinado`
  do atestado e `registrada` da contrarreferência são exemplos
  deliberados de SEM frase — não são terminais). Sete espécies de
  objeto cobertas (6 tipos públicos + circulação diagnóstica). Achado
  ao rodar a suíte: 4 asserções antigas checavam o protocolo COMPLETO
  (agora mascarado por desenho) — migradas. Teste novo, ponta a ponta:
  emite → dispensa de verdade (`dispensada`, TERMINAL) → consulta na
  abertura → "Dispensada. Jornada concluída." + a linha de
  neutralidade, ambas literais. 620 unit + 221 browser tests verdes.
- ✅ **Lista de espera direta — ENTREGUE e FECHADO 02/09** — ✔️ **#247**
  (`9ca2b5d`, squash — RATIFICADA pelo arquiteto ["as seis invariantes
  verificadas com prova própria"] + martelo do Fabiano). `POST
  /lista-espera` (público, sem auth) substitui o mailto-como-mecanismo
  em `entrar.html` (que vira fallback visível, não mais o caminho
  principal). Base isolada POR CONSTRUÇÃO, não por exceção no script de
  reset: schema próprio `lista_espera` em PostgreSQL (nunca `public` —
  fora do `DROP SCHEMA CASCADE` do reset diário), arquivo próprio em
  SQLite. **Achado real ao rodar o reset de verdade**: `alembic_version`
  mora no schema dropado — a migração reaplicava contra uma tabela que
  SOBREVIVEU e colidia; corrigida para idempotente (guard
  `_table_exists`, disciplina de `2a36dba2e33f`). Prova de ponta a
  ponta: `test_lista_espera_sobrevive_ao_reset` — dois resets seguidos
  (o cron roda todo dia), a inscrição sobrevive às duas. Defesas
  mínimas: validação Pydantic, honeypot (campo fora da tela por
  posicionamento — não `display:none`, sinal que bots avançados
  reconhecem e pulam — preenchido finge sucesso sem gravar, o robô
  nunca sabe que foi pego), rate limit por IP (reuso de
  `rate_limit.py`), caps de volume total. Sem GET público — enumeração
  é vazamento. Copy antiga morta ("nada é enviado sem que ela veja e
  confirme"); linha de consentimento nova no lugar. 635 unit + 673
  integração + 224 browser = 1.532 no gate.
  **Conferência pendente do arquiteto**: ciclo completo com o relógio
  do Render — inscrição de teste hoje, reset das 04:00, a inscrição
  ainda lá às 04:01. Leitura manual (Render), sem GET público por
  desenho.
- ✅ **Link do código-fonte na fachada — ENTREGUE e FECHADO 02/09** —
  ✔️ **#251** (`a2158ab`, squash). "Código-fonte (GitHub)" →
  github.com/Tonaco-13/PicSaude em `index.html` (coluna Plataforma do
  rodapé) e `entrar.html` (linha de contato) — `target="_blank"` +
  `rel="noopener noreferrer"`, microcopy "Código aberto · AGPL-3.0".
  Vermelho-antes-do-verde confirmado: é o ÚNICO alvo `http(s)://`
  externo em cada página (sabotagem com um segundo link externo pegou
  o teste). 643 unit + 228 browser tests verdes.
- ✅ **FAQ da abertura — ENTREGUE e FECHADO 04/09** — ✔️ **#253**
  (`9fd5a4d`, squash; ratificada pela auditoria do arquiteto, martelo
  do Fabiano). Seção "Perguntas de quem acabou de chegar" em
  `index.html`, logo após Princípios: 9 entradas em
  `<details>`/`<summary>`, accordion **nativo**, âncora `#faq`.
  **O primeiro ticket nascido do público** — pergunta de amiga médica,
  resposta na primeira porta, sem jargão no caminho de volta.
  Copy do arquiteto **9/9 verbatim** (comparação palavra por palavra
  contra o texto canônico, na entrega e na auditoria; zero travessões,
  zero aspas curvas). Só formatação: quebra em dois parágrafos nas
  respostas 1, 3 e 7, onde o texto vira de assunto — ratificada.
  **Sem JS provado por comportamento**, não por leitura de código: um
  contexto com `java_script_enabled=False` clica no `<summary>` e o
  `<details>` fica `[open]` com a resposta visível. Teste irmão reprova
  se algum `<script>` da página passar a mencionar a FAQ — se o
  accordion nativo virar um de JavaScript, o gate acusa.
  Link **"Perguntas"** no rodapé (coluna Plataforma, junto de #251) —
  a sonda achou **zero** links apontando para `#faq`, âncora sem porta;
  ratificado com convicção como defeito corrigido, não enfeite.
  **Achado registrado como exemplo:** o teste da âncora falhou primeiro,
  e o errado era o TESTE, não o produto. `scroll-behavior: smooth` sobre
  ~5.700px leva mais de um segundo, e `networkidle` dispara com a
  rolagem em voo (medida intermediária: `top=2314` numa janela de 720px;
  assentada: `top=100`, o `scroll-margin-top`, contra topbar sticky de
  87px). Sondar antes de "consertar" evitou mexer em código correto. O
  teste agora espera a condição final e, na mesma espera, guarda o
  invariante visual.
  6 testes novos; suíte de navegador completa 234 verdes (rodada
  inteira porque `index.html` é página compartilhada) + 160 guardas
  estáticas de frontend; CI `gates` + `smokes` verdes.
  **Melhoria de canal em vigor desta entrega em diante:** copy travada
  **viaja no repo**. Texto travado pelo arquiteto vem acompanhado de um
  doc de despacho em `docs/tickets/` com a copy na íntegra. O chat
  perdeu o texto uma vez (a entrega parou pedindo a copy de volta); o
  arquivo não perde.
- ✅ **Atribuição institucional — ENTREGUE e FECHADO 04/09** — ✔️ **#255**
  (`953709f`, squash; ratificada com dois acréscimos de uma linha).
  **A fachada fala pela instituição; o documento fala pela pessoa.**
  A linha "Responsável técnico: Dr. Fabiano Tonaco Borges." sai do rodapé
  das DUAS fachadas (`index.html` e `demo.html`) e dá lugar à linha
  institucional, que aponta para a certidão do projeto de extensão
  **PJ324-2026** no GitHub (`target="_blank"` + `rel="noopener
  noreferrer"`, paridade com o link do repositório). A responsabilidade
  pessoal não sumiu: mudou para onde é exigível e verificável — o
  responsável na certidão, o titular no README, o assinante das curadorias
  em cada row (`validado_por`).
  Intactas por decisão explícita: a assinatura "PicSaúde. Feito para o
  SUS.", a dedicação `.footer-sign p.sub` (voz da casa, não nomeação) e a
  descrição `.footer-ded`.
  **README** ganha a linha de registro junto aos extensionistas: código
  PJ324-2026 + título oficial do SIGAA, **verbatim da certidão**, com link
  relativo. **FAQ**: a resposta "Quem faz?" recebe a emenda (só a primeira
  frase muda; sem link, porque o rodapé já leva à certidão).
  **Proveniência com PII fora do repo:** `docs/institucional/PJ324-2026.md`
  (certidão, pública) + `data/fontes-oficiais/ufpe/MANIFEST.md` (sha256).
  O PDF do SIGAA **não é versionado** — a página 4 lista nomes completos de
  dez participantes que não consentiram com republicação (régua do B1).
  Verificado, não presumido: o sha256 bate; um `.pdf` de mentira no caminho
  foi **recusado** pelo `git add` (deny-by-default `*` + allowlist no
  `.gitignore` de `data/fontes-oficiais/`, não o glob genérico); o
  `Dockerfile` copia `data/` por nome explícito, então o PDF também não
  chega à imagem.
  **Copy travada versionada** em
  `docs/tickets/DESPACHO-ATRIBUICAO-INSTITUCIONAL.md` — primeira aplicação
  da convenção de 04/09, que nasceu do FAQ (#253).
  Guardas: `test_atribuicao_institucional.py` (7 testes — linha verbatim +
  href + atributos nas duas fachadas, a pessoal SAIU, emenda do FAQ
  verbatim, régua de pontuação); `test_link_codigo_fonte_fachada.py` passa
  a declarar **dois alvos externos nomeados** no index (guarda a lista
  fechada, não o número um).
  **Achado registrado:** a suíte completa pegou
  `test_smokes.py::test_index_tem_contato_institucional`, que **exigia** o
  nome pessoal no rodapé — guarda da decisão ANTERIOR
  (TICKET-RODAPE-CONTATO), a mesma inversão que já ocorrera no guia,
  agora chegando à abertura. Vermelho que não era bug: era decisão
  superada, emendada registrando a inversão. Um grep dirigido não acharia
  — o teste não cita id nenhum, só a frase. Lição ampliada: **trocar texto
  visível de página compartilhada conta como mudança compartilhada.**
  241 browser + 160 guardas estáticas verdes; CI `gates` + `smokes` verdes.
- ✅ **Linha institucional nas ESTAÇÕES — ENTREGUE e FECHADO 04/09** —
  ✔️ **#258** (`49bbb44`, squash). Extensão do princípio do #255: a linha
  **deixa de ser só da fachada**. Prescritor, dispensador, cidadão e
  clínica passam a mostrar a mesma linha institucional — mesma copy
  travada, mesmo href da certidão PJ324-2026, mesmos `target="_blank"` +
  `rel="noopener noreferrer"`. **Quem opera a plataforma também vê de quem
  é a casa.**
  **A clínica era a única estação SEM RODAPÉ nenhum.** Ganhou um com a
  forma das outras três (aviso de licença + linha institucional), depois
  das telas e antes dos modais, que são sobreposições. A alternativa —
  rodapé só com a linha — deixaria a clínica como a única tela servida sem
  o aviso de AGPL, num projeto cuja licença é AGPL. Decisão declarada na
  PR, reversível em duas linhas.
  **Dívida declarada, não escondida:** a linha vive hoje em **SEIS cópias**
  (2 fachadas + 4 estações). **Não existe rodapé compartilhado** no
  repositório — `submodulos.js` não injeta rodapé e só duas telas o
  carregam —, então as cópias são inevitáveis sem construir um componente,
  obra maior que esta e não pedida. O que impede a divergência é a guarda:
  a copy travada mora em **UMA constante** e as seis telas são conferidas
  contra ela. Componente de rodapé é ticket próprio, se o arquiteto quiser.
  Guarda: `test_atribuicao_institucional.py` sobe de 7 para **15 testes**,
  com as quatro estações numa **tabela parametrizada** (não quatro cópias
  de teste — a linha é uma só e o que se prova em cada tela é idêntico):
  linha verbatim + href + atributos + existe rodapé onde ela possa morar.
  Conferido por script nas seis telas (exatamente UMA ocorrência verbatim
  em cada) e o rodapé novo da clínica conferido renderizado.
  249 browser + 160 guardas estáticas verdes; CI `gates` + `smokes` verdes.
- ✅ **I10 v2 estrito — MERGEADO 13/09** — ✔️ **#256** (`637e5e7`, squash).
  Sinal verde do Fabiano de 04/09 ("sinal verde I10 estrito") + **martelo
  verbal de 13/09, verbatim: "Merge e canetas autorizados"**, citado no corpo
  da PR antes do merge. Elenco fundador 61 → **17**, cada row com página da
  RENAME 2024; as 44 excomungadas viram 🟡 com causa; clortalidona fora da
  posologia. Casos de demo preservados (I10×dapagliflozina segue 🟡, o
  contraste com E11🟢 vive). Guarda: `test_semaforo_flip_i10_v2.py`, 7 testes.
- ✅ **G1 CARIMBO REGULATÓRIO ATIVO — ENTREGUE e FECHADO 13/09** —
  ✔️ **#260** (`a7cc4e2`, squash). **Fecha o AC5 do
  `DESENHO-TALAO-DIGITAL-SNCR.md` §1.1, pendente desde 28/08 por falta de
  fonte.** O PDF consolidado do Anvisa Legis chegou (Atualização nº 101 —
  RDC 1.036/2026, 57 p., sha256 conferido contra o MANIFEST) e destravou tudo
  que era mecânico.
  **A inversão semântica está de pé:** substância ausente deixou de silenciar
  e passou a AFIRMAR "não-controlado sob a versão V". Verificado ao vivo
  contra banco limpo, e o vermelho-antes-de-verde confirmado — sem carimbo, a
  mesma chamada volta ao silêncio. A inversão é gated by design e continua.
  Transcrição offline (`scripts/transcrever_portaria_344.py`, pypdf, padrão
  CID/SIGTAP/PCDT): **476 substâncias** nas nove listas prescritíveis + 21
  designações alternativas declaradas pela própria fonte. D1/D2, E e F1–F4
  ficam FORA do catálogo de prescrição — proscrito não é "controlado com
  receita", e marcá-lo como classe faria o semáforo sugerir que existe
  receituário para ele. O transcritor **recusa emitir** se a numeração 1..N
  de alguma lista quebrar.
  **Reconciliação (AC5): 17 conferem · 3 divergem · 0 ausentes**, todas
  migrando no upsert — tramadol B1→**A2** (muda o receituário: A2 é
  Notificação "A"), isotretinoína D1→**C2**, talidomida D1→**C3**.
  Antimicrobianos e GLP-1 não são da Portaria 344 e sobrevivem. Relatório em
  `RECONCILIACAO-ANEXO-I-2026-09-13.md` — relatadas, nunca silenciosas.
  **Dois achados sobre a fonte**, registrados como errata no MANIFEST: (a) a
  probe do courier "TALIDOMIDA (Lista A1)" está **errada** — talidomida
  aparece nas listas UMA vez, na **C3**, como `Ftalimidoglutarimida
  (talidomida)`; as ocorrências das p. 47-49 são anexos do Termo de
  Esclarecimento. (b) o consolidado **traz o código da lista** além do título
  formal, ao contrário do briefing — e o código é indispensável, porque **A3 e
  B1 compartilham o título** "LISTA DAS SUBSTÂNCIAS PSICOTRÓPICAS"; mapear por
  título teria colapsado as duas listas. Nas duas, o PDF foi o juiz.
  Empacotamento: Dockerfile copia o snapshot **por nome** e o seed **falha
  alto** se ele faltar — carimbo que some em silêncio faria "ausência de
  alerta" significar duas coisas diferentes sem aviso.
  Guarda: `tests/unit/test_anexo_i_transcrito.py` (9 testes). O #218 guardava
  a MECÂNICA com snapshot sintético; o que faltava era guarda sobre **o
  dado** — contagens congeladas, ligadura tipográfica, cláusula de ADENDO
  capturada como substância, e a prova de que toda divergência migra.
  **Achado do gate:** `tests/test_seed_catalogo_dcb.py` roda num passo próprio
  do workflow, FORA de `tests/unit` — duas guardas datavam de antes do carimbo
  e reprovaram. Corrigidas e melhoradas (a fonte do clonazepam passa a exigir
  a citação oficial com versão, não o slug `portaria_344`). Lição ampliada:
  **rodar `tests/unit` inteiro não é a varredura do gate.**
- ✅ **Canetas J44 (DPOC) + I50 (IC) — ENTREGUE e FECHADO 13/09** —
  ✔️ **#261** (`535a526`, squash). Autorização verbal do Fabiano, verbatim
  **"Merge e canetas autorizados"** (13/09), citada no corpo — mesmo
  precedente do sinal verde I10 (#256): a palavra do Fabiano é a assinatura.
  Executado dos rascunhos auto-checkados, que entram versionados com carimbo
  de execução. **21 rows** exaustivas com página: J44 (8, PCDT DPOC 2025 ∩
  RENAME) e I50 (13, PCDT IC 2024 Quadro 5 ∩ RENAME). Pontos de decisão do §4
  seguiram a recomendação do próprio rascunho: estrito puro — ausente da
  RENAME fica 🟡 com causa.
  **O núcleo cardiorrespiratório crônico da APS ficou completo:** I10 · E11 ·
  J45 · J44 · I50 · F32 · N39.0 — sete condições exaustivas.
  **Achado desta caneta, e é dívida declarada:** `carregar_posologias` indexa
  por PRINCÍPIO ATIVO, não por (ativo, CID) — `idx[ativo_k] = ...`. Nove rows
  colidiam com HAS, asma e DM2, e **a última do CSV venceria em silêncio**:
  carvedilol começa em 3,125 mg 2x/dia na IC, e sobrescrever a dose de
  hipertensão com a de insuficiência cardíaca é **erro clínico calado**. As
  nove foram retiradas; guarda nova faz a PRÓXIMA colisão falhar. Posologia
  específica para fármaco compartilhado só entra quando o índice chavear por
  (ativo, CID) — **mudança `module`, ticket próprio se o arquiteto quiser.**
  Guarda: `test_semaforo_flip_j44_i50.py` (14 testes), incluindo
  não-contaminação entre protocolos. `test_semaforo_flip_i10_v2::
  test_nenhuma_outra_condicao_touch` foi de cinco para sete CIDs — o literal
  é proposital, e cada caneta o atualiza como ato declarado.
- 🟡 **RASCUNHO F41 (transtornos ansiosos) — LAVRADO 13/09, SEM FLIP** —
  ✔️ **#262** (`237e295`, squash, só documentação). Aguarda assinatura futura
  do Fabiano; **nenhuma linha de dado curado foi tocada**.
  **Duas premissas do despacho não se sustentaram, e o fato está registrado:**
  (a) **não existe PCDT da CONITEC para ansiedade** — varredura dos 242 PDFs
  do corpus: há esquizoafetivo, bipolar I e TDAH, mais nada. O padrão
  aplicável é o do **F32** (diretriz + RENAME), não o do J44/I50; (b) a
  levantura é dupla por desenho, mas **só um lado é possível hoje**: nenhuma
  diretriz de ansiedade está estagiada (o guia Fiocruz é de depressão —
  "ansiedade" aparece 1 vez em 40 páginas).
  Lado RENAME completo e verificável. **Achado: duas das cinco seeds citam
  RENAME que não as contém** — sertralina e escitalopram, NENHUMA página em
  254. É o mesmo defeito que o F32 excomungou em 02/09, sobrevivendo em outra
  condição. **Não propõe elenco**: meia fonte é o "close enough" que a casa
  recusa, e em saúde mental, com benzodiazepínico e risco de dependência, o
  erro não é cosmético. Quatro pontos de decisão no §4 do documento.
  **↳ SUPERADO PELA v2 (#264) no mesmo dia** — a premissa (b) caiu: o
  arquiteto caçou e estagiou as duas diretrizes horas depois. A premissa (a)
  (não existe PCDT de ansiedade) **continua valendo**.
- ✅ **RASCUNHO F41 v2 — LEVANTURA DUAL** — ✔️ **#264** (`4ee5d65`, squash, só
  documentação). Era a levantura **sem flip**, para a caneta. **A caneta veio
  no mesmo dia e o flip está FECHADO — ver entrada seguinte (#266).**
  Martelo que destravou, verbatim: *"Concordo com os três: segunda fonte na
  ordem SBP/AMB → NICE → mhGAP, citações falsas dobradas no flip, escopo F41
  puro. Caça a diretriz."* Fontes estagiadas pelo arquiteto e **sha256
  conferido contra os MANIFESTs antes da leitura**: AMB/CFM 2008
  (`2eb7d0df…`, 15 p.) + ABP/TAG 2024 (`20e9d955…`, 5 p.), somadas à
  RENAME 2024 (254 p.).
  **Escopo F41 puro, e o recorte é mecânico:** a AMB organiza por transtorno
  e o algoritmo da p. 9 tem uma linha para cada. Dentro: F41.0 pânico e
  F41.1 TAG. Fora: F40.1 ansiedade social, F42 TOC.
  **Elenco estrito proposto: DUAS substâncias** — clonazepam (pânico 3ª
  linha, AMB p. 6/9; RENAME p. 94/130) e clomipramina (pânico 2ª linha, AMB
  p. 5/9; RENAME p. 95/130).
  **O elenco é pequeno e isso é o achado:** das 9 substâncias que as
  diretrizes recomendam para pânico e TAG, **SETE não constam da RENAME
  2024** — inclusive **todas as de primeira linha** (sertralina, paroxetina,
  escitalopram, venlafaxina). Sobra no SUS um benzodiazepínico de 3ª linha e
  um tricíclico de 2ª. Marcar como 🟡 honesto é o serviço que o semáforo
  presta: o prescritor de APS vê que a 1ª linha do livro não está na
  prateleira dele.
  **Três pontos de decisão, DOIS deles contrariando premissas do despacho** —
  por isso subiram em vez de serem resolvidos pelo engenheiro (regra 5 do
  próprio despacho):
  1. **Clomipramina** — o despacho mandou tirar citando achado do engenheiro,
     e o achado estava **incompleto**: a AMB a recomenda para **transtorno de
     pânico** (F41.0, dentro do escopo), em seção própria e no algoritmo, com
     **dose distinta da do TOC** (100-150 contra 300 mg/dia) — indicações
     diferentes, não a mesma citação contada duas vezes. Consta da RENAME;
     pelo estrito é 🟢.
  2. **Fluoxetina** — seed vigente que o algoritmo só sustenta sob **TOC**.
     Consta da RENAME, então não é indisponibilidade: é indicação fora do
     escopo. Seria uma **terceira excomunhão**.
  3. **Diazepam** — seed vigente, na RENAME, mas **nenhuma das duas diretrizes
     o nomeia** (a TAG diz só "BZD: prazos curtos"). Ler classe genérica como
     endosso nominal é o "close enough" que o despacho proibiu.
  **Ressalva de fonte registrada:** a ABP/TAG 2024 **não é a diretriz da ABP**
  — pelo próprio texto é uma revisão sistemática *sobre* ela (Archives of
  Health, citando "ABP, 2020"). Usada só para corroborar, nunca como
  sustentação única. A AMB 2008 é a fonte forte, e tem 17 anos. NICE e mhGAP
  não foram caçados (a ordem do martelo os põe depois da AMB).
  §6 do documento traz a receita do flip pronta para quando vier o "concordo
  com o elenco": versão `semaforo_f41_exaustiva_v1_2026-09`, rows com página
  nas três obras, excomunhões dobradas no mesmo ato, guarda no padrão
  `test_semaforo_flip_*`.
- ✅ **CANETA F41 — FLIP EXAUSTIVO, ENTREGUE e FECHADO 13/09** — ✔️ **#266**
  (`63a3539`, squash). Caneta do Fabiano, verbatim: *"Concordo com o elenco:
  clonazepam e clomipramina 🟢. Fluoxetina e diazepam saem como 🟡 com causa
  (TOC fora de escopo; sem citação nominal). Vira flip —
  semaforo_f41_exaustiva_v1_2026-09."* Ratificada pelo arquiteto com
  verificação própria da branch (2 rows, ausências, conjunto de oito).
  F41 vai de **5 rows não-exaustivas para 2 exaustivas**, cada uma com página
  nas DUAS obras: clonazepam (AMB 2008 pânico 3ª linha, p. 6/9 + RENAME
  p. 94/130) e clomipramina (AMB 2008 pânico 2ª linha, p. 5/9 + RENAME
  p. 95/130).
  **O elenco de dois é o ACHADO, não lacuna da varredura:** das 9 substâncias
  que as diretrizes recomendam para pânico (F41.0) e TAG (F41.1), **SETE não
  constam da RENAME 2024** — inclusive **todas as de primeira linha**. Sobra
  no SUS um benzodiazepínico de 3ª linha e um tricíclico de 2ª. **O 🟡 é o
  serviço, não o defeito:** o prescritor de APS vê que a primeira linha do
  livro não está na prateleira dele.
  **Dois registros de mecanismo que o arquiteto pediu para guardar:**
  1. **"Sair como 🟡" é literalmente sair do CSV.** Com `exaustivo=true`, o
     portão da exaustividade gera `ausente_lista_exaustiva` sozinho — não há
     row marcada de amarelo. **Zero dívida de manutenção nos amarelos**: a
     lista de excluídos não existe para desatualizar.
  2. **Guarda que sabe se aposentar.** `test_primeira_linha_das_diretrizes_
     fica_amarela_por_ausencia_no_sus` **falha no dia em que a RENAME incluir
     sertralina** — um teste que documenta o mundo como é e obriga a
     revisitar quando o mundo melhorar.
  Os dois pontos de decisão que contrariavam premissas do despacho foram
  resolvidos pelo assinante **com a fonte**: clomipramina entra pelo pânico
  (dose 100-150 mg/dia, distinta da do TOC) e fluoxetina sai pelo TOC.
  **Conjunto exaustivo agora com OITO condições** — I10 · E11 · J45 · F32 ·
  N39.0 · J44 · I50 · F41. Com F32 + F41, a **dupla de saúde mental da APS**
  fica completa.
  **Posologia ficou FORA do flip por desenho:** o assinante nomeou a versão do
  semáforo, e só. As doses já estão levantadas (AMB algoritmo p. 9: clonazepam
  2-4 mg, clomipramina 100-150 mg) e entram na fila seguinte, junto com as
  **9 exiladas do I50/J44**, na mesma PR do índice por `(ativo, CID)`.
  Guarda: `test_semaforo_flip_f41.py` (10 testes).
  `test_semaforo_flip_i10_v2::test_nenhuma_outra_condicao_touch` foi de sete
  para OITO. 723 verdes no conjunto que o gate roda.
- ✅ **Higiene da `main` local — FEITA 13/09 pelo arquiteto.** Estava 7
  commits atrás com zero exclusivos (fast-forward limpo, não divergência de
  histórias). O engenheiro não conseguia executar — `git` recusa atualizar
  branch checada em outro worktree, e a sessão isolada é barrada de operar no
  checkout principal. Resolvido com `git pull --ff-only`; `main` = `d320ae4`
  no ato, verificada.

### Fila corrente (martelo 13/09)

~~**F41**~~ ✅ **fechado 13/09 (#266)** →
~~**posologia-por-condição**~~ ✅ **fechado 22/09 (#269, `d2f3803`)** →
~~**Receita Viva**~~ ✅ **fechado 22/09 (#268 `45a7dae` + #270 `b18b176`)**.

**A fila corrente de 13/09 está vazia.** Os três itens que ela nomeava
pousaram; o que cada um entregou, por ordem:

- **posologia-por-condição** (#269, `d2f3803`) — `carregar_posologias` passou a
  chavear por `(ativo, CID)`. As 9 rows exiladas de J44/I50 voltaram **8**, e as
  doses de F41 (clonazepam 2-4 mg, clomipramina 100-150 mg) entraram como rows
  novas. A guarda fail-loud de 13/09 foi **invertida**, não apagada: de "colisão
  é proibida" para "colisão não sobrescreve ninguém".
- **Receita Viva** (#268, `45a7dae`) — a folha ao lado da pena: uma função
  geradora, dois alvos, W ≡ Y com guarda que morde (sabotar um alvo reprova).
- **Receita Viva 1.1** (#270, `b18b176`) — o polimento visual, com valor medido
  em cada item (lacuna de 2,56:1 → 4,13:1, folha com 51% do palco).

> **Fica em aberto, e é do Fabiano — a nona row do J44.**
> `fumarato de formoterol + budesonida` NÃO voltou ao CSV de posologia. Fui às
> duas fontes: o **PCDT DPOC 2025** lista a associação (p. 19) mas não traz
> esquema de administração para LABA+ICS no Quadro 6; o **GOLD 2025** (edição
> que o próprio PCDT cita como referência 2, estagiada em
> `data/fontes-oficiais/diretrizes/gold-2025-report.pdf`, sha256 `a1a47993…`)
> tem a linha `Formoterol/budesonide · MDI, DPI · 12 hours` e **nenhuma coluna
> de dose** — zero ocorrências de mcg/µg nas 215 páginas. O GOLD 2023 repete a
> estrutura. Sem dose na fonte, não se escreve row.
> **Três saídas**: (A) nenhuma row, como está — a guarda já impede a dose de
> ASMA de vazar para a DPOC; (B) row sem miligramas, declarando a costura
> (frequência do GOLD + apresentações do PCDT); (C) ← *recomendada* — estagiar o
> **PCDT DPOC 2021** (`Portaria Conjunta SCTIE/SAES/MS nº 19, de 22/11/2021`),
> versão em que LABA+ICS ainda era opção inicial e que deve trazer o esquema.
> Registrado aqui porque é exatamente o tipo de pendência que a lição das 5
> perdas mandou parar de deixar só na conversa.

> **Fecho da semana (13/09).** Começou com *"o carimbo não está acontecendo
> plenamente?"* e fecha com: **~500 substâncias classificadas na emissão**
> (G1, #260 — o carimbo inverte o princípio da cautela), **oito condições de
> elenco estrito** com página na fonte, e um semáforo que diz a verdade
> inclusive quando a verdade incomoda — *a primeira linha do livro não está
> na prateleira do SUS*.

> **Retomada pós-volume (24/09, arquiteto).** A queda da manhã comeu a PR do
> Atestado Vivo: o branch `eng024-atestado-vivo` (`570c8e9`) está poussado e
> sincronizado na origin, revisado e aprovado em conteúdo (guardas re-rodadas
> 19+18+18+21 verdes; selo = fato conferido em `atestados.py:440/540/548`;
> núcleo byte-idêntico; zero backend), mas **a PR nunca foi aberta e o CI nunca
> correu** — veredito **AGUARDANDO**. A nona row J44 (GO verbal de 23/09
> já lavrado) não pousou: nenhum PCDT DPOC estagiado, sem caneta. Intensivo:
> R3 lavrou D50+D57 mas perdeu a seção do manual; R4 morreu na janela morta
> (K21+E03 sem rascunho); R5 (sex 25, 09:01 BRT) auto-resgata e fecha.
> Detalhe completo no manual do intensivo, seção "Retomada pós-volume — 24/09".

> **Martelos 1-2-3 dados na sequência (24/09, Fabiano): "Vamos lá prosseguir
> com 1, 2 e 3."** Lavrado o `DESPACHO-ENG-025-RETOMADA.md` à engenharia:
> §A abrir a PR do branch `eng024-atestado-vivo` (zero código — só o gesto que
> a janela morta comeu) → §B nona row J44 com PCDT DPOC 2021 estagiado como
> adendo (o PDF é o juiz da data) + dose com página → §C caneta em lote da
> pilha de **14 rascunhos** no disco (A30 · D50 · D57 · E28 · E78 · F17 · G20
> · G30 · G40 · IST · L20 · L40 · M81 · R52 — os "16" do registro projetavam
> K21+E03, ainda sem rascunho, fora deste lote). Ordem serial A→B→C; merge
> continua sendo clique do Fabiano após RATIFICADO por PR.
