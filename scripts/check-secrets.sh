#!/usr/bin/env bash
# Fails if any tracked or staged file is a secret file or holds secret text.
# Run from the repo root. Used by CI and by the optional pre-commit hook.
set -u
bad=0
files="$(git ls-files --cached)"

# 1) Files that must never be in git.
while IFS= read -r f; do
  [ -z "$f" ] && continue
  base="$(basename "$f")"
  case "$base" in
    .env.example|.env.testing.example) continue ;;
    .env|.env.*|*.keystore|*.jks|key.properties|google-services.json|GoogleService-Info.plist|*.p12|*.pem|id_rsa*|signing.key)
      echo "BLOCKED file: $f"; bad=1 ;;
  esac
done <<< "$files"

# 2) Secret-looking text inside tracked files.
patterns=(
  '-----BEGIN ([A-Z]+ )?PRIVATE KEY-----'
  'WAAFI_(API_KEY|API_USER_ID|MERCHANT_UID)=[^[:space:]$"]+'
  'AIza[0-9A-Za-z_-]{35}'
  'gh[pousr]_[A-Za-z0-9]{36}'
  'github_pat_[A-Za-z0-9_]{40,}'
  'APP_KEY=base64:[A-Za-z0-9+/=]{20,}'
)
if [ -n "$files" ]; then
  for p in "${patterns[@]}"; do
    hits="$(git grep -I -n -E -e "$p" -- . ':!scripts/check-secrets.sh' ':!scripts/tests/*' 2>/dev/null || true)"
    if [ -n "$hits" ]; then echo "BLOCKED text ($p):"; echo "$hits" | sed 's/\(.\{0,80\}\).*/  \1/'; bad=1; fi
  done
fi

if [ "$bad" -ne 0 ]; then
  echo "Secret scan failed. Remove these from git (see .gitignore)."
  exit 1
fi
echo "Secret scan passed."
