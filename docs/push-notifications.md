# Push notifications (Firebase Cloud Messaging)

The app and server are ready. Push stays off until these two files exist.
Neither file goes in git (the secret scan blocks them).

## 1. The app: `google-services.json`

1. Open the [Firebase console](https://console.firebase.google.com/) and pick your project.
2. Project settings → General → Your apps → Add app → Android.
   - Package name: `com.kulmis.dugsisare`
   - Add the SHA-1 of your release key too (the same one used for Google sign-in).
3. Download `google-services.json` and put it at `app/android/app/google-services.json`.
4. Build the app again. Crash reports and push both switch on.

## 2. The server: a service-account file

1. Firebase console → Project settings → Service accounts → **Generate new private key**.
   This downloads a JSON file with `project_id`, `client_email` and `private_key`.
2. Upload it to the server **outside `public_html`**, for example
   `/home/<cpanel-user>/secrets/firebase-service-account.json`, and set its permissions to `600`.
3. In the backend `.env` add the full path:
   ```
   FIREBASE_CREDENTIALS=/home/<cpanel-user>/secrets/firebase-service-account.json
   ```
4. Run `php artisan config:cache`.

The cron line from the deploy guide (`schedule:run` every minute) sends the scheduled ones.

## What gets sent

| Type | When | Student can turn off |
|---|---|---|
| New exams, solutions and textbooks | Checked every 15 minutes, one message per batch | Yes |
| New quizzes | When a quiz is approved (same 15-minute batch) | Yes |
| Daily study reminder | At the student's chosen time (default 7:00 PM Somalia time), skipped if they already did a quiz that day | Yes, and they pick the time |
| Streak warning | Friday 6:00 PM, if they had a streak and no quiz yet this week | Yes |
| Admin message to all or a group | Admin panel → Students → Send notification. Choose a grade, region or Premium, or leave them empty for all students | No |
| Admin message to one student | Admin panel → Students → open the student → Send notification | No |

A message to all students goes out at once. A message to a group starts within a minute (cron sends it,
a few hundred students a minute) and the page shows how many students it reached. It reaches signed-in
students only.

Weeks for streaks run Saturday to Friday, Somalia time.

When a friend joins with an invite link, the student who invited gets "A friend joined with your link". It is always in the list behind the bell, also when phone notifications are off.

A new badge is not sent to the phone. It is only in the list behind the bell in the app.

## Where sent notifications are kept

Every notification that goes out is saved for 90 days. The admin sees them on the student's page (tab
**Notifications**) and the student sees them behind the bell on Home. Ones sent before this was added are not listed.

## Check it works

- Admin panel → Students → Send notification. Without the server file it says
  "Push is not set up yet". With it, open your own
  student account under Students and send yourself a test message.
- On the phone, allow notifications when asked after signing in.
- Notifications slide in at the top of the screen whether the app is open or closed. If the student
  has turned notifications off, a message that arrives while the app is open shows as a bar at the bottom.
