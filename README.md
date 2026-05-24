# TraefikGen 🚀

GitOps-ready scaffold for self-hosted Docker stacks behind Traefik v3. Cloudflare DNS-01 wildcard TLS, basic-auth dashboard, JSON access logs, Prometheus metrics, and an opinionated per-service folder layout.

> Layout, naming, and per-service checklist live in **[CONVENTION.md](./CONVENTION.md)**. Read it first.

---

## Prerequisites

- **Docker** + **Docker Compose v2.20+** (`include:` directive). `docker compose version` to check.
- **A domain** with DNS managed by **Cloudflare**.
- **Cloudflare API token** with `Zone:DNS:Edit` scope on the target zone.
- **DNS records** for your services point at the VPS IP. In Cloudflare they must be **DNS only** (gray cloud), NOT proxied — DNS-01 wildcard challenge needs unproxied records.
- Open ports **80 + 443** on the VPS firewall.

---

## Quick start (server / VPS)

Pick any path for your stack root — `~/stack`, `~/apps/homelab`, `/srv/docker`, etc. The repo is the stack.

```bash
# 1. clone (use whatever path you want)
git clone <your-repo-url> ~/stack
cd ~/stack

# 2. shared external network
docker network create traefik-net

# 3. global env (used by every service for interpolation)
cp .env.example .env       # set DOMAIN=yourdomain.tld

# 4. Traefik
cd traefik
cp .env.example .env       # DOMAIN + TRAEFIK_DASHBOARD_CREDENTIALS
cp cf-token.example cf-token   # paste Cloudflare DNS-01 token
touch config/acme.json && chmod 600 config/acme.json
# edit config/traefik.yaml: set ACME email
docker compose up -d

# 5. any other app — sibling folder of traefik/
cd ../example-app
docker compose up -d
```

Dashboard: `https://traefik.${DOMAIN}` — basic-auth gated.

> **Note**: every service is a **sibling folder** of `traefik/` at the stack root. Not nested under `docker-compose/`. If your existing repo nests stacks (e.g. `<repo>/docker-compose/<svc>/`), adjust paths accordingly — convention is layout-agnostic.

---

## Reference examples

Pre-labeled deploys of popular apps live in [`examples/`](./examples/). Copy one as a sibling of `traefik/`:

```bash
cp -r examples/vaultwarden/ ../vaultwarden/   # if you're inside the cloned repo
# or, from stack root:
cp -r examples/vaultwarden/ vaultwarden/
```

Catalogue: see [examples/README.md](./examples/README.md).

---

## Add a new service

```bash
cp -r example-app/ <service>/
# edit <service>/compose.yml:
#   - service name + container_name (j-prefix rule)
#   - Host(`<service>.${DOMAIN}`)
#   - middleware names use own service name (NOT copy-paste)
#   - loadbalancer.server.port = upstream port
cd <service> && docker compose up -d
```

DNS: point `<service>.${DOMAIN}` at the VPS via Cloudflare (proxied or DNS-only — DNS-only required for the DNS-01 ACME challenge to issue wildcard certs).

---

## fail2ban (optional but recommended)

Out-of-the-box jails for HTTP basic-auth abuse + admin-probe scanning, reading Traefik's JSON access log via nftables ban backend.

```bash
sudo apt install -y fail2ban
cd fail2ban && ./install.sh
sudo fail2ban-client status
```

Details, tuning, caveats: [fail2ban/README.md](./fail2ban/README.md).

---

## Auto-deploy (cron GitOps)

```bash
(crontab -l 2>/dev/null; echo "* * * * * $(pwd)/auto-deploy.sh >> $(pwd)/deploy.log 2>&1") | crontab -
```

`auto-deploy.sh`:
- polls `origin/main` (override: `DEPLOY_BRANCH`)
- fast-forwards if behind
- runs `docker compose up -d --remove-orphans` in every active service dir (skips `_archive/`)

---

## Web generator

[cloudcap10.github.io/traefik-gen](https://cloudcap10.github.io/traefik-gen/) — paste an upstream compose, get a Traefik-labeled, conventionalized output. DNS, naming, and middleware boilerplate filled in.

---

## Security

- Cloudflare API token stored as a Docker secret (`/run/secrets/cf-token`), not an env var.
- All services pinned with `no-new-privileges:true`.
- All proxied apps go through `default-security-headers@file` (HSTS preload, CSP, X-Content-Type-Options).
- Dashboard behind basic-auth (`TRAEFIK_DASHBOARD_CREDENTIALS`, bcrypt-hashed with `$` escaped for compose).
- `*.${DOMAIN}` wildcard cert via DNS-01 — no public TXT records leaked, no per-subdomain renewals.
- Optional fail2ban jails (`./fail2ban/install.sh`) ban basic-auth brute-forcers + admin-probe scanners via nftables.

---

## Decommissioning

Don't delete — park under `_archive/`. `auto-deploy.sh` skips it. Configs stay around for revival/audit.

```bash
mv <service>/ _archive/
docker compose -f _archive/<service>/compose.yml down
```

---

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `network traefik-net not found` | Run `docker network create traefik-net` once. |
| Certificate stuck on default Traefik self-signed | Check `traefik/config/acme.json` exists with `chmod 600`. Tail `traefik/logs/traefik.log` for DNS-01 errors. Cloudflare record must be **DNS only**, not proxied. |
| Dashboard returns 404 | Dashboard is at `https://traefik.${DOMAIN}` (not `/dashboard/`). Trailing slash matters: `/dashboard/` works, `/dashboard` 404s. |
| Dashboard returns 401 over and over | `TRAEFIK_DASHBOARD_CREDENTIALS` `$` chars not doubled. Use `sed -e 's/\$/\$\$/g'` on the htpasswd output. |
| App accessible on HTTP, not HTTPS | Missing `<svc>-https-redirect` middleware on the HTTP router. Use the `example-app/compose.yml` shape. |
| `port is already allocated` for :80/:443 | Another reverse proxy or web server is bound. Stop nginx/apache/caddy or move them off 80/443. |
| ACME rate-limit hit while testing | Switch to staging in `traefik/config/traefik.yaml`: uncomment the `caServer:` line pointing at `acme-staging-v02.api.letsencrypt.org`. |

---

## License

MIT. See [LICENSE](./LICENSE).
