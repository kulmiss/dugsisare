#!/usr/bin/env bash
# Updates the live server to the newest "main". Started by `php artisan dugsi:update` (App\Support\ServerUpdate),
# which holds a lock, so only one copy runs. It takes no input from the web: always origin/main, never anything else.
#
# The new version is built and tried in a separate folder first. Only when it works is it swapped in, so a
# failed download, a missing package or broken code never touches the live site. If a later step fails,
# the old code and packages are put back. The database is backed up first and is never restored by itself.
#
# usage: server-update.sh run|recover <backend folder> <work folder> <php>
#   recover: the server stopped an earlier run half way; put the old version back.

# Everything is inside main(), so bash has read the whole file before git replaces it.
main() {
  set -uo pipefail
  MODE="$1" BACKEND="$2" WORK="$3" PHP="$4"
  STAGE="$WORK/stage" OLD_VENDOR="$WORK/old-vendor" LIVE="$WORK/live"
  OLD="" NEW=""
  export PATH="$PATH:/usr/local/cpanel/3rdparty/lib/path-bin:/usr/local/bin:/usr/bin:/bin"
  export HOME="${HOME:-$(cd ~ && pwd)}"
  export GIT_TERMINAL_PROMPT=0 COMPOSER_NO_INTERACTION=1
  export GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh -o BatchMode=yes -o ConnectTimeout=30}"

  cd "$BACKEND" || exit 1
  if [ "$MODE" = recover ]; then
    recover
  else
    update
  fi
}

update() {
  : > "$WORK/steps"
  : > "$WORK/output"
  : > "$WORK/changes"
  : > "$WORK/error"
  rm -rf "$STAGE" "$OLD_VENDOR"
  rm -f "$LIVE"
  state running "Update in progress."

  step "Looking for a new version"
  command -v git > /dev/null || fail "git was not found on the server."
  local branch
  branch="$(git symbolic-ref --short -q HEAD)"
  [ "$branch" = main ] || fail "The server is on branch '${branch:-none}', not main. Nothing was changed."
  OLD="$(git rev-parse HEAD)"
  try git -c gc.auto=0 -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=60 fetch origin main \
    || fail "Could not download from GitHub. Nothing was changed. If the repository is private now, the server needs a deploy key (see docs/deploy-cpanel.md)."
  NEW="$(git rev-parse FETCH_HEAD)"
  if [ "$OLD" = "$NEW" ]; then
    state ok "Already up to date."
    return 0
  fi
  git merge-base --is-ancestor "$OLD" "$NEW" \
    || fail "The server has commits that are not on GitHub. Nothing was changed."
  git log --no-merges --max-count=30 --format='%s' "$OLD..$NEW" > "$WORK/changes"

  # Filament writes these files itself. Drop its copies, so they never block an update.
  reset_assets
  local edited
  edited="$(comm -12 <(git diff --name-only HEAD | sort) <(git diff --name-only "$OLD" "$NEW" | sort) | head -5 | tr '\n' ' ')"
  [ -z "$edited" ] || fail "These files were edited by hand on the server: ${edited% }. Nothing was changed."

  step "Preparing the new version"
  mkdir -p "$STAGE" || fail "Could not write to the server disk. Nothing was changed."
  (cd "$(git rev-parse --show-toplevel)" && git archive "$NEW" backend) 2>> "$WORK/output" | tar -x -C "$STAGE" 2>> "$WORK/output" \
    || fail "Could not unpack the new version. Is the disk full? Nothing was changed."
  local new="$STAGE/backend"
  ln -s "$BACKEND/.env" "$new/.env"
  # Start from the packages we have, so only changed ones are downloaded.
  try cp -a vendor "$new/vendor" || fail "Could not copy the packages. Is the disk full? Nothing was changed."
  local composer
  composer="$(find_composer)" || fail "composer was not found on the server. Nothing was changed."
  (cd "$new" && try "$PHP" "$composer" install --no-dev --optimize-autoloader --no-interaction --no-progress) \
    || fail "Could not install the packages. Nothing was changed."

  step "Testing the new version"
  (cd "$new" && try "$PHP" artisan optimize) || fail "The new version does not start. Nothing was changed."

  step "Backing up the database"
  # From here on the live site is touched. This file says how to go back.
  echo "$OLD" > "$LIVE" || fail "Could not write to the server disk. Nothing was changed."
  try "$PHP" artisan down --retry=30 || back "Could not pause the site."
  try "$PHP" artisan dugsi:backup --before-update || back "The database backup failed."

  step "Going live"
  { try mv vendor "$OLD_VENDOR" && try git merge --ff-only "$NEW" && try mv "$new/vendor" vendor; } \
    || back "Could not put the new files in place."
  try refresh_assets || back "Could not refresh the admin files."

  step "Updating the database"
  try "$PHP" artisan migrate --force || back "The database update failed. A backup from just before is in storage/app/private/backups."

  step "Opening the site again"
  try "$PHP" artisan optimize || back "The new version did not start."
  try "$PHP" artisan up || back "Could not open the site again."
  state ok "Updated."
  rm -f "$LIVE"
  rm -rf "$STAGE" "$OLD_VENDOR"
}

recover() {
  if [ -f "$LIVE" ]; then
    rm -f "$(git rev-parse --git-dir)/index.lock"
    NEW="$(git rev-parse HEAD)"
    back "The server stopped the update half way."
  fi
  fail "The server stopped the update before it finished. Nothing was changed. Try again."
}

# Stops before anything live was changed.
fail() {
  keep_error
  rm -rf "$STAGE"
  state failed "$1"
  exit 1
}

# Puts the old code and packages back, opens the site, and stops.
back() {
  keep_error
  step "Putting the old version back"
  OLD="$(cat "$LIVE")"
  if [ -d "$OLD_VENDOR" ]; then
    rm -rf vendor
    try mv "$OLD_VENDOR" vendor
  fi
  reset_assets
  local ok=1
  try git reset --keep "$OLD" || ok=0
  try refresh_assets || ok=0
  try "$PHP" artisan optimize || ok=0
  try "$PHP" artisan up || rm -f storage/framework/down storage/framework/maintenance.php
  if [ "$ok" = 1 ]; then
    state failed "$1 The old version is back and the site is open."
  else
    keep_error
    state failed "$1 Putting the old version back also had a problem. See the details below."
  fi
  rm -f "$LIVE"
  rm -rf "$STAGE"
  exit 1
}

# Remembered files belong to the version that wrote them.
refresh_assets() {
  rm -f bootstrap/cache/*.php
  "$PHP" artisan filament:assets
}

reset_assets() {
  git checkout -q -- public/css/filament public/js/filament public/fonts/filament 2> /dev/null || true
}

find_composer() {
  local c
  for c in "$HOME/bin/composer" "$(command -v composer)" /opt/cpanel/composer/bin/composer; do
    if [ -f "$c" ] && "$PHP" "$c" --version 2> /dev/null | grep -qi 'composer'; then
      echo "$c"
      return 0
    fi
  done
  return 1
}

step() {
  echo "$1" >> "$WORK/steps"
  echo "== $1" | tee -a "$WORK/output"
}

# The page shows this. Taken before going back, which prints a lot of its own.
keep_error() {
  tail -n 40 "$WORK/output" >> "$WORK/error"
}

# Runs a command and keeps what it prints, without any password inside a web address.
try() {
  "$@" 2>&1 | sed -E 's#(://)[^/@[:space:]]+@#\1***@#g' | tee -a "$WORK/output"
}

state() {
  printf 'state=%s\nmessage=%s\nfrom=%s\nto=%s\nat=%s\n' "$1" "$2" "$OLD" "$NEW" "$(date +%s)" > "$WORK/status.tmp"
  mv -f "$WORK/status.tmp" "$WORK/status"
  [ "$1" = running ] || echo "$2"
}

main "$@"; exit
