# BLAST Through Buildings! — notes (place 127287932283027)

Creator: Houston Games · Universe: 10765942485 · PlaceVersion verified: 596 (22/12/2026)
Script: `games/blast_through_buildings.lua` (v1.0) · control `FrutuosoBlastControl` in
`FrutuosoBlastState` · prefs `FrutuosoBlast/prefs.json`

## Game loop (verified live)

The player owns a plot in `workspace.GrassDistrict.Plots[PlotIndex]` with:

| Part | What it does |
|---|---|
| `CannonAnchor` → ProximityPrompt `Fire` | Fires the cannon along -Z. `ShotActive` stays true ~5.6 s; buildings from `Rules.Course` (228) break and pay `Cash`. Prompt `Enabled` only within 9 studs. |
| `ForgeSpot` (billboard "Train") | Standing on it sets `Station = "Forge"`: `ScoopSize` (cannon power) grows every 0.62 s (`Rules.ForgeInterval`). |
| `ScoopSpot` (billboard "Scoop") | Standing on it sets `Station = "Scoop"`: `Powder` grows (`Rules.ScoopInterval`). |
| `CannonWorkshop.CraftPad` → `ApplyCannonScrap` | Applies scrap to the cannon craft (`plot.CannonWorkshopProgress`, e.g. `Silver:0.32`). |
| `ForgeUpgradeAnchor` / `workspace.YourForgeUpgrade.Panel` → `UpgradeForgePad` | Forge upgrade UI (cost `Shop.ForgePrices[ForgeLevel+1]`). |

Important: **firing exits the station** (`Station` becomes `""` and the fill stops). Both pads
are within the 9 studs of the Fire prompt, so standing on the Train pad fires too — the
script alternates: enter pad → hold `Hold Time` seconds → fire → wait `ShotActive` false → back.

## Attributes on LocalPlayer (read only)

`Cash`, `ScoopSize`, `Powder`, `Ball`, `Balls` (JSON list), `Pets` / `EquippedPets` (JSON),
`PetMult`, `World`, `WorldUnlocked`, `ShotActive`, `FurthestShot`, `DailyDay`, `DailyLast`,
`DailyUnlocked`, `FirstScoopsEligible`, `FirstScoopsReadyAt`, `CashBoostUntil`,
`ScoopBoostUntil`, `Station`, `Gingerbread`.
Plot attributes: `ForgeLevel`, `CannonWorkshopProgress`, `Powder`, `OwnerUserId`, `CannonSkin`,
`HelperActive`, `HelperBank`, `HelperMode`.

## Shot remote — `RS.CannonballPower.Shot:FireServer(action, ...)`

| Action | Args | Notes |
|---|---|---|
| `"UpgradeForge"` | `ForgeLevel` (plot attr) | Cost `Shop.ForgePrices[level + 1]`; verified 4 → 5 for 250K. Works from anywhere. |
| `"HatchEgg"` | `eggId`, `1` or `3` | Refused with `HatchRejected \| eggId \| "Move closer to the egg"` unless near the egg stand. Server replies `HatchPreview` then the client must send `"FinishHatch", eggId` → `HatchGranted`. |
| `"FinishHatch"` | `eggId` | Grants the pet (verified: Cash -250 and pet added for Forest Egg). |
| `"AutoHatchEgg"` | `eggId` | Auto hatch (same stand rule). |
| `"ClaimDaily"` | day index 1..7 | Verified: `DailyDay` 0 → 1, `CashBoostUntil` set (2x cash 10m). Next index = `DailyDay % 7 + 1`. |
| `"ClaimFirstSessionScoops"` | — | Needs `FirstScoopsEligible == true` and `os.time() >= FirstScoopsReadyAt` (15 min after join). |
| `"RedeemCode"` | code string (≤50) | |
| `"TravelWorld"` | world id | Guard with `WorldUnlocked`. |
| `"BuyCannon"` / `"SelectCannon"` / `"EquipCannon"` | cannon id | Menu actions. |
| `"BuyPetSlot"`, `"BuyDoubleCash"`, `"BuyTrainingBoost"`, `"BuyScoopPack"`, `"BuyCashPack"`, `"BuyPremiumEgg"`, `"BuyTripleCookie"`, `"BuyGuardianAngel"`, `"BuyGingerbread"` | … | Robux/paid shop actions (not automated). |

Server also broadcasts station ticks (`"Forge" | level | value | name`, `"Scoop" | …`).

## Egg stands

`workspace.GrassDistrict.Hub<EggWorld>.Eggs.<EggId>.EggAnchor` (world 1 = `Hub`, world 2 =
`Hub2`, … world 5 = `Hub5`). `Shop.Eggs` gives id / name / price / world; the event egg
(Christmas) lives at `Hub.ChristmasWorkshop.Christmas.EggAnchor` and costs Gingerbread.

## Balls

`Shop.Balls` (50 tiers, `mult`, `price`, `world`). Display stands:
`workspace.GrassDistrict.Hub<World>.Balls.<BallId>.BallAnchor` with a ProximityPrompt `Ball`.
`ActionText` is `Buy` / `Equip` / `Equipped`. Firing it while `Buy` pays the price and
auto-equips (verified: Magma 900K → `Balls` list + `Ball = "Magma"`). Prompt range 8 studs.

## FreeGiftRequest (RemoteFunction)

`RS.CannonballPower.FreeGiftRequest:InvokeServer({action = "Check"})` →
`{success, member, claimed}` (verified: `member=false` for a player outside the group).
Claim: `:InvokeServer({action = "Claim", favoriteConfirmed = true})`.
Config in `FreeGiftConfig`: `GroupId`, `Radius`, `Position`, `RewardName`, `RewardRarity`.

## Other modules worth knowing

* `Shop`: `ForgePrices` (75 levels), `Balls`, `Eggs`, `Pets`, `Index`, `DailyRewards` (7 days),
  `TrainingBoosts`, `MaxPets` (500), `MaxEquipped` (6, base 3), `DailyCooldown` 86400.
* `Rules`: `ForgeInterval` / `ScoopInterval` 0.62, `BallSpeed` 120, `StationRadius` 9,
  `PlotCount` 6, `Course` (228 buildings: z, hp, cash), `Regions` (8 zones), `WorldCount`,
  `Tutorial` steps, `Regions`/`WorldRegions`.
* `CannonCraft`: 10 skins (Silver 50 … Riftbreaker 500), `Bands` 12, `DropOdds` 10.
* Never use `AdminControl` / `AdminBroadcast` (admin remotes).

## Script v1.0

Tabs: Farm · Pets · Balls · World · Rewards · Player · Config (Home + Discord hidden tab).

* **Farm**: Auto Fire, Auto Pad, Pad (Train/Scoop), Hold Time (1–15 s), Auto Upgrade Forge,
  Auto Apply Scrap, Keep Cash (B), Start/Stop. Status: Tiles Cash/Scoop/Powder, Phase badge,
  Station, Cannon, Forge, Craft Scrap, Forge Note, Shots, Cash Rate, Message.
* **Pets**: Egg dropdown (all cash eggs, world 1–5), Auto Hatch, Hatch, Refresh.
  Status: Tiles Pets/Equipped/Pet Mult, Egg, Hatched, Note, ValueList pets.
* **Balls**: Auto Buy Ball, Buy Best, Refresh. Status: Tiles Owned/Tier/Mult, Equipped,
  Best Owned, Next Ball, Note, ValueList balls.
* **World**: World dropdown 1–5, Travel, Refresh. Status: World/Unlocked/Best Shot + zone row.
* **Rewards**: Auto Daily, Auto First Scoops, Auto Free Gift, Code input, Redeem, Check Gift.
  Status: Daily, First Scoops, Free Gift, Cash Boost, Message.
* **Player**: Anti AFK, To Pad, To Cannon, Rejoin, Save; Status Tiles + message.
* **Config**: Save, Reload UI, Unload, Copy Game URL, Copy Script URL, Discord + Theme/SaveManager.
* Headless: `Status`, `Start`, `Stop`, `Configure{...}`, `Fire("shoot"|"hatch"|"upgrade"|
  "claimdaily"|"travel"|"redeem"|"gift"|"refresh")`, `Unload`.

Farm cycle verified live: `enterPad → hold (Hold Time) → fire → wait ShotActive false → enterPad`;
Auto Forge upgraded the plot forge (4 → 7) while the cycle ran; Auto Hatch hatched Blossom eggs
with the farm off; Auto Ball bought/equipped the next affordable ball.

## Publish trail (22/12/2026)

* Dispatcher `GAMES["127287932283027"]` → `/dl/games/blast_through_buildings.lua`,
  obfuscated (232,700 B) and uploaded to KV `asset:Dispatcher.lua`.
* KV `asset:games/blast_through_buildings.lua` 62,706 B (sha256 `eb0f7f79…c507209`).
* Site: card in `assets/js/config.js`, icon `assets/img/games/blast-through-buildings.png`
  (150×150), `config.js?v=3.7` in index.html/key.html, deployed with `--branch main`.

## Pets deep-dive (v1.1)

* `Pets` attribute = JSON list of entries `"Bunny"` or `"Penguin:1"` (suffix `:N` = evolution stage).
  `Shop.Pets[key]` has `name` (base / `Enchanted` / `Ascended` / `Transcended`), `bonus`,
  `rarity`, `stage`, `egg`, `noEvolve` (limited/robux pets cannot evolve).
* Evolution: **5 copies of the same entry** (`Shop.EvolutionCopies = 5`) merge into one of the next
  stage. `Shop.Evolutions` 1..3 = Enchanted / Ascended / Transcended (stage 3 = MAXED).
  Bonus scale example Bunny 2 → 8 → 26 → 80; Kitsune 35 → … → 971.
* Shot actions (verified live):
  * `"EvolveAllPets"` — merges every ready group in one call; server replies `PetEvolved | <key>`.
    Verified: Cat x5 → Cat:1, Chicken x5 → Chicken:1, Bunny x5 → Bunny:1 (30 pets → 23).
  * `"EquipBest"` — equips the strongest pets (`EquippedPets` changed to Kitsune/RedPanda:1/GrizzlyBear,
    PetMult 62 → 71). `"UnequipAllPets"` exists too.
  * `"TogglePet", <entry>` — equip/unequip one entry; `"EvolvePet", <index>, <entry>` single evolve
    (needs 8 s confirm window in the UI); `"DeletePets", <list>` (never automated).
  * `"ClaimIndex"` — pays every found pet not claimed yet. Reply
    `IndexClaimed | 8 | 236000 | 8` (count, scoops, percent training gain); `IndexClaimed`
    attribute jumps to match `IndexFound`. `"ClaimIndex", <petKey>` claims one pet.
    Index total = `#Shop.Index` = 139; `PetIndex.pending(found, claimed)` = open rewards.
* Index rewards give Scoops + % training gain per pet (`Shop.IndexScoopPercentPerPet = 1`).

### Script v1.1 (Pets tab)

* Controls: Egg dropdown, Auto Hatch, **Auto Equip Best**, **Auto Evolve**, **Auto Claim Index**,
  Hatch, Refresh, Equip Best, Evolve All, Claim Index, Refresh Pets.
* `RX.petGroups()` aggregates the list by entry (count, stage, name, bonus, noEvolve);
  `RX.canEvolveGroup(g)` = count >= 5 and stage < 3 and not noEvolve.
* `RX.petsTick()` (every 1.5 s): refreshes groups / index counts; Auto Evolve fires
  `EvolveAllPets` when any group is ready (3 s cooldown); Auto Claim Index fires `ClaimIndex`
  when found > claimed (4 s cooldown); Auto Equip Best fires `EquipBest` whenever the `Pets`
  attribute changes.
* Status: tiles Pets/Equipped/Pet Mult, rows Egg/Hatched/Pet Index (found/total · open)/
  Evolve Ready/Note, ValueList "Groups" (`Enchanted Penguin · x2 · +14`, tags `[equip]`/`[evolve]`).
* Headless: `Configure {autoEquip, autoEvolve, autoIndex}`; `Fire("equipbest"|"evolveall"|"claimindex")`;
  `Status` adds `autoEquip/autoEvolve/autoIndex/canEvolve/indexFound/indexClaimed/indexTotal`.
* Tested live: Cat x5 auto-evolved to Cat:1 while Auto Hatch ran; Index 12/12 claimed;
  PetMult 71 with auto equip.

## Worlds (v1.2)

Everything in `Rules.Worlds` / `Shop` is per world; all 5 worlds are released (`Rules.worldReleased(i) == true`).
Travel is gated: `TravelWorld, w` answers `Notice | Complete World 1 to unlock World 2 | ...` until
`World<N-1>Completed`. The player owns one plot per world: `Plots[PlotIndex + 6*(World-1)]`
(verified: plots 1, 7, 13, 19, 25 are OwnerUserId 2591274783) and each plot has its own
`ForgeLevel`, `CannonWorkshopProgress` and `Powder` (world 2+ forge starts at 0).

| World | Zones (8 regions, 18..33 buildings each) | Forge cap | Cash/gain | Eggs (cash + Robux) | Balls (tiers) | Index pets |
|---|---|---|---|---|---|---|
| 1 | Grass District → Volcano | 15 | x1 | Forest 250, Blossom 30K, Crystal 15M, Magma 12B (+Galaxy R$49, Singularity R$149) | 1–10 Iron → Prism | 36 |
| 2 | Jungle Ruins → Celestial Empire | 30 | gain 2e8, price 7.5e9 | Golden 5T, Rainbow 3e15, Royal 5e17 (+Phantom R$) | 11–20 Vine → Celestial | 24 |
| 3 | Pumpkin Patch → Haunted Highlands | 45 | gain 4e8 | Solar 3.75e22, Nebula 1e27 (+Tempest R$) | 21–30 Jack-o'-Blast → Solar Eclipse | 18 |
| 4 | Moon Base → Black Hole Core | 60 | gain 13.5e9 | Celestial 2.8e32, Astral 7.5e36 (+Supernova R$) | 31–40 Lunar Crater → Black Hole | 18 |
| 5 | Skyport Zero → Glitch City | 75 | gain 1.2e8 | Overdrive 2.1e42, Paradox 5.6e46 (+Corrupted R$) | 41–50 Burnout → Reality Breaker | 18 |

* Course scale per world (228 buildings each): W1 hp 2..1.3e12 / cash 5..1.2e10; W2 hp 6e11..2e23 /
  cash 5e8..1.2e18; W3 hp 9e22..3e34 / cash 5e16..1.2e26; W4 hp 2e34..6.7e45 / cash 5e24..1.2e34;
  W5 hp 4.5e43..7.9e54 / cash 5e32..1.2e42. Index: 25 limited/event + 36/24/18/18/18 = 139.
* Hubs: `Hub` (world 1, with FreeGiftDisplay + FeedbackMailbox) and `Hub2..Hub5` (with WorldN spawn);
  every hub repeats Eggs, Balls, CannonDisplays, PetDisplays, boards. Hubs sit at X = 0/2000/4000/6000/8000.
* `FreeGiftConfig`: GroupId 328149518, Radius 8 (claim needs to be within 8 studs of
  `Hub.FreeGiftDisplay` at -76, 0.52, 58), RewardName Peacock; Check/Claim answer
  `{success=false, message="Please wait a moment."}` when called too often.
* `Rules.SuperCharge` (GuaranteedFollowUpShot/Intro/Mult/Odds) and `RuneShrine` (Enabled=false,
  Odds 20, BoostSeconds 600, AutoPlaceSeconds 60, `RegionRuneShrine.DepositTarget`) exist as event
  systems; the rune event is disabled and neither is an automation target.
* `Rules.Worlds[i]`: 1 Grass…, 2 Jungle→Celestial (🌌), 3 Pumpkin→Haunted (🎃),
  4 Moon→Black Hole (🪐), 5 Skyport→Glitch (👾).

### Script v1.2 changes

* `RX.plot()` is world aware: `Plots[PlotIndex + 6*(World-1)]`, so Farm (fire/pads/craft),
  Forge, CraftPad and forge level follow the current world.
* `RX.ensureWorld(world, label)` + `RX.travelTo(world)`: Auto Hatch / Auto Buy Ball travel with
  `TravelWorld` when the chosen egg/ball lives in another unlocked world and show
  "world N locked" when `world > WorldUnlocked` (rate-limited to one request per 6 s).
* `RX.forgeMax(world)` = `Shop["World"..w.."ForgeMax"]` (15/30/45/60; world 5 → 75) stops Auto Forge
  at the world cap ("world cap N"); `RX.gainScale(world)` = `Shop.WorldNGainScale`.
* Egg dropdown labels carry the world ("W2 Rainbow Egg · 3.00e+15" style formatted) —
  `RX.fmt` uses K/M/B/T/Qa… suffixes, so prices like 3e15 show as "3.00Qa".
* World tab: dropdown labels use `Rules.Worlds[i].subtitle` ("1 · Grass District to Volcano"),
  Status rows World / Forge Cap (Lv + gain) / Completed (W1..W5 flags) / Egg World (here | W2).
* Free Gift claim teleports to `Hub.FreeGiftDisplay` first (radius 8) and the 25 s check keeps the
  request rate low to avoid "Please wait a moment.".

## Scrap goal + hatch loop (v1.3)

### Scrap (CannonCraft)

* Player attribute `CannonCraft` is JSON:
  `{"applied":24,"balance":76,"skin":"Gold","cost":100,"world":1}` — `balance` is the scrap waiting to
  be applied, `applied`/`cost` the progress on the current cannon skin. When the world-1 skins are done
  it becomes `{"applied":0,"balance":0,"skin":"","cost":0,"requiredWorld":2,"world":1}`.
* Plot attribute `CannonWorkshopProgress` mirrors it as `"Gold:0.24"`.
* `CannonWorkshop.CraftPad` prompt: ActionText "Apply Scrap", ObjectText "<skin> Cannon",
  HoldDuration 0, MaxActivationDistance 8, `Enabled` goes false right after a fire.
* Live: one prompt fire at balance 78 → 76 (`applied` 22 → 24); the rest of the balance drained by
  itself (`applied` 24 → 98 in <10 s) once the prompt had been fired, so "apply all" = fire once when
  enabled and wait for `balance == 0`. Scrap is only credited while the world has a skin left
  (`requiredWorld`); world 1 is already at `requiredWorld = 2`.
* Script: slider "Scrap Goal (0 = off)" 0..500 (`S.scrapGoal`, pref `scrapGoal`).
  `RX.goalTick()` (loop 0.2 s): when `balance >= goal` → `S.goalOn = true`, farm/hatch/ball pause,
  TP to `CraftPad` (throttle 0.6 s), fire the prompt while `Enabled` (0.4 s), finish when
  `balance <= 0` or after 30 s, then resume the previous activity (`S.goalDone` counts the runs,
  `S.goalNote` holds the note). Configure key `scrapGoal`. Status rows "Scrap" (balance · skin
  applied/cost) and "Scrap Goal" (goal · applying · note).

### Hatch loop

* `Shot:FireServer("HatchEgg", eggId, 1)` → server replies `HatchPreview | eggId | results | serial`
  → client answers `FinishHatch` with **the serial** (not the egg id) → `HatchGranted | eggId | serial`.
  `HatchRejected | eggId | "Move closer to the egg"` when the character is not at the egg stand
  (also happens when another loop moves the character during the request).
* `Rules.HatchAnimationSeconds = 3.9`; the client waits `3.9 - 1.7 = 2.2 s` before `FinishHatch`.
  The grant is server-timed: sending `FinishHatch(serial)` 0.05 s after the preview gave the grant at
  3.94 s, sending it at 2.23 s gave 3.93 s — so the animation cannot be cut below ~3.9 s, but the
  script no longer waits the extra stages: grant → next `HatchEgg` immediately (~4.4 s per egg).
* `RX.hookEvents()` hooks `Shot.OnClientEvent` once (`HatchPreview`/`HatchGranted`/`HatchRejected`
  → `S.hookSerial`, `S.hookGrantedAt`, `S.hookReject`).
* `RX.hatchTick` now stays at the egg: stage "go" only teleports when the character is more than
  8 studs from `EggAnchor` (0.5 s throttle, no teleport per hatch); stage "wait" sends
  `FinishHatch(serial)` the moment the preview arrives, counts the hatch on grant, retries after a
  reject (re-teleports after 3 rejects in a row) and drops the wait after a 6 s timeout.
