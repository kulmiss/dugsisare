# Dugsi Sare

Exam preparation for students in Grades 8 to 12 in Somalia.
Past national exam papers, textbooks and short quizzes. Works offline. No ads.

| Folder | What |
|---|---|
| `app/` | Flutter Android app (`com.kulmis.dugsisare`, Android 9+) |
| `backend/` | Laravel API + Filament admin panel |
| `scripts/` | Secret scan and helper scripts |
| `docs/` | Setup, deploy and launch steps |

## Rules for this repo

- Never commit secrets: `.env`, keystores, `key.properties`, `google-services.json`, WAAFI keys, tokens.
  CI runs `scripts/check-secrets.sh` and gitleaks on every push.
- Every bug or feature starts with a failing test.
- Flutter UI has golden tests in `app/test/goldens/`.
- One PR per phase into `develop`. Merge with "Create a merge commit".

> **Reminder:** this repo should be made **private** before launch.

## Guides

- [Run the backend and admin panel with Docker](docs/local-docker.md)
- [Run the Flutter app against your local backend](docs/run-app-locally.md)
- [Deploy the backend to cPanel](docs/deploy-cpanel.md)
- [Google sign-in setup](docs/google-sign-in.md)
- [Release signing (keystore)](docs/release-signing.md)
- [WaafiPay setup](docs/waafipay.md)
- [Push notifications (Firebase)](docs/push-notifications.md)
- [Invite friends](docs/invite-friends.md)
- [Analytics (Google Analytics for Firebase)](docs/analytics.md)
- [Google Play update popup](docs/in-app-updates.md)
- [Launch checklist (Google Play)](docs/play-launch.md)

## Run the tests

```bash
# Backend
cd backend && composer install && cp .env.example .env && php artisan key:generate && php artisan test

# App
cd app && flutter pub get && flutter test

# Secret scan
bash scripts/tests/check-secrets.test.sh && bash scripts/check-secrets.sh
```

## Run the app against a local API

```bash
cd backend && php artisan migrate && php artisan serve
cd app && flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1 \
  --dart-define=GOOGLE_SERVER_CLIENT_ID=<your web client id>.apps.googleusercontent.com
```
