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

## Repo layout

```
<repo>/                              ← clone target (e.g. ~/apps/homelab/)
├── docker-compose/                  ← all live services live under here
│   ├── compose-common.yml
│   ├── traefik/                     ← reverse proxy
│   ├── example-app/                 ← template — copy to add services
│   └── _archive/                    ← decommissioned (gitignored)
├── examples/                        ← reference deploys to copy from
├── fail2ban/                        ← host-side fail2ban + logrotate
├── auto-deploy.sh                   ← cron GitOps sync
└── README.md
```

> Services live under `docker-compose/`. This mirrors production deployment patterns where the repo may also host `ansible/`, `terraform/`, or other IaC layers as siblings of `docker-compose/`.

---

## Quick start (server / VPS)

```bash
# 1. clone (pick any path — repo name becomes stack name)
git clone <your-repo-url> ~/apps/homelab
cd ~/apps/homelab/docker-compose

# 2. shared external network (run once per host)
docker network create traefik-net

# 3. Traefik
cd traefik
cp .env.example .env           # DOMAIN + TRAEFIK_DASHBOARD_CREDENTIALS
cp cf-token.example cf-token   # paste Cloudflare DNS-01 token
touch config/acme.json && chmod 600 config/acme.json
# edit config/traefik.yaml: set ACME email
docker compose up -d

# 4. any other app — sibling folder under docker-compose/
cd ../example-app
docker compose up -d
```

Dashboard: `https://traefik.${DOMAIN}` — basic-auth gated.

---

## Reference examples

Pre-labeled deploys of popular apps live in [`examples/`](./examples/). Copy one into `docker-compose/`:

```bash
cp -r examples/vaultwarden/ docker-compose/vaultwarden/
cd docker-compose/vaultwarden
cp .env.example .env           # fill ADMIN_TOKEN
docker compose up -d
```

Catalogue: see [examples/README.md](./examples/README.md).

---

## Add a new service

```bash
cp -r docker-compose/example-app/ docker-compose/<service>/
# edit docker-compose/<service>/compose.yml:
#   - service name + container_name (j-prefix rule)
#   - Host(`<service>.${DOMAIN}`)
#   - middleware names use own service name (NOT copy-paste)
#   - loadbalancer.server.port = upstream port
cd docker-compose/<service> && docker compose up -d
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
- `default-security-headers@file` middleware available (HSTS preload, CSP, X-Content-Type-Options) — **opt-in per service**; the CSP `default-src 'self'` breaks most SPAs so it's NOT applied by default.
- Dashboard behind basic-auth (`TRAEFIK_DASHBOARD_CREDENTIALS`, bcrypt-hashed with `$` escaped for compose).
- `*.${DOMAIN}` wildcard cert via DNS-01 — no public TXT records leaked, no per-subdomain renewals.
- Optional fail2ban jails (`./fail2ban/install.sh`) ban basic-auth brute-forcers + admin-probe scanners via nftables.

---

## Decommissioning

Don't delete — park under `docker-compose/_archive/`. `auto-deploy.sh` skips it. Configs stay around for revival/audit.

```bash
docker compose -f docker-compose/<service>/compose.yml down
mv docker-compose/<service>/ docker-compose/_archive/
```

---

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `network traefik-net not found` | Run `docker network create traefik-net` once. |
| Certificate stuck on default Traefik self-signed | Check `traefik/config/acme.json` exists with `chmod 600`. Tail `traefik/logs/traefik.log` for DNS-01 errors. Cloudflare record must be **DNS only**, not proxied. |
| Dashboard returns 404 | Dashboard is at `https://traefik.${DOMAIN}` (not `/dashboard/`). Trailing slash matters: `/dashboard/` works, `/dashboard` 404s. |
| Dashboard returns 401 over and over | `TRAEFIK_DASHBOARD_CREDENTIALS` `$` chars not doubled. Use `sed -e 's/\$/\$\$/g'` on the htpasswd output. |
| App accessible on HTTP, not HTTPS | Missing `<svc>-https-redirect` middleware on the HTTP router. Use the `docker-compose/example-app/compose.yml` shape. |
| SPA renders as plain text / no styles | `default-security-headers@file` middleware applied — its `default-src 'self'` CSP blocks inline scripts. Remove that label from the secure router. |
| `port is already allocated` for :80/:443 | Another reverse proxy or web server is bound. Stop nginx/apache/caddy or move them off 80/443. |
| ACME rate-limit hit while testing | Switch to staging in `traefik/config/traefik.yaml`: uncomment the `caServer:` line pointing at `acme-staging-v02.api.letsencrypt.org`. |

---

## License

MIT. See [LICENSE](./LICENSE).
