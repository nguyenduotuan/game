# Technical Decisions — Cat Game

**Status:** Initial baseline; some choices remain proposed  
**Last updated:** 2026-12-19 (engine and language confirmed; TD-033 to TD-036 added; TD-041 Android export)  
**Scope:** MVP and near-term technical direction

## 1. Purpose and decision status

This document records the project's technical direction and the reasoning behind it. It is intended to guide both the human developer and AI coding assistants.

Decision statuses:

- **Accepted:** Explicitly selected by the project owner.
- **Proposed:** Recommended, but not explicitly confirmed.
- **Deferred:** Intentionally postponed.
- **TBD:** Needs a later decision.

Do not treat proposed or TBD items as accepted requirements.

## 2. Project goals and constraints

The project should:

- Be inexpensive to develop, run and maintain.
- Be understandable and maintainable by one developer.
- Work on PC and mobile from the first prototype.
- Support up to 8 players in a session.
- Support LAN discovery and direct IP connections.
- Start with a small shared hub and one game mode, with the first game mode still undecided.
- Allow new cat classes and game modes to be added incrementally.
- Avoid a custom backend, paid hosting and unnecessary external dependencies in the MVP.

The previous open-world, survival, crafting and large RPG scope is deferred. Do not implement those features unless the project owner brings them back into scope.

## 3. Engine and language

### TD-001 — Game engine

**Status:** Accepted (2026-12-19, confirmed by the project owner)  
**Decision:** Godot **4.8-stable** (standard build, not .NET).

**Rationale:**
- Strong 2D and pixel-art workflow.
- Free and open source.
- No engine royalties.
- Built-in scene, resource, input and networking facilities.
- Suitable for desktop and mobile targets.

**Alternatives considered:** Unity and GameMaker.

**Follow-up:** Planned export targets are Linux, Windows, Android and iOS (iOS needs macOS and Xcode). No export presets exist yet; verify each target before promising it. Upgrade the pinned version deliberately, not automatically.

### TD-002 — Programming language

**Status:** Accepted (2026-12-19, confirmed by the project owner)  
**Decision:** Statically typed GDScript.

**Rationale:** Native Godot integration, rapid iteration and accessible code for a developer maintaining AI-assisted contributions.

**Guidelines:**
- Use explicit types for public APIs, parameters, return values and important state.
- Keep functions short and purpose-specific.
- Prefer composition and data resources over deep inheritance.
- Avoid introducing C# or native extensions unless a concrete requirement justifies them.

## 4. Rendering and assets

### TD-003 — Visual rendering

**Status:** Accepted  
**Decision:** 2D pixel-art presentation.

- Initial internal resolution target: **480 × 270**.
- Use nearest-neighbor texture filtering.
- Preserve pixel consistency when scaling.
- Adapt viewport and UI layout to different aspect ratios.
- Test on real target devices; do not assume every screen can use integer scaling without trade-offs.

The exact stretch mode, aspect-ratio policy and safe-area behavior are implementation tasks.

**Current setting (2026-12-19, to be validated on real devices):** stretch mode `viewport`, aspect `keep`, fractional scaling. The game renders at 480 × 270 and is scaled with nearest-neighbor filtering, so screens with another aspect ratio get letterbox bars. Alternatives: integer scaling (crisper pixels, but tiny on small phones) or aspect `expand` (fills wide phone screens, but the visible world width varies by device). Mobile safe areas are not handled yet.

### TD-004 — Tile dimensions

**Status:** Accepted  
**Decision:** Use a **16 × 16 pixel environment grid** as the initial standard.

Characters and other sprites may occupy multiple tiles or use dimensions that do not exactly match one tile.

### TD-005 — Animation assets

**Status:** Accepted  
**Decision:** Use sprite sheets for character animation.

Initial player animation needs are expected to include idle, walk, jump, fall, attack, ability use and damage reactions. The exact frame counts and animation timings are art decisions.

### TD-006 — Asset workflow

**Status:** Accepted  
**Decision:** Use a mixed workflow: AI-assisted concept/reference generation, manually created or edited production sprites, and suitable free or purchased assets where licensing permits.

Keep a record of asset sources and licenses. Do not assume AI concept images are production-ready pixel-art sprite sheets.

## 5. Game structure and world

### TD-007 — Overall game structure

**Status:** Accepted  
**Decision:** Build a shared 2D side-scrolling hub with separate game modes.

The hub is an interactive environment where players can see one another and access game/session options. Game modes should be separate scenes or self-contained scene groups.

### TD-008 — World creation

**Status:** Accepted  
**Decision:** Use handcrafted environments for the initial project.

No procedural world generation is required for the MVP. The large open-world concept is deferred.

### TD-009 — Game mode boundaries

**Status:** Accepted (2026-12-19, selected by the project owner)  
**Direction:** Keep each game mode separate from hub presentation and session coordination. Use a small, documented lifecycle rather than building a generalized plugin framework before multiple modes exist.

Expected lifecycle:
1. Prepare mode and settings.
2. Add/confirm participants.
3. Start gameplay.
4. Report completion/result.
5. Return participants to the hub or session flow.

Soulmate is the initial specified co-op mode; see TD-042 for its rules and session lifecycle. Other modes keep their own rules and lifecycle.

## 6. Cat classes and gameplay

### TD-010 — Cat class definitions

**Status:** Accepted  
**Decision:** Use data-driven cat class definitions.

In Godot, class definitions can be represented as Resources containing display information, base stats, ability references and presentation references. Runtime player state must remain separate from the shared class definition.

Adding a class should not require modifying the core movement controller.

### TD-011 — Movement

**Status:** Accepted  
**Decision:** Start with classic 2D platformer movement.

Initial scope: horizontal movement, jumping, gravity, falling and collision. Jump reach depends on take-off speed: a walking jump is smaller (~32 px high, ~45 px far), a sprint jump is full size (~40 px high, ~80 px far) and a jump during a dash lunges furthest (~125 px). Sprint (hold Shift, `sprint` action) and a short dash on a cooldown (L, `dash` action) were added on request, both driven through `CatController` intents (`sprint_requested`, `dash_requested`). Wall climbing and wall jumping are opt-in controller features used by Soulmate; they remain disabled in other modes. Swimming remains deferred.

### TD-012 — Combat

**Status:** Accepted  
**Decision:** Start with simple combat.

Keep the first implementation focused on basic attacks, health and damage. More complex combat rules, status systems and specialized combat modes are deferred.

### TD-013 — Abilities

**Status:** Accepted  
**Decision:** Support both passive and active class abilities.

Start with a small reusable ability pattern. Avoid building a large skill-tree or ability framework before actual class designs require it. Ability definitions/configuration should be separated from runtime execution.

### TD-014 — Camera

**Status:** Accepted  
**Decision:** Use a hybrid camera approach.

The hub uses a shared camera suitable for a shared side-scrolling space. Individual game modes may use their own camera behavior, including individual cameras where appropriate. Split-screen is not implied and remains TBD.

## 7. Multiplayer and sessions

### TD-015 — Player capacity

**Status:** Accepted  
**Decision:** Maximum **8 players per session** initially.

Keep the limit configurable rather than scattering a literal player count through the code. Revisit only after performance and game-mode needs are known.

### TD-016 — Multiplayer authority

**Status:** Accepted  
**Decision:** Host-authoritative networking.

The host owns authoritative session/game state. Clients send requests or input; the host validates important actions and replicates relevant state.

Do not trust client-reported damage, results or other consequential game state.

### TD-017 — Connection methods

**Status:** Accepted  
**Decision:** Support both LAN discovery and manual direct-IP connection.

LAN discovery should make local sessions convenient to find. Manual IP entry should allow direct connections when the host is reachable.

**Important limitation:** Direct IP over the internet is not guaranteed to work through every router, firewall, carrier network or CGNAT configuration. Internet connections may require router port forwarding. A relay or matchmaking service is deferred, not promised by the direct-IP design.

### TD-018 — Session discovery

**Status:** Accepted  
**Decision:** Provide LAN discovery and manual IP entry.

Use a clearly defined discovery protocol and configurable ports. Handle discovery failures gracefully and retain manual connection as a fallback.

### TD-019 — Host disconnect

**Status:** Accepted  
**Decision:** If the host disconnects, end the session and return remaining players to an appropriate menu/hub state.

Host migration and session recovery are deferred.

### TD-020 — Session model and queue

**Status:** Accepted  
**Decision:** Use host-based sessions for the initial queue/session flow.

Players can host or join a session; the host selects/starts the game when participants are ready. Global matchmaking is deferred because it would require additional infrastructure.

The word “queue” in the MVP means a host-managed session/ready flow, not a global matchmaking queue.

### TD-021 — Networking implementation

**Status:** Accepted for LAN play (2026-12-19, see TD-040); mobile and internet play still unverified  
**Direction:** Godot's built-in high-level multiplayer API with ENet for LAN/direct-IP sessions.

Keep transport details behind a small networking boundary so the rest of the game does not depend on transport-specific calls. (`NetSession` is that boundary: game modes use its `send_event` / `send_state` and signals, never RPCs.)

Verify mobile export and networking behavior on target devices before committing to the final implementation.

## 8. Profiles and persistence

### TD-022 — Player profiles

**Status:** Accepted  
**Decision:** Use local profiles initially. No online account system is required.

The exact number of profiles and profile-selection UX are TBD.

### TD-023 — Save format

**Status:** Accepted  
**Decision:** Store profile data in versioned JSON files.

Use Godot `ConfigFile` or an equivalent simple configuration mechanism for application settings. Validate loaded data and handle missing, malformed or older save files safely.

Do not store secrets in profile JSON.

### TD-024 — Cloud persistence and backend

**Status:** Deferred  
**Decision:** No custom backend, database, online account service or cloud-save service in the MVP.

Revisit only when a specific feature requires it, such as global matchmaking, cross-device progression or persistent online services.

## 9. Input and platforms

### TD-025 — Platform targets

**Status:** Accepted  
**Decision:** Design and test for PC and mobile from the first prototype.

Exact operating systems and minimum device specifications remain TBD. Export feasibility should be verified before promising every platform.

### TD-026 — Input architecture

**Status:** Accepted  
**Decision:** Use Godot's input actions as a shared gameplay input abstraction. Gameplay systems should consume actions rather than inspect device-specific controls.

### TD-027 — PC controls

**Status:** Accepted  
**Decision:** Keyboard and mouse.

Gamepad support is not part of the current confirmed scope.

### TD-028 — Mobile controls

**Status:** Accepted  
**Decision:** Virtual joystick and on-screen action buttons.

Touch controls should call the same gameplay actions as PC input. Keep UI scaling and touch target sizes suitable for mobile screens.

## 10. Code organization and maintainability

### TD-029 — Architecture style

**Status:** Accepted  
**Decision:** Lightweight modular architecture with clear responsibilities.

The goal is separation that makes the code easier to understand, test and change—not abstraction for its own sake.

**Responsibility examples:**
- Player controller: movement and local character behavior.
- Health/combat logic: health and damage rules.
- Class data: class configuration and references.
- Ability logic: ability behavior and cooldowns.
- Networking layer: connection and replicated communication.
- Session manager: hosting, joining, readiness and session lifecycle.
- UI: presentation and forwarding user intent.
- Save/profile service: loading, validating and writing profile data.

**Rules:**
1. A class or script should have one clear primary responsibility.
2. UI should not own gameplay rules.
3. Gameplay scripts should not directly implement transport or connection setup.
4. Shared class definitions should not contain mutable per-player runtime state.
5. Avoid global singletons unless there is a clear, documented need.
6. Prefer explicit dependencies and signals over hidden cross-scene coupling.
7. Do not create generic frameworks for hypothetical future requirements.
8. Avoid duplicate implementations; extend the existing responsible system.
9. Keep public APIs small and name functions according to their actual responsibility.
10. Add comments for non-obvious decisions, not to narrate every line.

## 11. Quality, version control and builds

### TD-030 — Testing

**Status:** Accepted  
**Decision:** Lightweight automated testing plus manual gameplay testing.

Prioritize tests for data validation, ability cooldowns, damage rules, profile save/load and session lifecycle. Multiplayer, input feel, rendering and device behavior also require manual testing.

A testing framework may be selected when the first testable systems exist; do not add tooling without a practical use.

### TD-031 — Version control

**Status:** Accepted  
**Decision:** Use Git and GitHub from the beginning.

Commit source scenes, scripts, project settings and original assets. Exclude generated caches and temporary build outputs. Use small, descriptive commits.

### TD-032 — Build strategy

**Status:** Accepted  
**Decision:** Use local builds initially.

Build and test on the actual PC and mobile target devices. Downloadable tester builds and automated release pipelines are deferred.

### TD-033 — Renderer

**Status:** Accepted (2026-12-19)  
**Decision:** Use Godot's **Compatibility** (OpenGL) renderer for desktop and mobile.

**Rationale:** The game is 2D pixel art and needs no Forward+/Mobile features; Compatibility runs on the widest range of GPUs and phones.
**Consequence:** Revisit only if a needed visual feature is unavailable.

### TD-034 — Scene transitions

**Status:** Accepted (2026-12-19)  
**Decision:** `scenes/main/main.tscn` is the application root and the single place that switches top-level scenes. Scenes emit signals (for example `play_requested`, `exit_requested`) and never load each other. No autoload singletons are used.

**Visual transition:** Every switch plays one plain transition owned by `Main` (`ScreenTransition`): the old screen closes to dark and the new scene opens from it (about 0.45 s, no shader). The scene swap itself stays synchronous so `show_*` callers can still connect signals on the returned scene; the transition covers the new scene with a screenshot of the previous frame. Input is ignored while it plays. Per-screen transition styles were tried and dropped in favour of this single simple one.

**Alternative considered:** An autoload scene-router. Rejected for now to avoid global state (TD-029 rule 5); it can be revisited if scenes need to switch from deep in the tree.

### TD-035 — Input and movement separation

**Status:** Accepted (2026-12-19)  
**Decision:** `CatController` only simulates movement from `move_direction` and `jump_requested`. `LocalCatInput` reads Input Map actions and feeds the controller; remote cats will not have it. Touch controls (`TouchJoystick`, `TouchActionButton`) only press Input Map actions. `CatAnimator` selects animations from the controller's state and never writes to it. Holding the `jump` action re-requests a jump every physics tick, so the cat re-jumps on each landing.

### TD-036 — Visual pipeline and placeholder art

**Status:** Accepted (2026-12-19)  
**Decision:** The hub is built from Godot built-ins, with no add-ons:
- `TileMapLayer` with a 16 x 16 `TileSet` (`resources/forest_cave_tileset.tres`). Ground and stone are two *terrains* (match-sides terrain set), so painting in the editor auto-selects rounded corners, grass fringes, mossy sides and root-dripping undersides. Solid tiles carry a full-cell collision on physics layer 1 ("world"); the grass surface is flat at the cell top so the cat rests flush.
- Decor (swaying grass, flowers, ferns, reeds, hanging vines, pulsing glow mushrooms) uses *animated tiles* on a separate non-colliding `Decor` layer; each decor type has phase-shifted variants so nothing sways in lockstep. Glow mushrooms get a pulsing `GlowLight` (`PointLight2D`) placed by hand.
- The pond is a `Water` tile layer drawn *in front of* the cat (translucent, animated surface, lily pads) over a basin carved into the ground. It is decorative only (no swimming mechanics); the basin is 2 tiles deep, which the cat can jump out of.
- Seven `Parallax2D` background layers (480 px wide, tiling horizontally): sky haze, distant trees, drifting fog (`autoscroll`), mid trees, additive light rays, opaque bushes and ferns, and foreground trunks and vines.
- `Pond` (`WaterZone`, an `Area2D`) detects bodies entering or leaving the water: it spawns a `WaterSplash` (animated crown plus droplets) and tells the cat's `CatWetness` component. Wetness is presentation only (cool tint, drips that fade over ~14 s, shake-off spray); `CatAnimator` plays a `shake` animation once a wet cat stands still, which sheds most of the water. No swimming mechanics or physics changes.
- `CPUParticles2D` for spores, falling leaves and fireflies; `CanvasModulate` for the mood tint and a `PointLight2D` on the cat.
- A project-wide pixel `Theme` (`assets/ui/pixel_theme.tres`) using Press Start 2P (OFL) at multiples of 8 px, with antialiasing and hinting disabled.
- Pixel snapping for 2D transforms and vertices is enabled so sprites do not shimmer when the camera moves.

**Placeholder art:** The current tiles, backgrounds and cat are generated by `assets/placeholder/generate_environment.py` and `generate_cat_sheet.py` (CC0) so that the pipeline can be tested. They are meant to be replaced by licensed packs or hand-drawn art (TD-006). `assets/ASSETS.md` records every asset's source and licence.

**Related tuning:** The cat's jump apex is about 40 px (2.5 tiles) so that 2-tile steps in the 16 px grid are reachable.

**Hub and world (2026-12-19):** Pressing Play shows a flat `Hub` (`scenes/hub/hub.tscn`) built from the same assets as the former test level, which was moved unchanged in behavior to `World` (`scenes/world/world.tscn`, with the pond and `WaterZone`/`WaterSplash` under `scenes/world/` and `scripts/world/`). The hub teleporter opens the game mode menu and its Infinite card loads the world (`Main` owns the switching).

**Consequence:** Light/particle effects use the Compatibility renderer (TD-033); check their performance on low-end phones.

### TD-037 — Vitals: health, hunger and experience

**Status:** Accepted (2026-12-19, requested by the project owner; survival rules were previously deferred)  
**Decision:** `CatVitals` (a child `Vitals` node of the cat) owns health, hunger, XP and level. It holds numbers and rules only, emits signals (`health_changed`, `hunger_changed`, `xp_changed`, `died`) and never touches movement or UI. `VitalsHud` + `PixelBar` display it; the world scene connects them with `bind()`.

**Hunger rules (all exported, tunable):**
- Full to empty takes **15 minutes standing still** and **3 minutes moving and jumping at once**.
- Drain scales linearly with activity = 0.5 x horizontal speed ratio + 0.5 x airborne factor, so walking alone takes about 5 minutes.
- At zero hunger the cat loses **0.1 health per second** (100 health lasts ~17 minutes). Only the time after hunger ran out counts.
- Reaching zero health emits `died` once; no death handling exists yet. XP and levels are data only (level needs 100 + 50 per level); nothing awards XP yet and there is no way to eat yet (`restore_hunger()` is the hook).

**Consequences:** In multiplayer the host must own these numbers (TD-016); the HUD stays local. Vitals reset whenever the world scene reloads because there is no saving yet.

### TD-038 — Ambient wildlife (mice, birds, fish)

**Status:** Accepted (2026-12-19, requested by the project owner)
**Decision:** Ambient animals live in a self-contained `Wildlife` scene (`scenes/wildlife/`, `scripts/wildlife/`) that a level instances once, placed behind the cat and before the `Water` layer so fish sit under the translucent water. Each animal owns its behaviour; `Wildlife` only spawns them. Cats join the `cats` group and animals sense them through `CatSense`, so several cats work unchanged.
- **Mice** live at `MouseHole` burrow mounds (placed in `wildlife.tscn`, snapped to the terrain by a ray cast). They emerge, sniff, sit up, walk and dash within a 60 px leash, and go home on their own; a cat within 56 px makes them flee (135 px/s, faster than the cat) to the nearest hole on their ground level, avoiding running past the cat, and they stay hidden while a cat is within 96 px.
- **Fish** wander inside `pond_rect`, turn with a body-squash, keep apart from each other, and dart away at 150 px/s (also faster than the cat) when a cat is within 46 px.
- **Birds** spawn just outside a screen edge, cross in bounding flight (wingbeats that climb, wings tucked while dropping) with altitude feedback, and free themselves past the other edge; sometimes in small flocks.
- Art is generated (`assets/placeholder/generate_wildlife.py`, CC0) and sliced by `SheetFrames`.

**Scope:** The animals only react to the cat. There is no catching, eating or ecosystem simulation (still deferred). Animals are not networked; with multiplayer they should be local presentation or host-spawned (TD-016).

### TD-039 — Cat attack and animal hits

**Status:** Accepted (2026-12-19, requested by the project owner; hunting was previously deferred)  
**Decision:** The cat attacks with the shared `primary_attack` action: **K or left mouse click** on PC, the **ATK button** on touch (`J` and right click are now `ability_primary`). `CatAttack` (child `Attack` node) owns the rule: a 0.42 s cooldown, a swipe animation, and 0.13 s later every attackable thing in a box in front of the cat (24 x 20 px) takes 1 damage. Attackable things carry an `AnimalHealth` child (group `attackable`) that owns hit points, the white flash, spark, debris and floating text; the animal listens to `damaged` / `died` and reacts in its own way (stun and knockback, panic, tumble, float). `CombatFx` holds the shared effects.
- Hit points: mouse 2 (stun, knockback, then panic), fish 1, bird 1. A kill shows KO!, the XP gained, a bigger spark burst and a short hit-stop, and awards XP through `CatVitals.add_xp` (mouse 10, fish 8, bird 12).
- Killed animals leave a corpse (X eyes, belly-up) that fades after a few seconds; `Wildlife` brings replacements for fish and mice after 18-32 s.
- On mobile builds the emulated left-click binding is removed from `primary_attack`, because every touch also emits a click (needed by menus) and the joystick would otherwise attack.

**Scope:** There is no eating, loot, enemy attacks or damage to the cat; animals only flee. The attack is local presentation plus rules for now; with multiplayer the host must validate hits (TD-016).

### TD-040 — LAN multiplayer (Infinite, PvP and Soulmate)

**Status:** Accepted (2026-12-19, requested by the project owner)  
**Decision:** A player can host a party for Infinite, PvP or Soulmate; others on the LAN find it (UDP broadcast on port 24501) or join by IP (ENet, port 24500, both in `SessionConfig`). The host chooses the player limit (2-8, `SessionConfig.MAX_PLAYERS`); Soulmate fixes it at two. Joining is refused with a reason when the party is full, the game has started, or the protocol version differs. Host disconnect ends the session (TD-019); a client leaving mid-game removes its cat, and a PvP match ends when one player is left.
- **Flow:** hub teleporter -> mode -> party menu (found parties, host, join by IP, play solo except in Soulmate) -> lobby (roster, host's *friendly fire* toggle for Infinite, Start) -> everyone picks a cat (the lobby roster then shows each player's name and cat) -> for PvP the host picks the map -> the game starts for all. Soulmate requires exactly two players and ends at the shared results screen; returning to the hub leaves the party. After a party PvP match the only choice is the hub (leaving the party); there is no rematch yet.
- **Structure:** `NetSession` (child `NetSession` of `Main`, so RPC paths match on every peer) is the only code that uses RPCs: transport, roster, lobby phases and two generic channels. `LanBeacon` / `LanListener` do discovery. `NetCombat` (child of the mode scene) registers each player's cat, validates and applies hits on the host and mirrors health; `NetCatLink` replicates one cat's pose. `PvpMatch` and `World` get an optional `net`; alone they behave as before.
- **Authority (TD-016):** Every peer simulates only its own cat and sends position, facing and animation (30 Hz, unreliable) plus swipe/ability events. Other cats are not simulated; they follow the received pose. A client never applies damage to another player: its hit is sent to the host, which checks it (`NetHitRules`: damage cap of the attacker's race, reach, repeat rate, attacker alive), applies it to its own copy of the victim through the ordinary damage rules (defense, guard) and broadcasts the result and the new health. Clients only mirror health (`CatVitals.mirror_health`). In PvP the host also owns lives, respawn points, deaths (including leaving the arena), the winner and the results. In Infinite the host owns deaths; a dead cat returns at the start after 2 s. Soulmate's host validates shared-heart proximity and owns hazard damage, turret shots, enemy health, respawns and stage results. Hunger is off in a party.
- **Friendly fire (Infinite):** off by default; then other players' cats cannot be hit. PvP always allows hits.
- **Known limits:** Lifesteal and XP gained from hitting players are not applied in parties; a player's own pose is trusted (a modified client could teleport); latency is not compensated beyond smoothing; the lobby cannot be re-opened after a game; LAN discovery needs UDP broadcast (some Wi-Fi networks block it; use the IP then) and only one game per machine can search at a time; direct IP over the internet needs port forwarding (TD-017). Not tested on mobile.
- **Rejected:** fully server-simulated cats (needs input prediction and rollback; far more code for a LAN prototype); a separate networking autoload (RPC paths and lifecycle stay explicit under `Main`).

### TD-041 — Android export (debug builds)

**Status:** Accepted (2026-12-19)  
**Decision:** Export Android with the prebuilt Godot templates (no Gradle build): `arm64-v8a` only, package `com.nguyenduotuan.catgame`, landscape (existing `window/handheld/orientation`), debug keystore, permissions `INTERNET` and `ACCESS_NETWORK_STATE` (needed for the LAN multiplayer of TD-040). The preset lives in `export_presets.cfg` (committed, no secrets). `rendering/textures/vram_compression/import_etc2_astc` is enabled because Android export requires it.

**Consequences:** The APK builds and is signed but has not been run on a real device; movement feel, scaling, safe areas, touch targets and LAN discovery are untested. No release keystore or Play Store setup exists (a private keystore must stay out of the repository). Other ABIs (`armeabi-v7a`, x86) are off to keep the APK small; enable them if a target device needs them.

**iOS:** The Codemagic workflow builds an unsigned device IPA with bundle ID `com.nguyenduotuan.catgame` (matching Android) for personal sideloading. Xcode signing is disabled in CI; the IPA must be signed on Windows with a free Apple ID through Sideloadly. Free provisioning expires after 7 days, so the app must be refreshed periodically. The workflow has not yet been run or validated; App Store and TestFlight distribution are not configured.

### TD-042 — Soulmate co-op mode

**Status:** Accepted (2026-12-19, requested by the project owner)
**Decision:** Add Soulmate as a two-player LAN co-op platform mode. It uses three fixed-layout stages with wall climbing/jumping, cat stacking, lava, spikes and attackable firing turrets. Both players must interact at each shared heart; the host checks both replicated positions before advancing and reports final elapsed time, knockouts and enemies defeated. Solo play is not offered for this mode.

**Consequences:** The mode reuses the existing party, race selection, cat controller, combat and replication systems. Its placeholder geometry and visuals are intentionally small and code-authored for this prototype; LAN behavior and mobile touch play still need real-device testing.

### TD-043 — Wave mode, run cards and elements (solo Infinite)

- **Date:** 2026-12-19
- **Decision:** Solo Infinite is a wave-survival mode (`WaveMode`; it first used the forest PvP arena, replaced by the shared forest map in TD-044). Party Infinite keeps the parkour `World`; waves are not networked yet. Kills give *run experience* (reset every run, `WaveRules.run_xp_needed`); each run level drafts three cards (`RunCatalog`, held in a `RunBuild`). 12 buff cards, each up to level 5; ability slots start at 2 and grow by one per 5 profile (general) levels up to 5; exactly one of six elements (no slot) transforms the cat (tint and aura) and adds a special (10 s cooldown, poison 1 s) plus an effect on every third basic attack. The profile's general experience is unchanged and stays reserved for a later skill tree.
- **Why:** Waves need hostile enemies, which Infinite did not have; per-run cards keep the profile format unchanged.
- **Alternatives:** Add waves to the parkour world (rejected by the owner); save cards in the profile.
- **Consequences:** The race's four directional moves are not used in this mode (the `Abilities` node is disabled). Balance numbers live in `RunCatalog`, `ElementRules` and `WaveRules`; they need playtesting.

### TD-044 — Shared forest map, enemy sprites and wave preparation (Infinite)

- **Date:** 2026-12-20
- **Decision:** Solo (`WaveMode`) and party (`World`) Infinite play on one level, `scenes/world/forest_map.tscn` (`ForestMap`: mostly flat forest with hills, valleys, ponds and ledges). `world.tscn` is an inherited scene of it, so existing node paths are unchanged. `ForestMap` also knows where enemies appear: every third enemy falls from the canopy onto a ledge (`sky_drop_position`), the rest walk in from the forest beyond the screen edge (`walk_in_position`). Enemies are `EnemySprite` animations (idle, walk, attack) from generated sheets (`assets/placeholder/generate_enemies.py`): slime, thornfox and golem for the wave mode, four spirits and a boss for the party mode; the blow lands on the attack animation's strike frame. Between waves there are `WavePrep.SECONDS` (20 s) of preparation; in a party only the host can skip it (E / USE), clients get the countdown through the `wave_prep` event.
- **Pathing:** Ground enemies path through the terrain (`GroundNav` + `PathSteering`) instead of walking straight at the cat; jump heights are per kind (`WaveRules.KINDS[...]["jump"]`, spirits 3 tiles). Spirits are `CharacterBody2D`s that collide with the terrain, so none can pass through the ground.
- **Why:** The floating-platform PvP arena did not fit the forest mode, the two Infinite implementations had two copies of the level, and box enemies without animation were hard to read.
- **Alternatives:** Keep the arena for solo and only add ponds (rejected: a second map to maintain); build the map in code.
- **Consequences:** TD-043's "on the forest PvP arena" no longer holds; the PvP arena scenes are PvP only. Enemy hit boxes come from `EnemySprite.LOOKS`, not from a size multiplier. The sheet cell sizes in `generate_enemies.py` and `EnemySprite.LOOKS` must stay in sync (a test checks the sheet sizes). Wildlife in the solo map is ambient only (food drops are a `World` feature).

### TD-045 — Card games (Blackjack first)

- **Date:** 2026-12-20
- **Decision:** A fourth card on the game mode menu, **Cards**, opens a second menu with the same look (`CardGameMenu`, one parchment scroll per game). Blackjack is the only playable game; Mau Mau, Uno and Go Fish are locked scrolls ("Soon"). Card games are not side-scrolling levels: each game is a single 2D table scene (`scenes/cardgames/blackjack_mode.tscn`) in front of the forest backdrop, on an old, flawed wooden table. Blackjack has a dealer cat that faces the players; games without a dealer will only show their players. The flow reuses the party flow of the other modes: Cards -> game -> party menu (play solo, or host/join a LAN party of 2-8) -> cat pick -> table; leaving the table returns to the card game menu.
- **Structure:** `BlackjackRules` (static arithmetic), `CardDeck` (shoe, shuffling) and `BlackjackRound` (seats, hands, phases, tally; the single source of truth) are plain `RefCounted` code with no scene or network dependency. `BlackjackMode` (the scene root) owns the round on the host or solo, schedules the turn, dealer and result timers, and broadcasts a full snapshot (`bj_state`) after every change; clients send `bj_action` (hit or stand) and `bj_ready`, which the host validates against `BlackjackRound.can_act`. The dealer's hole card is hidden in the snapshot until the dealer plays. `BlackjackTable` and `DealerCat` only draw a snapshot. Card art is `CardArt` (atlas lookups).
- **Rules (prototype):** two decks, reshuffled below 52 cards; players act at the same time; the dealer stands on every 17; a blackjack beats a 21 of three cards; results are win, lose, push or blackjack, counted per seat as a running tally (no betting, so no chips or currency). Everybody stands after 30 s, and a round starts 6 s after the results (the host or solo player can deal early). Double down, split, insurance and betting are not implemented.
- **Why:** The owner asked for card games for solo and party play that do not feel like the platform modes. A snapshot per change is tiny (at most 8 hands) and avoids per-event desync; simultaneous play avoids turn-order stalls.
- **Alternatives:** Hand-built card buttons or TextureRects in the table (rejected: sprites and tweens are simpler); one `CardGame` base class for all games (rejected until a second game shows what is shared; the deck, art and menu already are); a turn-by-turn order (rejected: a slow or absent player would block everybody).
- **Consequences:** Adding a game means a scene, its rules class, an entry in `CardGameMenu.GAMES` and a branch in `Main`; `NetSession` needed no change (it accepts any mode id). Art is placeholder, generated by `assets/placeholder/generate_cardgames.py`. LAN behavior is tested between processes on one computer only. `Main` uses the hub track for the table.

### TD-046 — Shared results screen and Infinite run end

- **Date:** 2026-12-20
- **Decision:** PvP and Infinite share one end screen, `ResultsMenu` (`kind` PVP or RUN). Every player gets a `ResultsCard` (their cat on a mossy stone, name, then numbers underneath), all side by side on the forest backdrop; `ResultsMenu.layout_for(count)` picks the card width, cat scale (3x, 2x, 1x) and stat layout for one to eight players. A mode hands over a `MatchStats`, a list of `ResultsEntry` (id, name, race, colour) and for a run the wave reached. Infinite counts kills, deaths, damage dealt (`CatAttack.damage_dealt`) and damage taken in the same `MatchStats` totals. Solo Infinite (`WaveMode`) ends when the cat falls (results after 1.8 s, with Retry). Party Infinite (`World`) no longer respawns cats: a fallen cat stays down and the run ends when every cat is down; the host sends `over` with the wave and totals and every peer shows the screen (hub only).
- **Why:** Infinite had no end screen, and the PvP table did not scale to the cat-and-name presentation the owner asked for.
- **Alternatives:** A second results scene for Infinite (rejected: duplicates layout code); respawn at the next wave (rejected by the owner in favour of a wipe ending).
- **Consequences:** Party Infinite deaths are permanent for the run; the `respawn` event is gone from `World`. Solo `World` (no party) is unchanged and not reachable from `Main`. Assists exist only in PvP.

### TD-047 — Unified solo and party Infinite

- **Date:** 2026-12-20
- **Decision:** Solo and party Infinite enter the same `WaveMode`. Party runs retain each player's own run-card build, while the host owns wave progression, enemy spawns, movement, health, attacks and final results. The existing `WaveRules` scales enemy count and health by the active party size. `NetSession` events replicate wave state, enemy spawns/health/removals, player builds, attack effects and preparation; clients render host enemy state. The old party `World`/`SpiritEnemy` path is no longer used as the Infinite entry point.
- **Why:** Party Infinite had a separate spirit/loot implementation that did not match solo WaveMode, which caused party enemy behavior and progression to diverge. Reusing the solo lifecycle keeps wave rules, cards, elements and enemies consistent while preserving host authority.
- **Consequences:** TD-043's separate party mode and TD-044's party spirit enemies are superseded for the main Infinite flow. Loot and wildlife systems still present in `World` are not part of the unified WaveMode. LAN test coverage checks scaled first-wave spawns, replicated enemies, prep ownership and cat replication.

## 12. Deferred features

Unless explicitly reintroduced, the following are outside the MVP:

- Large open world and procedural terrain.
- Survival, hunger and food simulation.
- Hunting and ecosystem simulation.
- Crafting and extensive inventory systems.
- Story campaign and quest systems.
- Global matchmaking and public queue services.
- Dedicated servers and host migration.
- Online accounts and cloud saves.
- Large skill trees and complex progression.
- Multiple game modes before the first mode is validated.

## 13. Open questions

- Which export targets actually work (Linux, Windows, Android and iOS are planned, none verified).
- First playable game mode and its rules.
- Final cat class roster, stats and ability designs.
- Hub layout, interactions and visual direction.
- Exact profile fields and progression persistence.
- Network ports, discovery protocol and connection UX.
- Camera behavior and player framing in each game mode.
- Pixel scaling, aspect-ratio and mobile safe-area policy.
- Audio direction and accessibility requirements.

Review this document when a decision changes. Record the date, reason, alternatives and consequences rather than silently changing established architecture.
