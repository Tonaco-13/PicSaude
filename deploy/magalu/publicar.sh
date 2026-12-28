#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# publicar.sh: põe no ar uma nova versão da demo.
#
#   sudo /opt/picsaude/repo/deploy/magalu/publicar.sh sha-abc1234
#   sudo /opt/picsaude/repo/deploy/magalu/publicar.sh main
#
# Passos (o mesmo que a Render faz, mais o retorno automático):
#   1. baixa a imagem e fixa o digest (referência imutável);
#   2. roda `sh predeploy.sh` (migrações + seed) com a imagem NOVA;
#   3. troca o contêiner web;
#   4. confere /health e /health/db, por dentro e pela borda (Caddy).
# Se 2, 3 ou 4 falhar, VOLTA À VERSÃO ANTERIOR: imagem anterior + reset do
# schema public COM ELA (a imagem antiga pode não conhecer uma migração que a
# nova acabou de aplicar). O schema lista_espera não é tocado em nenhum caso.
# ─────────────────────────────────────────────────────────────────────────────
PICSAUDE_SCRIPT=publicar
# shellcheck source=deploy/magalu/lib.sh
. "$(dirname "$(readlink -f "$0")")/lib.sh"

[ $# -eq 1 ] || { echo "uso: $0 <tag|imagem>   (ex.: sha-abc1234)" >&2; exit 2; }

carregar_env
com_trava

# .env: ou é o mesmo que já funcionou (estado/env.ok), ou é a 1ª publicação.
# Na 1ª, o nome do .env tem de responder no DNS ANTES: a saúde é conferida
# pela borda HTTPS no primeiro endereço, e sem DNS não há certificado.
if [ -f "$PICSAUDE_ENV_OK" ]; then
  exigir_env_aplicado || exit 1
else
  conferir_base_url || morrer "PICSAUDE_BASE_URL inválida (ver log). Nada foi mudado."
  conferir_dns || morrer "o DNS do endereço do .env ainda não aponta para este servidor (ver log). Nada foi mudado. docs/DEPLOY-MAGALU.md, seção 'Virada do domínio'."
fi

nova="$(resolver_ref "$1")" || morrer "não consegui obter a imagem $1"
anterior="$(imagem_atual || true)"
log "nova: $nova"
log "atual (vira anterior se der certo): ${anterior:-nenhuma; primeira publicação}"

if [ "$nova" = "$anterior" ]; then
  log "essa imagem já está no ar; nada a fazer"
  exit 0
fi

# Banco e borda no ar (na primeira vez, cria tudo).
dc_img "$nova" up -d db caddy

antes="$(impressao_lista_espera)"
# "sem-tabela" só é aceitável se ainda não há versão publicada (1ª migração).
# "indisponivel" aborta sempre, antes do predeploy: nada foi mudado.
if [ -z "$anterior" ]; then primeira=sim; else primeira=nao; fi
exigir_lista_legivel "$antes" "$primeira" || exit 1

falha=""
log "predeploy (alembic upgrade head + seed_demo) com a imagem nova"
if ! dc_img "$nova" run --rm --no-TTY web sh predeploy.sh; then
  falha="predeploy"
fi

if [ -z "$falha" ]; then
  log "trocando o web"
  if ! dc_img "$nova" up -d --no-deps web; then
    falha="subir o web"
  elif ! PICSAUDE_IMAGE_REF="$nova" esperar_saude; then
    falha="saúde (/health ou /health/db)"
  fi
fi

if [ -n "$falha" ]; then
  log "FALHOU em: $falha"
  if [ -z "$anterior" ]; then
    morrer "primeira publicação falhou em '$falha' e não há versão anterior para voltar"
  fi
  log "voltando à versão anterior com reset: $anterior"
  if resetar_com_imagem "$anterior"; then
    alertar "publicação de $1 falhou em '$falha'. Voltei sozinho à versão anterior (com reset da demo). Site no ar."
  else
    alertar "publicação de $1 falhou em '$falha' E o retorno à versão anterior também falhou. Site possivelmente fora. Veja docs/DEPLOY-MAGALU.md, seção 'Se o site cair'."
  fi
  exit 1
fi

# A versão nova está no ar: o estado registra isso ANTES de qualquer outra
# conferência, para nunca dizer uma coisa e rodar outra.
gravar_estado "$nova" "$anterior"
guardar_env_ok
log "publicada: $nova"

depois="$(impressao_lista_espera)"
# O site ficou no ar durante o predeploy: alguém pode ter se inscrito.
# Por isso aqui a régua é "não diminui", não "idêntica".
conferir_lista_preservada "$antes" "$depois" nao-diminui || exit 1

# Limpeza: mantém só as imagens atual e anterior desta aplicação. Só para
# imagens de registro: com PICSAUDE_PULL=0 (imagens locais, CI) não se apaga
# nada, porque a imagem local pode ser a próxima a publicar.
[ "${PICSAUDE_PULL:-1}" != "0" ] || exit 0
manter="$(docker image inspect --format '{{.Id}}' "$nova" ${anterior:+"$anterior"} 2>/dev/null || true)"
for id in $(docker images --no-trunc --format '{{.ID}}' "$PICSAUDE_IMAGE" | sort -u); do
  grep -qx "$id" <<<"$manter" || docker rmi "$id" >/dev/null 2>&1 || true
done
