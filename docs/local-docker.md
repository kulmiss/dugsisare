# Run the backend and admin panel with Docker

For trying the API and the admin panel on your own computer. Not for the live server
(that is cPanel: see [deploy-cpanel.md](deploy-cpanel.md)).

What you get: the Laravel API and Filament admin panel on http://localhost:8000, a MySQL 8.4
database, and made-up demo data (240 students, exam papers, textbooks, quizzes, payments).

## Windows with WSL2

1. Install Docker Desktop. In Settings > Resources > WSL integration, turn on your Ubuntu distro.
2. Keep the code inside WSL (for example `~/projects/dugsisare`), not on `C:\`. It is much faster.

## Start

```bash
cd ~/projects/dugsisare
docker compose up --build
```

The first start takes a few minutes: it builds the image, installs PHP packages, makes
`backend/.env`, creates the database tables and adds the demo data. When you see
`Server running on [http://0.0.0.0:8000]`, open http://localhost:8000/admin

## Sign in

- Email: `admin@dugsisare.test`
- Password: `dugsisare-local`

Two-factor authentication (2FA) is optional. To turn it on:

1. Click your initials (top right) > **Profile**.
2. Under **Authenticator app**, click **Set up**.
3. Scan the QR code with Google Authenticator or Microsoft Authenticator on your phone.
4. Type the 6-digit code from the app and your password, then click **Next**.
5. Save the recovery codes and click **Enable authenticator app**.

After that, each sign-in also asks for the 6-digit code. You can turn it off again in Profile.

## Everyday commands

| What | Command |
|---|---|
| Start in the background | `docker compose up -d` |
| See the logs | `docker compose logs -f app` |
| Stop | `docker compose down` |
| Run an artisan command | `docker compose exec app php artisan <command>` |
| Run the backend tests | `docker compose exec app php artisan test` |
| Start again from an empty database | `docker compose down -v` then `docker compose up` |

Use another port if 8000 is busy: `APP_PORT=8080 docker compose up`.
A database tool can connect to `localhost:3307` (user `dugsisare`, password `local-only-password`).

These passwords are only for your computer. Never use them on the live server.
