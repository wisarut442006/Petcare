# Pawbean — owner app (Flutter, Android)

Mobile app for pet owners. Staff keep using the web app; the web owner portal stays as well.

- Package id: `com.pawbean.owner` · app name: Pawbean
- State: Riverpod · navigation: go_router · HTTP: dio
- Languages: Thai (default) and English, switchable in Settings (`lib/l10n/*.arb`)

## Layout

```
lib/
  main.dart            app entry, ProviderScope, MaterialApp.router
  core/                config (API URL), api_client, locale, router, theme
  features/<name>/     one folder per feature (home, settings, later auth, pets, ...)
  l10n/                app_th.arb (template), app_en.arb; Dart files are generated
```

## Run on the Android emulator

1. Start the web API on the computer: `npm run dev:https` (port 3100) in the repo root.
2. Start the emulator: `flutter emulators --launch Medium_Phone_API_37.0`
3. In `mobile/`: `flutter run`

Debug builds call `https://10.0.2.2:3100` (the computer, seen from the emulator) and accept
the local self-signed certificate for that host only. Release builds call production.

Other servers:

```
flutter run --dart-define=API_BASE_URL=https://petcare-eta-plum.vercel.app
```

Settings → "การเชื่อมต่อเซิร์ฟเวอร์" shows whether the server is reachable.

## Checks

```
flutter analyze
flutter test
```

After editing an `.arb` file, `flutter gen-l10n` (or any `flutter run`/`build`) regenerates the Dart files.

## Release build

Signing reads `android/key.properties` (git-ignored):

```
storeFile=C:/path/outside/the/repo/petcare-release.jks
storePassword=...
keyAlias=petcare
keyPassword=...
```

Then raise `version:` in `pubspec.yaml` (and `AppConfig.appVersion`) and run:

```
flutter build apk --release        # direct install
flutter build appbundle --release  # Play Store
```

Without `key.properties` the release build is unsigned and cannot be installed.
Every update must be signed with the same key, so keep a backup of the keystore and its
password. The key's SHA-1 must be registered in Google Cloud for Google sign-in to work.

## Never commit

Keystores (`*.jks`, `*.keystore`), `android/key.properties`, `android/local.properties`,
`google-services.json`. They are git-ignored.
