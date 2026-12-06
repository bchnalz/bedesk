#!/usr/bin/env bash
# BeDesk server setup for a Linux VPS (Ubuntu, Debian, CentOS, Rocky, AlmaLinux).
# Run as root:   curl -fsSL <raw url of this file> | bash
#           or:  sudo bash setup-server-linux.sh
# Installs the RustDesk OSS server (hbbs + hbbr) to /opt/bedesk-server as two
# systemd services that start on boot, opens the firewall, and prints the key.
set -euo pipefail

VERSION="1.1.16"
DIR="/opt/bedesk-server"
ARCH="$(uname -m)"
case "$ARCH" in
  x86_64)  PKG="amd64" ;;
  aarch64) PKG="arm64v8" ;;
  *) echo "Unsupported CPU: $ARCH"; exit 1 ;;
esac
[ "$(id -u)" -eq 0 ] || { echo "Please run as root (sudo)."; exit 1; }

if command -v apt-get >/dev/null; then
  apt-get update -qq && apt-get install -y -qq unzip curl >/dev/null
elif command -v dnf >/dev/null; then
  dnf install -y -q unzip curl >/dev/null
elif command -v yum >/dev/null; then
  yum install -y -q unzip curl >/dev/null
fi
command -v unzip >/dev/null || { echo "Please install unzip first."; exit 1; }
mkdir -p "$DIR"
tmp="$(mktemp -d)"
echo "Downloading the server from the official RustDesk GitHub release..."
curl -fsSL -o "$tmp/server.zip" "https://github.com/rustdesk/rustdesk-server/releases/download/$VERSION/rustdesk-server-linux-$PKG.zip"
unzip -q -o "$tmp/server.zip" -d "$tmp"
install -m 755 "$tmp"/*/hbbs "$tmp"/*/hbbr "$DIR"/
rm -rf "$tmp"

for name in hbbs hbbr; do
cat > "/etc/systemd/system/bedesk-$name.service" <<UNIT
[Unit]
Description=BeDesk server ($name)
After=network-online.target
Wants=network-online.target

[Service]
WorkingDirectory=$DIR
ExecStart=$DIR/$name
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT
done
systemctl daemon-reload
systemctl enable --now bedesk-hbbr bedesk-hbbs
systemctl restart bedesk-hbbr bedesk-hbbs

if command -v ufw >/dev/null && ufw status | grep -q "Status: active"; then
  ufw allow 21115:21117/tcp >/dev/null
  ufw allow 21116/udp >/dev/null
fi
if command -v firewall-cmd >/dev/null && firewall-cmd --state >/dev/null 2>&1; then
  firewall-cmd -q --permanent --add-port=21115-21117/tcp
  firewall-cmd -q --permanent --add-port=21116/udp
  firewall-cmd -q --reload
fi

for i in $(seq 30); do [ -f "$DIR/id_ed25519.pub" ] && break; sleep 1; done
KEY="$(cat "$DIR/id_ed25519.pub")"
IP="$(curl -fsS --max-time 10 https://api.ipify.org || echo '(could not detect)')"
echo
echo "==================== BeDesk server is running ===================="
echo "KEY        : $KEY"
echo "Public IP  : $IP"
echo "Services   : hbbs $(systemctl is-active bedesk-hbbs), hbbr $(systemctl is-active bedesk-hbbr)"
echo "==================================================================="
echo "Also open TCP 21115-21117 and UDP 21116 in your VPS provider's"
echo "firewall / security group if it has one. Then send the KEY and IP back."
