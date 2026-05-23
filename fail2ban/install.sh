#!/usr/bin/env bash
#
# Install fail2ban + logrotate for the Traefik stack.
# Idempotent: safe to re-run.
#
# Requires: fail2ban already installed (apt install -y fail2ban),
#           sudo privileges,
#           Traefik stack running with JSON accessLog at TRAEFIK_LOGS_DIR.

set -euo pipefail

# --- detect paths ---------------------------------------------------------
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
REPO_ROOT=$(cd "$SCRIPT_DIR/.." && pwd)
TRAEFIK_LOGS_DIR=${TRAEFIK_LOGS_DIR:-"$REPO_ROOT/traefik/logs"}
LOG_USER=${LOG_USER:-$(stat -c '%U' "$TRAEFIK_LOGS_DIR")}
LOG_GROUP=${LOG_GROUP:-$(stat -c '%G' "$TRAEFIK_LOGS_DIR")}

# --- preflight ------------------------------------------------------------
if ! command -v fail2ban-client >/dev/null; then
    echo "ERROR: fail2ban not installed. Run: sudo apt install -y fail2ban" >&2
    exit 1
fi
if [ ! -d "$TRAEFIK_LOGS_DIR" ]; then
    echo "ERROR: $TRAEFIK_LOGS_DIR not found. Start Traefik first (docker compose up -d)." >&2
    exit 1
fi
if [ ! -f "$TRAEFIK_LOGS_DIR/access.log" ]; then
    echo "ERROR: $TRAEFIK_LOGS_DIR/access.log missing. Ensure traefik.yaml has accessLog.filePath set." >&2
    exit 1
fi

echo "==> Detected:"
echo "    logs dir: $TRAEFIK_LOGS_DIR"
echo "    owner:    $LOG_USER:$LOG_GROUP"

# --- symlink logs into /var/log/traefik/ ---------------------------------
# fail2ban systemd unit on Ubuntu/Debian has ProtectHome=true.
# Read /home/* paths inaccessible to fail2ban process. /var/log/ works.
echo "==> Symlinking logs into /var/log/traefik/"
sudo mkdir -p /var/log/traefik
sudo chmod 755 /var/log/traefik
sudo ln -snf "$TRAEFIK_LOGS_DIR/access.log"  /var/log/traefik/access.log
sudo ln -snf "$TRAEFIK_LOGS_DIR/traefik.log" /var/log/traefik/traefik.log

# --- install filter -------------------------------------------------------
echo "==> Installing fail2ban filter"
sudo install -m 0644 "$SCRIPT_DIR/filter.d/traefik-auth-json.conf" \
    /etc/fail2ban/filter.d/traefik-auth-json.conf

# --- install jail ---------------------------------------------------------
echo "==> Installing fail2ban jail"
sudo install -m 0644 "$SCRIPT_DIR/jail.d/traefik.conf" \
    /etc/fail2ban/jail.d/traefik.conf

# --- install logrotate ----------------------------------------------------
echo "==> Installing logrotate config"
sudo sed \
    -e "s#{{TRAEFIK_LOGS_DIR}}#$TRAEFIK_LOGS_DIR#g" \
    -e "s#{{LOG_USER}}#$LOG_USER#g" \
    -e "s#{{LOG_GROUP}}#$LOG_GROUP#g" \
    "$SCRIPT_DIR/logrotate.d/traefik" \
    | sudo tee /etc/logrotate.d/traefik >/dev/null

# --- validate + reload ----------------------------------------------------
echo "==> Validating fail2ban config"
sudo fail2ban-client -t

echo "==> Validating logrotate config"
sudo logrotate -d /etc/logrotate.d/traefik 2>&1 | tail -5

echo "==> Reloading fail2ban"
sudo systemctl reload fail2ban

echo
echo "==> Done. Check status:"
echo "    sudo fail2ban-client status traefik-auth"
echo "    sudo fail2ban-client status traefik-botsearch"
echo
echo "==> Whitelist your own IP in /etc/fail2ban/jail.local:"
echo "    [DEFAULT]"
echo "    ignoreip = 127.0.0.1/8 ::1 YOUR.IP.HERE"
