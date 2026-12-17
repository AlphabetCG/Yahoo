# Bitfenders (Roblox)

A pixel-art tower defense game for Roblox. Players place **units** beside a path. Waves of **wisps** walk toward the castle, and the stage ends with a boss, the **Wisp King**. Between stages, players spend **Gems** to summon units and collect **materials** for future upgrade systems.

The whole world is drawn as 2D pixel art on a GUI layer, built from plain colored `Frame`s with no uploaded images. The server simulates everything with invisible parts and attributes, and each client draws what it sees.

> The roadmap and the full feature specification live in **[SPECIFICATION.md](SPECIFICATION.md)**.

---

## Getting started

Tooling is managed by [Rokit](https://github.com/rojo-rbx/rokit) (see [rokit.toml](rokit.toml)), and the project uses Rojo 7.7.1.

```sh
rokit install      # installs rojo
rojo serve         # serves default.project.json
```

Then open the place in Roblox Studio and click **Connect** in the Rojo plugin.

- **API access:** To test saving in Studio, turn on *Game Settings → Security → Enable Studio Access to API Services*. If it's off, the DataStore calls fail and the game runs on default data without saving. This is intended behaviour.
- **Syncback:** The repo was imported from the live place with `rojo syncback`, so `.rbxm` files (waypoints, terrain, baseplate, tower models) are binary. Edit them in Studio and sync back.

---

## Current features

| Area | What exists today |
|---|---|
| **Play flow** | **PLAY** → Select **Mode** (Story / Infinite / Challenge / Raid) → **Episode** (Story) or **Map** (other modes) → **Stage** → **Create Lobby** (Public / Friends / Invite only) or **Matchmaking** → lobby room: the host invites players and presses **START**. Invites pop up for the invited player. Story is played as **Episodes** (`Config.Episodes`): Episode 1 has 12 stages on 6 maps (a new map every 2 stages, a boss on the even ones) that unlock in order. Clearing Stage 12 opens **Hard**: every stage again, tougher, in order too. |
| **Match flow** | **Prep** phase (60 s, or the host presses START MATCH) → the stage's rounds (or endless in Infinite) → Victory / Game Over → Retry (same stage, same players) or Main Menu. |
| **Stages** | `Config.Stages`: mode, map, difficulty (Normal / Hard / Nightmare: enemy health, speed and reward multipliers), rounds (0 = endless) and rules (faster / tougher enemies, start money, allowed rarities, a boss every N rounds, Raid escorts). 1 map for now (`Config.Maps`). |
| **Waves** | Enemy count = `5 + 3 × (round − 1)` (5 in round 1, 47 in round 15), one every 2.2 s at most. The whole game runs at 80 % speed (`Config.TimeScale`). Each enemy spawns as tier 1–5 (colour, base HP, speed) **and a type** (`Config.EnemyTypes`, mixed in by round via `Config.WaveMix`): **Wisp**; **Runner** (fast, fragile, from round 3); **Tank** (slow, ×3 HP, costs ×2 lives, from round 5); **Shielded** (a shield of 50 % HP to break first, from round 7); **Flyer** (only units with `CanHitAir` can hit it: Herobrine, Zaruto, Voidseer; shown with an AIR tag; flies over the line, from round 9). health grows 9 % per round. Its color steps down through the tiers as it loses health. Enemies walk the path center in single file, keeping `EnemySpacing` studs apart: a faster enemy queues behind a slower one instead of overlapping it. Bosses (200 HP × the stage's boss multiplier) close the last round, or every N rounds in Infinite / Raid; each later boss is 40 % tougher. |
| **Auto Skip** | Each player's own setting (ON by default). **ON**: you skip the wave by yourself once 60–70 % of it has spawned. **OFF**: no timer while the wave spawns (`WAVE r  x/y`); you can press **SKIP**; after the last enemy appears a 20 s timer starts. The next round begins when every player skips, the timer runs out, or every enemy is gone. |
| **Game speed** | x1 / x2 / x3 for everyone. The stage timer runs in real time. |
| **Units** | **Herobrine**, **Roy** (Rare), **Zaruto**, **Fluffy**, **Ichitoe**, **Flower Mage** (Epic), **Voidseer** and **Puppet Ninja** (Legendary), plus **Lord Moon** (Secret, developers only). Unit types (`Config.UnitTypes`): **Farm** (Roy: pays its owner about 2/3 of his current level's cost when each wave ends: $200, $330, $670, $1,330, $2,670), **Buffer** (Flower Mage: +20–35 % damage for units in her range, no stacking), **Summoner** (Puppet Ninja: sends puppets from the castle down the path; a puppet's HP is the damage it can deal) and **Wipe** (Lord Moon: kills every enemy every 5 s; never drops from a banner, given to developers on join, can't be sold for Gold). Each has 5 in-match **Upgrade** levels (UPGRADE buys one, MAX buys as many as you can afford; units show `UP1`–`UP5`). The last levels add an ability: Burn (damage over time) or Slow. 6 targeting modes (First / Last / Strongest / Weakest / Closest / None), selling at a 50 % refund. Each player can have up to 3 copies of each unit on the map (`DefaultPlaceLimit`; a unit can set its own `PlaceLimit`). |
| **Money** | Per player, but **shared income**: every whole HP removed (`RewardPerPop` 2, burn included) and every round bonus (160, +30 per round) pays **every** player in the match the same amount, scaled by party size (`Config.TeamIncome`: 1.0 / 0.65 / 0.5 / 0.42). A solo full clear earns about 13,200. `Config.DebugEconomy` prints income by source at stage end. |
| **Saved profile** | Gems, Gold, owned units (one record per unit: id, level, XP, trait, lock), items, settings and lifetime stats. Kept in a DataStore with a session lock, autosave, retries and versioned migrations. |
| **Rewards** | Gems, Wisp Essence and Void Crystal at stage end, based on result, round reached, kills and whether the boss died. Every equipped unit also gets XP (`20 + 4 × round`, doubled on a clear). |
| **Summon** | **SUMMON** on the main menu opens the banners (`Config.Banners`): an always-on **Standard** banner (Rare 71 % / Epic 24 % / Legendary 5 %) and limited-time banners with a **rate-up** unit (50 % of its rarity). x1 (100 Gems) or x10 (900 Gems). **Pity** per banner: a Legendary is guaranteed within 60 pulls (50 on rate-up banners). The screen shows time left, all chances (RATES), pity progress and reveals results card by card. The first copy of a new unit is equipped automatically if a loadout slot is free. |
| **Inventory & loadout** | **Loadout** of 6 slots, **one copy of each unit** (equipping another copy swaps it in): only equipped units appear in the in-match shop (keys 1–6). **Units** tab: one card per copy, sortable (rarity / level / newest) and filterable by rarity (only units you own); a detail panel to equip / unequip, feed Wisp Essence, lock, and sell for **Gold** (Rare 5 · Epic 15 · Legendary 40; locked and equipped units can't be sold). Gold is a separate currency with no use yet (#50). **Materials** tab. |
| **Unit leveling** | Each copy has a saved level (cap by rarity: Rare 30, Epic 40, Legendary 50, Mythic 60). +3 % damage and +0.1 range per level. XP from stages and from feeding Wisp Essence (10 XP each). Separate from in-match upgrades. |
| **Settings** | Auto Skip, health bars (hover, or tap on touch / always), resume, surrender. |
| **Map** | The path is `Config.Path` (16 points, about 550 studs, cave on the left, castle on the right); it replaces the old `Workspace.Waypoints`. **Hills** (`Config.Hills`): only units that can hit air (`CanHitAir`) can stand on them. |
| **Painted maps** (#84) | A map can be a painting instead of being drawn in code (`Config.Maps[id].Image`). Its path, platforms (`HillsPx`), no-place areas (`BlockedPx`: river, chasm, pool, wall) and placeable area are given in the painting's pixels and turned into studs. Paintings are in `assets/maps/` (1856 x 1344); each is uploaded as 4 tiles (`<Map>_1.png` ... `_4.png`, left to right then top to bottom, because Roblox shrinks images over 1024 px) by the experience's owner, and the ids go in `Config.MapImages`. The map fills the screen and can't be zoomed or scrolled past its edges. Until then the map is drawn in code on the painting's path. Studio: the chat command `/mapdebug` draws the path, platforms and no-place areas over the map. |
| **Daily rewards** (#29) | **DAILY** on the main menu, and a popup the first time a player is in the menu on a day they haven't claimed. 7-day cycle (`Config.Daily`): Gems, Wisp Essence, Trait Stones, Void Crystals; day 7 is 300 Gems + 2 Trait Stones. The day is the UTC day on the server; missing a day starts again at day 1. VIP ×2. |
| **Traits / trait rolling** (#20) | **TRAIT ROLL** on the main menu: every unit copy has one trait (`Config.Traits`: Sharp / Swift / Eagle I–III, Greedy, Overlord). One Trait Stone rolls a new one on the server, by weight; no pity, no guarantees, no Gems. Locked units need a second press. Traits change the unit's stats in stages. |
| **Auto trait roll** | The **AutoTrait** gamepass adds **AUTO ROLL** to TRAIT ROLL: it spends Trait Stones until a trait ticked in the chances table comes out (top traits are ticked by default), they run out, or STOP is pressed. Always on in Studio. **SKIP ANIMATION** is free and saved. |
| **Artifacts** (#21) | **ARTIFACTS** on the main menu: artifacts (`Config.Artifacts`: rarity + one stat: damage, range, speed or money) drop at the end of a stage (35 % for the boss kill, 15 % for a clear). One per unit copy; equip, take off, or scrap for Gold. |
| **Quests** | **QUESTS** on the main menu: the same daily and weekly quests every time (`Config.Quests`): clear stages, defeat enemies (the team's kills), defeat bosses, summon, and one for completing them all. They reset at midnight Thai time (UTC+7; weekly on the night to Monday); unclaimed rewards are lost. Surrendering a stage gives no progress. |
| **Index** | **INDEX** on the main menu (`Config.Index`): every unit and artifact ever owned, even after it is sold. 100 Gems per normal unit and 1,000 Gems + 5 Trait Stones per 5 of them. Secret and Limited units have their own tab (500 Gems + 5 Trait Stones each) and don't count toward the 5s. Owning all four stats of an artifact rarity gives a set reward. CLAIM takes everything that is ready. |
| **Shop** (#22) | **SHOP** on the main menu: Passes (VIP: −20 % summon cost and daily rewards ×2; +100 Storage; x3 Speed and x2 Drop Rate are placeholders with no effect yet), Gems, Packs (Starter Pack, Trait Stones) and a link to SUMMON. Ids in `Config.Monetization` (0 = not made yet: "SOON"). `Shop.luau` grants products in `ProcessReceipt` (once per receipt, saved before it says yes), caches gamepasses as `Pass_<Key>` attributes, and hides Gems where paid random items are restricted. |
| **Touch & small screens** | The HUD and main menu buttons are laid out for 1280 x 720 and shrink to fit smaller screens (down to 50 %); the settings and result popups shrink like the inventory, PLAY and SUMMON screens. While placing, a bar at the bottom shows **CANCEL** (any device) and, on touch, **PLACE**: tap the map to move the preview, then press PLACE. The **lock** button under the gear freezes the view: no panning or zooming. On touch, pinch or the **+ / -** buttons zoom (down to 1 screen pixel per art pixel, so a phone can see the whole map), one-finger drag pans, and tapping an enemy shows its health bar for 3 s. The base's lives are not in the HUD: a health bar over the castle always shows them. |
| **Party, host & votes** | One server = one match for up to 4 players (`Config.MaxPartySize`); the main menu shows the party. The player in the server longest is the **host**: only the host starts the stage, starts the match early, sets the **speed**, retries and returns to the menu. **Skipping waves**: the next round starts early once **every** player skips. A player with **Auto Skip ON** (their own setting, ON by default) skips by themselves once 60–70 % of the wave is out; a player with it OFF presses **SKIP** next to the round timer. Otherwise a 20 s timer starts after the last enemy spawns (or the wave is wiped). **Surrender** needs everyone (solo = instant). Every player has a **colour** (`Config.PlayerColors`): their units are outlined in it and it shows in the party panel. Players who join mid-stage spectate and join at the next round with the team's money. Enemy HP +35 % per extra player. A player who leaves takes their units with them. |
| **Rendering** | Pixel map with path, cave and castle. Enemy sprites per type (flyers float over a shadow, shielded ones in a bubble with a blue shield strip on their health bar). Sprites with idle and recoil animations, health bars, shot bolts and particles, a placement ghost with a range ring, mouse-wheel zoom, and panning (right/middle-drag, WASD or arrow keys, one-finger drag on touch; `C` re-centers). |

---

## Project layout

```
default.project.json          Rojo tree (maps src/* to Roblox services)
src/
  ReplicatedStorage/
    Config.luau               ALL tunable numbers: economy, waves, units, tiers, boss, rewards, summon
                              + path helpers (GetPath, DistanceToPath, CanPlace)
    PixelArt.luau             Sprite definitions (Herobrine, Wisp, Arrow) + Frame-based renderer
    WorldView.luau            Client-side 2D world renderer (map, enemies, units, shots, ghost, zoom)
  ServerScriptService/
    GameServer.server.luau    Authoritative game loop: rounds, spawning, movement, targeting, damage,
                              money, lives, place/upgrade/sell, remotes
    PlayerData.luau           DataStore profiles (v2 + migrations, session lock), rewards, summon, settings,
                              daily rewards, trait rolling, artifacts, purchases
    Shop.luau                 Robux: ProcessReceipt, gamepass cache, paid-random-items policy
    RateLimit.luau            Per-player, per-remote request limits
    Lobby.luau                Lobby rooms: privacy, invites, kicks, matchmaking, start
    Banners.luau              Banner rolls (rarity, rate-up, pity) + a pull simulation
  StarterPlayer/StarterPlayerScripts/
    ClientMain.client.luau    Main menu, HUD, shop, upgrade panel, settings, result screen, input
    UITheme.luau              Every UI colour, button role, outline, spacing and text size
    UIKit.luau                Shared UI components: panel, button (by role), header, tabs, toggle, stat bar,
                              slot, currency bar, speech bubble, loading bar
    MenuKit.luau              Pixel icons + the shared frame for the menu screens (MenuKit.screen)
    InventoryMenu.luau        INVENTORY screen: loadout, units, details, materials
    PlayMenu.luau             PLAY flow UI: mode > map > stage > lobby room, invite popups
    BannerMenu.luau           SUMMON screen: banners, rates, pity, x1 / x10, results reveal
    DailyMenu.luau            DAILY screen + popup     ShopMenu.luau   SHOP screen
    TraitMenu.luau            TRAIT ROLL screen        ArtifactMenu.luau   ARTIFACTS screen
    QuestMenu.luau            QUESTS screen            IndexMenu.luau   INDEX screen
  ServerStorage/
    Eclipse Animator Saves/   Plugin data (not game code)
  Workspace/
    Towers/, Enemies/         Runtime folders filled by the server
  Map/
    Waypoints/1..10           The old enemy path (unused while Config.Path is set)
```

---

## How it works

### Server authority
`GameServer` owns all game state. Clients only send requests through remotes and read state from attributes.

**Match state** is stored as attributes on `workspace`:

| Attribute | Meaning |
|---|---|
| `State` | `Menu` · `Playing` · `GameOver` · `Victory` |
| `Phase` | `Menu` · `Prep` · `Match` |
| `Round`, `Lives`, `Countdown`, `PrepLeft` | Round and HUD values |
| `GameSpeed`, `AutoSkip` | Match settings |
| `StageTime`, `StageSync` | Stage clock. The client extrapolates between syncs |
| `EndReason` | `Clear` · `Defeat` · `Surrender` |
| `HostId` | UserId of the host (the player who controls the match flow) |
| `Voters`, `SkipVotes`, `SurrenderVotes` | Vote totals for the HUD. Each player's own vote is a player attribute (`VoteAutoSkip`, `VoteSkip`, `VoteSurrender`); `InMatch` marks the players in the stage; `PlayerColor` is their colour index |
| `WaveState`, `WaveSpawned`, `WaveCount` | `Spawning` · `Clearing` (Auto Skip OFF timer) · `""`, plus spawn progress of the current wave |

Other state lives on other objects:

- **Per-player money:** the `Money` attribute on each `Player`.
- **Enemies:** invisible ball parts in `workspace.Enemies` with the attributes `Tier`, `Health`, `MaxHealth`, `Boss`, `Born` and `Status` (`Burn` · `Slow` · `BurnSlow` · empty).
- **Units:** invisible models in `workspace.Towers` with the attributes `UnitName`, `UnitId`, `Level`, `OwnerId`, `Targeting` and `Spent`.

### Remotes (`ReplicatedStorage.Remotes`, created at runtime)
| Remote | Kind | Purpose |
|---|---|---|
| `BeginMatch`, `Retry`, `ReturnToMenu` | Event | Match flow (host only) |
| `LobbyCreate`, `LobbyJoin`, `LobbyMatchmake`, `LobbyInvite`, `LobbyKick`, `LobbyStart` | Function | Lobby rooms (server module `Lobby`) |
| `LobbyLeave`, `LobbySetPrivacy`, `LobbyRefresh` / `LobbyState`, `LobbyInvited`, `LobbyKicked` | Event | Lobby rooms: requests / what each client sees |
| `Surrender`, `SkipWave` | Event | Votes (toggle); pass when every player in the match agrees |
| `SetSpeed`, `SetAutoSkip`, `SetTargeting` | Event | Speed: host only. Auto Skip: the player's own setting. Targeting: per unit |
| `PlaceTower(unitId, pos)`, `UpgradeTower(model, all)`, `SellTower` | Function | Unit actions (validated on the server). `unitId` is a key of `profile.Units`; `all = true` buys as many upgrade levels as affordable |
| `Shot` | UnreliableEvent | Tells clients to draw a shot |
| `GetProfile`, `Summon(bannerId, count)` | Function | Profile data / banner pulls (count 1 or 10) |
| `EquipUnit(uid, slot)`, `LockUnit(uid, locked)`, `SellUnits({uid})`, `FeedUnit(uid, amount)` | Function | Inventory actions (refused during a stage) |
| `RollTrait(uid, confirmLocked)`, `EquipArtifact(id, uid)`, `ScrapArtifact(id)`, `ClaimDaily()` | Function | Trait rolling (1 Trait Stone), artifacts, daily reward |
| `ClaimQuest(period, questId)`, `ClaimIndex()` | Function | Quest reward; every index reward that is ready |
| `ProfileUpdated`, `StageRewards`, `SetSetting` | Event | Profile data |

### Timing
- **Game time:** `gameTime` speeds up with x2 / x3. Spawning, cooldowns and round countdowns all use game time.
- **Real time:** the prep countdown, the stage timer and shot travel (`ShotTravel`) use real time.
- **Hit timing:** damage lands when the shot arrives. Enemies track `Pending` damage so units don't overkill.

### Saving
`PlayerData` stores one table under `Player_<UserId>` in the DataStore `PlayerData_v1`. The layout is described at the top of [PlayerData.luau](src/ServerScriptService/PlayerData.luau).

- **Versions:** the profile has a `Version`. Old saves are upgraded on load by `MIGRATIONS[oldVersion]` (v1 copy counts → v2 unit records). To change the layout, bump `PROFILE_VERSION` and add a migration.
- **Session lock:** the saved copy holds `Lock = { JobId, Time }`. A server only loads a profile when no other live server holds it, and it waits up to 30 s for the other server to let go. Locks older than 180 s are treated as stale. In Studio, locks from earlier Studio play-tests are ignored.
- **Saving:** at most once every 7 s, and every 60 s for every loaded profile (which also refreshes the lock). The lock is released when the player leaves and on `BindToClose`.
- **Failures:** if loading fails or the profile stays locked, the player plays on default data and their real save is never overwritten.

---

## Two places: Lobby and Match

The experience has two places. The scripts are shared; `Config.PlaceRole()` checks `game.PlaceId` to know where they run.

| Place | Rojo project | What it has |
|---|---|---|
| **Lobby** (start place) | `default.project.json` | Menus only: main menu, inventory, summon, PLAY flow and lobby rooms. **No map.** START always teleports the room to its own reserved Match server |
| **Match** (a place in the same experience, `Config.Places.Match` = 114181242148498) | `match.project.json` (adds `src/Map/Waypoints`) | The map and the stages. Waits for the room's players (max 20 s), plays the stage from the TeleportData; **BACK TO LOBBY** sends each player back. Only the room's members can be there: joining the place directly, following a friend in, or arriving with another room's key gets you kicked (Studio is exempt) |

**Syncing and publishing:**
1. **Lobby:** `rojo serve` (default project; the plugin shows **Bitfenders**), connect from the Lobby place in Studio, then **Publish**.
2. **Match:** `rojo serve match.project.json` (stop the lobby server first, or add `--port 34873`), open the Match place, connect (the plugin shows **BitfendersMatch**), then **Publish**.
3. Both servers can run at the same time on their own ports.

**Testing:**
- **Stages in Studio:** open the **Match place** and press Play. It starts Episode 1 Stage 1 by itself. When it ends, BACK TO LOBBY (host) restarts it.
- **The lobby in Studio:** menus, inventory and lobby rooms work. START says teleports only work in the published game.
- **Teleports:** test in the live game or a private server.
- **One place for everything** (development only): set `Config.Places.Match = 0` and sync `match.project.json`.

## Tweaking the game

Nearly everything is in [Config.luau](src/ReplicatedStorage/Config.luau):

- **New unit:** add a sprite to `PixelArt` (`defs.<Name>`) and an entry to `Config.Units`. Then add it to `Config.UnitOrder` to show it in the shop, and to `Config.Summon.Pool` to make it summonable.
- **Unit image instead of pixel grid:** add `Image = { Id, Size, FrameSize, Frames }` to the unit in `Config.Units` (format described above `Config.UnitOrder`). As soon as `Id` is set, the map, shop, inventory and placement preview use the image. Leave `Id = ""` to keep the pixel grid. A unit with neither an image nor a grid shows a grey "?" placeholder.
- **Unit images (`Config.UnitImages`):** upload `assets/units/<Name>_4x.png` (the character cropped from `artifacts/`, 4x its in-game size) as an **Image** (Studio: *View → Asset Manager → Import*), right-click it → *Copy Asset ID*, and paste it into `Config.UnitImages` as `"rbxassetid://<number>"`. Until an id is set the unit keeps its pixel grid; the new units show a grey "?".
  1. Draw the character facing **right** on a transparent PNG. For a sprite sheet, put the frames side by side, all the same size (e.g. idle, then attack).
  2. Upload it in Studio: **View → Asset Manager → Bulk Import** (or the Creator Dashboard → Development Items → Images).
  3. Right-click the image → **Copy Asset ID** and paste it as `Id = "rbxassetid://<number>"`. Use the *image* id, not a decal id.
  4. Set `Size` (on-screen size in art pixels, around 14–20 × 18–24 to match the other units) and `FrameSize` (the size of one frame in the file, ideally an exact multiple of `Size`).
- **New material:** add it to `Config.Materials` and `Config.MaterialOrder`. Grant it with `PlayerData.AddMaterial(player, key, n)`.
- **Waves and economy:** `EnemiesBase`, `EnemiesPerRound`, `HpPerRound`, `WaveClearTime`, `EnemySpacing`, `RewardPerPop`, `RoundBonus`, `StartMoney`, `DefaultPlaceLimit`, and `Tiers[*].Speed` / `HP`.
- **Attack shapes:** add `Attack = { Kind = "Splash" | "Line" | "Cone" | "Circle", ... }` to a unit or an upgrade level (later levels keep it). The target always takes full damage; the shape adds everyone else inside it (closest to the castle first, up to `MaxHits`). Now: Ichitoe Cone, Fluffy Splash (Lv4+), Voidseer Line (Lv4+), Zaruto Circle (Lv5).
- **Upgrade abilities:** add `Ability = { Kind = "Burn", Dps, Duration }` or `{ Kind = "Slow", Pct, Duration }` to a `Levels[i]` entry.
- **Banners:** add an entry to `Config.Banners` / `Config.BannerOrder` (rates, cost, featured unit, pity, start/end time). `Limited = true` on a unit keeps it out of every banner that doesn't feature it. Studio: `Config.DebugSummonSim = true` prints a 10,000-pull check of every banner.
- **Unit leveling:** `Config.Leveling` (XP per stage, XP per Essence, damage / range per level), `Config.XpToNext(level)`, level caps in `Config.Rarities[*].MaxLevel`.
- **Path:** move or add the `Workspace.Waypoints` parts in the Match place (`src/Map/Waypoints`), which are numbered in order.

---

## Known limitations

These are all covered in the spec:

- **Teleports only work in the published game.** In Studio, test stages by opening the Match place.
- **Little content.** There are five units, one enemy type plus the boss, and one map.
- **x3 speed is free.** It is planned as a gamepass perk.
