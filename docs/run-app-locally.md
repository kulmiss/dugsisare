# Run the Flutter app against your local backend

The backend runs in Docker (see [local-docker.md](local-docker.md)) on http://localhost:8000.

## 1. Install Flutter on Windows (not inside WSL)

An Android emulator and a USB phone are much easier from Windows.

1. Install **Android Studio**. In its first-run wizard, install the Android SDK and create an emulator
   (Device Manager > Create device > Pixel, Android 14).
2. Install **Flutter** (stable) from https://docs.flutter.dev/get-started/install/windows/mobile and add `flutter\bin` to PATH.
3. In PowerShell: `flutter doctor --android-licenses`, then `flutter doctor` until Android shows a tick.

## 2. Open the code from Windows

The code is in WSL. From PowerShell:

```powershell
cd \\wsl.localhost\Ubuntu\home\faadi\projects\dugsisare\app
```

(If your WSL distro has another name, run `wsl -l` to see it. Building from a WSL path works but is slower. For speed, `git clone` a second copy to `C:\dev\dugsisare`.)

## 3. Run

Emulator (it reaches your PC as `10.0.2.2`, which is already the default):

```powershell
flutter pub get
flutter run
```

Real phone on the same Wi-Fi, with USB debugging on: use your PC's IP (`ipconfig`, IPv4 address).

```powershell
flutter run --dart-define=API_BASE_URL=http://192.168.1.50:8000/api/v1
```

If the phone cannot connect, allow port 8000 in Windows Firewall (private networks).

Debug builds allow plain `http://`. Release builds need `https://`.

### How fast is the app really?

`flutter run` makes a **debug** build. It is several times slower than what students get: it opens
slowly, skips frames and stutters. To feel the real speed, add `--profile` to the same command:

```powershell
flutter run --profile
```

A profile build runs at release speed but is signed with your debug key, so it installs over the
debug app and Google sign-in keeps working. Hot reload does not work in it. A real phone gives a
better idea than the emulator.

## 4. Google sign-in

Students sign in with Google, so local sign-in needs your own Google client ids
(free, about 10 minutes, see [google-sign-in.md](google-sign-in.md)):

1. Make a **Web** OAuth client id and an **Android** client id for package `com.kulmis.dugsisare`
   with your **debug** SHA-1. On Windows:
   `keytool -list -v -keystore %USERPROFILE%\.android\debug.keystore -alias androiddebugkey -storepass android -keypass android`
2. Put the Web client id in `backend/.env`: `GOOGLE_CLIENT_IDS=<web id>`, then `docker compose restart app`.
3. Run the app with it:

```powershell
flutter run --dart-define=GOOGLE_SERVER_CLIENT_ID=<web id>
```

Until then, the app opens and shows the sign-in screen, but signing in fails.

## 5. Premium (optional)

Docker made a local `PREMIUM_SIGNING_KEY` in `backend/.env`. To let the app check Premium,
print its public half and pass it to the app:

```bash
docker compose exec app php artisan tinker --execute='echo base64_encode(sodium_crypto_sign_publickey_from_secretkey(base64_decode(config("services.premium.signing_key"))));'
```

```powershell
flutter run --dart-define=PREMIUM_PUBLIC_KEY=<printed key>
```

## google-services.json

Not needed locally. Without it, push notifications and crash reports are off and everything else works.
Never commit it (see [push-notifications.md](push-notifications.md)).
