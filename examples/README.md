# Examples

Reference deploys of common self-hosted apps. Each is the **output you'd get** by pasting the upstream compose into the [web generator](https://cloudcap10.github.io/traefik-gen/), with Traefik labels already injected per convention.

Drop one into your stack:

```bash
cp -r examples/<app>/ docker-compose/<app>/   # or wherever your stack root is
cd docker-compose/<app>
cp .env.example .env                          # fill secrets
docker compose up -d
```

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
