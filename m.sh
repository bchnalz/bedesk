#!/usr/bin/env bash
# Installs the BeDesk dashboard (live online status) and device collector
# on the VPS, HTTPS on port 443. Run on the same VPS as the BeDesk server.
#   curl -fsSL https://raw.githubusercontent.com/bchnalz/bedesk/main/bedesk/collector/setup-collector.sh | bash
# Prints an UPLOAD key and PIN (for the deploy script) and an ADMIN key
# (to view the list). Run again with --new-keys to replace the keys.
set -euo pipefail
DIR=/opt/bedesk-collector
RAW=https://raw.githubusercontent.com/bchnalz/bedesk/main/bedesk/collector
[ "$(id -u)" -eq 0 ] || { echo "Please run as root."; exit 1; }

if ! command -v python3 >/dev/null || ! command -v openssl >/dev/null; then
  if command -v dnf >/dev/null; then dnf install -y -q python3 openssl
  elif command -v yum >/dev/null; then yum install -y -q python3 openssl
  else apt-get update -qq && apt-get install -y -qq python3 openssl; fi
fi

mkdir -p "$DIR" && chmod 700 "$DIR"
curl -fsSL -o "$DIR/collector.py" "$RAW/collector.py"

if [ ! -f "$DIR/config.json" ] || [ "${1:-}" = "--new-keys" ]; then
  UP=$(openssl rand -hex 8); AD=$(openssl rand -hex 8)
  printf '{"upload_key": "%s", "admin_key": "%s", "port": 443}\n' "$UP" "$AD" > "$DIR/config.json"
fi
if [ ! -f "$DIR/cert.pem" ] || [ "${1:-}" = "--new-keys" ]; then
  openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj "/CN=bedesk-collector" \
    -keyout "$DIR/key.pem" -out "$DIR/cert.pem" 2>/dev/null
fi
chmod 600 "$DIR"/config.json "$DIR"/key.pem

cat > /etc/systemd/system/bedesk-collector.service <<UNIT
[Unit]
Description=BeDesk dashboard and device collector
After=network-online.target
Wants=network-online.target

[Service]
WorkingDirectory=$DIR
ExecStart=/usr/bin/env python3 $DIR/collector.py
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable bedesk-collector >/dev/null 2>&1
systemctl restart bedesk-collector

if command -v ufw >/dev/null && ufw status | grep -q "Status: active"; then ufw allow 443/tcp >/dev/null; fi
if command -v firewall-cmd >/dev/null && firewall-cmd --state >/dev/null 2>&1; then
  firewall-cmd -q --permanent --add-port=443/tcp && firewall-cmd -q --reload
fi
if command -v getenforce >/dev/null && [ "$(getenforce)" = "Enforcing" ]; then
  echo "Note: SELinux is enforcing; if the service fails, run: setenforce 0"
fi

sleep 2
UP=$(python3 -c "import json;print(json.load(open('$DIR/config.json'))['upload_key'])")
AD=$(python3 -c "import json;print(json.load(open('$DIR/config.json'))['admin_key'])")
PIN=$(openssl x509 -in "$DIR/cert.pem" -outform der | sha256sum | cut -c1-16)
IP=$(curl -fsS --max-time 10 https://api.ipify.org || echo SERVER_IP)
grp() { echo "$1" | sed 's/.\{4\}/& /g'; }
echo
echo "=============== BeDesk dashboard: $(systemctl is-active bedesk-collector) ==============="
echo "UPLOAD KEY : $(grp "$UP")"
echo "PIN        : $(grp "$PIN")"
echo "ADMIN KEY  : $(grp "$AD")"
echo "Dashboard  : https://$IP/?key=<ADMIN KEY tanpa spasi>"
echo "==============================================================="
echo "Kirim screenshot ini. Simpan ADMIN KEY hanya untuk Anda."
