AI Coding Agent Instructions
These instructions apply to AI assistants and coding agents working in this repository.
Before changing code
1. Read README.md and the relevant documents under docs/.
2. Inspect the existing project structure and related scripts before creating anything.
3. Identify the existing system responsible for the requested behavior.
4. Ask for clarification when a requirement is ambiguous and a wrong assumption would affect architecture or gameplay.
5. Do not assume deferred features are in scope.
Core engineering principles
- Optimize for a single human developer maintaining AI-assisted code.
- Prefer simple, explicit, readable solutions.
- Separate responsibilities: each class, script, scene and function should have a clear purpose.
- Keep gameplay rules, UI, networking, persistence and presentation separate.
- Reuse existing systems rather than creating duplicate implementations.
- Avoid unnecessary abstractions, frameworks, dependencies and premature generalization.
- Do not create a large generic system for hypothetical future game modes.
- Use typed GDScript if Godot/GDScript is the confirmed project stack.
- Use descriptive names and small, focused functions.
- Avoid deep inheritance and circular dependencies.
Responsibility boundaries
- Player controller: movement and character control.
- Class resources: static class configuration.
- Runtime player state: mutable per-player data.
- Ability logic: activation, cooldown and effects.
- Combat/health: damage and health rules.
- Networking: connections, replication and transport.
- Session management: hosting, joining, readiness and lifecycle.
- Profiles: JSON save/load, validation and migration.
- UI: presentation and forwarding player intent.
- Game modes: their own rules and lifecycle.
Do not move responsibilities between these systems merely to make a quick implementation easier.
Multiplayer rules
- The host is authoritative.
- Validate consequential gameplay actions on the host.
- Never trust a client to decide authoritative damage, results or shared state.
- Keep local UI state local.
- Handle disconnects and invalid network messages safely.
- Maximum initial session size is 8, configurable in one appropriate place.
- Host disconnect ends the session; do not implement host migration unless requested.
Platform and presentation rules
- PC and mobile are first-prototype targets.
- Use shared Input Map actions for keyboard/mouse and virtual touch controls.
- Initial internal resolution target is 480 × 270.
- Initial environment grid is 16 × 16.
- Use nearest-neighbor filtering for pixel art.
- Test touch targets, safe areas and scaling on actual devices.
Data and persistence
- Local profiles use versioned JSON.
- Validate loaded data and handle missing or malformed fields.
- Keep settings separate from profile progression.
- Do not store credentials or secrets in profile files.
Scope protection
Do not implement these unless explicitly requested:
- Large open world or procedural terrain.
- Survival, hunger, hunting or ecosystem simulation.
- Crafting and large inventory systems.
- Story campaign and quests.
- Global matchmaking.
- Dedicated servers, relay services or host migration.
- Online accounts and cloud saves.
The first game mode is undecided. Do not invent its rules or implement a speculative mode.
Delivery expectations
For each task:
1. State the intended change briefly.
2. Make the smallest coherent implementation.
3. Follow existing naming and structure.
4. Add or update tests for important logic.
5. Run relevant tests or explain why they could not be run.
6. Summarize changed files and any manual testing still needed.
7. Update documentation if a recorded decision or project workflow changed.
Do not silently rewrite unrelated systems or introduce broad refactors as part of a small feature.