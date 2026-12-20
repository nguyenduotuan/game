# Game Design Document — Cat Game

**Status:** Initial concept and MVP definition  
**Last updated:** 2026-12-19

## 1. Game overview

Cat Game is a 2D pixel-art multiplayer game centered on playable cats with distinct classes, stats and abilities.

Players enter a shared side-scrolling hub, choose a cat class, and host or join game sessions. The project will grow through the addition of separate game modes over time.

The initial goal is not to build a large open world or a full-scale RPG. Infinite uses a focused endless-wave loop with persistent cat equipment and loot.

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
| Main progression feature | Cat classes, abilities and persistent equipment |
| Initial co-op mode | Soulmate (two-player LAN co-op) |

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

Wall climbing and wall jumping are enabled specifically in Soulmate; they remain opt-in on the shared cat controller. Swimming remains deferred.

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

Each mode is self-contained and reuses shared player, class, input and session systems where appropriate.

### 9.1 Soulmate

Soulmate is a two-player cooperative platform mode played through the existing LAN party flow. Both cats traverse three handcrafted-layout stages with gaps, lava, spikes, climbable walls, raised platforms and hostile turrets that fire avoidable shots. Cats can stand on one another and climb or wall-jump to reach routes.

Each stage ends at a shared heart. Each player must approach and interact with it; the host checks both players are still at the heart before advancing. The host owns hazard damage, turret shots, enemy health, respawns and stage completion. Finishing the third stage shows a shared results screen with elapsed time, knockouts and enemies defeated. Soulmate requires exactly two party members and has no solo option.

### 9.2 Infinite forest waves

Infinite keeps the existing handcrafted forest and adds an endless sequence of combat levels. It supports solo play and the existing hosted party sizes; every player in a party fights the same spirits and fifth-level bosses. The host owns wave progression, enemy health and attacks, and validates multiplayer loot pickups.

Spirits emerge near the forest edges, pursue cats and use readable, minimal animations with varied silhouettes and colors. Each cleared wave starts the next with more and stronger spirits. Every fifth wave adds a stronger boss. The HUD announces each wave and tracks spirits defeated out of the wave total. Solo and party runs end with the shared results screen (every player's cat with name and numbers underneath, laid out for one to eight players): a solo run ends when the cat falls; in a party fallen cats stay down and the run ends when every cat is down. Persistent profile loot is retained.

Enemies can drop equipment, but drops are not guaranteed. Common gear is more likely than rare gear; bosses have a higher overall drop chance and a better rarity distribution. Wildlife can drop species-specific food, which restores health and hunger when used from the inventory.

The local profile stores a 24-slot stackable inventory, equipped gear and gear levels between runs. Equipment has five slots: helmet, body armor, amulet, claws and gadget. Rarity and gear level affect stats; duplicate gear upgrades its level. Equipment can improve damage, defense, health, regeneration, movement or lifesteal. Inventory and equipment presentation remain local, while the host computes shared combat outcomes.

### 9.3 Card games

The fourth entry of the mode menu, **Cards**, opens a second menu that looks exactly like the first, with one scroll per card game. They are meant to feel unlike the side-scrolling modes: each game is a single table on screen, in front of the forest, on an old wooden table with knots, scratches, rings and chips. Blackjack and Texas Hold'em Poker are playable; the other card games are added one at a time.

**Blackjack** has a dealer cat (green eyeshade, vest and bow tie) who faces every player from across the table. Up to eight cats sit along the near edge, each with its own hand, total and result; play alone or host and join a LAN party like other modes. Everybody chooses Hit or Stand at the same time; after 30 seconds the slowest players stand. The dealer then reveals the hole card and draws to 17, and each seat wins, loses, pushes or scores a blackjack. The next round is dealt a few seconds later (the host or solo player can deal early). Results are a running win/lose/push tally; there is no betting.

**Poker** is fixed-limit Texas Hold'em for a LAN party of two to eight players, using the same dealer cat and table view. Each player starts with 500 session chips; 5/10 blinds rotate with the dealer button. Players act in turn with check, call, fixed-limit bet/raise or fold, with 30 seconds per action. The host deals private hole cards and shared flop, turn and river cards, ranks each live player's best five-card hand, and awards the pot (ties split it). Chips reset to 500 when a player cannot cover the big blind; chips are not saved to the profile. Poker has no solo opponents.

The cards are rustic pixel art: worn parchment with ink-coloured suits, cat faces on the jacks, queens and kings, and a paw print on the green back.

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
- Soulmate, a two-player co-op mode with three stages and a shared completion objective.
- Infinite forest waves, including a boss every fifth level, persistent equipment and food loot.
- Card games, starting with solo and party Blackjack played at a table with a dealer cat.
- PC keyboard/mouse and mobile virtual controls.
- Basic save/load and lightweight automated tests.

### Explicitly deferred

- Large open world.
- Procedural terrain and structures.
- Full survival and hunger simulation.
- Hunting and ecosystem simulation.
- Crafting and large inventory systems beyond Infinite's compact 24-slot inventory.
- Story campaign.
- Global matchmaking.
- Dedicated servers and relay infrastructure.
- Online accounts and cloud saves.
- Extensive skill trees.
- Many game modes before the current modes are validated.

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

- What are the initial cat classes and their gameplay identities?
- What stats should classes have?
- What are the first active and passive abilities?
- What is the hub's theme, layout and interaction set?
- How are players selected and represented in the hub?
- What is the combat model and what happens on defeat?
- What progression, if any, is retained between game modes?
- What are the final visual palette, sprite dimensions and audio direction?
