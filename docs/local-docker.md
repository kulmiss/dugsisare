# Run the backend and admin panel with Docker

For trying the API and the admin panel on your own computer. Not for the live server
(that is cPanel: see [deploy-cpanel.md](deploy-cpanel.md)).

What you get: the Laravel API and Filament admin panel on http://localhost:8000, a MySQL 8.4
database, and made-up demo data (60 students, exam papers, textbooks, quizzes, payments).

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

The first sign-in asks you to set up two-factor authentication, like on the real server:

1. Click **Set up**.
2. Scan the QR code with Google Authenticator or Microsoft Authenticator on your phone.
3. Type the 6-digit code from the app and your password (`dugsisare-local`), then click **Next**.
4. Save the recovery codes, click **Enable authenticator app**, then **Continue**.

After that, each sign-in asks for the email, the password and the 6-digit code.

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
