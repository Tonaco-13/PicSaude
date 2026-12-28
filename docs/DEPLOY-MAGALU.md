# Demo do PicSaúde na Magalu Cloud

Guia de operação da **demo pública** (`stg` + `DEMO_MODE`, dados fictícios)
hospedada na Magalu Cloud, com site e banco no Brasil. O piloto com pacientes é
outro ambiente, com outro desenho, e **não** usa este guia.

> **Atenção: o banco NÃO é descartável.** O schema `lista_espera` guarda nomes e
> e-mails **reais** (o formulário "em obras" de `entrar.html`). O reset diário,
> o retorno de versão e a recriação de contêineres **não tocam** nesse schema, e
> há teste automático provando isso. Mesmo assim:
>
> - **nunca** rode `docker compose down -v`;
> - **nunca** apague o volume `picsaude_pgdata`;
> - antes de qualquer cirurgia no banco, rode o backup (seção 8).

---

## Sumário

1. [Como a demo está montada](#1-como-a-demo-está-montada)
2. [Criar a máquina (Fase 2)](#2-criar-a-máquina-fase-2)
3. [Preparar o servidor](#3-preparar-o-servidor)
4. [Instalar a demo](#4-instalar-a-demo)
5. [Publicar uma versão](#5-publicar-uma-versão)
6. [Voltar à versão anterior](#6-voltar-à-versão-anterior)
7. [Reset diário](#7-reset-diário)
8. [Lista de espera: cópia, backup e restauração](#8-lista-de-espera-cópia-backup-e-restauração)
9. [Avisos: vigia local e vigia externo](#9-avisos-vigia-local-e-vigia-externo)
10. [SSH: IP de casa que muda](#10-ssh-ip-de-casa-que-muda)
11. [Firewall, IPv6 e Docker](#11-firewall-ipv6-e-docker)
12. [Se o site cair](#12-se-o-site-cair)
13. [Persona admin](#13-persona-admin)
14. [A conferir na Fase 2](#14-a-conferir-na-fase-2)
15. [Comandos úteis](#15-comandos-úteis)

---

## 1. Como a demo está montada

```
visitante ──HTTPS──▶ caddy (80/443) ──rede interna──▶ web (FastAPI) ──▶ db (PostgreSQL 18)
                      certificados                     sem porta          sem porta
                      automáticos                      na internet        na internet
```

| Peça | Onde está |
|---|---|
| `docker-compose.magalu.yml` | os três serviços, limites de memória, logs com rotação |
| `deploy/magalu/Caddyfile` | HTTPS, bloqueio de `/metrics`, `X-Forwarded-For` reescrito |
| `deploy/magalu/*.sh` | publicar, voltar, reset, vigia, backup, cópia da lista; `dc.sh` = `docker compose` da demo |
| `deploy/magalu/systemd/` | timers: backup 03:30, reset 04:00, vigia a cada 5 min |
| `/opt/picsaude/.env` (só no servidor, permissão 600) | segredos e configuração |
| `/opt/picsaude/estado/` | qual imagem está no ar (`atual`) e a anterior (`anterior`) |

A **imagem** é construída pelo GitHub Actions (workflow `magalu-imagem`) depois
de cada merge na `main` com o gate verde, e publicada em
`ghcr.io/tonaco-13/picsaude` com a etiqueta `sha-<7 primeiros caracteres do
commit>`. O GitHub **não** tem acesso ao servidor: quem põe a versão no ar é
você, rodando `publicar.sh` no servidor.

## 2. Criar a máquina (Fase 2)

Proposta: **Ubuntu 24.04 LTS · 1 vCPU · 2 GB de RAM · 20 GB de disco · região
Sudeste (`br-se1`) · IPv4 público**.

1. **Chave SSH, no MacBook Air** (a chave privada nunca sai dele):
   ```bash
   ssh-keygen -t ed25519 -C "picsaude-magalu-air" -f ~/.ssh/picsaude_magalu
   cat ~/.ssh/picsaude_magalu.pub     # isto (a PÚBLICA) vai para o painel
   ```
2. No painel da Magalu, crie a máquina com essa chave pública.
3. **Grupo de segurança** (o firewall da Magalu, que fica fora da máquina):
   entrada TCP 80, TCP 443, UDP 443 e TCP 22, em IPv4 e IPv6. Para o 22, veja a
   seção 10.
4. Anote o IP público. Teste: `ssh -i ~/.ssh/picsaude_magalu ubuntu@<IP>`.

## 3. Preparar o servidor

Uma vez só, logado como `ubuntu`:

```bash
curl -fsSLo preparar.sh https://raw.githubusercontent.com/Tonaco-13/PicSaude/main/deploy/magalu/preparar-servidor.sh
sudo bash preparar.sh
```

O script ajusta o fuso para Brasília e cria 2 GB de swap. Liga as atualizações
de segurança automáticas, que reiniciam a máquina às 05:30 quando precisam.
Instala o Docker oficial e fecha o SSH (só chave, sem root, sem senha). Liga o
firewall (ufw) em IPv4 e IPv6, o fail2ban, e instala o `age` e o `rclone`.

> Ele **confere antes** que o seu usuário tem chave SSH. Sem chave, para sem
> mexer no SSH. **Antes de fechar a sessão**, abra outra janela e confirme que
> `ssh ubuntu@<IP>` ainda entra.

## 4. Instalar a demo

```bash
curl -fsSLo instalar.sh https://raw.githubusercontent.com/Tonaco-13/PicSaude/main/deploy/magalu/instalar.sh
sudo bash instalar.sh
sudo nano /opt/picsaude/.env
```

O `instalar.sh` clona o repositório em `/opt/picsaude/repo` e cria o `.env` com
**segredos novos** (JWT, senha do banco, `instance_id`). Depois liga os timers.
No `.env`, preencha os itens marcados `[VOCÊ]`:

| Variável | O que pôr |
|---|---|
| `PICSAUDE_SITE_ADDRESS` | antes da virada: o endereço provisório (ver abaixo); depois: `"picsaude.com.br, www.picsaude.com.br"` |
| `PICSAUDE_BASE_URL` | o mesmo endereço, com `https://` (é o que vai nos QR Codes) |
| `PICSAUDE_DEMO_ADMIN` | `false` (já vem assim; ver seção 13) |
| `PICSAUDE_ALERTA_URL`, `PICSAUDE_PING_*` | ver seção 9 |
| `PICSAUDE_BACKUP_*`, `RCLONE_CONFIG_MGC_*` | ver seção 8 |

**Endereço provisório, sem mexer no site atual:** no Registro.br, crie **só**
um registro `A` novo, por exemplo `demo-magalu.picsaude.com.br → <IP da
Magalu>`. Isso não altera `picsaude.com.br`, `www`, `MX` nem `TXT`. O Caddy
obtém o certificado HTTPS sozinho assim que o nome responder.

Variáveis que a Render tem e que aqui são **fixas** no compose:
`PICSAUDE_ENV=stg`, `PICSAUDE_DEMO_MODE=true`, `PICSAUDE_JWT_TTL_MIN=480`,
`PICSAUDE_DECISAO_CLINICA=true`. A `DATABASE_URL` é montada pelo compose a
partir de `POSTGRES_PASSWORD`. A `PICSAUDE_BASE_URL` **não existe na Render**:
lá os QR Codes apontam para `http://127.0.0.1:8000`, o valor padrão. Aqui ela
é obrigatória.

**Imagem pública no GHCR.** Na primeira publicação, o GitHub pode criar o
pacote como privado. Abra *github.com/Tonaco-13 → Packages → picsaude →
Package settings → Change visibility → Public*. A imagem não tem segredos (o
workflow audita antes de publicar), e o repositório já é público. Sem isso, o
servidor precisaria de um token do GitHub, o que esta montagem evita.

## 5. Publicar uma versão

Depois do merge, espere o workflow **magalu-imagem** ficar verde (aba Actions).
O resumo dele mostra o comando exato. No servidor:

```bash
sudo /opt/picsaude/repo/deploy/magalu/publicar.sh sha-abc1234
```

O script:

1. baixa a imagem e fixa o digest;
2. roda `sh predeploy.sh` (migrações + seed) com a imagem nova;
3. troca o `web`;
4. confere `/health` e `/health/db` por dentro e pela borda HTTPS.

**Se qualquer passo falhar, ele volta sozinho à versão anterior** (ver seção 6)
e avisa você. Ele também confere que a lista de espera não perdeu nenhuma
linha.

Para atualizar os **scripts** (não a aplicação), puxe o repositório:
`sudo git -C /opt/picsaude/repo pull`.

## 6. Voltar à versão anterior

```bash
sudo /opt/picsaude/repo/deploy/magalu/voltar.sh              # a anterior
sudo /opt/picsaude/repo/deploy/magalu/voltar.sh sha-abc1234  # uma específica
```

A imagem antiga pode não reconhecer uma migração que a nova aplicou. Por isso
**voltar sempre é: imagem antiga + reset da demo com ela.** A demo volta ao
estado de fábrica daquela versão. A lista de espera não é tocada, e o script
confere isso antes e depois. O teste de CI faz exatamente isto com uma migração
no meio (A → B com migração → C quebrada → volta sozinho a B → volta à mão a A).

## 7. Reset diário

Todo dia às **04:00 de Brasília** (timer `picsaude-reset`):

1. para o `web`;
2. confere que `DATABASE_URL` não está vazia, que é PostgreSQL e que o schema a
   apagar é `public`. Se algo não bater, aborta;
3. roda `python3 scripts/reset_demo_db.py --sim-eu-quero` (com as guardas
   dele: nunca `prod`, exige `DEMO_MODE`, confere as sentinelas);
4. religa o `web`, confere a saúde e confere que a lista de espera saiu idêntica.

**Antes de mudar qualquer coisa**, publicar, reset e voltar leem a lista de
espera. A leitura dá um de três resultados, nunca confundidos:

| Resultado | O que significa | O que acontece |
|---|---|---|
| `N:hash` | lista lida (contagem + impressão digital, sem dado pessoal) | segue; no fim confere que a lista ficou igual (reset/voltar) ou não diminuiu (publicar) |
| `sem-tabela` | a consulta funcionou e a tabela **não existe** | só é aceito na **primeira publicação** (antes da 1ª migração). Com versão já publicada, **aborta sem mudar nada** e avisa |
| `indisponivel` | a consulta **não funcionou** (banco fora, lock, timeout) | **aborta sempre, sem mudar nada**, e avisa |

O CI testa os dois abortos: prende um lock na tabela e depois esconde a
tabela. Nos dois casos, confere que `publicar`, `reset` e `voltar` param sem
tocar no `web`, no estado, no alembic nem no schema `public`.

Falha → aviso para você. Rodar na mão: `sudo systemctl start picsaude-reset`.
Ver o resultado: `sudo journalctl -u picsaude-reset --since today`.

## 8. Lista de espera: cópia, backup e restauração

### 8.1 Cópia da Render para a Magalu (obrigatória: há pessoas reais)

São **duas cópias**: uma antes da virada do DNS e outra depois (para pegar quem
se inscreveu na Render enquanto o DNS propagava). A cópia **não duplica**: pode
rodar quantas vezes quiser. Ela compara pelo conteúdo (nome, e-mail, origem e
data), não pelo número da linha. Assim, inscrições novas dos dois lados nunca
se atropelam.

1. No painel da Render: *picsaude-db → Connect → External Database URL*. Copie.
2. No servidor da Magalu:
   ```bash
   sudo /opt/picsaude/repo/deploy/magalu/copiar-lista-espera.sh --simular
   sudo /opt/picsaude/repo/deploy/magalu/copiar-lista-espera.sh
   ```
   O script pede a URL **sem mostrar na tela**. Ela não fica no histórico, nem
   em log, nem em arquivo. A saída tem **só contagens**:
   ```
   [copia] origem: 3 inscrições
   [copia] destino antes : 0
   [copia] inseridas agora: 3
   [copia] destino depois: 3
   [copia] faltando no destino (tem de ser 0): 0
   [copia] só no destino (inscrições feitas direto na Magalu): 0
   ```
3. Confira que **`origem`** bate com a sua contagem (3 hoje) e que **`faltando`
   é 0**. Se faltar algo, o script desfaz tudo e sai com erro.
4. Depois da virada do DNS, rode o passo 2 de novo.

Se a Render recusar a conexão, libere o IP do servidor da Magalu em *Render →
picsaude-db → Access Control*.

### 8.2 Backup diário (03:30)

O timer `picsaude-backup` exporta **só** o schema `lista_espera` e o cifra com
a sua chave **pública** age. Depois envia o arquivo para o armazenamento de
objetos da Magalu (no Brasil, fora do servidor). O servidor não tem a chave
privada: quem o invadir não abre os backups.

**Configurar (uma vez):**

1. **Chave age.** Gere num lugar seguro (no Air: `brew install age`; ou no
   servidor, que já tem o `age`):
   ```bash
   age-keygen -o picsaude-backup.key
   ```
   O arquivo tem a chave **privada** (`AGE-SECRET-KEY-1…`) e, num comentário, a
   **pública** (`age1…`). Guarde a privada no seu gerenciador de senhas e
   **apague o arquivo** (`shred -u picsaude-backup.key`). Sem a privada, nenhum
   backup abre, nem para você.
2. **Bucket.** No painel da Magalu, *Object Storage*: crie um bucket (por
   exemplo `picsaude-backup-lista-espera`) e uma chave de acesso com o menor
   poder possível (de preferência só gravar nesse bucket). Se o painel oferecer
   regra de ciclo de vida, configure para apagar objetos com mais de 90 dias.
3. No `.env`: `PICSAUDE_BACKUP_AGE_RECIPIENT` (a pública), `PICSAUDE_BACKUP_DESTINO`,
   `RCLONE_CONFIG_MGC_ENDPOINT` (confirme no painel), `…_ACCESS_KEY_ID`,
   `…_SECRET_ACCESS_KEY`.
4. Teste: `sudo systemctl start picsaude-backup && sudo journalctl -u picsaude-backup -n 20`.

### 8.3 Restaurar

**Ensaio (recomendado uma vez por mês; não muda nada):**

```bash
sudo /opt/picsaude/repo/deploy/magalu/restaurar-lista-espera.sh --verificar
```

Ele baixa o backup mais recente e pede a chave privada (sem eco; ela fica só
na memória). Depois restaura num banco **temporário**, mostra "linhas no backup
· linhas no ar" e apaga o temporário.

**Restauração de verdade (se a lista se perder):**

```bash
sudo /opt/picsaude/repo/deploy/magalu/restaurar-lista-espera.sh --aplicar
```

A restauração mescla o backup na lista no ar, sem duplicar, pelo mesmo
mecanismo da cópia da Render. O CI ensaia isso com dados inventados: apaga a
lista inteira, restaura e confere que voltou idêntica.

## 9. Avisos: vigia local e vigia externo

**Local** (timer `picsaude-vigia`, a cada 5 minutos): confere o site pela borda
(`/health/db`), o disco (< 90%) e se há alguma porta aberta para fora além de
22/80/443. Avisa **ao cair e ao voltar**, não a cada 5 minutos. O reset e a
publicação também avisam quando falham.

**Externo (proposta):** se o servidor inteiro cair, o vigia local cai junto e
não avisa ninguém. Para isso, dois serviços gratuitos, que você escolhe:

| Para quê | Sugestão | Como liga |
|---|---|---|
| Receber os avisos no celular | [ntfy](https://ntfy.sh) (app no celular) | `PICSAUDE_ALERTA_URL=https://ntfy.sh/<nome-longo-e-aleatório>` |
| "O servidor parou de dar sinal" e "o reset/backup não rodou" | [healthchecks.io](https://healthchecks.io) | crie 3 checks (vigia: período 5 min, folga 15 min; reset: diário 04:00, folga 1 h; backup: diário 03:30, folga 1 h); cole as URLs em `PICSAUDE_PING_VIGIA_URL`, `…_RESET_URL`, `…_BACKUP_URL` |
| HTTPS válido visto de fora (certificado, DNS) | UptimeRobot ou similar | monitor HTTP em `https://picsaude.com.br/health` |

Os avisos **nunca** levam dado pessoal: só "site fora", "reset falhou" etc. No
ntfy, quem souber o nome do tópico lê os avisos; use um nome longo e aleatório.

## 10. SSH: IP de casa que muda

**Recomendação:**

- **No servidor (ufw):** porta 22 aberta para qualquer IP, com **limite de
  tentativas** (`ufw limit`), **só chave** (senha desligada), **sem root**, só
  o usuário `ubuntu`, e **fail2ban**. Força bruta não tem por onde entrar sem a
  chave, que nunca sai do Air.
- **No grupo de segurança da Magalu (opcional, camada extra):** restringir o 22
  ao seu IP de casa. **Se o IP mudar**, você corrige **pelo navegador**, no
  painel (*grupo de segurança → regra SSH → trocar o IP*), de qualquer lugar.
  Por isso a restrição por IP fica no painel e não no ufw: no ufw, um IP que
  muda só se corrige entrando na máquina, que é justamente o que você não
  conseguiria.

Para restringir também no ufw (não recomendado):
`sudo SSH_PERMITIR_DE="<seu-ip>/32" bash preparar.sh`.

**Recuperação se ficar trancado para fora:**

1. Painel → grupo de segurança → regra da porta 22 → origem `0.0.0.0/0` e `::/0`
   (temporariamente) → tente de novo.
2. Ainda sem acesso: use o console da máquina pelo painel, se a Magalu
   oferecer (confirmar na Fase 2). Entre e rode `sudo ufw status`,
   `sudo ufw allow 22/tcp`.
3. Perdeu a chave do Air: pelo painel, associe uma chave nova à máquina (se o
   painel permitir) ou crie uma máquina nova e refaça as seções 3 a 5. O banco
   **não** se perde junto só se houver backup da lista de espera (seção 8).
   A demo em si se reconstrói sozinha.

## 11. Firewall, IPv6 e Docker

- O ufw cobre IPv4 **e** IPv6 (`IPV6=yes`).
- **Docker contorna o ufw** nas portas que um contêiner publica. Defesas: (1)
  só o `caddy` publica portas (80, 443, 443/udp), e o teste de CI falha se outro
  serviço ganhar `ports:`; (2) o vigia avisa se aparecer porta inesperada; (3)
  o grupo de segurança da Magalu fica fora da máquina, e o Docker não o
  contorna.
- A rede interna tem IPv6 ligado. Assim, quem chega por IPv6 é encaminhado com
  o próprio IP, e não com o do gateway do Docker, o que juntaria todos num só
  balde de rate limit. A conferir na Fase 2 (seção 14).

## 12. Se o site cair

1. **Está tudo de pé?**
   ```bash
   sudo /opt/picsaude/repo/deploy/magalu/dc.sh ps
   ```
   (ou, mais curto: `sudo /opt/picsaude/repo/deploy/magalu/subir.sh`, que sobe
   o que faltar e confere a saúde.)
2. **Logs** (sem dados da lista de espera; a aplicação não loga a lista):
   `sudo docker logs --tail 100 picsaude-web-1`, idem `picsaude-db-1` e
   `picsaude-caddy-1`.
3. **Foi depois de publicar?** → `voltar.sh` (seção 6).
4. **Disco cheio?** `df -h /`. Limpe imagens velhas: `sudo docker image prune`
   (**nunca** `docker volume prune` nem `docker system prune --volumes`).
5. **Aviso "ABORTADO sem mudar nada"?** Publicar/reset/voltar se recusaram
   porque não conseguiram ler a lista de espera, ou porque a tabela sumiu. O
   site continua como estava. Confira o banco (`dc.sh ps`, `dc.sh logs db`).
   Se a tabela sumiu, restaure do backup (seção 8.3) antes de qualquer outra
   coisa.
6. **Banco com problema na demo?** → reset na mão:
   `sudo systemctl start picsaude-reset` (não toca a lista de espera).
7. **Servidor não responde nem ao SSH?** → painel da Magalu: reiniciar a
   máquina. Ao voltar, o `picsaude-subir.service` sobe tudo e o vigia confirma.
8. **Nada resolve?** A Render continua ligada por 2 ou 3 dias depois da virada:
   voltar os registros `A`/`CNAME` do site no Registro.br para a Render devolve
   a demo antiga enquanto se investiga. Antes de voltar o DNS, rode a cópia da
   lista **no sentido contrário** (peça ao Engenheiro; não é o caminho normal).

## 13. Persona admin

Na Render, `PICSAUDE_DEMO_ADMIN=true`. Com `true`, o seletor de papéis oferece
"admin" a **qualquer visitante, sem senha**. O que esse visitante passa a ter:

**Vê:**
- todos os objetos da demo de **todos** os visitantes do dia, sem filtro de
  dono: prescrições, atestados, pedidos de exame, laudos, encaminhamentos,
  contrarreferências, agendamentos, custódia, comprovantes, PDFs e QR Codes;
- a fila e o histórico de qualquer farmácia;
- `GET /eventos` sem `org_id`: o feed de eventos do ledger da instalação
  inteira;
- relatórios de dispensação (CSV/PDF);
- a lista de chaves de API e de prestadores/unidades cadastrados.

**Faz:**
- age em nome de qualquer papel nos fluxos (emitir, dispensar, estornar,
  devolver, assinar e liberar laudo, encaminhar, cancelar…);
- **cria usuários** (`/auth/registrar`), **chaves de API** institucionais
  (`/admin/api-keys`) e **prestadores/unidades**.

Tudo isso vive no schema `public` e **some no reset das 04:00**. O token de
admin vale 8 horas, mas não acha nada depois do reset.

**Lista de espera: não alcança.** Não existe rota de leitura da lista: o router
só tem `POST /lista-espera`, e `GET` devolve 405. O módulo
`app/domain/lista_espera.py` não é importado por nenhum outro router. O CI
confirma isso **na prática**: entra como admin e chama todas as rotas `GET` sem
parâmetro. Nenhuma devolve os nomes ou e-mails inventados que ele pôs na lista.

**O risco real** não é a lista de espera, é o **texto livre da própria demo**.
Se um visitante digitar dados de uma pessoa real numa prescrição de teste,
qualquer outro visitante "admin" consegue ler até as 04:00. Sem admin, o
mesmo vale dentro de cada persona compartilhada (todos os visitantes são a
mesma "Dra. Demo"), mas o admin junta tudo num lugar só (`/eventos`, filas,
relatórios).

**Decisão (Fabiano, 28/12):** na Magalu, `PICSAUDE_DEMO_ADMIN=false`. O
`.env` modelo já vem assim. Com `false`, o seletor de papéis não oferece
"admin" e `POST /demo/login` com `role: admin` devolve 403.

## 14. A conferir na Fase 2

- **IP real de visitantes IPv6:** abra o site por IPv6 (celular em 4G costuma
  usar) e confira que o rate limit separa visitantes. Se não separar, a saída é
  ajustar a rede do Docker; o site funciona igual.
- **Endpoint do Object Storage** da região escolhida (o modelo usa
  `https://br-se1.magaluobjects.com`): confirmar no painel.
- **Console da máquina pelo painel** (recuperação do SSH): confirmar se existe.
- **Render → Access Control** do banco, para a cópia da lista.

## 15. Comandos úteis

```bash
# docker compose da demo, já com o .env e a imagem atual (recusa -v)
sudo /opt/picsaude/repo/deploy/magalu/dc.sh ps
sudo /opt/picsaude/repo/deploy/magalu/dc.sh logs --tail 100 web

cat /opt/picsaude/estado/atual /opt/picsaude/estado/anterior   # o que está no ar
sudo tail /opt/picsaude/estado/historico                       # publicações
systemctl list-timers 'picsaude-*'                             # próximos reset/backup/vigia
sudo journalctl -u picsaude-reset -u picsaude-backup -u picsaude-vigia --since yesterday
sudo /opt/picsaude/repo/deploy/magalu/vigia.sh                 # checagem agora
```
