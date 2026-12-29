# Google Play update popup

Two kinds, both only for apps installed from Google Play:

| | Optional | Required |
|---|---|---|
| When | Google Play has a newer version | The app is older than **Minimum version** in the admin (App settings) |
| What the student sees | Google's popup when the app opens. The download runs while they study, then a **Restart** bar shows above the tabs | The "Please update" screen. **Update** opens Google's full-screen update |
| Can say no | Yes. Asked again after 7 days, or for the next version | No |

Nothing to switch on. Upload a new `.aab` with a higher number after the `+` in `version:`
(`pubspec.yaml`) and students get the popup. It never covers a quiz, a payment or the reader.
If Google's popup cannot open on the required screen, the button opens the Google Play page instead.

## Test it

Works only with a build from Google Play:

1. In Play Console, upload version `1.0.0+1` to
   [internal app sharing](https://support.google.com/googleplay/android-developer/answer/9844679)
   and install it on your phone from that link.
2. Upload a build with a higher number, for example `1.0.1+2`.
3. Open the second link on the phone, but **do not** tap Update there.
4. Open Dugsi Sare from the home screen. The popup shows.
