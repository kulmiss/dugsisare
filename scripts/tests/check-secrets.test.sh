#!/usr/bin/env bash
# Tests for scripts/check-secrets.sh. Each case builds a tiny git repo.
set -u
here="$(cd "$(dirname "$0")/.." && pwd)"
pass=0; fail=0

run_case() { # name, expected exit (0 ok / 1 blocked), setup command
  local name="$1" want="$2" setup="$3"
  local dir; dir="$(mktemp -d)"
  ( cd "$dir" && git init -q && eval "$setup" && git add -A >/dev/null 2>&1 )
  ( cd "$dir" && bash "$here/check-secrets.sh" >/dev/null 2>&1 ); local got=$?
  [ "$got" -ne 0 ] && got=1
  if [ "$got" = "$want" ]; then pass=$((pass+1)); echo "ok   - $name"; else fail=$((fail+1)); echo "FAIL - $name (exit $got, want $want)"; fi
  rm -rf "$dir"
}

run_case "clean repo passes"            0 "echo hello > README.md"
run_case ".env.example is allowed"      0 "echo 'WAAFI_API_KEY=' > .env.example"
run_case ".env is blocked"              1 "echo 'APP_KEY=base64:abc' > .env"
run_case "backend/.env is blocked"      1 "mkdir backend && echo x > backend/.env"
run_case ".env.production is blocked"   1 "echo x > .env.production"
run_case "keystore is blocked"          1 "echo x > upload.keystore"
run_case "jks is blocked"               1 "echo x > upload.jks"
run_case "key.properties is blocked"    1 "mkdir -p app/android && echo x > app/android/key.properties"
run_case "google-services.json blocked" 1 "mkdir -p app/android/app && echo {} > app/android/app/google-services.json"
run_case "private key text is blocked"  1 "printf -- '-----BEGIN PRIVATE KEY-----\nabc\n' > k.txt"
run_case "real WAAFI key value blocked" 1 "echo 'WAAFI_API_KEY=API-1234567890ABCDEF' > config.txt"
run_case "Google API key is blocked"    1 "echo 'key = AIzaSyA1234567890abcdefghijklmnopqrstuv' > a.txt"
run_case "GitHub token is blocked"      1 "echo 'ghp_abcdefghijklmnopqrstuvwxyz0123456789' > t.txt"

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
