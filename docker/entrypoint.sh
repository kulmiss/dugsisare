#!/usr/bin/env sh
# First run and every start: .env, packages, app key, database, demo data, then the web server.
set -e
cd /var/www/html

if [ ! -f .env ]; then
  cp .env.example .env
  echo "Made backend/.env from .env.example"
fi

if [ ! -f vendor/autoload.php ] || [ composer.lock -nt vendor/autoload.php ]; then
  echo "Installing PHP packages (first run takes a few minutes)..."
  composer install --no-interaction --prefer-dist --no-progress
  touch vendor/autoload.php
fi

# Write the Docker database settings into .env. "php artisan serve" starts its web
# workers with .env only, so the settings must be there, not just in the environment.
set_env() {
  sed -i -E "/^#? ?$1=/d" .env
  printf '%s=%s\n' "$1" "$2" >> .env
}
for var in DB_CONNECTION DB_HOST DB_PORT DB_DATABASE DB_USERNAME DB_PASSWORD APP_URL QUEUE_CONNECTION; do
  value="$(printenv "$var" || true)"
  if [ -n "$value" ]; then set_env "$var" "$value"; fi
done
rm -f bootstrap/cache/config.php

if ! grep -q '^APP_KEY=base64:' .env; then
  php artisan key:generate --force
fi

# A local key for signing Premium status, so Premium works when you test the app.
if grep -q '^PREMIUM_SIGNING_KEY=$' .env; then
  key="$(php -r 'echo base64_encode(sodium_crypto_sign_secretkey(sodium_crypto_sign_keypair()));')"
  sed -i "s|^PREMIUM_SIGNING_KEY=$|PREMIUM_SIGNING_KEY=${key}|" .env
fi

echo "Waiting for the database..."
i=0
until php -r 'new PDO("mysql:host=".getenv("DB_HOST").";port=".getenv("DB_PORT").";dbname=".getenv("DB_DATABASE"), getenv("DB_USERNAME"), getenv("DB_PASSWORD"));' >/dev/null 2>&1; do
  i=$((i + 1))
  if [ "$i" -ge 60 ]; then echo "Database did not start. Run: docker compose logs db"; exit 1; fi
  sleep 2
done

php artisan migrate --force
php artisan db:seed --class=LocalDemoSeeder --force
php artisan optimize:clear >/dev/null

echo ""
echo "  Admin panel: ${APP_URL:-http://localhost:8000}/admin"
echo "  Email:       ${LOCAL_ADMIN_EMAIL:-admin@dugsisare.test}"
echo "  Password:    ${LOCAL_ADMIN_PASSWORD:-dugsisare-local}"
echo "  First sign-in shows a QR code: scan it with Google Authenticator or Microsoft Authenticator."
echo ""

exec php artisan serve --host=0.0.0.0 --port=8000
