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

To see a court or a language, add launch arguments: `-theme usopen` (`ao`, `clay`, `wimbledon`),
`-AppleLanguages "(fr)"`.

## Where things are

- `TennisDraft/Backend`: Supabase client and public keys, `Session` (who is signed in), analytics.
- `TennisDraft/Design`: `Theme` (the 13 courts, read with `@Environment(\.theme)`), `ThemeStore` (which one to paint),
  court drawing, shared components.
- `TennisDraft/Auth`, `TennisDraft/Tabs`: the screens.
- `TennisDraft/Localizable.xcstrings`: French (source), English, Spanish. Keys are the website's:
  `login.email` is `Text(.loginEmail)`. Copy strings from the website with
  `node ios/scripts/strings.mjs login.email login.password`.

Debug builds send nothing to PostHog.
