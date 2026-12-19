# Technical Decisions — Cat Game

**Status:** Initial baseline; some choices remain proposed  
**Last updated:** 2026-12-19 (engine and language confirmed; TD-033 to TD-036 added)  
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

**Status:** Proposed  
**Direction:** Keep each game mode separate from hub presentation and session coordination. Use a small, documented lifecycle rather than building a generalized plugin framework before multiple modes exist.

Expected lifecycle:
1. Prepare mode and settings.
2. Add/confirm participants.
3. Start gameplay.
4. Report completion/result.
5. Return participants to the hub or session flow.

The first game mode and its exact interface remain TBD.

## 6. Cat classes and gameplay

### TD-010 — Cat class definitions

**Status:** Accepted  
**Decision:** Use data-driven cat class definitions.

In Godot, class definitions can be represented as Resources containing display information, base stats, ability references and presentation references. Runtime player state must remain separate from the shared class definition.

Adding a class should not require modifying the core movement controller.

### TD-011 — Movement

**Status:** Accepted  
**Decision:** Start with classic 2D platformer movement.

Initial scope: horizontal movement, jumping, gravity, falling and collision. Jump reach depends on take-off speed: a walking jump is smaller (~32 px high, ~45 px far), a sprint jump is full size (~40 px high, ~80 px far) and a jump during a dash lunges furthest (~125 px). Sprint (hold Shift, `sprint` action) and a short dash on a cooldown (L, `dash` action) were added on request, both driven through `CatController` intents (`sprint_requested`, `dash_requested`). More advanced movement such as climbing or swimming is deferred until a game mode needs it.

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

**Status:** Proposed  
**Direction:** Evaluate Godot's built-in high-level multiplayer API with ENet for initial LAN/direct-IP sessions.

Keep transport details behind a small networking boundary so the rest of the game does not depend on transport-specific calls.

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
