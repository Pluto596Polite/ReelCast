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
- **Prep:**
  - native scheduled notifications (they fire with the app closed);
  - an automatic reminder the evening before each good day;
  - a packing checklist.
- **Gear:** a gear locker that tracks trips, fish, biggest catch and badges per rod/reel. Also a trip log and a Fish-dex.
- **Accounts:** Apple, Google and email via Firebase, synced through Firestore. Without Firebase, the app runs in guest mode and saves on the device.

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
2. **Authentication → Sign-in method:** enable **Google**, **Email/Password** and **Apple**.
3. **Firestore Database → Create.** Paste these rules:
   ```
   rules_version = '2';
   service cloud.firestore {
     match /databases/{db}/documents {
       match /users/{uid}/{doc=**} { allow read, write: if request.auth != null && request.auth.uid == uid; }
     }
   }
   ```
4. Generate the config. This overwrites `lib/firebase_options.dart`:
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure --platforms=android,ios,macos
   ```
5. **Google on iPad/Mac:** copy `REVERSED_CLIENT_ID` from `ios/Runner/GoogleService-Info.plist` into `CFBundleURLTypes` in `ios/Runner/Info.plist`, and do the same for macOS.
6. **Google on Android:** add your SHA-1 to Firebase → Project settings → Android app. Get it with `cd android && ./gradlew signingReport`.
7. **Apple:** needs a paid Apple Developer account.
   - In Xcode, add the **Sign in with Apple** capability to the iOS and macOS targets.
   - For Android, also set up the Services ID and key in Firebase → Apple provider.
8. On macOS, also add **Keychain Sharing** in Xcode. Firebase Auth needs it.

## Notes
- Tide comes from an ~8 km model. Use it as a guide, not for navigation.
- The species guide covers South African waters. Check current DFFE rules before you keep fish, and carry your permit.
- Tests: `flutter test` covers moon phase, tides, scoring, species and sprites.
