# Privacy

Riftglass has no account, no backend, no analytics and no telemetry. Logs go only to the macOS unified
log (`os.Logger`) and never contain client tokens.

## What stays on your Mac
- The League client's local API (LCU) on `127.0.0.1`: champ select, rune pages, item sets, region,
  and the augments you took in your recent ARAM: Mayhem games (match history; game ID, champion and augment IDs
  of up to 50 games are stored in the settings and never sent).
  The auth token is read from the client's process arguments and only kept in memory.
- The Live Client Data API on `127.0.0.1:2999` during a game.
- The keys Riftglass listens for (Tab and the overlay shortcut) and, only while the ARAM: Mayhem augment list is
  open, the position of left clicks – to notice that you chose or rerolled a card. Neither is stored nor sent.
- Settings in `UserDefaults`, caches in `~/Library/Caches/Riftglass` and
  `~/Library/Application Support/Riftglass`.

## What is sent over the network
| Recipient | When | Data |
|---|---|---|
| OP.GG (`mcp-api.op.gg`) | champ select | champion name and role |
| OP.GG (`op.gg`, public champion page) | ARAM: Mayhem champ select or game, at most one answered request per champion in 6 hours (without any answer, e.g. offline, retried after a minute at the earliest) | champion ID |
| OP.GG (`mcp-api.op.gg`) | champ select, if "Matchup-Briefing" is on | your champion, the enemy lane champion and the role (no names or IDs of players) |
| OP.GG (`mcp-api.op.gg`) | champ select, if "Pick & ban options" is on | the tier list (no parameters), champion names and roles of your team and of visible enemies (no names or IDs of players); your mastery is read from the local client and never sent |
| OP.GG (`mcp-api.op.gg`) | ARAM champ select with a bench, if "Pick & ban options" is on | names of your champion and the champions on the bench |
| OP.GG (`mcp-api.op.gg`) | game start, if "Ränge über OP.GG laden" is on | Riot IDs (name#tag) of the players in your game, region |
| Riot Data Dragon (`ddragon.leagueoflegends.com`) | when the client connects or the menu bar shows recent games; artwork when a champion is first shown | nothing personal (static files; the request names the champion) |
| GitHub (`raw.githubusercontent.com`, releases) | update check | standard Sparkle request (app version, macOS version) |

You can turn off the rank lookup in Settings → "Im Spiel".
