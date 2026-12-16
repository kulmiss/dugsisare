# Google sign-in setup

Students sign in with Google. The server checks each sign-in with Google, so the app cannot fake it.

1. Open <https://console.cloud.google.com/> and create a project, for example "Dugsi Sare".
2. **OAuth consent screen**: External, app name "Dugsi Sare", your support email, and the privacy link `https://api.yourdomain.com/privacy`. Scopes: only `email`, `profile`, `openid`.
3. **Credentials → Create OAuth client ID → Web application.** Name it "Dugsi Sare server".
   - Copy its client id. Put it in the server `.env` as `GOOGLE_CLIENT_IDS=` and use it for the app build as `--dart-define=GOOGLE_SERVER_CLIENT_ID=`.
   - This id is public. It is not a secret.
4. **Create OAuth client ID → Android**, package `com.kulmis.dugsisare`, once for each SHA-1:
   - your debug key: `keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android`
   - your upload key (see `release-signing.md`)
   - the **Play app signing** key: Play Console → your app → *Test and release → App integrity* → copy the SHA-1.
   The Android clients have no secret and you never put their ids in the app. Google uses them to allow the sign-in.
5. Publish the consent screen (*In production*) before the closed test, or only test users can sign in.

If sign-in fails with "DEVELOPER_ERROR" or code 10, a SHA-1 is missing in step 4.
