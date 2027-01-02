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

The crowd of the stadiums is a Metal shader (`Crowd.metal`). If the build asks for the Metal Toolchain, run `xcodebuild -downloadComponent MetalToolchain` once; on Xcode Cloud,
`ci_scripts/ci_post_clone.sh` does it.

The app talks to the live database: sign in and read, but do not create test data.

To see a language, add the launch argument `-AppleLanguages "(fr)"`. To see the first-launch pages again, add `-intro-seen NO`.

## Where things are

- `TennisDraft/Backend`: Supabase client and public keys, `Session` (who is signed in), analytics, the models and
  reads (`Tournament`, `TournamentDetail`), the pick rules (`PickRules`, which only explain: the database decides), the
  draw as a bracket (`Bracket`), what a tournament's page shows and saves (`TournamentStore`), scoring, flags, and `Offline` (reads fall back on their last answer when the network fails; writes never do).
- `TennisDraft/Season`: the Season tab: my route on the globe (`RouteView`), my results (`ResultsView`) and the ranking. Under the globe, the line of the year (`SeasonLine`)
  and the tournaments side by side (`StopCard`) are one control: a finger on either moves the other, and the globe goes there once it stays on a stop. `GlobeView` is Apple's satellite map cut to
  the ball: the camera, the route and the stops are worked out by us (`Lens`), and so are the fingers (`Grip` holds the ground under them, `Motion` lets the ball run
  on), since the map's own come nearer the ground as they go north. The day and the night on it are the real ones, as Apple draws them.
- `TennisDraft/Design`: `Theme` (the courts: the 13 of the biggest tournaments and seven for all the others; read with `@Environment(\.theme)`), `CourtFloor`
  (the one background of every screen: change it there), `CourtArt` (the wash of a court's colours, on the pages under a grain and on the cards without; the tiles come from `ios/scripts/grains.py`), `Court` (what puts it behind a page; `CourtStack`, a navigation stack on it; `CourtList`, a list of glass cards; `CourtPage`, a page
  with a header on the court and, if needed, tabs that stay under the bar, or as high as the screen with `fits`; `Daylight`, the player's light or dark mode: it paints the court, the rest of the app is always dark), `CourtPrint` (the small court of the settings), `Glass` (cards, buttons, chips, tabs, and the three movements of the app: `.arrive`, `.move`, `.press`), `Space` (the few sizes every screen shares), `ThemeStore` (which court to paint), shared components.
- `TennisDraft/Design`, the brand: `Opening` (on a cold start we dive into a full stadium until the lines of its court become the logo;
  then the logo turns into its place on the welcome screen, or the app fades in), `UprightStadium` (that stadium, one for each Grand Slam, and its drawing in Metal, `Stadium.metal`: its stands
  and its crowd are made in code, in metres, and only its court is a picture, `opening-*` in `Tournaments/Stadiums`, without its lines), `Brand` (the logo), `Fonts` (Archivo behind `.headline`, `.body` and the other
  styles, Big Shoulders with `.display(size)` for titles and numbers; both scale with the player's text size).
- `TennisDraft/Tournaments/Cards`: the cards of tournaments, in the lists and in the Live tab. `Arena` is the table that gives each
  tournament its court and its stadium, by its theme or by a word of its name: add a tournament there, else it gets a plain hard court (Stockholm's).
  The Grand Slams and the Masters 1000 show their real stadium in 3D (`ArenaPhoto`): at night while the tournament is being played, by day the rest of the time.
  The ATP 500 and ATP 250 show theirs from straight above (`ArenaFlat`). When a stadium is large, people in its stands stand up and sit down (`StandingCrowd`).
  The pictures are in `Tournaments/Stadiums`: everyone sitting (`<court>-live` at night and `<court>-day`; `-large` and `-row` for the flat ones), everyone standing (`-up`), and who sits
  where (`-map`, whose colours are numbers: never compress it with loss). Their measures are in `ArenaPhotos` and `ArenaFlats`. To replace them, run `ios/scripts/stadiums.py` or `ios/scripts/flats.py` on
  the folder of the large ones. `ArenaPicture` reduces a picture once to the pixels of the screen and keeps it, `ArenaView`
  places it and moves its crowd, `ArenaHeader` is the same stadium at the top of the tournament's page, `CardFacts` is what a
  card says, `TournamentCard` the card, and `CardParts` its ground (the pane of every other page too), its texts and how it is pressed.
- `TennisDraft/Tournaments/CourtCard.swift`: what is under the tabs of a tournament. `HalfCourt` is a card drawn as half a court, for my
  pick (`PickCourt`) and for a place in the ranking (`RankCourt`); `StepRow` is a round of a run, `LockLine` the time left.
- `TennisDraft/AppIcon*.icon`: the app icon and its three alternates, which open in Icon Composer. The player chooses in
  Settings, where the small pictures are the `AppIconPreview-*` images.
- `TennisDraft/Auth`, `TennisDraft/Tabs`, `TennisDraft/Tournaments`: the screens. A tournament's page
  wears its own court, by day or by night after the system's light and dark.
- `TennisDraft/Backend/Tour.swift`: the tour of a player, stop by stop (`Places` has where each tournament is and the colour of its part of the season). The Season and Profile tabs read mine from the `SeasonStore`;
  `Profile/PlayerView` reads another player's, and shares `Profile/PersonParts` with my profile. Only locked picks are read.
- `TennisDraft/Auth/IntroView.swift`: the first launch, once per phone: the rules in three pages, the season, then the notifications.
- `TennisDraft/Season/RulesView.swift`: How to play. `TryIt` is the tournament to try, with made-up players: nothing is sent or saved.
- `TennisDraft/Backend/Reminders.swift`: the notifications (push): a tournament to join, a draw that is out, a player to pick, a result. The server side is
  `supabase/migrations/0026_notifications.sql` (who gets what, and when), over `0025_reminders.sql`, and `supabase/functions/send-reminders`, whose `message.ts` says which
  sentence of the String Catalog (`push.*`, `reminder.today`, `reminder.tomorrow`) the phone shows. A build on a database without 0026 has the pick reminder only.
- `TennisDraft/Localizable.xcstrings`: French (source), English, Spanish. Keys are the website's:
  `login.email` is `Text(.loginEmail)`. Copy strings from the website with
  `node ios/scripts/strings.mjs login.email login.password`.
- `TennisDraftTests`: the pick rules and the bracket. Run them with `xcodebuild ... test`, or Product > Test.

Debug builds send nothing to PostHog.
