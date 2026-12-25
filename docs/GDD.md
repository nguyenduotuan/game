# Game Design Document — Cat Game

**Status:** Initial concept and MVP definition  
**Last updated:** 2026-12-19

## 1. Game overview

Cat Game is a 2D pixel-art multiplayer game centered on playable cats with distinct classes, stats and abilities.

Players enter a shared side-scrolling hub, choose a cat class, and host or join game sessions. The project will grow through the addition of separate game modes over time.

The initial goal is not to build a large RPG or open world. It is to create a polished, small and enjoyable multiplayer foundation that can be expanded without replacing its core systems.

### High-level identity

| Attribute | Direction |
|---|---|
| Genre | Action / Adventure |
| Format | 2D |
| Perspective | Side-scrolling |
| Art style | Pixel art |
| Platforms | PC and mobile |
| Multiplayer | Host-based, up to 8 players |
| Main social space | Shared side-scrolling hub |
| Main progression feature | Cat classes and their abilities |
| First game mode | TBD |

## 2. Design pillars

### 2.1 Cats are the characters

Cats are the central identity of the game. Each class should feel and play differently through its stats and abilities while sharing a common core character controller.

The game may use fictional abilities, but character presentation and animation should retain a recognizable cat-like feel.

### 2.2 Social shared hub

The hub is a small, shared 2D environment. Players should be able to see other players' cats moving and interacting in the same space.

It is both a social meeting point and the place from which players organize game sessions.

### 2.3 Small, expandable game modes

Game modes should be added individually. The first mode must be small enough to complete and test before expanding the game.

### 2.4 Attractive, readable pixel art

Pixel art should have a coherent visual style. Character silhouettes, animations, effects and UI must remain readable on both PC and mobile displays.

### 2.5 Maintainable development

The game should remain manageable for one developer using AI-assisted coding. Features should be implemented in clear, separate systems with minimal unnecessary complexity.

## 3. Core player flow

The intended high-level flow is:

1. Launch the game.
2. Choose or create a local player profile.
3. Select a cat class.
4. Enter the hub.
5. Host a session or join an existing session.
6. Wait for participants and prepare the session.
7. The host starts the selected game mode.
8. Play the game mode.
9. View the outcome and return to the hub/session flow.

Exact menu transitions, reconnection behavior and post-game flow remain to be designed.

## 4. Main menu and local profiles

The game will initially use local profiles rather than online accounts.

Expected responsibilities:
- Create or select a local profile.
- Store profile-specific player data.
- Store local settings separately from gameplay progression.
- Handle missing or invalid profile data gracefully.

The exact profile fields, profile limit and profile deletion behavior are TBD.

## 5. Cat classes

Players choose a cat class. Classes differ through base stats and active and passive abilities.

### 5.1 Class design principles

- All classes share the same foundational movement and interaction systems.
- Classes should have meaningful differences.
- Class configuration should be data-driven.
- Adding a class should not require rewriting the player controller.
- Class-specific behavior should be implemented through reusable ability or modifier logic where practical.

### 5.2 Class data

A class definition may contain:
- Internal identifier.
- Display name.
- Description and visual presentation.
- Base stats.
- Passive ability references.
- Active ability references.
- Sprite/animation references.
- Optional class-specific UI presentation.

The final stat list, balance model, class roster and abilities are TBD.

### 5.3 Abilities

The game supports:

**Passive abilities**
- Always active or triggered automatically by defined conditions.
- Modify stats or provide a persistent gameplay effect.

**Active abilities**
- Triggered by the player.
- May have cooldowns or other constraints.
- Must work with the shared PC/mobile input model.

Initial implementation should remain small. A large skill tree is not part of the MVP.

## 6. Player movement and combat

### 6.1 Movement

Initial movement is classic 2D platformer movement:
- Move left and right.
- Jump.
- Fall under gravity.
- Collide with the environment.
- Sprint (hold) and a short dash with a cooldown. Jumps keep their take-off speed: walking is short, sprinting goes further, and jumping during a dash lunges furthest.

Advanced traversal such as climbing, swimming and wall jumping is deferred until justified by a game mode.

### 6.2 Combat

The initial combat direction is simple combat:
- Basic attack behavior.
- Health and damage.
- Clear feedback when damage is received.

Exact weapons, attack types, hit detection, invulnerability rules and death behavior are TBD.

### 6.3 Camera

The hub uses a shared camera suitable for the shared side-scrolling environment. Game modes may choose their own camera approach. Split-screen is not currently specified.

## 7. Shared hub

The hub is a handcrafted 2D side-scrolling environment shared by the players in a session.

### 7.1 Hub goals

- Provide a recognizable home space for players.
- Show other connected cats.
- Allow players to move around.
- Provide access to class selection and session/game options.
- Give players a place to gather before starting a game.

### 7.2 Multiplayer behavior

Up to 8 players can be present in a session. Player movement and relevant visual states should be synchronized so that participants see one another.

UI panels and local menu navigation do not need to be replicated unless they represent shared session state.

### 7.3 Hub content

The initial hub should be compact. Its exact layout, art, interactable objects and environmental theme are TBD.

Do not build the former open-world structure, procedural biomes or survival systems as part of the hub.

## 8. Hosting, joining and game sessions

### 8.1 Hosting

A player can host a session. The host is authoritative for session state and starts the selected game mode.

### 8.2 Joining

Players can join using:
- LAN session discovery.
- Manual IP and port entry.

Direct internet IP connections depend on network reachability and may require port forwarding. The initial design does not guarantee that connections work through CGNAT or restrictive firewalls.

### 8.3 Session capacity

The initial maximum is 8 players per session. The value should be configurable.

### 8.4 Host authority and disconnects

The host controls authoritative session/game state. If the host disconnects, the session ends. Host migration is not part of the initial scope.

### 8.5 Queue meaning

The initial queue is host-managed: players join a hosted session, prepare, and the host starts the game. Global matchmaking is deferred.

## 9. Game modes

The game will contain multiple modes eventually, but the first mode has not yet been selected.

Each mode should be self-contained and use shared player, class, input and session systems where appropriate.

A future game mode specification should define:
- Core objective and rules.
- Number of players and team structure.
- Map and duration.
- Win/loss or completion conditions.
- Class and ability restrictions, if any.
- Scoring and rewards, if any.
- Camera behavior.
- Required UI and audio feedback.

Do not invent these rules before selecting the first mode.

## 10. Art and audio direction

### 10.1 Art

- 2D pixel art.
- Initial internal resolution target: 480 × 270.
- 16 × 16 environment grid.
- Sprite-sheet animation.
- Readable cat silhouettes and class distinctions.
- Consistent palette, outlines, lighting and effects.

The final palette, sprite dimensions, animation frame counts and environment theme remain TBD.

### 10.2 Asset workflow

Use a mixed workflow:
- AI-assisted concept art and visual exploration.
- Manually created or edited final sprites.
- Free or purchased assets when suitable and properly licensed.

Keep source files and asset attribution where applicable.

### 10.3 Audio

Music, sound effects, accessibility options and audio style have not yet been specified. They should be designed before a public release, but need not block the first movement/networking prototype.

## 11. Platforms and controls

### PC
- Keyboard and mouse.
- Controls should be documented and configurable where practical.

### Mobile
- Virtual joystick.
- On-screen action buttons.
- UI layouts must account for different aspect ratios and touch-safe areas.

Both platforms are intended to be supported from the first prototype. Test actual devices early, particularly for touch input and networking.

## 12. MVP scope

### Included in the initial development target

- Godot-based 2D project (engine selection remains proposed in the technical decisions).
- Pixel-art rendering setup.
- Basic cat movement.
- Shared side-scrolling hub.
- Local profiles.
- Data-driven cat class selection.
- Initial active and passive ability support.
- Host-authoritative multiplayer for up to 8 players.
- LAN discovery and manual IP connection.
- Basic session readiness and host-start flow.
- One small first game mode, to be selected.
- PC keyboard/mouse and mobile virtual controls.
- Basic save/load and lightweight automated tests.

### Explicitly deferred

- Large open world.
- Procedural terrain and structures.
- Survival, hunger and food.
- Hunting and ecosystem simulation.
- Crafting and large inventory systems.
- Story campaign.
- Global matchmaking.
- Dedicated servers and relay infrastructure.
- Online accounts and cloud saves.
- Extensive skill trees.
- Many game modes before the first mode is validated.

## 13. Success criteria for the first playable milestone

The first meaningful prototype should demonstrate that:

1. The game launches on the chosen PC and mobile test targets.
2. A player can control a cat with the appropriate input method.
3. The hub can display multiple connected players.
4. A host can create a session.
5. Another player can discover or join it over LAN.
6. A player can connect using manual IP where network conditions permit.
7. The host can start the selected first game mode.
8. The session can finish and return to the expected flow.
9. Local profile data can be saved and loaded.
10. The code remains understandable, with clear responsibility boundaries.

## 14. Open design questions

- What is the first game mode?
- What are the initial cat classes and their gameplay identities?
- What stats should classes have?
- What are the first active and passive abilities?
- What is the hub's theme, layout and interaction set?
- How are players selected and represented in the hub?
- What is the combat model and what happens on defeat?
- What progression, if any, is retained between game modes?
- What are the final visual palette, sprite dimensions and audio direction?
