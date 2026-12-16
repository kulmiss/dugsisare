# Release signing (keystore)

The keystore proves future updates come from you. **If you lose it, you cannot update the app.**
It is never committed (`.gitignore` blocks `*.jks`, `*.keystore` and `key.properties`).

## Make the upload key (once)
```bash
keytool -genkey -v -keystore ~/dugsisare-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```
Choose a strong password. Store the `.jks` file and the password in two safe places (for example a password manager and an offline USB drive).

## Tell the build where it is
Create `app/android/key.properties` (not in git):
```
storeFile=/full/path/to/dugsisare-upload.jks
storePassword=YOUR_PASSWORD
keyAlias=upload
keyPassword=YOUR_PASSWORD
```
Without this file, release builds use the debug key. That is fine for testing but Google Play will not accept it.

## Use Play App Signing
In Play Console, keep **Play App Signing** on (the default). Google keeps the final signing key; you only keep the upload key. If you lose the upload key, Google can reset it.

## Get the SHA-1 for Google sign-in
```bash
keytool -list -v -keystore ~/dugsisare-upload.jks -alias upload
```
Add it as an Android OAuth client (see `google-sign-in.md`).
