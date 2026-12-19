# Development Roadmap — Cat Game

**Status:** Initial incremental plan  
**Last updated:** 2026-12-19

The roadmap prioritizes working, testable milestones. The first game mode is not yet selected, so mode-specific development must wait for that design decision.

## Phase 0 — Project foundation

- [x] Confirm exact Godot version (4.8-stable) and planned export targets. Export presets are not set up yet.
- [x] Create Godot project and Git repository.
- [x] Configure 480 × 270 initial internal resolution and pixel filtering.
- [x] Configure 16 × 16 environment grid (TileSet with collision; placeholder art, see `assets/ASSETS.md`).
- [x] Set up Input Map actions for PC and touch controls.
- [x] Establish naming, folder and responsibility conventions.
- [x] Add a minimal test setup when there is code worth testing.

**Status:** Implemented and tested on Linux (headless tests and windowed render). Still to verify: Windows, Android and iOS.

**Exit condition:** A clean project opens and runs on the initial PC and mobile test targets.

## Phase 1 — Single-player cat prototype

- [x] Create a basic cat scene (placeholder polygon art).
- [x] Implement left/right movement, jump, gravity and collision.
- [x] Add cat sprite-sheet animations: idle, walk, run, jump, fall, land, and sit/lie down after 5 s idle (placeholder art; attack, hurt and death animations wait for combat).
- [x] Add keyboard/mouse controls.
- [x] Add virtual joystick and action buttons (untested on a real device).
- [ ] Test movement feel and screen scaling on actual devices.

**Exit condition:** One cat can move reliably on PC and mobile.

## Phase 2 — Class and ability foundation

- [ ] Define the first class data resource.
- [ ] Separate class configuration from runtime player state.
- [ ] Implement basic stats.
- [ ] Implement one passive ability.
- [ ] Implement one active ability and cooldown.
- [ ] Add basic health and simple combat only as needed for the prototype.
- [ ] Add tests for class data and ability behavior.

**Exit condition:** A class can be selected and its abilities work without class-specific logic being embedded in the movement controller.

## Phase 3 — Multiplayer foundation

- [ ] Implement host creation and client joining.
- [ ] Implement LAN discovery.
- [ ] Implement manual IP and port connection.
- [ ] Set an 8-player configurable session limit.
- [ ] Synchronize player presence, movement and required animation state.
- [ ] Add disconnect handling.
- [ ] End sessions cleanly when the host disconnects.
- [ ] Test LAN on multiple devices.
- [ ] Test direct-IP connectivity on networks where the host is reachable.

**Exit condition:** Multiple players can join and see one another in a test environment.

## Phase 4 — Shared hub

- [ ] Create a small handcrafted side-scrolling hub.
- [ ] Add local and remote cat representations.
- [ ] Add shared camera behavior.
- [ ] Add class selection flow.
- [ ] Add host/join session UI.
- [ ] Add participant/readiness display.
- [ ] Add host-controlled start flow.

**Exit condition:** Players can gather in the shared hub and prepare a hosted session.

## Phase 5 — First game mode

**Blocked until the first game mode is selected and specified.**

- [ ] Define objective, rules and completion conditions.
- [ ] Define player count and class/ability rules.
- [ ] Build a small map and playable loop.
- [ ] Connect the mode to the session lifecycle.
- [ ] Implement results and return flow.
- [ ] Test with multiple players on PC and mobile.

**Exit condition:** A complete session can start, be played, finish and return players to the expected flow.

## Phase 6 — Polish and expansion

- [ ] Improve visual consistency and animation quality.
- [ ] Add sound effects and music. (Looping background music track added; sound effects and volume settings pending.)
- [ ] Improve accessibility and settings.
- [ ] Test performance and usability on target devices.
- [ ] Add further cat classes.
- [ ] Add additional game modes one at a time.
- [ ] Revisit relay/global matchmaking only if direct-IP limitations become a real blocker.

## Deferred / out of current scope

Open-world generation, survival, hunger, hunting, crafting, story campaign, online accounts, cloud saves, global matchmaking and dedicated servers are not MVP tasks.
