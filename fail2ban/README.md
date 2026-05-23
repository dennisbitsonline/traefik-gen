# fail2ban for Traefik

Drop-in fail2ban + logrotate setup for the TraefikGen stack. Bans IPs that:

- Repeatedly fail HTTP basic-auth on proxied apps (`traefik-auth`, 5 hits / 10 min → 1h ban)
- Hammer 4xx URLs scanning for admin probes (`/.env`, `/phpinfo`, `/_profiler/*`, etc) (`traefik-botsearch`, 12 hits / 5 min → 24h ban)

Reads Traefik's JSON access log. Ships nftables ban backend (matches Debian/Ubuntu fail2ban default).

## Install

```bash
sudo apt install -y fail2ban
cd fail2ban/
./install.sh
```

The script:

1. Detects `TRAEFIK_LOGS_DIR` (defaults to `../traefik/logs/`)
2. Symlinks logs into `/var/log/traefik/` (required — fail2ban's systemd unit has `ProtectHome=true` and refuses `/home/`)
3. Installs filter, jail, and logrotate configs to `/etc/`
4. Validates + reloads fail2ban

Idempotent — re-run anytime after editing the jail/filter.

## Verify

```bash
sudo fail2ban-client status                    # should list traefik-auth + traefik-botsearch
sudo fail2ban-client status traefik-botsearch  # see live failure counters
sudo nft list table inet f2b-table             # see active bans (after first hit)
```

## Whitelist your own IP

Edit `/etc/fail2ban/jail.local`:

```ini
[DEFAULT]
ignoreip = 127.0.0.1/8 ::1 YOUR.IP.HERE/32
```

Then `sudo systemctl reload fail2ban`.

## Tuning

Edit `/etc/fail2ban/jail.d/traefik.conf`:

| Knob | Default | Meaning |
|------|--------|---------|
| `maxretry` | 5 / 12 | Hits before ban |
| `findtime` | 10m / 5m | Window the hits must fall within |
| `bantime` | 1h / 24h | How long the IP stays banned |
| `bantime.increment = true` | off | Exponential backoff on repeat offenders (add to `[DEFAULT]`) |

Reload after edits: `sudo systemctl reload fail2ban`.

## Caveats

- **Dashboard 401s aren't caught.** Traefik's `api@internal` router bypasses accessLog. Use a separate basic-auth middleware on a normal router if you want bans on dashboard scans.
- **Cloudflare-proxied traffic** logs the Cloudflare edge IP, not the real client. Either disable Cloudflare proxy (gray cloud) for the hosts you want bans on, or add a Traefik plugin / middleware that rewrites `ClientHost` from `CF-Connecting-IP` before access logging.
- **Log rotation** uses `copytruncate` because the Traefik container holds the file descriptor. No SIGHUP needed.

## What gets written

| Path | Source |
|------|--------|
| `/etc/fail2ban/filter.d/traefik-auth-json.conf` | this dir |
| `/etc/fail2ban/jail.d/traefik.conf` | this dir |
| `/etc/logrotate.d/traefik` | this dir (templated) |
| `/var/log/traefik/access.log` → `<repo>/traefik/logs/access.log` | symlink |
| `/var/log/traefik/traefik.log` → `<repo>/traefik/logs/traefik.log` | symlink |

## Uninstall

```bash
sudo rm /etc/fail2ban/filter.d/traefik-auth-json.conf
sudo rm /etc/fail2ban/jail.d/traefik.conf
sudo rm /etc/logrotate.d/traefik
sudo rm -r /var/log/traefik
sudo systemctl reload fail2ban
```
