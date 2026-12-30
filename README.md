# Arrow Escape

A relaxing yet brainy arrow-clearing puzzle game built with Flutter (package `arrow_escape`, version `1.0.0+1`).

Tap an arrow to slide it off the board. An arrow can only leave if nothing blocks its path, so the puzzle is finding the right order.

- **Platform:** Android only (application id `com.arrowescape.game`). There are no `ios/`, `web/` or desktop folders.
- **Orientation:** portrait, phones and tablets.
- **Offline:** play and save data are local. Ads, purchases and optional purchase verification need a network.

## Features

### Campaign

- 120 pre-generated levels in six chapters. Levels 1–100 are free; 101–120 are the premium "Vault".

  | Chapter | Levels |
  |---|---|
  | First Steps | 1–12 |
  | Getting Sharp | 13–32 |
  | Twists & Turns | 33–56 |
  | Mind Benders | 57–84 |
  | Grand Master | 85–100 |
  | Premium Vault | 101–120 |

- 3 hearts per attempt. A blocked tap costs one; at zero you can watch an ad or spend 50 coins for one more heart, or restart.
- No move limit and no countdown.
- Stars: 3 for no hints and at most 2 blocked taps, 2 for at most one hint, otherwise 1.

### Daily challenge

- One deterministic puzzle per calendar date, the same for every player. Board size and difficulty vary by weekday.
- Move limit and countdown timer, with a streak bonus for consecutive days.
- After a fail, an ad or 50 coins buys extra moves or time.

### Play screen

- Back and pause/settings buttons, arrows-left counter, hearts (campaign) or moves and timer (daily).
- **Hint** button and a **Guide lines** (ruler) toggle. There is no Undo button.

### Economy and extras

- Coins, hints (free wallet topped up to 3 each day; 1 hint costs 60 coins, 5 cost 250), and a 7-day login reward cycle.
- Achievements and statistics screens.
- Board themes: Paper and Stone (free); Slate, Mist, Chalk and Noir (premium). Premium also offers sparkle and glossy arrow effects.
- Sound effects, background music and haptics, each switchable.
- Onboarding, settings, progress reset and an in-app privacy policy.

The Settings screen has a **Notifications** switch, but it only stores the preference: no notification plugin is included.

### Monetisation

- **Ads (Google AdMob)** with UMP consent: banners on menu screens (never during play), an interstitial at most once every 3 completed campaign levels, and opt-in rewarded videos.
- **Premium (Google Play Billing):** removes ads, unlimited hints, Vault levels and premium themes. Product ids:
  - `arrow_escape_premium_monthly`
  - `arrow_escape_premium_yearly`
  - `arrow_escape_premium_lifetime`

## Tech stack

Flutter with `material_ui`, Riverpod (state), Hive (save data), SharedPreferences (settings), `audioplayers`, `google_mobile_ads`, `in_app_purchase`, `http`.

## Project structure

```
lib/
  main.dart, app.dart   Entry point, root widget, lifecycle
  core/                 Bootstrap, build-time config, services container, routes, theme
  game_engine/          Pure Dart rules: puzzle, solver, generator, level plan, daily challenge
  features/             One folder per screen (game, home, levels, daily, shop, settings, ...)
  state/                Riverpod providers and controllers
  models/               Progress, settings, entitlement, achievements
  repositories/         Level, progress and settings persistence
  services/             Ads, audio, billing, haptics, storage
  widgets/              Shared UI components
assets/
  levels/levels.json    Generated level catalog (do not edit by hand)
  audio/                Generated sound effects and music
  branding/             Generated icon and splash artwork
  fonts/                Inter, Fredoka, Nunito (with OFL licences)
tool/                   Generators, checks and screenshot previews
android/                Android project
store/                  Play Store icon and feature graphic
dist/                   A packaged 1.0.0 release APK
```

## Setup

Requirements (versions this README was checked with):

| Tool | Version | Needed for |
|---|---|---|
| Flutter | 3.50.4 stable (Dart 3.14.4; `pubspec.yaml` requires `^3.14.4`) | Everything |
| JDK | 17 | Android builds |
| Android SDK | with platform-tools | Android builds and devices |
| Python | 3.10, with `numpy` and `Pillow` | Only to regenerate audio and artwork |

`android/local.properties` (holds `flutter.sdk` and `sdk.dir`) is created by the Flutter tool and is not committed.

`flutter doctor` on the checking machine reported that the Android `cmdline-tools` component is missing. Installing it is recommended (it is needed for `flutter doctor --android-licenses`).

```powershell
flutter doctor
```

```powershell
flutter pub get
```

```powershell
pip install numpy Pillow
```

## Commands

Run everything from the project root. Commands are PowerShell; the single-line ones also work in other shells.

**Status:** ✅ run successfully on 2026-12-28 (Windows 11) · ⚠️ run, with a caveat · ⛔ not run

The generators and builds were run in a throwaway copy of the project, so they did not modify this working tree.

### Run

No Android device or emulator was available while checking, so these were not run.

| Command | Purpose | Status |
|---|---|---|
| `flutter devices` | List connected devices | ✅ |
| `flutter emulators` | List Android emulators (none were configured) | ✅ |
| `flutter emulators --launch <id>` | Start an emulator | ⛔ |
| `flutter run` | Debug run with hot reload | ⛔ |
| `flutter run -d <device-id>` | Run on a specific device | ⛔ |
| `flutter run --release` | Release-mode run (debug-signed without a keystore) | ⛔ |

### Analyze and test

| Command | Purpose | Status |
|---|---|---|
| `flutter analyze` | Static analysis (`flutter_lints`) | ✅ no issues |
| `flutter test` | Unit and widget tests | ⚠️ fails with `Test directory "test" not found.`: the project has no test suite |

### Screenshot previews

| Command | Purpose | Status |
|---|---|---|
| `flutter test tool/_preview_test.dart` | Render screens and dialogs to `build/preview/*.png` | ✅ 22 images |

It uses fake billing, ad and audio services, so no device is needed. Icons are loaded from a hardcoded path, `J:\tools\flutter\bin\cache\artifacts\material_fonts\`, in `tool/_preview_test.dart`. On another machine, edit that path or the icons will not render properly.

### Levels and daily challenges

| Command | Purpose | Status |
|---|---|---|
| `dart run tool/build_levels.dart` | Regenerate and verify `assets/levels/levels.json` (**overwrites it**) | ✅ 120 levels, 0 failures, output identical to the committed file |
| `dart run tool/check_daily.dart` | Check that every daily challenge for 2026–2028 generates and solves | ✅ 1096 checked, 0 failures |
| `dart run tool/bench_gen.dart 1 5` | Time generation for a level range: `<from> <to> [maxAttempts]` | ✅ |

The difficulty curve lives in `lib/game_engine/level_plan.dart`.

### Assets

These overwrite tracked files.

| Command | Purpose | Status |
|---|---|---|
| `python tool/audio/gen_audio.py` | Synthesise sound effects and music into `assets/audio/` | ✅ |
| `python tool/images/gen_images.py` | Draw icons and splash into `assets/branding/` and `store/` | ✅ |
| `dart run flutter_launcher_icons` | Apply the launcher icon to Android | ✅ changed `values/colors.xml` |
| `dart run flutter_native_splash:create` | Apply the splash screen to Android | ✅ changed launch backgrounds and `values*-v31/styles.xml` |

Review the diff after the last two, because they rewrite Android resources.

### Build

| Command | Output | Status |
|---|---|---|
| `flutter build apk --debug` | `build/app/outputs/flutter-apk/app-debug.apk` | BUILD_DEBUG |
| `flutter build apk --release` | `build/app/outputs/flutter-apk/app-release.apk` | BUILD_APK |
| `flutter build appbundle --release` | `build/app/outputs/bundle/release/app-release.aab` | BUILD_AAB |
| `flutter build apk --release --split-per-abi` | One APK per ABI | ⛔ |
| `flutter install` | Install the built APK on a device | ⛔ |

### Maintenance

| Command | Purpose | Status |
|---|---|---|
| `flutter clean` | Delete build output (including `build/preview`) | ⛔ |
| `flutter pub outdated` | List newer dependency versions | ⛔ |

## Release configuration

Without the settings below, a release build is **signed with the debug key and shows Google's test ads**. Do not upload such a build to Play. The production commands in this section were **not run**: they need a keystore and real AdMob ids.

### 1. Signing

Create an upload keystore:

```powershell
keytool -genkeypair -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Then create `android/key.properties`. A relative `storeFile` is resolved from `android/app/`.

```properties
storeFile=C:/path/to/upload-keystore.jks
storePassword=your-store-password
keyAlias=upload
keyPassword=your-key-password
```

`key.properties` and keystores are ignored by `android/.gitignore`. Keep the keystore outside the repository and back it up.

### 2. AdMob ids

The **app id** is a Gradle property. Put it in `~/.gradle/gradle.properties` (or `android/gradle.properties`):

```properties
ADMOB_APP_ID=ca-app-pub-XXXXXXXXXXXXXXXX~YYYYYYYYYY
```

The **ad unit ids** are Dart defines (below). Test ads stay on unless `ADMOB_USE_TEST_ADS=false`.

### 3. Build

```powershell
flutter build appbundle --release `
  --dart-define=ADMOB_USE_TEST_ADS=false `
  --dart-define=ADMOB_BANNER_ID=ca-app-pub-XXXX/BANNER `
  --dart-define=ADMOB_INTERSTITIAL_ID=ca-app-pub-XXXX/INTERSTITIAL `
  --dart-define=ADMOB_REWARDED_ID=ca-app-pub-XXXX/REWARDED
```

### Build-time settings

| `--dart-define` | Default | Purpose |
|---|---|---|
| `ADMOB_USE_TEST_ADS` | `true` | Set `false` for real ads |
| `ADMOB_BANNER_ID`, `ADMOB_INTERSTITIAL_ID`, `ADMOB_REWARDED_ID` | empty (test unit) | Ad unit ids |
| `VERIFY_URL` | empty | Optional server purchase verification; falls back to Play Store checks |
| `APP_VERSION`, `APP_BUILD_NUMBER` | `1.0.0`, `1` | Version text shown in Settings |

The Android version comes from `version:` in `pubspec.yaml` (or `--build-name` / `--build-number`). The Settings text does **not** follow it automatically, so pass `APP_VERSION` and `APP_BUILD_NUMBER` to match.

### Before publishing

- The support email, privacy policy URL and terms URL in `lib/core/app_config.dart` point to `arrowescape.game`. Confirm they are real.
- Create the three premium products in Play Console with the ids above.
- Release builds use R8 shrinking; keep the WorkManager/Room rules in `android/app/proguard-rules.pro`, which prevent a crash on launch.
- `lib/core/app_config.dart` mentions `docs/RELEASE.md`, which does not exist in this project.
