# Kizuna mobile 0.3.1 beta

By default, explore episode tracking with three fictional series. Tap + to finish Cloud Garden, then tap minus to undo. The preview keeps changes in memory. It needs no login, server, analytics or API key.

## Run on Android

Use Flutter 3.44.4, JDK 17 and an Android device or emulator. Initial tool and dependency downloads require internet.

```sh
flutter pub get
flutter test
flutter run
```

## Full client

With authorized access to a compatible API, launch with
`flutter run --dart-define=API_BASE_URL=https://your-api.example`.
Use the origin without a trailing slash. Never pass secrets in build arguments. The connected client uses the KIZUNA catalogue for anime, manga and discovery. Legacy JSON fields named anilist_id and mal_id carry KIZUNA identifiers. External list imports are disabled in this beta. The backend, real subscriptions and signing credentials are separate.

## Build 13

The GitHub beta is free. Use **Continue as guest** for offline tracking or **Create an account** with an invited address. Verify the link from your inbox before joining the community. Existing testers should update to accept the current rules before posting. The account settings screen asks for your password before permanent removal. Profile > Safety lists blocked users and contact options. Open another profile to report or block a user.

The preview application ID is com.kizuna.preview so local builds can coexist with the beta. For the beta variant, change the application ID to com.kizuna.beta and replace the label and URI scheme in AndroidManifest.xml with Kizuna Beta and kizuna-beta. Set your own signing information in android/key.properties. Build with flutter build apk --release --dart-define=API_BASE_URL=https://kizuna-free-beta.onrender.com. You cannot update an installed official APK with a different signing key. No signing credentials are distributed.

The Play bridge is excluded from the GitHub APK. Building it requires Gradle property kizunaPlay=true and Flutter define PLAY_STORE=true. A matching authorized service and store setup are required. No purchase can unlock membership locally.

## Using the app

Home > For You opens free anime and manga recommendations. The server returns catalogue picks for new accounts and uses completed titles where available. Plus accounts use the Kizuna Ni endpoint. Profile > Settings > Kizuna Plus shows membership status. Purchases remain off in the free beta.

Use Social > Discover > Load more anime for another catalogue row. On Android press Back twice within two seconds to leave a root screen. Nested pages and dialogs still use a single Back. Account deletion is under Profile > Settings > Account settings.

## Guest library

For closed testing, add `--dart-define=INVITE_ONLY=true` to the connected build. This hides registration in the client. The server controls actual registration access independently. Tap **Continue as guest** to search the bundled December 2026 catalogue, add titles and log episodes or chapters without contacting a server. Tap a saved title to edit the count or remove it. Guest progress is shared by anyone using this app on this device. It is separate from account data and is lost if app data is cleared. Guest mode has no social features or rewards.

The offline index uses title facts from [Wikidata](https://www.wikidata.org/wiki/Wikidata:Licensing) under CC0 with local numeric identifiers. Coverage and episode counts can be incomplete. Test guest tracking and session recovery with `flutter test test/guest_test.dart test/session_test.dart`.

## What changed in 0.3.0

The connected app adds an illustrated Home screen, anime and manga shelves, a Social tab, a Library and profile themes. The two bundled illustrations are AI-generated for Kizuna. Title cards are original scenery supplied by the server.

Verified accounts can open Play for five daily trivia questions, progress missions, streaks, XP, levels and badges. The server awards Kizu Coins and saves cosmetic inventory. Frames, name colors and backgrounds appear on your own profile. The weekly quiz leaderboard is opt-in. Days reset at midnight UTC and weeks start on Monday. This beta has no coin checkout or live ads.

The connected experience requires a compatible backend with authenticated POST routes under `/api/v1/play/` for `session`, `answer`, `style` and `ranking`. The offline demo stays limited to tracking. Run `flutter test test/play_test.dart` to exercise the new screens using sample data.

## Distribution

Original client code is licensed under [GPL-3.0-only](LICENSE). Third-party packages retain their own licenses. See [dependency inventory](DEPENDENCIES.md). No trademark license is granted for the Kizuna name or logo.

The private backend, official signing keys and production services are outside this repository. No APK is included. The beta APK was tested for startup on an Android emulator. Physical device testing is pending.
