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
  reads (`Tournament`, `TournamentDetail`), the pick rules (`PickRules`, which only explain: the database decides), the
  draw as a bracket (`Bracket`), what a tournament's page shows and saves (`TournamentStore`), scoring, flags, and `Offline` (reads fall back on their last answer when the network fails; writes never do).
- `TennisDraft/Design`: `Theme` (the 13 courts: a surface and an accent; read with `@Environment(\.theme)`), `Court`
  (the background of every screen, and `CourtStack` and `CourtList`, a navigation stack and a list of frosted cards on
  it), `Space` (the few sizes every screen shares), `ThemeStore` (which court to paint), shared components.
- `TennisDraft/Design`, the brand: `Stadium` (seen from above; `StadiumLook` has each
  tournament's shape and colours, the values of the website's `stadiums.ts`, and `Bowl` turns a shape into paths and seats), `Opening` (the stadium fills up on a
  cold start, then becomes the welcome screen's), `Brand` (the logo, and Big Shoulders for the few big titles and numbers).
- `TennisDraft/AppIcon*.icon`: the app icon and its three alternates, which open in Icon Composer. The player chooses in
  Settings, where the small pictures are the `AppIconPreview-*` images.
- `TennisDraft/Auth`, `TennisDraft/Tabs`, `TennisDraft/Tournaments`: the screens. Standard iOS components on the court:
  lists, large titles, the system's light and dark. A tournament's page wears its own court.
- `TennisDraft/Localizable.xcstrings`: French (source), English, Spanish. Keys are the website's:
  `login.email` is `Text(.loginEmail)`. Copy strings from the website with
  `node ios/scripts/strings.mjs login.email login.password`.
- `TennisDraftTests`: the pick rules and the bracket. Run them with `xcodebuild ... test`, or Product > Test.

Debug builds send nothing to PostHog.
