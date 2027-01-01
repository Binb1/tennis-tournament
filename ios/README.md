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
- `TennisDraft/Design`: `Theme` (the courts: the 13 of the biggest tournaments and seven for all the others; read with `@Environment(\.theme)`), `CourtFloor`
  (the one background of every screen: change it there), `CourtArt` (the wash of a court's colours, on the pages under a grain and on the cards without; the tiles come from `ios/scripts/grains.py`), `Court` (what puts it behind a page; `CourtStack`, a navigation stack on it; `CourtList`, a list of glass cards; `CourtPage`, a page
  with a header on the court and, if needed, tabs that stay under the bar; `Daylight`, the player's light or dark mode: it paints the court, the rest of the app is always dark), `CourtPrint` (the small court of the settings), `Glass` (cards, buttons, chips, tabs, and the three movements of the app: `.arrive`, `.move`, `.press`), `Space` (the few sizes every screen shares), `ThemeStore` (which court to paint), shared components.
- `TennisDraft/Design`, the brand: `Stadium` (seen from above; `StadiumLook` has each
  tournament's shape and colours, the values of the website's `stadiums.ts`, and `Bowl` turns a shape into paths and seats), `Opening` (the stadium fills up on a
  cold start, then becomes the welcome screen's), `Brand` (the logo), `Fonts` (Archivo behind `.headline`, `.body` and the other
  styles, Big Shoulders with `.display(size)` for titles and numbers; both scale with the player's text size).
- `TennisDraft/Tournaments/Cards`: the cards of tournaments, in the lists and in the Live tab. `Arena` is the table that gives each
  tournament its stadium (its court, the shape of its floor, its stands, its roof), by its theme or by a word of its name:
  add a tournament there, else it gets a hard court. The Grand Slams and the Masters 1000 show their real stadium in 3D (`ArenaPhoto`, the pictures of
  `Tournaments/Stadiums`): to replace them, run `ios/scripts/stadiums.py` on the folder of the large ones. The ATP 500 and ATP 250 show a picture from
  straight above (`ArenaFlat`, its table written by `ios/scripts/flats.py`; without pictures, a tournament is still drawn), where some people stand up now and then (`StandingCrowd`, `Crowd.metal`:
  building it needs Xcode's Metal Toolchain, `xcodebuild -downloadComponent MetalToolchain`). `ArenaPicture` draws a stadium once and keeps the picture, with its floor of acrylic, clay or grass (`CourtSurface`, in `Design`), `ArenaView`
  places it and has its crowd, `ArenaHeader` is the same stadium at the top of the tournament's page, `CardFacts` is what a
  card says, `TournamentCard` the card, and `CardParts` its ground (the pane of every other page too), its texts and how it is pressed.
- `TennisDraft/Tournaments/CourtCard.swift`: what is under the tabs of a tournament. `HalfCourt` is a card drawn as half a court, for my
  pick (`PickCourt`) and for a place in the ranking (`RankCourt`); `StepRow` is a round of a run, `LockLine` the time left.
- `TennisDraft/AppIcon*.icon`: the app icon and its three alternates, which open in Icon Composer. The player chooses in
  Settings, where the small pictures are the `AppIconPreview-*` images.
- `TennisDraft/Auth`, `TennisDraft/Tabs`, `TennisDraft/Tournaments`: the screens. A tournament's page
  wears its own court, by day or by night after the system's light and dark.
- `TennisDraft/Localizable.xcstrings`: French (source), English, Spanish. Keys are the website's:
  `login.email` is `Text(.loginEmail)`. Copy strings from the website with
  `node ios/scripts/strings.mjs login.email login.password`.
- `TennisDraftTests`: the pick rules and the bracket. Run them with `xcodebuild ... test`, or Product > Test.

Debug builds send nothing to PostHog.
