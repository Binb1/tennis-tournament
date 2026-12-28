# Tennis Draft for iPhone

SwiftUI app, iOS 26 and later. A second client of the website's Supabase backend: the rules stay in Postgres.

## Build and run

Open `TennisDraft.xcodeproj` in Xcode 27 and run, or from the repo root:

```sh
xcodebuild -project ios/TennisDraft.xcodeproj -scheme TennisDraft -derivedDataPath ios/build \
  -destination 'platform=iOS Simulator,name=iPhone 17' build
xcrun simctl install booted ios/build/Build/Products/Debug-iphonesimulator/TennisDraft.app
xcrun simctl launch booted com.tennisdraft.moqa.studio
```

The app talks to the live database: sign in and read, but do not create test data.

To see a language, add the launch argument `-AppleLanguages "(fr)"`.

## Where things are

- `TennisDraft/Backend`: Supabase client and public keys, `Session` (who is signed in), analytics, the models and
  reads (`Tournament`, `TournamentDetail`), scoring, flags.
- `TennisDraft/Design`: `Theme` (the 13 courts, each one a colour: the app tint, and a wash behind the top of a screen;
  read with `@Environment(\.theme)`), `ThemeStore` (which one to paint), shared components.
- `TennisDraft/Auth`, `TennisDraft/Tabs`, `TennisDraft/Tournaments`: the screens. Standard iOS components: `List`,
  `Form`, large titles, the system's light and dark. A tournament's page wears its own court's colour.
- `TennisDraft/Localizable.xcstrings`: French (source), English, Spanish. Keys are the website's:
  `login.email` is `Text(.loginEmail)`. Copy strings from the website with
  `node ios/scripts/strings.mjs login.email login.password`.

Debug builds send nothing to PostHog.
