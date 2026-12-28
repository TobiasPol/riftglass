# Changelog

## 0.11.0
- **Native docked companion panel.** Follows League's client smoothly via Accessibility notifications (`AXObserver`)
  across moves, resizes and macOS Spaces, stays docked outside champ select (optional), docks on either edge with a
  collapse handle, and yields when other windows cover the client.
- **Instant loading-screen ranks.** Preloads ranked stats directly from the LCU at game start (falling back to OP.GG
  with a dedicated limiter and 30-minute cache) and shows a centred banner at the top of the loading screen before
  spawn, never colliding with augment cards.
- **ARAM: Mayhem – live augment card highlighting.** With Screen Recording allowed, Riftglass takes a single
  screenshot of the 3 offered cards (never video) and uses on-device Vision OCR to highlight the strongest pick or
  suggest a reroll right above the cards, falling back cleanly to a compact 2-column side list.
- **Just-in-time HUD & ultrawide layout.** Strict overlay priority prevents overlap and loading-screen flashes. On
  21:9 ultrawide monitors the Tab overlay docks in the right wing beside the scoreboard; the skill hint is a minimal
  keycap pill; a fountain pill signals when your next planned item can be bought.
- **Reliability & polish.** Scoped champ-select cancellation and generation guards prevent stale build flashes;
  manual imports are preserved across updates; Mayhem spells auto-import even when runes are disabled;
  keyboard-layout-aware shortcut key; cross-locale recent-game artwork; shared OP.GG request throttling; automatic
  memory cache cleanup after games.

## 0.10.0
- **New look.** Riftglass now takes its colours and its fracture from the app icon. In champ select the header puts
  your champion's artwork against your lane opponent's; the crack between them gives the side with the better
  head-to-head win rate more room. Cyan always means in your favour and red against you, also for red-green
  colour-blind players. The Tab overlay, rank banner, skill hint, augment list, menu bar and setup window match.
- **The build comes first.** After lock-in the build is at the top instead of below the briefing, with a tab per
  option, and the import buttons stay at the bottom of the panel wherever you scroll. They import the option shown.
- **Menu bar:** your last game over its champion's artwork, the games before it with icons. Settings are split into
  tabs.
- **ARAM: your champion and the bench.** Champ select lists OP.GG's ARAM tier and win rate for your champion and
  everything on the bench. Swapping to a bench champion shows its build at once. Part of the pick & ban options.
- **ARAM: Mayhem – a list that covers the offer.** Instead of four augments per rarity the in-game list shows all of
  OP.GG's tiers S to 2 that fit beside the cards (up to four columns on a wide screen). It says when it is
  complete, so an augment that is missing is a weaker one. Tab and champ select list five per rarity.
- **The list follows your game.** Within a tier, augments that go with your items come first, marked "◆": damage or
  resilience, whichever you are building, and upgrades of an item you have or plan. Before you have bought much, the
  planned build counts.
- **Your own picks count.** After that, augments you took in recent Mayhem games come first, marked "2×". They
  come from the client's match history and stay on your Mac.
- **An augment choice you skipped comes back.** Leaving the fountain without clicking a card no longer counts as
  chosen; the list shows again at your next death.
- **No more flashing augment list** when you level up just as you leave the fountain; that choice comes up at your next
  death. A click in the first three seconds, still meant for the fight, no longer hides the list.
- **The augment list goes away sooner:** as soon as you click a card, at the latest 45 seconds after it
  appeared or after your last reroll, instead of staying for the whole death. With several choices waiting it stays
  for each of them; <kbd>⌥A</kbd> brings it back.
- **Recent form in the menu bar**: average KDA, CS/min and kill participation of your last games.
- **Matchups for champions with several words in their name – fixed.** The matchup card, matchup build and
  head-to-head never loaded for Lee Sin, Miss Fortune, Wukong, Master Yi, Twisted Fate and seven others,
  neither as your pick nor as the opponent.
- **Build progress understands transformed and upgraded items.** Muramana, Seraph's Embrace, Fimbulwinter and
  Diadem of Songs count as the item you bought, a used-up Tear and upgraded boots stay done, and "Next" only
  names items the shop sells.
- **Failed loads recover by themselves.** When OP.GG or Data Dragon does not answer, Riftglass says so, retries
  every half minute and offers "Try again"; before, the panel stayed empty until you changed champion. Answers up to
  two weeks old bridge an outage, and an outage no longer causes a request on every champ-select update.
- **New patches without a restart.** The app now notices a new patch while it keeps running; new champions
  showed up as unknown before.
- The skill hint can no longer stay on screen after an ARAM: Mayhem game ends with the augment list open.
- Reconnecting after a crash no longer records the same game twice, and the region is found when the login
  takes longer.
- Objective timers are translated; one incomplete augment entry no longer hides the whole list; caches of old
  patches are cleaned up.

## 0.9.0
- **Champ select: champion stats card.** Next to the builds, your champion's OP.GG tier with its rank in the
  lane and the trend since the last patch, win/pick/ban rate, KDA, damage type, difficulty, the ability max
  order with ability names, OP.GG's skill combos, the three lane matchups it wins and loses (outlined when that
  champion is already in the enemy team) and late-game item options with their win rates. It comes from the
  same OP.GG request as the build, so no extra traffic.
- **Champion tips.** Riot's tips (Data Dragon, in the app's language) for playing your champion, against your
  lane opponent (open) and against every other visible enemy (collapsed). Part of the matchup briefing setting.
- **More team hints.** The Teams card now also notes when your own team leans on one damage type and when the
  enemy has three or more durable champions (up to three hints instead of two).

## 0.8.0
- **Champ select: lane switcher, stat shards and matchup builds.** Switch between all five lanes in the docked
  panel to compare role-specific OP.GG builds and matchup briefings. Build cards now show the three stat
  shards beneath the runes with tooltips, and surface a matchup-specific build from OP.GG's lane guide
  alongside the general build whenever its runes, items, spells or skill order differ.
- **In game: recipe-aware item gold, objective timers and Flex ranks.** The Tab overlay subtracts owned
  component and sub-component costs and your current gold to show `(Ready)` or the remaining gold needed for
  the next planned item. Active respawn countdowns for Dragon, Elder Dragon (including after the 4th team
  elemental drake / Dragon Soul), Baron and Inhibitors appear in the Tab overlay (toggleable in Settings).
  Ranked Flex games now look up Flex ranks first (falling back to Solo rank when unranked in Flex) and show
  each player's win rate and game count.
- **Post-game recap and session history.** After a match, the menu bar popover enriches the summary from the
  client's end-of-game scoreboard with Win/Loss, kill participation, damage share and vision score, keeps a
  W–L tally and history of your last 10 games across restarts, and adds an `Updates` button.
- **Settings, overlay preview and diagnostics.** Adjust the skill-point hint height (10 %–40 %) and test both
  overlays out of game with a 5-second live preview, choose the augment overlay shortcut (`⌥A`, `⌥G`, `⌥Z`,
  `⌥X`, `⌥M`), override the region manually if needed, and inspect or clear on-disk caches under Diagnostics &
  Cache.
- **Reliability and bug fixes.** Fixed skill-order advice for form-swapping champions (Elise, Nidalee, Jayce),
  URF levels above 18 and deviated skill paths; hardened LCU WebSocket reconnection, Live Client polling,
  case-insensitive Data Dragon keys, corrupt disk-cache recovery, multi-monitor overlay placement and
  plain-Tab hotkey detection.

## 0.7.0
- **Pick and ban options in champ select.** While your ban is open, five ban options: strong champions the
  enemy is likely to pick (OP.GG win, pick and ban rate), champions in your lane weighted higher, and the
  champions that beat your declared pick. Until you lock in, pick options for your lane, each with the
  reasons behind it: lane strength, head-to-head against your (likely) lane opponent, duo synergy with your
  teammates, what your team lacks (magic or physical damage, frontline) and your own champion mastery –
  champions you have barely played rank lower, because players below ~12k mastery win ~44 % instead of
  ~51 %. Matchup and synergy are measured against both champions' usual win rates, so a strong champion
  is not mistaken for a counter. After the lock-in: your champion's duo win rate with each ally.
  Options only – Riftglass never hovers, bans or locks anything. Can be turned off in the settings.
- The counter list during your pick is now part of the pick options.

## 0.6.0
- **ARAM: Mayhem augments were wrong and nearly the same for every champion – fixed.** OP.GG's API only
  hands out the three weakest tiers of its augment list, and Riftglass ranked that remainder by a
  "performance" score that favours the same generic augments everywhere (Hand of Baron, Stats!, Omni
  Soul). The list now comes from OP.GG's champion page with all tiers and shows OP.GG's own tier (S, 1–5)
  per rarity: Garen gets Spin To Win, Kog'Maw his on-hit augments. The pick share is gone – that number
  never was one.
- **Builds come from OP.GG only.** Riot's recommendations from the client are no longer shown or used as a
  fallback; without an assigned lane (blind pick, custom) OP.GG's most played lane for the champion decides.
- Swapping lanes in champ select now loads the build, matchup and counters for the new lane.
- Build progress in the Tab overlay counts core items and boots plus one of the "Then" options. Starter
  items and all three alternatives used to count, so a finished build read 5/8 with a sold Doran's item as
  "next". A build left over from another champion is no longer shown.
- The skill-point hint recovers when OP.GG is briefly unreachable at game start (it used to stay off for
  the whole game) and uses the champion's usual lane when the game reports none.
- An error text from OP.GG is no longer cached for six hours as if it were data.
- No lane guess for an enemy who is never played in the remaining lane; lane shares refresh every 6 hours.
- The win rate on the build card is labelled as what it is: the core item path's.

## 0.5.1
- Riftglass no longer registers as a game. macOS showed a rocket in the menu bar in place of the
  Riftglass ◇ icon; the app category is now Utilities.

## 0.5.0
- Riftglass is now in **English and German** and follows your macOS language (per app: System Settings →
  General → Language & Region → Applications). Champion, item, rune and augment names follow it too.
- ARAM: Mayhem: the augment list now sits **left of the selection cards** as one narrow column instead of
  covering the middle card at the top. **⌥A** hides it until the next choice or shows it any time; there is
  also a switch in the menu bar.
- ARAM: Mayhem: a choice is no longer lost when you reach a new level just before leaving the fountain –
  each choice must have been open for 5 seconds to count as made.
- ARAM: Mayhem: the skill-point hint steps aside while the augment list is shown (it covered the card
  description), and the rank banner sits right of the cards.
- Rank banner waits for the game to start (a long loading screen used to let it expire unseen).
- Fewer requests: ranks that can't be found are given up after three tries instead of every 30 seconds.

## 0.4.0
- ARAM: Mayhem in game: the champion's strong augments per rarity (Prismatic, Gold, Silver) appear at the
  top of the screen whenever an augment choice is likely open – at the start and after levels 7, 11 and 15,
  while dead or in the fountain. Icons and names match the client; grades S/A/B/C from OP.GG performance,
  plus pick share. Also in the Tab overlay. Toggle in settings. The offered cards are not read.
- Champ select (Mayhem): augment card ranked the same way, per rarity, instead of by popularity.
- Fix: no rune import in ARAM: Mayhem (runes are disabled in the mode).

## 0.3.0
- Champ select: matchup briefing with your likely lane opponent (inferred lanes are marked "vermutlich"),
  matchup tips and head-to-head win rate from OP.GG, counter picks during your own pick turn, and a
  team-comp summary (damage split, frontline). Only locked champions are used; toggle in settings.
- Fix: "Einstellungen …" in the menu bar opens the Settings window in front of other apps.

## 0.2.0
- Game mode detection from the client's queue (Ranked Solo/Flex, Normal, Swiftplay, ARAM,
  ARAM: Mayhem, Arena, URF, One for All, Ultimate Spellbook, Nexus Blitz, Brawl, Swarm, League Classic).
- Builds per mode: OP.GG Ranked, Flex and ARAM statistics; Mayhem shows the champion's most picked augments.
  Modes without data (Arena, League Classic, …) say so instead of importing wrong pages.
- Item sets are bound to the mode's map (ARAM sets no longer replace the Summoner's Rift set).
- Automatic import after lock-in: item set on by default, runes and spells opt-in.
- In game: skill-point hint above the ability bar showing which ability to level next.

## 0.1.0 – first public release
- Champ select panel docked to the client: OP.GG build with win rate, Riot recommendations,
  one-click import of runes, summoner spells and item sets (own pages and sets only).
- In game: Tab overlay with ranks (OP.GG), KDA, CS, CS/min vs. role guide value, build progress;
  rank banner at game start; optional item-gold estimate (off by default).
- Post-game summary in the menu bar.
- Onboarding with Input Monitoring setup, launch at login, Sparkle auto-updates.
