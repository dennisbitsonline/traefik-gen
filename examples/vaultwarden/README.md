# Vaultwarden

Self-hosted Bitwarden-compatible password manager. Single Rust binary, SQLite by default. Compatible with all official Bitwarden clients (web, iOS, Android, browser ext, CLI).

## Deploy

> **Adjust `include:` path after copy.**
> The example lives at `examples/vaultwarden/compose.yml` so it uses `include: ../../compose-common.yml`.
> Once you copy to your stack root (sibling of `traefik/`), change to `../compose-common.yml`.
> If you nest under `docker-compose/<svc>/`, also `../compose-common.yml`.

1. **DNS**: add A record `vault.<your-domain>` → VPS IP, **DNS only** (gray cloud) — wildcard cert via DNS-01 already covers it if you used `traefik-gen`.
2. **Admin token**: generate the Argon2 hash:
   ```bash
   docker run --rm vaultwarden/server /vaultwarden hash
   ```
   Paste the **full hash** (starts with `$argon2id$...`) into `.env` as `ADMIN_TOKEN`. Escape every `$` as `$$` so docker-compose doesn't interpolate.
3. **Env**: `cp .env.example .env`, fill `DOMAIN` + `ADMIN_TOKEN`.
4. **Run**:
   ```bash
   docker compose up -d
   ```
5. **First user**: visit `https://vault.<your-domain>`, click **Create Account**. After your account exists, flip `SIGNUPS_ALLOWED: "false"` (already default here) and `docker compose up -d` to reload.

## Verify

- App: `https://vault.<your-domain>` — login screen.
- Admin: `https://vault.<your-domain>/admin` — enter plain admin password (matches the hashed `ADMIN_TOKEN`).

## Backup

State lives in `./data/db.sqlite3` + `./data/attachments/`. Back up the whole `data/` dir nightly:

```bash
# example: rsync to remote
rsync -a data/ remote:/backups/vaultwarden/$(date +%F)/
```

For automated DB-consistent backups, use [Vaultwarden's built-in backup script](https://github.com/dani-garcia/vaultwarden/wiki/Backing-up-your-vault).

## Hardening

- **Hide it**: `vault.${DOMAIN}` is in DNS, so it's discoverable. Add Cloudflare Access in front to gate at the edge (no traefik changes needed; flip A record to orange cloud + define Access app).
- **Disable signups**: `SIGNUPS_ALLOWED: "false"` after your account exists. Owner-only.
- **Rate-limit failed logins**: fail2ban jail catches login brute-force via Vaultwarden's log. Reference: [vaultwarden wiki — fail2ban](https://github.com/dani-garcia/vaultwarden/wiki/Fail2Ban-Setup).
- **2FA**: enable TOTP or WebAuthn on your account.
