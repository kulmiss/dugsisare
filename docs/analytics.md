# Analytics (Google Analytics for Firebase)

Shows which pages, papers and quizzes students use, and where they stop.
Works in release builds that have `google-services.json`. Debug builds count nothing.

## Turn it on (once)

1. Open the [Firebase console](https://console.firebase.google.com/) and pick the project.
2. Project settings → **Integrations** → Google Analytics → **Link** (or **Enable**).
   If the card says **View link**, it is already on and you can go to step 4.
3. Pick or create an Analytics account and finish.
4. Project settings → General → your Android app → download a fresh `google-services.json`
   to `app/android/app/`, then build the release again.
5. In [Google Analytics](https://analytics.google.com/) → Admin → Data collection, leave
   **Google signals** off, and do not link Google Ads. The privacy page says we do not use the data for ads.

The first numbers can take up to 24 hours. After that: Firebase console → Analytics.

## What is counted

| Event | When | Details sent |
|---|---|---|
| `screen_view` | A page opens | Page name, like `subject` |
| `tutorial_complete` | The welcome pages are finished | |
| `login` | Signed in with Google | |
| `content_download` | A paper or book is saved on the phone | `kind`, `item_id` |
| `content_open` | A paper or book is opened | `kind`, `item_id` |
| `quiz_start`, `quiz_finish` | A quiz starts or ends | `quiz_id`, `mode` |
| `quiz_leave` | A quiz is left before the end | `quiz_id`, `mode`, `question` |
| `premium_pay_start`, `premium_paid`, `premium_pay_failed` | Steps of buying Premium | `plan` |

To see details like `quiz_id` in reports, add them once in Google Analytics → Admin →
Custom definitions.

## Rules

Many students are under 18, so:

- Never send a name, email, account id, phone number, grade, region or quiz score.
- The advertising ID is off, and nothing goes to ads (`AndroidManifest.xml`).
- A new event that sends anything about the person needs a new privacy page and new Google Play answers first.

## Check it works

```bash
adb shell setprop debug.firebase.analytics.app com.kulmis.dugsisare
flutter run --release
```
Then open Firebase console → Analytics → DebugView and tap around in the app.
