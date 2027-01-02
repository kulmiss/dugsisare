# Invite friends

A student shares a link. A new student opens it, gets the app and signs in with Google. Both get free Premium days. It is **off** until you switch it on in the admin: **Students > Invite friends**.

## Switch it on
1. Update the server (**App > Update**) and release an app version that has Invite friends.
2. In **Invite friends**, fill in the **Google Play address** (`https://play.google.com/store/apps/details?id=com.kulmis.dugsisare`).
3. Fill in the **SHA-256 of the app signing key**: Play Console > your app > App integrity > App signing, "SHA-256 certificate fingerprint". If you also give out an APK signed with your upload key, add that SHA-256 on a second line. With it, Android opens the links in the app at once. Without it, the links open the web page, and its button opens the app.
4. Switch on **Invite friends** and save. No new app version is needed for the switch or for the numbers.

Test it with a phone and a Google account that never had Dugsi Sare.

## The rules (the server checks them)
- 3 days each. One student can earn at most 30 days. All can be changed in the admin.
- Free days are added to the end of Premium that is running.
- Only new students count: the account was made less than 24 hours ago, and neither the phone nor the Google account was counted before. Deleting an account and making it again gives nothing.
- A student never sees who joined, only how many. The admin sees the names.
- "Questions the friend must answer" is 0: signing in is enough. With a higher number, both get the days after the friend has answered that many different questions.

## How the app knows the link
- **Google Play** keeps the code of the link during the install, and the app reads it at the first start.
- **APK:** the student opens the link again after the install and taps "Open the app". The app reminds them once after signing in.
- The app keeps the code for 7 days, so a friend can sign in later, and tries again after a bad connection.
- `/e/SUBJECT/EXAM/CODE` opens one exam. The share button on the page of an exam makes this link.

## What to know
- The phone check uses the Android ID. It changes after a factory reset, and it is different for an app signed with another key.
- Google Play does not want apps to pay people only for installing, or to push their place in the lists that way. Its rules do not name invites between friends. If Google ever asks, set a number of questions above 0: then the reward is for studying, not for installing.
  Source: https://android-developers.googleblog.com/2017/06/google-plays-policy-on-incentivized.html
- **iPhone:** there is no iPhone app yet. The link page says "Coming soon for iPhone." until the App Store address is filled in. The iPhone app will need Universal Links, the scheme `dugsisare`, and Apple DeviceCheck for the phone check.
