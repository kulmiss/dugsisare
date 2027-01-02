# Launch checklist (Google Play, closed test first)

## Before the first build
- [ ] Backend deployed (`deploy-cpanel.md`) and `/api/v1/config` works over HTTPS.
- [ ] Google sign-in set up with all three SHA-1s (`google-sign-in.md`).
- [ ] Upload keystore made and backed up (`release-signing.md`).
- [ ] Firebase project (optional, for crash reports and analytics): add an Android app `com.kulmis.dugsisare`, download `google-services.json` to `app/android/app/` (not in git). Without it the app works but sends no crash reports and counts nothing.
- [ ] Google Analytics turned on in Firebase (`analytics.md`).
- [ ] Privacy and terms text checked, then `LEGAL_PAGES_DRAFT=false`.
- [ ] Support WhatsApp and email set in the admin (App settings).
- [ ] Subjects checked, exams loaded (`php artisan dugsi:seed-exams`), textbooks uploaded, sample data removed.

## Build
```bash
cd app
flutter build appbundle --release \
  --dart-define=API_BASE_URL=https://api.yourdomain.com/api/v1 \
  --dart-define=GOOGLE_SERVER_CLIENT_ID=XXXX.apps.googleusercontent.com \
  --dart-define=PREMIUM_PUBLIC_KEY=XXXX
```
All three values are needed. If one is missing or wrong, the release build stops and says which one.
`PREMIUM_PUBLIC_KEY` must be the public key your live server prints with `php artisan dugsi:premium-keys`.
The file is `build/app/outputs/bundle/release/app-release.aab`.
Raise `version:` in `pubspec.yaml` (for example `1.0.1+2`) for every upload.

## Play Console
- [ ] Create the app: name "Dugsi Sare", free, app (not game).
- [ ] **Privacy policy:** `https://api.yourdomain.com/privacy`
- [ ] **Account deletion URL:** `https://api.yourdomain.com/delete-account`
- [ ] **Ads:** No ads.
- [ ] **Data safety:** collects name, email, user IDs (Google), grade and region (picked by the student; declare the region as approximate location), purchase history, phone number (wallet, for payments), crash logs and device info, plus what Google Analytics collects:
  - App activity → App interactions (pages opened, papers and quizzes used), purpose Analytics.
  - App activity → Other actions (quiz answers and scores saved in the account), purpose App functionality.
  - Device or other IDs (a random app ID, not the advertising ID), purpose Analytics. Also a hash of the Android ID, purpose Fraud prevention (Invite friends counts a phone once).
  - Approximate location (country or city from the internet address), purpose Analytics.

  Data is encrypted in transit. Users can request deletion. Not shared for ads; shared with payment processor (WaafiPay) only to process payments.
- [ ] **Advertising ID:** answer **No**, the app does not use it. The app removes the permission.
- [ ] **Target audience:** 13–17 and 18+ (secondary school). Do not choose under 13.
- [ ] **Content rating** questionnaire: education, no violence.
- [ ] **Payments:** WaafiPay is used for a digital subscription. Google Play's payments policy normally requires Google Play Billing for digital content. **Check this with Google before launch** (see the report). This is the biggest launch risk.
- [ ] **Closed testing** track: add testers by email list, upload the `.aab`, share the opt-in link. Google asks new personal accounts for 12+ testers for 14 days before production.

## Before production
- [ ] Make the GitHub repo **private** (Settings → General → Danger Zone → Change visibility).
- [ ] Switch on Invite friends when the app is on Google Play (`invite-friends.md`).
- [ ] Test the Google Play update popup (`in-app-updates.md`).
- [ ] Set `min_app_version` in the admin only when you need to force an update.
- [ ] Download a database backup and keep it off the server.
