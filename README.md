# ReelCast (Flutter)

Fishing forecast app. One codebase for **Android phone, iPad/iPhone and Mac**. Built against Flutter 3.38.

## Features
- **Map:** fish pins coloured by the live fishing score. Spots come from local picks, OpenStreetMap and your own pins (long-press the map).
- **Spot sheet:**
  - weather, wind, swell, water temperature, UV, sun times and moon;
  - tide state with the next highs and lows;
  - a 0–100 score with the reasons behind it, plus safety warnings;
  - best bait, and species cards with game-style fish art, sizes, bait, tips and DFFE rules.
- **Heat zones:** a map overlay of where catches are most likely, with a 72-hour time slider.
- **Forecast:** 14 days, the best 3-hour window each day, and an hourly chart and table. You can pick the weather model: ECMWF, GFS, ICON or Best match.
- **Go:**
  - a 14-day calendar of good days, and the best sessions for the hours you have;
  - your spots ranked for the chosen day;
  - a game plan: target fish, bait, rig drawings and an hour-by-hour timeline that follows the tide;
  - saved plans with tick-off steps, reminders and a warning when the forecast changes.
- **Live session:** score, tide and wind now, a bait timer, one-tap catch logging and a catch animation. Saves to the trip log.
- **Bite clock, badges, animated scenes.** Animations stop when the phone's reduced-motion setting is on.
- **Prep:**
  - native scheduled notifications (they fire with the app closed);
  - an automatic reminder the evening before each good day;
  - a packing checklist.
- **Gear:** a gear locker that tracks trips, fish, biggest catch and badges per rod/reel. Also a trip log and a Fish-dex.
- **Accounts:** email sign-up via Firebase (Google and Apple optional), live sync between devices, email confirmation, password reset, account deletion and text backup. Without Firebase settings, the app runs in guest mode and saves on the device.
- **Map styles:** Clean, Satellite, Terrain, Streets and Night, with hideable controls, sea marks, spot names, grouped pins, scale bar and shaded no-fishing zones.

Data sources: Open-Meteo (weather, marine and tide), OpenStreetMap Overpass (spots), Nominatim (search). All free and keyless.

## Run it
```bash
flutter pub get
flutter run                 # pick a device
```

### Android phone
1. On the phone, enable Developer options and turn on **USB debugging**, then plug it in.
2. Install with `flutter run --release`, or:
   ```bash
   flutter build apk --release
   adb install -r build/app/outputs/flutter-apk/app-release.apk
   ```

### Mac
```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer   # once
sudo xcodebuild -runFirstLaunch                                    # once
flutter build macos --release
open build/macos/Build/Products/Release/ReelCast.app               # drag to Applications
```

### iPad / iPhone
1. Open `ios/Runner.xcworkspace` in Xcode.
2. Go to **Runner → Signing & Capabilities**, set **Team** to your Apple ID (a free account works), and use a unique bundle ID if Xcode complains.
3. Plug in the iPad, then on the iPad turn on **Settings → Privacy & Security → Developer Mode**.
4. Run `flutter run --release -d <ipad>`, or press ▶ in Xcode.
5. With a free Apple ID, the app expires after 7 days. Re-run it to renew. A paid developer account ($99/yr) lasts a year and allows TestFlight.

## Turn on accounts (Firebase, free)
1. Create a project at https://console.firebase.google.com.
2. **Authentication > Sign-in method:** enable **Email/Password**.
3. **Firestore Database > Create database**, production mode, region `africa-south1`. Paste `firestore.rules` into the **Rules** tab and publish.
4. **Project settings > Add app > Android**, package `com.adriaanvanwyk.reelcast`. Download `google-services.json`.
5. Copy its values into the `defaultValue`s in `lib/firebase_options.dart`:
   `current_key` = API key, `project_id`, `project_number` = sender ID, `mobilesdk_app_id` = Android app ID.
   These values are public identifiers. `firestore.rules` is what protects the data.
6. iPad/Mac: add an Apple app with the same bundle ID and fill in the Apple app ID. On macOS also add **Keychain Sharing** in Xcode.

**Google button (optional):** enable Google in step 2, add the release key's SHA-1 to the Android app, and fill in the web client ID.
**Apple button (optional):** needs a paid Apple Developer account, then `--dart-define=FB_APPLE_SIGN_IN=true`.

Test locally without a real project: `firebase emulators:start --project demo-reelcast`, then run with `--dart-define=FB_EMULATOR=127.0.0.1` and dummy `FB_*` values.

## Notes
- Spot photos come from Wikimedia Commons under CC licences, credited in `lib/data/spot_photos.dart` and in the app.
- Fish photos come from iNaturalist under CC BY, CC BY-SA or CC0. Credits are in `lib/data/fish_photos.dart` and under each photo; keep them there.
- Tide comes from an ~8 km model. Use it as a guide, not for navigation.
- The species guide covers South African waters. Check current DFFE rules before you keep fish, and carry your permit.
- Tests: `flutter test` covers moon phase, tides, scoring, species and sprites.
