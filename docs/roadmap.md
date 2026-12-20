# Development Roadmap — Cat Game

**Status:** Initial incremental plan  
**Last updated:** 2026-12-19

The roadmap prioritizes working, testable milestones. Soulmate is the selected initial co-op mode; its implementation and real-device validation are tracked below.

## Phase 0 — Project foundation

- [x] Confirm exact Godot version (4.8-stable) and planned export targets. An Android debug export preset exists (TD-041); other platforms have none yet.
- [x] Create Godot project and Git repository.
- [x] Configure 480 × 270 initial internal resolution and pixel filtering.
- [x] Configure 16 × 16 environment grid (TileSet with collision; placeholder art, see `assets/ASSETS.md`).
- [x] Set up Input Map actions for PC and touch controls.
- [x] Establish naming, folder and responsibility conventions.
- [x] Add a minimal test setup when there is code worth testing.

**Status:** Implemented and tested on Linux (headless tests and windowed render). Android builds a signed debug APK but is not yet run on a device. Still to verify: Windows, Android on a device and iOS.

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

- [x] Implement host creation and client joining (party menu and lobby, TD-040).
- [x] Implement LAN discovery (UDP broadcast).
- [x] Implement manual IP connection (the port is fixed in `SessionConfig`; there is no port field).
- [x] Set an 8-player configurable session limit (the host picks 2-8).
- [x] Synchronize player presence, movement and required animation state.
- [x] Add disconnect handling.
- [x] End sessions cleanly when the host disconnects.
- [ ] Test LAN on multiple devices (only loopback processes are tested so far).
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

## Phase 5 — Soulmate co-op

- [x] Define a two-player shared-heart objective and completion rules.
- [x] Add three stages with hazards, climbable walls, stacking and attackable firing enemies.
- [x] Connect the mode to the LAN party, race selection and host-authoritative session lifecycle.
- [x] Show shared run results, including time, knockouts and enemies defeated.
- [x] Add headless checks for mode flow, level completion and wall movement.
- [ ] Test two real LAN devices and mobile touch controls.

**Exit condition:** Two players can start, finish all three levels and return from results on supported devices.

## Phase 6 — Polish and expansion

- [x] Add endless forest waves to Infinite, with host-authoritative spirits and a boss every fifth level.
- [x] Add persistent food/equipment inventory, rarity-based drops, equipment stats and inventory icons.
- [x] Add a Cards mode with a card game menu, rustic card art, a wooden table and solo and LAN Blackjack with a dealer cat.
- [ ] Add Blackjack betting, double down and split if wanted; add Mau Mau, Uno, Go Fish and other card games one at a time.
- [ ] Test Blackjack between multiple real LAN devices and on touch.
- [ ] Test Infinite waves and loot between multiple real LAN devices.
- [ ] Improve visual consistency and animation quality.
- [ ] Add sound effects and music. (Looping per-screen music tracks added; sound effects and volume settings pending.)
- [ ] Improve accessibility and settings.
- [ ] Test performance and usability on target devices.
- [ ] Add further cat classes.
- [ ] Add additional game modes one at a time.
- [ ] Revisit relay/global matchmaking only if direct-IP limitations become a real blocker.

## Deferred / out of current scope

Open-world generation, full survival simulation, broad hunting/ecosystem systems, crafting, story campaign, online accounts, cloud saves, global matchmaking and dedicated servers are not MVP tasks.
