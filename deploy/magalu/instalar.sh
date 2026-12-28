#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# instalar.sh: instala a demo em /opt/picsaude (depois do preparar-servidor.sh).
#
#   curl -fsSLo instalar.sh https://raw.githubusercontent.com/Tonaco-13/PicSaude/main/deploy/magalu/instalar.sh
#   sudo bash instalar.sh            # ou: sudo bash instalar.sh <branch>
#
# 1. clona (ou atualiza) o repositório em /opt/picsaude/repo;
# 2. cria /opt/picsaude/.env a partir do modelo, com segredos NOVOS gerados
#    aqui (JWT, senha do banco, instance_id) e permissão 600;
# 3. instala os timers: reset (04:00), backup (03:30), vigia (5 em 5 min) e
#    o serviço que sobe a demo no boot.
# Não publica nada: depois de editar o .env, rode publicar.sh.
# ─────────────────────────────────────────────────────────────────────────────
set -Eeuo pipefail
[ "$(id -u)" -eq 0 ] || { echo "rode com sudo" >&2; exit 1; }

BRANCH="${1:-main}"
HOME_PS=/opt/picsaude
REPO="$HOME_PS/repo"
URL_REPO="${PICSAUDE_URL_REPO:-https://github.com/Tonaco-13/PicSaude.git}"

install -d -m 700 "$HOME_PS" "$HOME_PS/estado"

if [ -d "$REPO/.git" ]; then
  git -C "$REPO" fetch --quiet origin "$BRANCH"
  git -C "$REPO" checkout --quiet "$BRANCH"
  git -C "$REPO" reset --quiet --hard "origin/$BRANCH"
else
  git clone --quiet --branch "$BRANCH" "$URL_REPO" "$REPO"
fi
chmod +x "$REPO"/deploy/magalu/*.sh

ENV_FILE="$HOME_PS/.env"
if [ ! -f "$ENV_FILE" ]; then
  umask 077
  sed \
    -e "s|^PICSAUDE_JWT_SECRET=.*|PICSAUDE_JWT_SECRET=\"$(openssl rand -hex 32)\"|" \
    -e "s|^POSTGRES_PASSWORD=.*|POSTGRES_PASSWORD=\"$(openssl rand -hex 24)\"|" \
    -e "s|^PICSAUDE_INSTANCE_ID=.*|PICSAUDE_INSTANCE_ID=\"$(python3 -c 'import uuid; print(uuid.uuid4())')\"|" \
    "$REPO/deploy/magalu/env.exemplo" > "$ENV_FILE"
  chmod 600 "$ENV_FILE"
  echo "criado $ENV_FILE (segredos novos gerados)."
else
  echo "$ENV_FILE já existe; mantido como está."
fi

install -m 644 "$REPO"/deploy/magalu/systemd/*.service "$REPO"/deploy/magalu/systemd/*.timer /etc/systemd/system/
systemctl daemon-reload
systemctl enable picsaude-subir.service >/dev/null
systemctl enable --now picsaude-reset.timer picsaude-backup.timer picsaude-vigia.timer >/dev/null

echo
echo "Próximos passos (docs/DEPLOY-MAGALU.md):"
echo "  1. sudo nano $ENV_FILE    (endereço, avisos, backup)"
echo "  2. sudo $REPO/deploy/magalu/publicar.sh main"
systemctl list-timers 'picsaude-*' --no-pager
