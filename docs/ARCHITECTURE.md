# Architektur

Stand: v0.2 (Phasen 1–4 + Spielmodi/Skill-Overlay, PLAN §11; ein eigenes Backend gibt es nicht). Ausführlicher Plan: `PLAN.md`; verifizierte Fakten über den Client: `SPIKE.md`.

## Datenfluss

```
NSWorkspace.runningApplications (KVO)
        │  LeagueProcesses (clientUxPID, gamePID)
        ▼
   AppModel ──────────────► GameflowStateMachine ──► AppMode (dormant/client/champSelect/inGame/postGame)
        │ clientUxPID                ▲                        │
        ▼                            │ phase                  ▼ champSelect
   LCUConnection                     │               ChampSelectCoordinator
   ├─ CredentialResolver (KERN_PROCARGS2 → Lockfile-Fallback)       ├─ BuildProvider (StatsKit)
   ├─ LCUClient (REST, actor)  ◄──────────────── Aktionen ──────────┤─ DataDragon / IconCache (DataKit)
   └─ LCUEventStream (WAMP, actor)                                  └─ ChampSelectPanel + ClientDockController
        └─ [5,"OnJsonApiEvent"] → URI-Filter → phase / gameflow session / champ-select session
             gameflow session → GameQueue (GameMode.classify) → AppSettings.lastQueue
                                                   │ inGame (Spielprozess läuft, LCU meist beendet)
                                                   ▼
                                          InGameCoordinator
                                          ├─ LiveClient (2999, 1 Hz, nur Änderungen)
                                          ├─ RankLookup → OPGGRankProvider (Riot-IDs aus playerlist)
                                          ├─ HotkeyMonitor (Tab, ⌥A, listen-only) → OverlayPanel (Shielding+1)
                                          ├─ SkillOrderAdvisor (abilities + Skill-Order) → Skillpunkt-Overlay
                                          └─ GameSummary → Menüleiste
```

Build-Quelle im Champ Select (`BuildLoader`): nur `OPGGBuildProvider` (OP.GG MCP, Klassen-Notation →
`OPGGNotation`, 6-h-Disk-Cache; gecacht wird erst, was sich parsen lässt). Riots Empfehlungen aus dem Client
werden nicht genutzt; ohne zugewiesene Position entscheidet OP.GGs Lane-Anteil (`RoleRates.mainRole`).
Welche Statistik (`BuildQueue`: ranked/flex/aram) und welche Importe gelten, entscheidet der erkannte
`GameMode`; nach dem Lock-in importiert `ChampSelectCoordinator+AutoImport` das Item-Set (Map des Modus).
In ARAM: Mayhem zusätzlich `AugmentBoardLoader` (App): `OPGGAugmentProvider` (liest OP.GGs Tierliste aus
der öffentlichen Champion-Seite, `OPGGAugmentPage`; das MCP-Tool liefert nur Tier 3–5) + `AugmentCatalog`
(DataKit, CommunityDragon: lokalisierter Name, Icon) → `AugmentBoard`: OP.GGs Reihenfolge (Tier, dann
Beliebtheit), pro Seltenheit. `AugmentBoard.personalised` zieht innerhalb eines Tiers vor, was der Spieler zuletzt
öfter genommen hat (`AugmentPickRecord` aus dem Match-Verlauf der LCU, geladen von `AppModel` nach dem Verbinden und
zu jedem Champ Select, gespeichert, weil die LCU im Spiel zu ist). Davor kommt, was zum aktuellen Build passt:
`BuildFocus` (App, pur) vergleicht die Data-Dragon-Tags der eigenen Items (unter 2000 Gold: des geplanten Builds) mit
Riots `augmentDisplayTags` – Schaden, Widerstand oder beides – und kennt die Augments, die ein bestimmtes Item
aufwerten. Neu geordnet wird nur, wenn die Liste erscheint, nicht während sie gelesen wird. Im Spiel zeigt `InGameCoordinator+Augments` das
Board, wenn `AugmentPickTracker` (LeagueKit, pur: Stufe 3/7/11/15 + tot/Brunnen) eine Wahl vermutet, bis zum Klick auf eine
Karte (`ClickMonitor`, läuft nur solange die Liste offen ist), höchstens 45 s ab dem letzten Reroll
(`isListDue`; die Wahl selbst bleibt bis zum Ende des Fensters offen); `AugmentLayout` füllt den freien Platz neben
den Karten mit 1–4 Spalten. Mit Tab jederzeit.

Matchup-Briefing (`ChampSelectCoordinator+Briefing`, unabhängig von den Builds): sichtbare Gegner aus
`ChampSelectSession.enemyPicks` → `LaneAssigner` (StatsKit, pur; OP.GG-Lane-Anteile aus
`OPGGLaneMetaProvider`, eine Anfrage für alle Champions) → Lane-Gegner → `OPGGMatchupProvider`
(`lol_get_lane_matchup_guide`, antwortet als **JSON**, nicht in Klassen-Notation) und, nur während des
eigenen Picks, `OPGGCounterProvider` (`weak_counters`) + `pickable-champion-ids` der LCU. `TeamProfile`/
`CompHint` (DataKit, pur) schätzen Schadensverteilung und Frontline aus Data Dragons `info`/`tags`.
Schlüssel im `ChampSelectBriefing` verhindern Arbeit bei identischen WAMP-Sessions und verwerfen späte
Antworten für einen alten Pick.

Champion-Statistik und Tipps (`ChampSelectCoordinator+Insights`): `OPGGBuildProvider` fragt in derselben
`lol_get_champion_analysis`-Anfrage wie den Build auch Tier/Rang (mit Vor-Patch-Rang), Raten, KDA, Schadensart,
Skill-Max-Order, Combos, `strong_`/`weak_counters` und fünfte/sechste Items ab (`ChampionInsight`, Cache-Schlüssel
`-v2`); `BuildLoader.insight` liest nach den Builds dieselbe gecachte Antwort. Riots Tipps und Fähigkeitsnamen
kommen aus Data Dragons `champion/<Key>.json` (`DataDragon.championDetail`, `ChampionDetail`, pro Patch auf Platte)
– nicht aus OP.GGs `lol_list_champion_details`, das Namen wie `KOG_MAW` ablehnt und dann die ganze Anfrage verwirft.
Geladen für den eigenen Champion und die sichtbaren Gegner, sobald sich der Briefing-Schlüssel ändert.

Pick- und Ban-Optionen (`ChampSelectCoordinator+Draft`, nur Summoner's Rift mit bekannter eigener Lane):
`DraftInput` (Session → Lane, eigener Champion, offener Ban/Pick, Mitspieler mit Lane, sichtbare Gegner,
Bans der Mitspieler) → `DraftSources` (parallel, jede Quelle optional): OP.GG-Tierliste (`LaneMeta`, dieselbe
Anfrage wie die Lane-Anteile), `LaneCounters` des Lane-Gegners bzw. des eigenen Picks (`weak_`/`strong_counters`),
`OPGGSynergyProvider` je Mitspieler (dessen Top-10-Partner auf der eigenen Lane), `pickable-champion-ids`
und die eigene Meisterschaft (LCU) → `PickAdvisor`/`BanAdvisor` (StatsKit, pur). Alle Faktoren sind
Prozentpunkte Siegquote, damit sie sich addieren und jeder Grund seinen Anteil zeigt: Matchup und Synergie
werden gegen die Basis-Siegquoten beider Champions normalisiert und nach Stichprobe geschrumpft
(`n/(n+1000)`). Danach liefert der Lane-Matchup-Guide das echte Duell für die fünf besten Optionen.
`ChampionDirectory` ordnet OP.GGs englische Namen den LCU-IDs zu (Data-Dragon-Namen sind lokalisiert).

ARAM-Bank (`ChampSelectCoordinator+Bench`): eigener Champion + `benchChampionIds` → nacheinander dieselbe Anfrage
wie der Build (gemeinsamer Cache, daher ist der Build nach einem Tausch sofort da); nach einem Fehler keine weitere.

Fehler und Wiederholung: `ResponseCache.load` ist der gemeinsame Weg aller MCP-Quellen zu OP.GG – frischer Cache,
sonst Anfrage, bei einem Fehler 30 s Pause pro Schlüssel und so lange eine bis zu 14 Tage alte Antwort. Session-Updates
lösen selbst keine Wiederholung aus; `ChampSelectCoordinator+Retry` fragt einmal nach der Pause alles Fehlende neu an,
„Erneut versuchen“ überspringt die Pause für die Builds. Die Mayhem-Augment-Seite behält ihr eigenes Budget.
`prepare()` vergleicht den Patch stündlich beim Verbinden, im Champ Select und beim Spielstart; `CacheManager.prune()`
löscht beim App-Start alte Patches (behält zwei) und Cache-Dateien älter als 60 Tage.

## Module

| Modul | Verantwortung | Nebenläufigkeit |
|---|---|---|
| `LeagueKit` | Prozess-Erkennung, Credentials, TLS (`LocalTrustEvaluator`), REST, WAMP, `GameflowStateMachine`, `RunePagePlanner`, `ItemSetMerger`, `ChampSelectActions` | `ClientWatcher` `@MainActor`; `LCUClient`/`LCUEventStream` sind Actors; Logik ist pur |
| `DataKit` | Data Dragon (per Patch auf Platte gecacht), Icon-Cache (`NSCache` + Disk), `TeamProfile`/`CompHint` | `DataDragon` Actor, `IconCache` `@MainActor` |
| `LeagueKit` (Live) | `LiveClient`, `LiveGameSnapshot`, `InGameAnalysis` (CS/min, Build-Fortschritt, Item-Gold) | `LiveClient` Actor, Analyse pur |
| `StatsKit` | `BuildProvider`, `OPGGClient` (MCP/JSON-RPC), `OPGGNotation`, `OPGGBuildProvider`, `OPGGRankProvider`, `OPGGMatchupProvider`, `OPGGCounterProvider`, `OPGGLaneMetaProvider`, `LaneAssigner`, `ResponseCache` | Structs + Actor (Cache) |
| `OverlayKit` | `ChampSelectPanel`, `ClientDockController` (2 Hz, nur Champ Select), `OverlayPanel` (Shielding+1, klick-durchlässig), `HotkeyMonitor`, `DockGeometry` | `@MainActor` |
| `App` | `AppModel`, `LCUConnection`, `ChampSelectCoordinator`, `InGameCoordinator`, `AppSettings`, Onboarding, Sparkle-`Updater` | `@MainActor` |

## Entscheidungen

- **Keine Timer, wenn League zu ist.** Einzige aktive Komponente ist KVO. Der Docking-Timer läuft nur
  im Champ Select; WebSocket-Reconnects nur, solange `LeagueClientUx` läuft.
- **TLS:** `SecPolicyCreateBasicX509` + gebündelte `riotgames.pem` als einziger Anker + eigene
  Host-/Port-Prüfung (`127.0.0.1`, erwarteter Port). Die SSL-Policy scheitert an der 100-Jahre-Laufzeit
  des LCU-Zertifikats.
- **WAMP:** spezifische Topics liefern auf macOS nichts → Sammel-Topic, Byte-Vorfilter auf die
  benötigten URIs, erst dann JSON-Dekodierung. Nach jedem (Re-)Subscribe wird der Zustand per REST
  nachgeladen (`LCUStreamMessage.subscribed`), damit verpasste Events keine Rolle spielen.
- **Nur eigene Daten verändern:** Runenseiten mit Präfix „Riftglass“ (nie `isDeletable == false` oder
  temporär), Item-Sets per deterministischer `uid` pro Champion. Fremde Item-Sets werden als
  `JSONValue` unverändert zurückgeschrieben, weil `PUT` die ganze Liste ersetzt.
- **Spiel-Erkennung über den Prozess**, nicht über die LCU – der Client darf sich im Spiel schließen.
- **Spielmodus aus der Queue**, nicht aus dem Live Client: die LCU kennt Queue-ID und Namen (Ranked vs.
  Flex, Mayhem vs. ARAM). Im Spiel gilt die gemerkte Lobby-Queue, wenn die Map übereinstimmt.
- **Overlays ohne Observation messen:** `OverlayPanel.update(rootView:)` tauscht den Inhalt synchron,
  damit `present` die neue Größe misst (Skill-Overlay).
- **Fixtures** liegen am Repo-Root und werden über `#filePath` gefunden (SwiftPM-Ressourcen dürfen
  nicht außerhalb des Packages liegen).
- **Gestaltung in `App/Sources/Design`:** `Palette` (Farben aus dem App-Icon; `favour`/`against` sind immer die zwei
  Seiten eines Matchups, nie Dekoration), Schriften (Avenir Next Condensed für Namen und Zahlen, SF zum Lesen,
  nichts unter 10 pt), `SheetSection` statt Cards und `Fracture`. Der Riss im `DuelHeader` ist eine Anzeige: Seine
  Position folgt der Head-to-Head-Winrate (gestreckt um 50 %, die Zahl steht immer daneben). Overlays im Spiel
  bleiben einfarbig ohne `Material`. Quellenangabe und Riot-Hinweis stehen im festen Fuß des Panels.
