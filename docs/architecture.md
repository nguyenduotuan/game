# Architecture — Cat Game

**Status:** Initial implementation guidance  
**Last updated:** 2026-12-19

## 1. Architectural objective

Use a lightweight modular architecture that a single developer can understand and maintain.

The purpose of separation is to keep responsibilities clear. Do not add layers, interfaces, managers or frameworks unless they solve a real problem in the current project.

## 2. High-level scene flow

```text
Application
  |
  +-- Main Menu
  |     |
  |     +-- Local Profile Selection
  |     +-- Settings
  |
  +-- Hub
  |     |
  |     +-- Local Player
  |     +-- Remote Players
  |     +-- Session UI
  |     +-- Class Selection UI
  |
  +-- Game Mode Scene
        |
        +-- Players
        +-- Mode Rules
        +-- Mode UI
        +-- Results / Return Flow
```

Transitions are centralized in `scenes/main/main.tscn` (TD-034): it owns the current top-level scene, and scenes only emit signals such as `play_requested` and `exit_requested`. Flow: main menu → hub → (teleporter) game mode menu → party menu (play solo, or host/join a LAN party and its lobby) → race menu → `WaveMode` (Infinite), map menu → PvP match, or Soulmate; Back/Esc return one step. Soulmate uses the party/lobby/race flow but fixes party size at two and disables solo play. Further game mode scenes will be added the same way. `Main` also owns a `Music` `AudioStreamPlayer` (first child, looping tracks) and picks the track per screen in the same `show_*` functions: main menu, hub, mode menu and gameplay each have one; screens without their own track (profile, race and map menus) keep the current one, and a track that is already playing is not restarted. `Main` also owns a `ScreenTransition` (`scenes/ui/screen_transition.tscn`, second child): `_switch_to` still swaps the scene immediately, then calls `ScreenTransition.play()`, which lays a screenshot of the previous frame over the new scene, darkens it (0.2 s), drops it and fades the dark away (0.25 s). The first screen only opens from dark. The viewport ignores input while it plays (`gui_disable_input`, released again if `Main` is freed mid-transition), so a half-revealed scene cannot be triggered. The same transition is used for every scene change. The active scene is always the last child.

The game mode menu's **Cards** entry leads to the card game menu (`CardGameMenu`) instead of the party menu. The main menu also has a **Card Games** shortcut to the same selector; from there, choosing a game opens its party browser, where players can host, join a matching LAN lobby or join by IP. Back returns to the menu the selector was opened from, including after leaving a card table (`Main._back_to_mode_selection`, `_exit_to_card_menu`).

The hub's cat statue (`ProfileStatue`) opens the existing local profile editor for choosing a name. A completed local PvP match shows results with hub and rematch actions; rematch keeps the selected race and arena. Solo and party Infinite use the same endless forest waves and return directly to the hub when left; clearing a wave records profile progress.

`SoulmateMode` owns the three-stage co-op loop and its level hazards, while reusing `CatController`, `NetCatLink` and `NetCombat`. The host validates heart interactions against both replicated cat positions and is authoritative for hazards, turret damage, enemy health, respawns and stage changes. The results menu is presentation-only and receives the final shared time and run totals from the mode.

Soulmate's three fixed layouts are currently specified as constant rectangle data in `soulmate_mode.gd` and assembled at runtime. This is a contained prototype exception to the editor-authored geometry used by the hub and Infinite world; if the mode grows, move its layouts into authored scenes or tile layers while keeping the mode rules in the script.

## 3. Suggested project layout

```text
cat-game/
├── project.godot
├── README.md
├── AGENTS.md
├── docs/
│   ├── GDD.md
│   ├── decisions.md
│   ├── architecture.md
│   └── roadmap.md
├── assets/
│   ├── sprites/
│   ├── animations/
│   ├── environments/
│   ├── audio/
│   └── ui/
├── scenes/
│   ├── main/
│   ├── menus/
│   ├── hub/
│   ├── player/
│   └── games/
├── scripts/
│   ├── player/
│   ├── classes/
│   ├── abilities/
│   ├── combat/
│   ├── multiplayer/
│   ├── session/
│   ├── profiles/
│   └── ui/
├── resources/
│   ├── cat_classes/
│   └── abilities/
└── tests/
```

Create directories when they contain real project files; do not create empty folders merely to match the diagram. Currently present (among others): `scenes/{main,menus,hub,world,player,ui,cardgames}`, `scripts/{main,hub,world,player,session,ui,cardgames}`, `assets/{backgrounds,cardgames,fonts,placeholder,sprites,tilesets,ui}`, `resources/` (the tileset) and `tests/`. Asset sources and licences are recorded in `assets/ASSETS.md`. Scripts for scenes live in the matching `scripts/` folder.

## 4. Responsibility boundaries

### Player controller
Owns local character movement and animation state derived from movement. It should not create network connections, save profiles or own menu behavior.

### Player state / gameplay components
Represent runtime data such as health and current class. Keep mutable player state separate from reusable class definitions.

### Cat class resources
Store class configuration: name, description, base stats, ability references and visual references. Do not put runtime player state in shared resources.

### Ability system
Owns ability activation rules, cooldowns and effects. It should not directly manipulate UI nodes. It may emit signals or return results for UI to present.

### Combat / health
Owns damage and health rules. The host validates authoritative combat outcomes in multiplayer.

### Networking
Owns peer setup, connection, disconnection, transport and replication messages. It should not own game-mode rules or UI presentation.

### Session management
Owns hosting/joining flow, participant readiness, selected mode and session lifecycle. It calls the networking boundary rather than embedding transport details.

### Profiles and persistence
Owns profile selection, JSON serialization, validation and version migration. UI requests operations; it does not write save files itself.

### UI
Displays state and forwards user intent through signals or explicit APIs. Avoid placing game rules in button callbacks.

### Game mode
Owns the rules and lifecycle of one specific game. It should use shared player and session capabilities without depending on unrelated mode internals.

## 5. Multiplayer model

Use host-authoritative networking.

- Host is authoritative for session membership and shared game state.
- Clients send input or requests.
- Host validates consequential actions.
- Clients render replicated state.
- Do not trust client-provided results or damage values.

Initial transport direction is Godot high-level multiplayer with ENet, subject to validation on target platforms.

### Connection paths
- LAN discovery finds local hosts.
- Manual IP entry connects to a known address and port.
- Internet direct-IP connectivity depends on routing, firewall and NAT configuration.

### Host disconnect
End the session and return clients to a safe menu state. No host migration in the initial implementation.

### Network scope
Only synchronize state that other players need to see or that affects shared outcomes. Keep local UI state local.

### Implemented LAN multiplayer (TD-040)

`Main` owns one `NetSession` (transport, roster, lobby phases, generic event/state channels). Screens: `PartyMenu` (found parties, host, join by IP, solo), `LobbyMenu` (roster with each player's chosen cat, friendly fire, start), then the existing race and map menus. `NetSession` is the only place with RPCs; modes listen to `game_event` and `cat_state_received`. In a game, `NetCombat` registers every player's cat: the local cat is simulated and sends its pose through `NetCatLink`; other cats are not simulated and follow what they receive. Hits are sent to the host, validated by `NetHitRules` and applied there; the host broadcasts the result and health. `PvpMatch` (lives, respawns, winner, results) and `World` (friendly fire, respawn) run their rules on the host and present them on clients. Discovery is a UDP broadcast (`LanBeacon` / `LanListener`). Tests: the pure rules and screens in `tests/run_tests.gd`; real host/client processes over loopback with `tests/run_net_tests.sh`.

### Hubs and the letterbox
Showing the hub hosts it: a `NetSession` in `HUB_MODE` that LAN players see in the party menu's list. A visitor's request is not admitted at once; it waits in `NetSession.pending` (`requests_changed`) until the host answers from the hub's letterbox (`Letterbox` button + `MailboxPanel`, presentation only; `Hub` forwards `join_answered` and `Main` calls `accept_join` / `reject_join`). The letterbox also holds the unclaimed level rewards. Visitors see the host's hub but cannot pick games (the hub is not yet synced, so cats are not shown to each other). When the host hosts a game from the teleporter, `open_party` turns the hub into that game's lobby and every member is placed in it. `NetSession.in_party()` is false in a hub, so solo flows and `net == null` checks use it instead of `is_active()`.

## 6. Data flow examples

### Selecting a class
1. UI requests class selection.
2. Class selection logic validates the chosen class.
3. Player runtime state is updated.
4. Presentation updates sprite/animation references.
5. In multiplayer, the host validates and replicates the selection if it is shared session state.

Classes (cat races) are picked in `RaceSelectMenu`, either before a game or from the hub's
class shrine. The choice is remembered in `PlayerProfile.class_id`. Races above level 1
are locked until their level reward is claimed (`CatRace.unlock_level`).

### Level rewards
`LevelRewards` (`scripts/progression/level_rewards.gd`) is the static reward track
(`TRACK_LENGTH` levels): class unlocks, from `CatRace.unlock_level`, and skill slots,
from `RunCatalog.slots_for_level`. Levels without a reward stay empty for future rewards.
A reward applies only after it is claimed: `PlayerProfile.claim_level` records it in
`claimed_levels`, and `LevelRewards.skill_slots` and `is_race_unlocked` read that list.
The hub's rune totem and the letterbox's level-reward mail open `ProgressionMenu`. That menu only
emits `level_claimed`; Main claims the reward and saves the profile.

### Activating an ability
1. Input action is received.
2. Player/ability logic checks whether activation is valid.
3. Host validates authoritative effects in multiplayer.
4. Ability applies its gameplay effect.
5. Signals or state changes inform UI and animation presentation.

### Saving a profile
1. Profile service receives a save request.
2. Runtime profile data is converted to a versioned JSON representation.
3. Data is written safely to the local user data directory.
4. Loading validates the version and fields before applying data.

## 7. Persistence

Use JSON for local profiles. Include a schema/version field.

Recommended safeguards:
- Validate required fields and types.
- Apply defaults for optional fields.
- Handle malformed files without crashing the game.
- Preserve or back up a broken file before replacing it where practical.
- Add migration functions when the schema changes.
- Keep settings separate from gameplay profile data.

## 8. Input

Use Godot Input Map actions as the common interface.

Example action names:
- `move_left`
- `move_right`
- `jump`
- `primary_attack`
- `ability_primary`
- `interact`
- `pause`

Implemented actions: `move_left`, `move_right`, `jump`, `primary_attack`, `ability_primary`, `interact`, `pause`, `inventory` (B key, touch BAG button). Currently the movement actions, `pause` (back to menu) and `interact` (only on the hub's two `Interactable`s, the teleporter and the cat statue, which just emit `activated`) do anything. `inventory` opens the backpack.

`InventoryPanel` (`scenes/ui/inventory_panel.tscn`) is a UI overlay with a rugged forest look. Its 6×4 bag grid shows item icons, rarity colors and counts beside a cat preview; five interactive equipment icons (helmet, body armor, amulet, claws and gadget) surround the cat. Food is consumed from the bag; equipment can be equipped or returned to the bag. `PlayerInventory` owns validated item counts, equipped IDs and gear levels, and `PlayerProfile` serializes them with the profile version. `ItemCatalog` contains static item data and drop tiers; `CatEquipment` applies the equipped bonuses to combat, defense, movement and regeneration. `InventoryPanel` emits `opened`/`closed` so the active mode can disable local cat input, and emits inventory/equipment changes for persistence and stat refresh. The backdrop uses `scripts/ui/backdrop_dim.gdshader`, a plain darkening (no blur).

`Interactable` (`scripts/hub/interactable.gd`, an `Area2D`) is the shared base of everything in the hub the local cat can use. A wide `NearZone` child sets `_near`, the close area sets `_in_range` and shows the key prompt, and it polls `interact` (so the touch USE button, which presses the same action, behaves like the key) and emits `activated`. It emits `player_in_range_changed`, which `Hub` counts and forwards to `TouchControls.set_interact_visible` so the touch USE button is shown while at least one interactable is in range. The hub turns `interaction_enabled` off on all of them while the inventory is open. Subclasses only add presentation by overriding `_animate()`; the hub decides what `activated` means.

`Teleporter` is a rune stone: its glyph glows up when the cat is near (glyph sprite fade plus light) and the rune floats when it is close. `Hub` re-emits `activated` as `mode_selection_requested`; `Main` then shows `GameModeMenu` and, for the Infinite mode, the forest wave world.

`ProfileStatue` is a mossy stone cat on a pedestal at the left of the hub (x=290), beside the koi pond. Its eyes and the paw print on the pedestal glow amber when the cat is near, and its prompt reads "E / PROFILE". `Hub` re-emits `activated` as `profile_requested`; `Main` shows the profile editor and returns to the hub afterwards. It is presentation-only, like the teleporter: it has no collision, and the profile data and rename rules stay in `PlayerProfile`/`ProfileMenu`.

The cat is split into `CatController` (movement simulation, no input reading) and `LocalCatInput` (Input Map to controller). Remote cats will use the controller without `LocalCatInput`.

`Caretakers` (`scenes/hub/caretakers.tscn`, `CaretakerPair`) are Pipi and Popo, two `Caretaker` `Interactable`s holding hands beside the left cottage's door (x=368; their sprites are 24 px apart so the hands meet). Everything is presentation only: each `Caretaker` breathes and blinks and shows the face it is given; `CaretakerPair` makes them look around and sometimes look at each other with a heart each. Interacting makes Pipi smile with a heart and Popo flip and fart. `Hub` only registers them for range/inventory handling. Sprites and effects come from `assets/placeholder/generate_caretakers.py`; its face columns must match `Caretaker.Face`.

The hub is 1120 px wide (`Hub.WORLD_SIZE`; the right `ForestWalls` shape and forest edge sit at its end). Its town props and interactable structures are drawn at 1.25x scale in `hub.tscn` only (the scenes and art elsewhere are unchanged). The teleporter (game modes) is the centrepiece: drawn at 1.75x and raised onto a `TeleporterDais` stone platform (x=600; art from `generate_hub_structures.py`). Its `Steps` body is a shallow ramp over the stepped edges (under the cats' 45° floor angle), so cats walk up onto it. When `Main` shows the hub it calls `Hub.play_door_intro()`: the cottage `Doorway` darkens, the cat fades in at the door (`Hub.DOOR_POSITION`) and walks out while input and interactables are off, then control returns. `KoiGarden` is a shallow, one-tile-deep koi pond carved into the hub's `Ground` tiles at the left, in front of the forest (x 128-224): a `KoiWater` tile layer drawn over the fish and cats, a `WaterZone` for splashes and wetness, and its own `Wildlife` node with `fish_species` set to the two koi rows and no mice, so the cat can hunt the koi as in the forest (no food drops: there is no `World`). The stone lantern, maple and rim rocks/lily pads come from `assets/placeholder/generate_koi_pond.py`.

`CatAnimator` (an `AnimatedSprite2D`) is presentation only: it reads the controller's velocity and floor state to pick the animation (idle, walk, run, sprint, jump, fall, land) and, after `rest_delay` seconds (default 5) standing still, randomly sits or lies down until the cat moves. It never changes the controller, so remote cats can use it unchanged. `CatWetness` (child `Wetness` node) holds the presentation-only wet state set by the hub's `WaterZone`; the animator plays `shake` when a wet cat stands still. The animation table in `cat_animator.gd` must match `assets/placeholder/generate_cat_sheet.py`.

`CatNameTag` (the `NameTag` label child of the cat scene) shows the player's name very small (font size 5) and light above every cat's health bar. It is presentation only: it sits beside `Visual`, so it does not mirror when the cat turns, and it stays hidden until the mode that creates the cat calls `show_name(name, color)`. The hub and the solo world show the local profile name, `PvpMatch` names every fighter (the bot is "Bot") with its HUD colour, and `NetCombat.register` names party cats the same way, so a cat never has more than one tag. A cat that is hidden (a knocked-out fighter) hides its tag with it.

Keyboard/mouse and mobile UI controls should trigger the same actions. Gameplay code should not branch on whether the input came from a keyboard or touch screen unless a genuine platform-specific behavior is required.

## 8a. Visual layers (hub and world)

`scenes/hub/hub.tscn` and `scenes/world/world.tscn` share the forest look. The level itself is `scenes/world/forest_map.tscn` (`ForestMap`: terrain, backdrop, ponds, wildlife, and enemy spawn helpers `walk_in_position` and `sky_drop_position`). `WaveMode` instances this map for both solo and party Infinite. The mode owns wave timing, run-card builds, enemy spawns, enemy attacks and run results. In parties, the host alone advances waves and simulates enemies; `NetSession` events replicate wave state, spawns, health and positions. The local cat's ordinary input and combat components remain in use on every peer. Fish, mice and birds are ambient presentation and are not part of Infinite combat.

## 8b. Ambient wildlife

`scenes/wildlife/wildlife.tscn` (`Wildlife`) spawns fish, mice and birds; a level instances it once, behind the cats and before the water layer. Animals read the cats through `CatSense` and follow terrain through `SurfaceProbe`; their movement remains local ambient behavior. The older `World` scene handles food rolls when an animal dies, but the main Infinite mode (`WaveMode`) treats wildlife as ambient. Mice use `MouseHole` mounds placed in the scene; tune counts, `pond_rect` and bird timing on the `Wildlife` node.

## 8c. Combat

`CatAttack` (input to rule) and `AnimalHealth` (hit points and hit presentation) are the combat boundary; neither knows about the other's internals beyond `take_hit()`, `can_be_hit()`, `hit_center()` and the `attackable` group. `CatAnimator` only listens to `attack_started`. Animals keep their own reactions and decide what `is_hittable()` means (a mouse in its hole is not).

Local PvP records per-fighter damage dealt and received (actual health lost, excluding environmental knockouts), kills, deaths and assists in `MatchStats`. A direct lethal hit is a kill; another fighter's hit within the preceding 10 seconds is an assist. Contributions clear on death, and environmental knockouts have no credited killer or assists. `CatHurtbox.hit_applying` reports health loss before the death signal, allowing the last hit to be counted before the match ends. The results screen presents these totals and forwards choices to `Main`. `ResultsMenu` is shared with Infinite runs (TD-046): `ResultsCard` shows each player's cat, name and numbers, `ResultsMenu.layout_for(count)` sizes the cards for one to eight players, and the mode supplies `MatchStats` plus `ResultsEntry` data. Infinite fills the same totals (kills, deaths, damage dealt via `CatAttack.damage_dealt`, damage taken); `WaveMode` ends a solo run when its cat falls and a party run when all remaining cats are down. In a party the host owns the results (it broadcasts the final totals) and the results screen only offers the hub, which leaves the session; a rematch (which should require all remaining players to choose it) is not implemented.

## 8d. Infinite waves

`WaveMode` owns the endless forest waves in solo and party Infinite. It uses `WaveRules` and `WaveEnemy` for the same enemy mix, movement, attack timing, prep breaks, run XP, cards and elements in both modes. Party enemy count and health scale with the current party size. The host owns party wave progression, enemy movement, health and attacks; reliable `NetSession` events replicate wave starts, enemy spawns/health/removals, run-card builds and prep countdowns, while periodic enemy positions keep clients in sync. `NetCombat` continues to own cat hit validation and health replication. The older `World`/`SpiritEnemy` implementation remains in the project for existing scene tests but is no longer the Infinite game-mode entry point.

`ItemCatalog` is static item data, `PlayerInventory` is validated persistent profile data, and `CatEquipment` applies the equipped bonuses to the cat. Gear, rarities, equipment slots and gear levels are saved across runs. Food is consumed from the inventory UI; inventory changes are persisted by the owning local profile. Party equipment snapshots contain item IDs/levels only; the host derives combat bonuses from the catalog rather than accepting client-provided damage values.

## 8d. Wave mode (solo Infinite)

`WaveMode` (`scenes/wave/wave_mode.tscn`, built in code) plays in the shared `ForestMap` with a camera that follows the local cat, and owns the run: waves, run experience, the card draft and the end of the run. Pure rules: `WaveRules` (difficulty), `RunCatalog` (cards, slots), `RunBuild` (cards held and the stat bonuses they give), `ElementRules` (element numbers). `CatAttack.build` and `CatHurtbox.incoming_multiplier` apply the build's damage, crit, lifesteal, attack speed and defense; `ElementalCaster` (child of each cat) runs the element special on `ability_primary`, the third-attack effect and the elemental look; `ElementEffect` is each special's movement, hits and drawing; `CastPose` is the cat's cast animation (wind-up pose plus a blowgun barrel, mouth fire, tail whip, stomp or crackle) and the special leaves the cat when it ends; `ElementSlash` fuses the element into the claw swipe of every third attack (`CatAttack.swipe_tint`); `StatusFx` draws and tints an enemy's burn, poison and slow and fades with them (`EnemyHealth.*_fade()`). Status duration and strength are scaled by the Lingering and Potent cards. `WaveEnemy` and `EnemyHealth` (statuses: burn, poison, slow) are the hostile placeholder enemies. `CardPicker` and `WaveHud` are presentation only. Party networking is described in TD-047.

### Overhead health bars

`EntityBar` (`scripts/ui/entity_bar.gd`, a `Node2D`) is the one shared overhead bar: a very thin health bar (2 px, 14 px wide by default) with small status icons (burn, poison, slow, wet) beside it. Every cat (a `HealthBar` child of the cat scene), animal (mouse, bird, fish), wave enemy, forest spirit and Soulmate turret has one. It is presentation only: each frame it reads `health` and `max_health` from the entity's health node (`CatVitals`, `AnimalHealth`, `EnemyHealth`, `SpiritHealth`, the turret target), which on clients are the values mirrored from the host, and the status ids from `statuses()` on an optional status source (`EnemyHealth` for burn/poison/slow, `CatWetness` for wet). It hides at 0 health. Code-built entities add it with `EntityBar.attach()`. Enemy statuses are no longer drawn as dots on the enemy itself.

Enemy numbers were lowered to make the game easier: `WaveRules.KINDS` and its growth per wave, the forest spirit and boss health/damage/speed (`World._start_wave`, `SpiritEnemy.setup`) and the Soulmate turret health and shot damage.

**Enemy art and preparation (TD-044).** `EnemySprite` (`scripts/combat/enemy_sprite.gd`) is the animated body of every Infinite enemy: idle, walk and attack rows from the sheets that `assets/placeholder/generate_enemies.py` writes, anchored at the feet, with the hit box in `EnemySprite.LOOKS`. It is presentation only; `WaveEnemy` decides when to walk or attack and applies the blow on its `strike` signal. **Pathing.** Ground enemies use `ForestMap.nav_for(clearance, max_jump)` to build and cache a `GroundNav` (`AStar2D` over the tile map: walk, drop down a ledge, jump up a ledge, jump a one-tile gap; drops into pits that cannot be climbed out of are removed); `PathSteering` follows the route and supplies a walking direction and jump speed. In party runs, only the host simulates this enemy physics; clients follow periodic position updates and play the host's attack animation. `WavePrep` is the 20 s preparation between waves; only the host can skip it in a party, and clients count down the replicated timer for display.

## 8e. Card games

Card games are single-screen 2D tables, not levels, and nobody picks a cat for them (party menu -> table; `NetSession` starts a card game straight from the lobby, see `CardGames.is_card_game`). Code lives in `scripts/cardgames/`:

- **Ids:** `CardGames` (game ids, `is_card_game`, titles). `CardDeck` (a card is the int `suit * 13 + rank`, Ace = 0, `HIDDEN` = face down), `CardArt` (textures from `cards.png` and the Uno sheet `uno_cards.png`).
- **Blackjack:** `BlackjackRules` (totals, `can_split`, outcomes) and `BlackjackRound` (phases BETTING, INSURANCE, PLAYING, DEALER, RESULTS; chips, bets, hit/stand/double/split/insurance, `timeout()`, `snapshot()`). `BlackjackMode` is the only place touching `NetSession`; the host owns the round and sends snapshots. `BlackjackTable` and `DealerCat` draw it; the table is `table_blackjack.png`.
- **Poker:** `PokerRules` ranks five-to-seven-card Texas Hold'em hands; `PokerRound` owns fixed-limit betting, blinds, streets, private hole cards, showdown and pot payouts. `PokerMode` owns the host-authoritative LAN events and sends per-player snapshots so hole cards stay private. It reuses `BlackjackTable` and `DealerCat` for the table and dealer presentation. Poker is party-only.
- **Hand games (no dealer):** `HandGameRound` (seats, turns, stock, winners, private `snapshot_for(id)`), `DiscardGameRound` (shared by `MauMauRound` and `UnoRound`) and `GoFishRound`. Actions are plain dictionaries validated by `apply`; `legal_actions` also feeds the computer cats. `HandGameMode` runs the host side (solo = two bot cats, 30 s turn timer that plays a computer move, per-player snapshots, whitelisted client actions) and `HandTable` draws a snapshot and turns clicks into actions. Mau Mau and Uno share `table_round.png`, Go Fish uses `table_pond.png`.

- **Skip-Bo:** `SkipBoRound` (a `HandGameRound`: 162 cards, stock pile, four discard and four build piles; `snapshot_for` adds the piles and the legal `plays`). `HandGameMode` swaps `HandTable` for `SkipBoTable`, which draws the snapshot with plain styled buttons (no card art) and sends play/discard actions.
- **Host setting:** `CardGames.option_settings(id)` describes the one number a host may set (cards dealt in Mau Mau and Uno, stock size in Skip-Bo). `PartyMenu` shows the stepper, `Main` keeps it in `_card_option` and hands it to `HandGameMode.option`, which sets `HandGameRound.option` on the host. Clients only render snapshots, so it is never sent. The round fits it to the deck for big tables.
- **Blind Auction (1v1, simultaneous bids):** `BlindAuctionRound` holds the rules (13 bidding cards each, prize pool, ties stack prizes, bids hidden in `snapshot_for` until both are committed). `BlindAuctionMode` is the host-authoritative mode (computer cat solo, one LAN opponent, extra party players watch, a leaver is replaced by a computer cat); `BlindAuctionTable` draws the snapshot and flips the bids. It reuses the hand game scene layout (sign, tally, Leave/Again).
- **Animation:** `CardFx` holds the throwaway effects (a bobbing `turn_arrow` over whoever is to act in the hand games and Poker, sparks, confetti, floating text, pop, spin, shake). `HandTable` compares each snapshot with the previous one to fly cards between the stock, hands, other players and discard pile, and plays an effect when a special card lands (`HandTable.special_for`) or a round is won. `BlackjackTable` staggers the deal, glints aces, shakes busts and shows each seat's win or loss when the round is paid. No rules or network messages are involved.

Simplifications: Uno has no stacking and no "Uno!" call, Mau Mau has no "Mau" call, chips are not saved to the profile. A new card game keeps its rules in a scene-free class and is listed in `CardGameMenu.GAMES`. See TD-045.

## 9. Camera

- Hub: shared camera.
- Game modes: mode-selected camera behavior.
- Avoid building split-screen unless a chosen game mode requires it.

## 10. Maintainability rules

- Keep scripts focused and reasonably small.
- Use descriptive names.
- Avoid "manager" classes that accumulate unrelated responsibilities.
- Prefer explicit references and signals over hidden global access.
- Avoid circular dependencies between systems.
- Do not duplicate existing functionality.
- Do not introduce a dependency solely because it is fashionable.
- Add tests for important deterministic logic.
- Update documentation when changing a recorded decision.

## 11. Not part of the initial architecture

Do not implement a backend, online accounts, global matchmaking, dedicated servers, cloud saves, procedural world generation or a generalized mod/plugin framework until a real feature requires one.
