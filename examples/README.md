# Examples

Reference deploys of common self-hosted apps. Each is the **output you'd get** by pasting the upstream compose into the [web generator](https://cloudcap10.github.io/traefik-gen/), with Traefik labels already injected per convention.

Drop one into your stack as a sibling of `traefik/`:

```bash
# from stack root (where traefik/ lives)
cp -r examples/<app>/ <app>/
cd <app>
cp .env.example .env                          # fill secrets
docker compose up -d
```

> Path is layout-agnostic. If your stack nests services under `docker-compose/`, target `docker-compose/<app>/` and update `include:` in `compose.yml` accordingly (`../../compose-common.yml` → `../compose-common.yml`).

## Catalogue

| App | Hostname pattern | Notes |
|-----|-----------------|-------|
| [vaultwarden](./vaultwarden/) | `vault.${DOMAIN}` | Bitwarden-compatible password manager. Generate `ADMIN_TOKEN` via `docker run --rm vaultwarden/server /vaultwarden hash`. |

## Conventions

All examples follow [CONVENTION.md](../CONVENTION.md):

- `j`-prefix container names
- kebab-case folder = upstream project name
- `include: ../../compose-common.yml`
- Per-service `<svc>-https-redirect` middleware (no copy-paste)
- `traefik.docker.network=traefik-net` (rename to your actual network in deploy)
- `.env.example` checked in; `.env` gitignored
- No `default-security-headers@file` middleware (CSP `default-src 'self'` breaks most SPAs)
