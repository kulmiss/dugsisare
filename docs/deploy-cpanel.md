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
php artisan dugsi:premium-keys    # new server: prints PREMIUM_SIGNING_KEY (secret) and the public key; later: only the public key again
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
php artisan filament:assets
php artisan storage:link
php artisan dugsi:create-admin you@yourdomain.com --name="Your name"   # asks for a password (12+ characters)
php artisan config:cache && php artisan route:cache && php artisan view:cache
```
Make sure `storage/` and `bootstrap/cache/` are writable (755 folders is usually enough on cPanel).

Open `https://api.yourdomain.com/admin` and sign in. 2FA is optional, but strongly recommended on the live server: click your initials (top right) > **Profile** > **Authenticator app** > **Set up**. **Save the recovery codes.**

**Upload size.** PDFs can be up to 50 MB and exam zips up to 120 MB. `public/.user.ini` in the code already asks PHP for that. Check it in cPanel → *MultiPHP INI Editor* (choose the domain): `upload_max_filesize` must be 120M or more and `post_max_size` a little higher. With less, the admin says how big a file can be. Some hosts ignore `.user.ini`; then set the two values there.

### Load the exams
Each exam is one zip with its questions, pictures, exam PDF and solutions PDF. The zips are in the `exams` folder of
the repository ([what is in a zip](../exams/README.md)), so they come to the server with each update. One command loads them all:
```bash
cd ~/dugsisare/backend && php artisan dugsi:seed-exams
```
On hosts where `php` is an older version, give the full path: `/opt/alt/php84/usr/bin/php artisan dugsi:seed-exams`.

- It prints one line for each exam: created, updated or unchanged, and what the exam has now. It is live at once.
- Run it again after a correction. It makes no copies, and students keep their scores.
- Free or Premium stays as you set it in the admin. New solutions start as Premium, new quizzes as free (add `--premium` for Premium).
- A zip without a PDF keeps the PDF that is there.
- One exam, or another folder: `php artisan dugsi:seed-exams ~/uploads/maths-2025.zip`.
- Without the Terminal: admin, **Exams**, **Load exam file**. It takes the zip of one exam, or one big zip with many exam zips
  in it. Each exam is loaded on its own, and a list shows what happened with each.

### Demo data (optional)
To see the app and the admin full before you have real content:
```bash
php artisan dugsi:demo-data add       # sample exams, books, quizzes, students, scores and payments in every grade
php artisan dugsi:demo-data remove    # deletes all of it
```
- `remove` deletes only demo rows and their files. Your own content, students, payments, settings and admin stay.
- Every sample exam, book and quiz says "(sample)". Nobody gets a notification, email or payment request.
- Upload a real exam for the same subject and year and it takes the place of the sample one.
- A demo file you replace becomes yours and is not removed. The sample quiz of an exam goes with its exam.
- Scores that real students got in demo quizzes stay in their history.
- The dashboard counts demo students and demo payments until you remove them. **Remove the demo data before launch.**

## 5. Cron (one line)
cPanel → *Cron Jobs* → *Every minute*:
```
* * * * * cd /home/YOURUSER/dugsisare/backend && /usr/local/bin/php artisan schedule:run >> /dev/null 2>&1
```
(Check the PHP path with `which php` in Terminal.) This runs:
- every minute: close payments that were cut off because the server stopped (they show as "No answer");
- 02:00 Somalia time: database backup to `storage/app/private/backups` (7 days kept);
- 08:00 Somalia time: sales email, only on days with sales.

Tip: download a backup to your computer once a week. A backup on the same server does not help if the server is lost.

## 6. Updating later
In the admin, open **App > Update** and press **Update now**. Cron starts it within a minute. It:
1. gets the newest `main` from GitHub and tests it in a separate folder, while the site stays open;
2. pauses the site, backs up the database (`storage/app/private/backups/before-update-…`, last 5 kept);
3. puts the new version in place, updates the database and opens the site again.

If a step fails, the old code and packages are put back and the page says what went wrong. The database is
not put back by itself: use the backup if you ever need to.

The same update by hand, in the cPanel Terminal:
```bash
cd ~/dugsisare/backend && php artisan dugsi:update
```

It needs the cron line from step 5, the code cloned with `git` on branch `main`, and composer in `~/bin/composer`
or on the server's path. If the button does not work at all, this always does:
```bash
cd ~/dugsisare && git pull
cd backend && composer install --no-dev --optimize-autoloader
php artisan migrate --force && php artisan optimize && php artisan up
```

### When the repository is private
The server then needs its own read-only key. In the cPanel Terminal:
```bash
ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519     # skip if this file exists already
ssh-keyscan github.com >> ~/.ssh/known_hosts
cat ~/.ssh/id_ed25519.pub
```
Compare the fingerprint of GitHub with <https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints>
(`ssh-keygen -lf ~/.ssh/known_hosts`). Add the printed key on GitHub: repository > *Settings* > *Deploy keys* > *Add deploy key*,
with **Allow write access** off. Then:
```bash
cd ~/dugsisare && git remote set-url origin git@github.com:kulmiss/dugsisare.git && git fetch origin main && echo KEY-OK
```

## 7. Check it works
- `https://api.yourdomain.com/api/v1/config` shows prices.
- `https://api.yourdomain.com/privacy`, `/terms` and `/delete-account` open.
- In the admin, upload one PDF bigger than 12 MB. If it fails, check **Upload size** in step 4.
- The admin panel asks for the 2FA code (if you turned on the authenticator app).
