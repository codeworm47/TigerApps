# NightClubChat mobile app

Flutter app (iOS + Android) for `../docs/REQUIREMENTS.md`: type a line, show it big, pass the phone, get a reply.

- **Firebase project:** `tigerapps-43655` (Firestore Standard, `eur3`; Anonymous Auth)
- **App id / bundle id:** `com.tigerapps.nightclubchat`
- **Suggestions API:** see `../nightclubchat.backend/README.md`

## Run

Settings and keys come from a gitignored `.env` in this folder. On a fresh clone, copy the template and fill it in:

```bash
cp .env.example .env
```

- `APP_KEY`: in the backend's `.dev.vars`
- `FIREBASE_ANDROID_API_KEY`, `FIREBASE_IOS_API_KEY`: `firebase apps:sdkconfig android` and `firebase apps:sdkconfig ios`

Don't run `flutterfire configure`: it writes the keys back into `lib/firebase_options.dart`. Run from this folder.

iOS simulator:

```bash
flutter run -d "iPhone 18 Pro" --dart-define-from-file=.env
```

Android emulator:

```bash
flutter run -d emulator-5554 --dart-define-from-file=.env
```

Boot the device first (`open -a Simulator`, `flutter emulators --launch Pixel_10`). `flutter devices` lists the ids.

## Test

```bash
flutter analyze
flutter test
```

`integration_test/full_chat_test.dart` walks a whole chat against the real backend and Firebase, checks what the server stored, then deletes the chat:

```bash
flutter test --no-uninstall integration_test -d <device-id> --dart-define-from-file=.env
```

After changing a mocked class: `dart run build_runner build`.

## Layout

| Path | Purpose |
|---|---|
| `lib/domain/models/` | `Chat`, `Message` |
| `lib/data/services/` | Anonymous sign-in, `/suggest` client (5s timeout, last 6 messages as history) |
| `lib/data/repositories/` | Firestore reads and writes, offline first |
| `lib/ui/core/` | Theme, animated background, buttons, text fitting |
| `lib/ui/features/` | Chat List and Chat View (view models + views) |
| `firestore.rules` | Security rules: owner-only access with field validation |

## Firebase

```bash
firebase deploy --only firestore,auth
```

New rules can take a few minutes to reach every server; until then writes may be refused at random.
