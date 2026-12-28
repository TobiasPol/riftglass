# Riftglass

Native macOS companion app for League of Legends (Blitz.gg/OP.GG-like, within Riot's rules). Reads only
local Riot APIs (LCU, Live Client Data API on 2999). Plan: `docs/PLAN.md`; verified facts about the real
client: `docs/SPIKE.md` – trust SPIKE.md over community docs.

macOS 14+ on arm64, Swift 6 with strict concurrency. There is no backend and no Riot API key.
`docs/ARCHITECTURE.md` describes the packages.

## Commands
- `scripts/build.sh` — generate Xcode project + build app (signed; add `CODE_SIGNING_ALLOWED=NO` unsigned)
- `scripts/test.sh` — `swift test` for all packages
- `scripts/test-app.sh` — unit tests of the app target (`App/Tests`, unsigned)
- `scripts/lint.sh` — SwiftFormat check + SwiftLint strict (`--fix` to format)
- `scripts/check-l10n.sh` — after a build: every extracted UI string has a German translation
- `scripts/release.sh <version>` — Developer ID build, notarize, DMG, appcast (see docs/RELEASING.md)
- `scripts/spike/*.sh` — need a running League client; never print tokens

## Rules
- Never log or persist LCU tokens; `--riotgamesapi-settings` contains foreign tokens – never read it.
- Import only touches Riftglass-owned data: rune pages named `Riftglass…`, item sets with uid prefix
  `52494654-474c-4153-53`. `DELETE /lol-perks/v1/pages` only with an ID.
- WAMP: subscribe to `OnJsonApiEvent` after the welcome frame; specific topics deliver nothing on macOS.
- The LCU is closed during games on macOS – in-game data only from the Live Client API (2999).
- In-game overlays must use `CGShieldingWindowLevel() + 1` (`.screenSaver` is below the game).
- OP.GG MCP answers in a class notation, not JSON – parse with `OPGGNotation`.
- OP.GG is the only source of builds, roles and augments; never add Riot's client recommendations
  (`recommended-pages`, `recommended-champion-positions`) back, not even as a fallback.
- Within an OP.GG tier the in-game augment list may be reordered by the player's own items and past picks
  (`AugmentBoard.personalised`) – never across tiers, never by enemy data or results (docs/COMPLIANCE.md).
  Optional single-shot `ScreenCaptureKit` + `Vision` OCR (`AugmentCardScanner`) highlights offered Mayhem
  augment cards directly when Screen Recording permission is granted (never video recording).
- Mayhem augments come from the op.gg page (`OPGGAugmentPage`), not from `lol_list_aram_augments` – the
  MCP tool only returns tiers 3–5 and omits the champion's best augments. Rank by OP.GG's `tier` (0 = S),
  never by `performance`; `popular` is a score, not a pick share. This page is the only one Riftglass reads.
- Forbidden features (docs/COMPLIANCE.md): enemy ult/spell timers, memory reading, injection, input automation.
- Fixtures must be anonymized (`scripts/spike/lib.sh: anonymize`).
- UI strings are English literals (`Text("…")`, `String(localized:)`), German goes into
  `App/Sources/Localizable.xcstrings`; never build UI text with `+` (concatenated strings aren't localized).
