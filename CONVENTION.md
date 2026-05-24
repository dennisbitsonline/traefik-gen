# Folder & Naming Convention

> Source of truth for self-hosted Docker stacks behind Traefik. Aligns local templates with production.

## Folder layout

```
docker-compose/                  # root of the stack
├── .env                         # global secrets/vars (DOMAIN, etc) — gitignored
├── .env.example                 # checked in
├── compose-common.yml           # shared networks/secrets
├── README.md
├── fail2ban/                    # host-side fail2ban + logrotate (optional)
├── traefik/                     # reverse proxy first
│   ├── compose.yml
│   ├── .env.example
│   ├── cf-token.example         # Cloudflare DNS-01 API token
│   └── config/
│       ├── traefik.yaml         # static config
│       ├── config.yaml          # dynamic config (middlewares)
│       └── acme.json            # 600 perms; gitignored
├── <service>/                   # one dir per running app
│   ├── compose.yml
│   ├── .env.example
│   ├── config/                  # RO static config (bind-mounted)
│   ├── data/                    # RW state (bind-mounted)
│   └── README.md                # optional, only if non-obvious setup
└── _archive/                    # decommissioned stacks (not pruned, just parked)
```

## Naming rules

| Thing               | Rule                                            | Example                                  |
|---------------------|-------------------------------------------------|------------------------------------------|
| Folder              | kebab-case, equals upstream project name        | `uptime-kuma`, `nginx-proxy-manager`     |
| service: key        | equals upstream name                            | `traefik`, `glance`                      |
| `container_name`    | `j`-prefix unless already starts with `j`       | `jtraefik`, `jglance`, `jnotes` (kept)   |
| Hostname            | `${SERVICE}.${DOMAIN}` via env var              | `traefik.${DOMAIN}` not `traefik.foo.net`|
| Compose file        | `compose.yml` (not `.yaml`, not `docker-compose.yml`) | `compose.yml`                       |
| Traefik network     | one shared external network                     | `traefik-net` (or whatever you pick)     |
| Middleware names    | always own service name; never copy-paste       | `glance-https-redirect` (not vaultwarden) |

### Container `j`-prefix rule
- Upstream name already starts with `j` → keep as-is (`jnotes`, `jpdf`, `jtoolbox`).
- Otherwise prefix `j` (`traefik` → `jtraefik`, `glance` → `jglance`, `wastebin` → `jwastebin`).
- Single-letter prefix avoids upstream-doc divergence while marking ownership.

## Per-service compose checklist

- [ ] `include: - ../compose-common.yml`
- [ ] `container_name` follows `j`-prefix rule
- [ ] `restart: unless-stopped`
- [ ] `security_opt: [no-new-privileges:true]`
- [ ] All host-facing URLs use `${DOMAIN}` (not hardcoded TLD)
- [ ] Traefik labels:
  - `traefik.enable=true`
  - HTTP router redirects to HTTPS via `<svc>-https-redirect` middleware
  - HTTPS router has `tls.certresolver=cloudflare`
  - (optional) `default-security-headers@file` on the secure router — only for static/server-rendered apps. SPAs (Angular/React/Vue using inline scripts/eval or external fonts) will render broken with this CSP.
  - Explicit `traefik.http.services.<svc>.loadbalancer.server.port=<N>`
  - `traefik.docker.network=<network-name>`
- [ ] Secrets via `env_file: .env` or Docker secrets — never inline

## What goes in `_archive/`

Any folder under `docker-compose/` whose service is NOT in `docker ps -a`. Keep the config (for revival/audit), just move it out of the active surface.

```bash
# audit script
running=$(docker ps -a --format '{{.Names}}')
for d in */; do
  svc=${d%/}
  [[ "$svc" == "_archive" || "$svc" == "traefik" ]] && continue
  # crude: any container name containing svc?
  echo "$running" | grep -qi "${svc#j}" || echo "ARCHIVE candidate: $svc"
done
```
