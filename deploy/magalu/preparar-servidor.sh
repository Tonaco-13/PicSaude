#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# preparar-servidor.sh: prepara uma máquina Ubuntu 24.04 LTS nova da Magalu
# Cloud. Roda UMA vez, logado com o usuário padrão (ubuntu), via sudo:
#
#   sudo bash preparar-servidor.sh
#   sudo SSH_PERMITIR_DE="203.0.113.7/32 2001:db8::/48" bash preparar-servidor.sh
#
# O que faz:
#   1. fuso America/Sao_Paulo; swap de 2 GB (a máquina tem 2 GB de RAM);
#   2. atualizações de segurança automáticas (reinicia sozinho às 05:30 se
#      precisar; o vigia confirma a volta);
#   3. Docker oficial + plugin compose, com rotação de logs;
#   4. SSH só por chave, sem root, sem senha, só o usuário que rodou o script;
#   5. firewall (ufw), IPv4 e IPv6: 80/443 abertas; 22 com limite de
#      tentativas (ou só dos endereços em SSH_PERMITIR_DE);
#   6. fail2ban no SSH; age e rclone para o backup.
#
# Antes de desligar senha e root, CONFERE que o seu usuário tem chave SSH
# autorizada. Sem chave, para e não muda nada no SSH (não tranca você fora).
#
# SSH e IP de casa que muda: a recomendação (docs/DEPLOY-MAGALU.md, seção
# "SSH") é NÃO restringir por IP aqui no ufw, porque, se o IP mudar, só se
# corrige entrando na máquina. Restrinja, se quiser, no GRUPO DE SEGURANÇA do
# painel da Magalu, que se edita pelo navegador de qualquer lugar.
# ─────────────────────────────────────────────────────────────────────────────
set -Eeuo pipefail

[ "$(id -u)" -eq 0 ] || { echo "rode com sudo" >&2; exit 1; }
. /etc/os-release
[ "${ID:-}" = ubuntu ] || { echo "feito para Ubuntu (achei ${ID:-?})" >&2; exit 1; }

ADMIN_USER="${SUDO_USER:-ubuntu}"
ADMIN_HOME="$(getent passwd "$ADMIN_USER" | cut -d: -f6)"
log() { printf '\n== %s\n' "$*"; }

# ── 0. Trava contra se trancar para fora ────────────────────────────────────
if ! grep -qE '^(ssh-(ed25519|rsa)|ecdsa-sha2|sk-)' "$ADMIN_HOME/.ssh/authorized_keys" 2>/dev/null; then
  echo "PARANDO: $ADMIN_USER não tem chave em $ADMIN_HOME/.ssh/authorized_keys." >&2
  echo "Desligar a senha agora trancaria você para fora. Nada foi alterado." >&2
  exit 1
fi

# ── 1. Básico ───────────────────────────────────────────────────────────────
log "fuso horário e pacotes"
timedatectl set-timezone America/Sao_Paulo
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get -y -q upgrade
apt-get -y -q install ca-certificates curl gnupg git ufw fail2ban \
  unattended-upgrades apt-listchanges age rclone

if ! swapon --show | grep -q .; then
  log "swap de 2 GB"
  fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap /swapfile >/dev/null && swapon /swapfile
  grep -q '^/swapfile ' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
  echo 'vm.swappiness=10' > /etc/sysctl.d/90-picsaude-swap.conf && sysctl -q --system
fi

# ── 2. Atualizações de segurança automáticas ───────────────────────────────
log "atualizações automáticas"
cat > /etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
EOF
cat > /etc/apt/apt.conf.d/52picsaude-unattended <<'EOF'
// Reinicia sozinho quando uma atualização exigir (kernel, libc), às 05:30:
// depois do backup (03:30) e do reset (04:00). Os contêineres voltam pelo
// restart: unless-stopped + picsaude-subir.service; o vigia confirma.
Unattended-Upgrade::Automatic-Reboot "true";
Unattended-Upgrade::Automatic-Reboot-Time "05:30";
Unattended-Upgrade::Remove-Unused-Kernel-Packages "true";
Unattended-Upgrade::Remove-Unused-Dependencies "true";
EOF
systemctl enable --now unattended-upgrades >/dev/null

# ── 3. Docker (repositório oficial) ─────────────────────────────────────────
if ! command -v docker >/dev/null; then
  log "Docker"
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu ${VERSION_CODENAME} stable" \
    > /etc/apt/sources.list.d/docker.list
  apt-get update -q
  apt-get -y -q install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
fi
mkdir -p /etc/docker
cat > /etc/docker/daemon.json <<'EOF'
{
  "log-driver": "local",
  "log-opts": { "max-size": "10m", "max-file": "5" },
  "ip6tables": true
}
EOF
systemctl enable docker >/dev/null
systemctl restart docker
# O usuário NÃO entra no grupo docker (equivale a root); os scripts usam sudo.

# ── 4. SSH ──────────────────────────────────────────────────────────────────
log "SSH: só chave, sem root, só $ADMIN_USER"
# "00-" para vir antes do 50-cloud-init.conf: no sshd vale o PRIMEIRO valor lido.
cat > /etc/ssh/sshd_config.d/00-picsaude.conf <<EOF
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
AuthenticationMethods publickey
PermitEmptyPasswords no
MaxAuthTries 3
LoginGraceTime 30
X11Forwarding no
AllowUsers $ADMIN_USER
EOF
sshd -t
systemctl reload ssh

# ── 5. Firewall (IPv4 e IPv6) ───────────────────────────────────────────────
log "firewall"
sed -i 's/^IPV6=.*/IPV6=yes/' /etc/default/ufw
ufw --force reset >/dev/null
ufw default deny incoming
ufw default allow outgoing
if [ -n "${SSH_PERMITIR_DE:-}" ]; then
  for origem in $SSH_PERMITIR_DE; do ufw allow from "$origem" to any port 22 proto tcp; done
else
  ufw limit 22/tcp comment 'SSH com limite de tentativas'
fi
ufw allow 80/tcp  comment 'HTTP (Caddy: certificado + redireciona p/ HTTPS)'
ufw allow 443/tcp comment 'HTTPS'
ufw allow 443/udp comment 'HTTP/3'
ufw --force enable
# Docker e ufw: portas PUBLICADAS por contêiner passam por fora do ufw (o
# Docker insere regras próprias no iptables). Defesas: (a) só o caddy publica
# portas, e o teste de CI falha se outro serviço publicar; (b) o vigia avisa
# se aparecer porta inesperada; (c) o grupo de segurança da Magalu, que fica
# FORA da máquina e o Docker não contorna.

# ── 6. fail2ban ─────────────────────────────────────────────────────────────
cat > /etc/fail2ban/jail.d/picsaude.local <<'EOF'
[sshd]
enabled = true
backend = systemd
maxretry = 5
findtime = 10m
bantime = 1h
EOF
systemctl enable --now fail2ban >/dev/null
systemctl restart fail2ban

log "pronto. Confira:"
ufw status verbose
echo
echo "IMPORTANTE: ANTES de fechar esta sessão, abra OUTRA janela e confirme que"
echo "ainda entra com:  ssh $ADMIN_USER@<ip-do-servidor>"
