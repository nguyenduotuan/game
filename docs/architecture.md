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

Transitions are centralized in `scenes/main/main.tscn` (TD-034): it owns the current top-level scene, and scenes only emit signals such as `play_requested` and `exit_requested`. Flow: main menu → hub → (teleporter) game mode menu → world (Infinite); Back/Esc return one step (mode menu → hub, world → hub). Further game mode scenes will be added the same way. `Main` also owns a `Music` `AudioStreamPlayer` (first child, autoplay, looping) so background music continues across scene switches; the active scene is always the last child.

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

Create directories when they contain real project files; do not create empty folders merely to match the diagram. Currently present: `scenes/{main,menus,hub,world,player,ui}`, `scripts/{main,hub,world,player,session,ui}`, `assets/{backgrounds,fonts,placeholder,sprites,tilesets,ui}`, `resources/` (the tileset) and `tests/`. Asset sources and licences are recorded in `assets/ASSETS.md`. Scripts for scenes live in the matching `scripts/` folder.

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

## 6. Data flow examples

### Selecting a class
1. UI requests class selection.
2. Class selection logic validates the chosen class.
3. Player runtime state is updated.
4. Presentation updates sprite/animation references.
5. In multiplayer, the host validates and replicates the selection if it is shared session state.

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

Implemented actions: `move_left`, `move_right`, `jump`, `primary_attack`, `ability_primary`, `interact`, `pause`, `inventory` (B key, touch BAG button). Currently the movement actions, `pause` (back to menu) and `interact` (only on the hub teleporter, which just emits `activated`) do anything. `inventory` opens the backpack.

`InventoryPanel` (`scenes/ui/inventory_panel.tscn`) is a UI overlay with a rugged forest look (matte bark, weathered stone frame, moss). Its art is generated by `assets/placeholder/generate_inventory.py` into `assets/ui/inventory/panel.png`, which also draws the seven armour slots (art only until equipment exists), the cat well and the banners. A `CatPreview` (its own nearest-filtered `SubViewport` with a copy of the cat, which sits or lies down) sits in the cat well and a 6×4 slot grid is placed over the drawn slots. The window is 208×112 design pixels, so it fits the 480×270 viewport without scaling. It has no item logic yet. It polls `inventory` in `_process` so the touch button works, and consumes `pause` in `_unhandled_input` to close itself without leaving the scene. It emits `opened`/`closed`, which the hub uses to disable cat input (`LocalCatInput.input_enabled`). The backdrop uses `scripts/ui/backdrop_dim.gdshader`, a plain darkening (no blur).

`Teleporter` (an `Area2D` in the hub) is a rune stone. Presentation follows the local cat: a wide `NearZone` makes the glyph glow up (glyph sprite fade plus light), and the close area makes the rune float and shows a key prompt. It polls `interact` and emits `activated`, which `Hub` re-emits as `mode_selection_requested`; `Main` then shows `GameModeMenu` and, for the Infinite mode, the parkour world. It emits `player_in_range_changed`, which `Hub` forwards to `TouchControls.set_interact_visible` so the touch USE button is only shown while it can be used. The hub turns `interaction_enabled` off while the inventory is open.

The cat is split into `CatController` (movement simulation, no input reading) and `LocalCatInput` (Input Map to controller). Remote cats will use the controller without `LocalCatInput`.

`CatAnimator` (an `AnimatedSprite2D`) is presentation only: it reads the controller's velocity and floor state to pick the animation (idle, walk, run, sprint, jump, fall, land) and, after `rest_delay` seconds (default 5) standing still, randomly sits or lies down until the cat moves. It never changes the controller, so remote cats can use it unchanged. `CatWetness` (child `Wetness` node) holds the presentation-only wet state set by the hub's `WaterZone`; the animator plays `shake` when a wet cat stands still. The animation table in `cat_animator.gd` must match `assets/placeholder/generate_cat_sheet.py`.

Keyboard/mouse and mobile UI controls should trigger the same actions. Gameplay code should not branch on whether the input came from a keyboard or touch screen unless a genuine platform-specific behavior is required.

## 8a. Visual layers (hub and world)

`scenes/hub/hub.tscn` (shown after Play) and `scenes/world/world.tscn` (the parkour world, entered from the Infinite mode card) share the same look. Each is composed of, back to front: parallax backgrounds (`Parallax2D`, seven layers), a colliding `Ground` tile layer (ground and stone terrains), a non-colliding animated `Decor` tile layer, the cats, glow lights, ambient particles (spores, falling leaves, fireflies) and a screen-space UI `CanvasLayer`. The hub has a flat floor and a `Teleporter` behind the cat. Its tree sprites (`Trees`, behind the ground layer so the ceiling and floor cover their ends) and bushes (`MidBushes`, behind the cat) are placed by hand in world space, denser toward the edges, and extra vines hang from the ceiling in `Decor`. `Foreground` (in front of the cat) holds the dense `forest_edge` thicket sprites at both map edges plus a few small bushes; `ForestWalls` (a `StaticBody2D`) blocks the cat at x=100 and x=860 so the forest cannot be entered yet. The world uses the same `Trees`, `MidBushes`, `Foreground` and `ForestWalls` set-up (walls at x=100 and x=2300) and adds platforms and translucent `Water` tile layers (in front of the cats, so they wade). It is 2400 px wide (`World.WORLD_SIZE`, 150 tiles, 2.5x the hub): the original 960 px stretch keeps its layout, its east wall is open, and the new section (tiles 58-140) adds 1-tile staircases of mounds, floating platforms, a long raised walkway, an optional sprint-jump ledge and a second pond (`Pond2`). Burrows `Hole4`-`Hole7` and extra fireflies and glow lights cover the new area. Level geometry is painted in the Godot tile editor; gameplay code does not build the level. Presentation (tiles, backgrounds, lighting, particles) must not contain gameplay rules.

## 8b. Ambient wildlife

`scenes/wildlife/wildlife.tscn` (`Wildlife`) spawns fish, mice and birds; a level instances it once, behind the cats and before the water layer. Animals are presentation-level: they read the cats through `CatSense` (the `cats` group), follow the terrain through `SurfaceProbe` ray casts, and never change gameplay state. Mice use `MouseHole` mounds placed in the scene; tune counts, `pond_rect` and bird timing on the `Wildlife` node.

## 8c. Combat

`CatAttack` (input to rule) and `AnimalHealth` (hit points and hit presentation) are the combat boundary; neither knows about the other's internals beyond `take_hit()`, `can_be_hit()`, `hit_center()` and the `attackable` group. `CatAnimator` only listens to `attack_started`. Animals keep their own reactions and decide what `is_hittable()` means (a mouse in its hole is not).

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
