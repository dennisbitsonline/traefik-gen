#!/usr/bin/env bash
#
# GitOps sync for self-hosted Docker stack.
# Pulls latest commit, then `docker compose up -d` every service dir
# that contains a compose.yml. Skips _archive/.
#
# Run via cron, e.g.:
#   * * * * * /path/to/auto-deploy.sh >> /path/to/deploy.log 2>&1

set -u

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
cd "$SCRIPT_DIR"

BRANCH=${DEPLOY_BRANCH:-main}

git fetch origin "$BRANCH" --quiet || exit 1

LOCAL=$(git rev-parse @)
REMOTE=$(git rev-parse "@{u}")

if [ "$LOCAL" = "$REMOTE" ]; then
    echo "$(date -Is) up-to-date"
    exit 0
fi

echo "$(date -Is) changes detected, pulling..."
git pull --ff-only origin "$BRANCH" || exit 1

# Reconcile every active service under docker-compose/ (skip _archive/, examples/, node_modules/).
# examples/ are reference deploys, not live services.
find ./docker-compose -maxdepth 2 -name "compose.yml" -not -path "*/_archive/*" | while read -r file; do
    app_dir=$(dirname "$file")
    [ "$app_dir" = "." ] && continue
    echo "$(date -Is) reconciling $app_dir"
    (cd "$app_dir" && docker compose up -d --remove-orphans) || echo "FAILED: $app_dir"
done

echo "$(date -Is) done"
