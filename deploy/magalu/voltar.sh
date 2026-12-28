#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# voltar.sh: volta a demo à versão anterior (ou a uma imagem escolhida).
#
#   sudo /opt/picsaude/repo/deploy/magalu/voltar.sh            # a anterior
#   sudo /opt/picsaude/repo/deploy/magalu/voltar.sh sha-abc1234
#
# Como a imagem antiga pode não reconhecer uma migração nova, o retorno é
# SEMPRE "imagem antiga + reset do schema public com ela". A demo volta ao
# estado de fábrica daquela versão. O schema lista_espera (dados reais) não é
# tocado, e o script confere isso antes e depois.
# ─────────────────────────────────────────────────────────────────────────────
PICSAUDE_SCRIPT=voltar
# shellcheck source=deploy/magalu/lib.sh
. "$(dirname "$(readlink -f "$0")")/lib.sh"

carregar_env
com_trava
exigir_env_aplicado || exit 1

atual="$(imagem_atual || true)"
if [ $# -ge 1 ]; then
  alvo="$(resolver_ref "$1")" || morrer "não consegui obter a imagem $1"
else
  alvo="$(imagem_anterior || true)"
  [ -n "$alvo" ] || morrer "não há versão anterior registrada em $PICSAUDE_ESTADO/anterior"
fi

log "atual: ${atual:-nenhuma}"
log "voltando para: $alvo (com reset da demo)"

if ! resetar_com_imagem "$alvo"; then
  morrer "o retorno para $alvo falhou. Veja docs/DEPLOY-MAGALU.md, seção 'Se o site cair'."
fi

gravar_estado "$alvo" "$atual"
log "no ar: $alvo  (a que estava, $atual, ficou como anterior)"
