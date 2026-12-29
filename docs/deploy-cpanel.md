# Deploy the backend to cPanel

Shared cPanel hosting: no queue workers, one cron job, files on disk.

## 1. What you need
- PHP **8.3** with: `sodium`, `pdo_mysql`, `mbstring`, `openssl`, `fileinfo`, `zip`, `intl`, `gd` (cPanel → *Select PHP Version*).
- A MySQL database and user (cPanel → *MySQL Databases*).
- SSH or Terminal access in cPanel (to run `composer` and `php artisan`).
- A domain or subdomain, for example `api.yourdomain.com`, with free SSL (cPanel → *SSL/TLS Status* → AutoSSL).

## 2. Upload the code
```bash
cd ~
git clone https://github.com/kulmiss/dugsisare.git   # or upload a zip of the main branch
cd dugsisare/backend
composer install --no-dev --optimize-autoloader
```
Point the domain's **document root** to `~/dugsisare/backend/public` (cPanel → *Domains* → Manage).
Never point it at `backend/` itself: that would expose `.env`.

## 3. Settings (`.env`)
```bash
cp .env.example .env
php artisan key:generate
php artisan dugsi:premium-keys    # prints PREMIUM_SIGNING_KEY (secret) and the public key for the app
```
Edit `.env` in the cPanel File Manager and fill in:

| Setting | Value |
|---|---|
| `APP_ENV` / `APP_DEBUG` | `production` / `false` |
| `APP_URL` | `https://api.yourdomain.com` |
| `SESSION_SECURE_COOKIE` | `true` (the admin sign-in cookie is only sent over HTTPS) |
| `DB_CONNECTION`, `DB_DATABASE`, `DB_USERNAME`, `DB_PASSWORD` | `mysql` and your database details |
| `GOOGLE_CLIENT_IDS` | Your Google **Web** client id (see `google-sign-in.md`) |
| `WAAFI_*` | From WaafiPay (see `waafipay.md`). Server only, never in git or chat. |
| `PREMIUM_SIGNING_KEY` | From `dugsi:premium-keys` |
| `MAIL_*` | Your cPanel email account (SMTP) for the daily sales email |
| `SALES_EMAIL` | Where the daily sales email goes |
| `LEGAL_PAGES_DRAFT` | `false` once you have checked the privacy and terms text |

## 4. Database, files and admin
```bash
php artisan migrate --force
php artisan db:seed --force          # grades 8 to 12 and their subject lists (check the lists first)
php artisan db:seed --class=SampleQuizSeeder --force   # optional: 2 sample quizzes, hidden until you approve them
php artisan filament:assets
php artisan storage:link
php artisan dugsi:create-admin you@yourdomain.com --name="Your name"   # asks for a password (12+ characters)
php artisan config:cache && php artisan route:cache && php artisan view:cache
```
Make sure `storage/` and `bootstrap/cache/` are writable (755 folders is usually enough on cPanel).

Open `https://api.yourdomain.com/admin` and sign in. 2FA is optional, but strongly recommended on the live server: click your initials (top right) > **Profile** > **Authenticator app** > **Set up**. **Save the recovery codes.**

**Upload size.** PDFs can be up to 50 MB. `public/.user.ini` in the code already asks PHP for that. Check it in cPanel → *MultiPHP INI Editor* (choose the domain): `upload_max_filesize` must be 50M or more and `post_max_size` a little higher. Some hosts ignore `.user.ini`; then set the two values there.

### Demo data (optional)
To see the app and the admin full before you have real content:
```bash
php artisan dugsi:demo-data add       # sample exams, books, quizzes, students, scores and payments in every grade
php artisan dugsi:demo-data remove    # deletes all of it
```
- `remove` deletes only demo rows and their files. Your own content, students, payments, settings and admin stay.
- Every sample exam, book and quiz says "(sample)". Nobody gets a notification, email or payment request.
- Upload a real exam for the same year and paper and it takes the place of the sample one.
- A demo quiz whose title or questions you edit, or a demo file you replace, becomes yours and is not removed.
- Scores that real students got in demo quizzes stay in their history.
- The dashboard counts demo students and demo payments until you remove them. **Remove the demo data before launch.**

## 5. Cron (one line)
cPanel → *Cron Jobs* → *Every minute*:
```
* * * * * cd /home/YOURUSER/dugsisare/backend && /usr/local/bin/php artisan schedule:run >> /dev/null 2>&1
```
(Check the PHP path with `which php` in Terminal.) This runs:
- hourly: re-check payments still waiting (after 24 h they are marked "not completed");
- 02:00 Somalia time: database backup to `storage/app/private/backups` (7 days kept);
- 08:00 Somalia time: sales email, only on days with sales.

Tip: download a backup to your computer once a week. A backup on the same server does not help if the server is lost.

## 6. Updating later
```bash
cd ~/dugsisare && git pull
cd backend && composer install --no-dev --optimize-autoloader
php artisan migrate --force && php artisan filament:assets
php artisan config:cache && php artisan route:cache && php artisan view:cache
```
Turn on **Maintenance** in the admin (App settings) first if the update is big.

## 7. Check it works
- `https://api.yourdomain.com/api/v1/config` shows prices.
- `https://api.yourdomain.com/privacy`, `/terms` and `/delete-account` open.
- In the admin, upload one PDF bigger than 12 MB. If it fails, check **Upload size** in step 4.
- The admin panel asks for the 2FA code (if you turned on the authenticator app).
