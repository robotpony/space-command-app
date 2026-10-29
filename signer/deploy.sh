#!/usr/bin/env bash
# Deploys the signer to keys.space-command.ca.
#
#   signer/deploy.sh           deploy committed signer/ files, then lint them on the host
#   signer/deploy.sh dry-run   show what would change
#
# Same SSH host as the site ([deploy] host in tools/config.toml). On the host:
#   ~/keys.space-command.ca/   the web root: index.php and .htaccess only
#   ~/keys-signer/lib/         the code, outside the web root
#   ~/keys-signer/data/        the SQLite file (never touched by a deploy)
#   ~/keys-signer/secrets.php  made once on the host, never in git, never overwritten
# The admin token is copied into the login Keychain (service ca.space-command.signer),
# where sc-licence reads it.
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="tools/config.toml"
read_field() { sed -n "s/^$1[[:space:]]*=[[:space:]]*\"\(.*\)\"/\1/p" "$CONFIG" | head -1; }
[[ -f "$CONFIG" ]] || { echo "error: copy tools/config.toml.example to $CONFIG first" >&2; exit 1; }
HOST=$(read_field host)
[[ -n "$HOST" ]] || { echo "error: [deploy] host is empty in $CONFIG" >&2; exit 1; }

if [[ -n "$(git status --porcelain -- signer)" ]]; then
  echo "error: signer/ has uncommitted changes; commit them first" >&2
  exit 1
fi

DRY=()
[[ "${1:-}" == "dry-run" ]] && DRY=(--dry-run --itemize-changes)

# The code first, so the web root never points at code that isn't there yet.
ssh "$HOST" 'mkdir -p keys-signer/lib keys-signer/data && chmod 700 keys-signer keys-signer/data'
rsync -rlt --delete ${DRY[@]+"${DRY[@]}"} signer/lib/ "$HOST:keys-signer/lib/"
# The web root keeps the host's own files (.dh-diag, the favicons).
rsync -rlt --delete ${DRY[@]+"${DRY[@]}"} \
  --exclude .dh-diag --exclude 'favicon.*' \
  signer/public/ "$HOST:keys.space-command.ca/"
[[ ${#DRY[@]} -gt 0 ]] && exit 0

# Secrets, once: a hash key for fingerprints and an admin token.
ssh "$HOST" 'cd keys-signer && php lib/make-secrets.php &&
for f in lib/*.php ../keys.space-command.ca/index.php; do php -l "$f" >/dev/null || exit 1; done &&
echo "lint ok"'

TOKEN=$(ssh "$HOST" "php -r '\$s = require \"keys-signer/secrets.php\"; echo \$s[\"admin_token\"];'")
security add-generic-password -U -s ca.space-command.signer -a admin -w "$TOKEN"
echo "deployed to https://keys.space-command.ca/ (admin token in the Keychain: ca.space-command.signer)"
