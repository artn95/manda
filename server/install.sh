#!/usr/bin/env bash
# Installs the Мандавошка game relay as a system service on port 8787.
# Run as root (or with sudo):  curl -fsSL <this file's raw URL> | sudo bash
set -euo pipefail
PORT="${PORT:-8787}"
SRC="https://raw.githubusercontent.com/artn95/manda/claude/project-thread-tpxq48/server/relay.js"
DIR=/opt/mandavoshka

if [ "$(id -u)" != 0 ]; then echo "Запусти через sudo"; exit 1; fi

if ! command -v node >/dev/null 2>&1; then
  echo "== ставлю Node.js"
  if command -v apt-get >/dev/null; then apt-get update -qq && apt-get install -y -qq nodejs
  elif command -v dnf >/dev/null; then dnf install -y -q nodejs
  elif command -v yum >/dev/null; then yum install -y -q nodejs
  elif command -v apk >/dev/null; then apk add --quiet nodejs
  else echo "Не нашёл менеджер пакетов, поставь Node.js вручную"; exit 1; fi
fi
NODE="$(command -v node)"
echo "== Node: $($NODE -v)"

mkdir -p "$DIR"
curl -fsSL "$SRC" -o "$DIR/relay.js"
id mandavoshka >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin mandavoshka 2>/dev/null || true

cat > /etc/systemd/system/mandavoshka.service <<EOF
[Unit]
Description=Mandavoshka game relay
After=network.target

[Service]
Environment=PORT=$PORT
ExecStart=$NODE $DIR/relay.js
Restart=always
RestartSec=2
User=mandavoshka
NoNewPrivileges=true

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now mandavoshka
systemctl restart mandavoshka

# auto-update: every minute fetch the latest relay.js from the repo, restart only if it changed
curl -fsSL "${SRC%relay.js}update.sh" -o "$DIR/update.sh"; chmod 755 "$DIR/update.sh"
cat > /etc/systemd/system/mandavoshka-update.service <<EOF
[Unit]
Description=Update Mandavoshka game relay
[Service]
Type=oneshot
ExecStart=$DIR/update.sh
EOF
cat > /etc/systemd/system/mandavoshka-update.timer <<EOF
[Unit]
Description=Update Mandavoshka game relay every minute
[Timer]
OnBootSec=1min
OnUnitActiveSec=1min
[Install]
WantedBy=timers.target
EOF
systemctl daemon-reload
systemctl enable --now mandavoshka-update.timer

if command -v ufw >/dev/null && ufw status | grep -q active; then ufw allow "$PORT"/tcp >/dev/null; fi
if command -v firewall-cmd >/dev/null && firewall-cmd --state >/dev/null 2>&1; then
  firewall-cmd --permanent --add-port="$PORT"/tcp >/dev/null && firewall-cmd --reload >/dev/null; fi

sleep 1
if curl -fsS "http://127.0.0.1:$PORT/" >/dev/null; then
  IP="$(curl -fsS -4 https://api.ipify.org 2>/dev/null || hostname -I | awk '{print $1}')"
  echo
  echo "ГОТОВО. Сервер игры работает: ws://$IP:$PORT"
  echo "Проверка из браузера: http://$IP:$PORT"
  echo "Журнал: journalctl -u mandavoshka -f"
  echo "Автообновление включено: сервер сам берёт новую версию раз в минуту."
else
  echo "Сервис не ответил. Журнал: journalctl -u mandavoshka -n 50"; exit 1
fi
