# Cat Game

A small, multiplayer-first 2D pixel-art cat game built around a shared side-scrolling hub, selectable cat classes, and independently developed game modes.

## Current direction

- **Engine:** Godot 4.8-stable (confirmed 2026-12-19, TD-001)
- **Language:** Statically typed GDScript (confirmed 2026-12-19, TD-002)
- **Renderer:** Compatibility (OpenGL), chosen for mobile and older GPUs (TD-033)
- **Platforms:** PC and mobile from the first prototype (planned exports: Linux, Windows, Android, iOS; none verified yet)
- **Visual style:** Pixel art
- **Internal resolution:** 480 × 270 (initial target)
- **Environment grid:** 16 × 16 pixels
- **Multiplayer:** Up to 8 players, host-authoritative
- **Connections:** LAN discovery and manual IP connection
- **Game structure:** Shared hub plus separate game modes
- **Persistence:** Local profiles stored as versioned JSON
- **Version control:** Git and GitHub

## Documentation

- [Game Design Document](docs/GDD.md)
- [Technical Decisions](docs/decisions.md)
- [Architecture](docs/architecture.md)
- [Roadmap](docs/roadmap.md)
- [AI coding instructions](AGENTS.md)

## Development principles

1. Build a small playable experience before expanding the feature set.
2. Keep functions, classes, scenes and systems focused on clear responsibilities.
3. Prefer straightforward code over unnecessary abstraction.
4. Keep gameplay rules independent from UI and networking code.
5. Avoid adding backend services or paid infrastructure without a demonstrated need.
6. Make PC and mobile input work from the first prototype.
7. Record significant changes to technical decisions in `docs/decisions.md`.

## Getting started

1. Install [Godot 4.8-stable](https://godotengine.org/download) (standard build, not .NET).
2. Open `project.godot` in the editor and press **F5**, or run `godot --path .`.
3. Follow the current milestone in `docs/roadmap.md`.

**Controls (PC):** A/D or arrow keys move, Space/W/Up jump (hold to keep jumping), Shift sprint (hold), L dash (short, with a cooldown; RUN and DASH buttons on touch), K or left mouse click attack (the ATK button on touch), J or right mouse ability (placeholder), E interact (walk up to the teleporter rune in the hub to open the mode selection; Infinite loads the world), Esc goes back one step (world → hub, hub → main menu). On touch devices a virtual joystick and buttons appear and trigger the same Input Map actions; a USE button appears while something can be interacted with. To preview them on desktop, enable *Project Settings > Input Devices > Pointing > Emulate Touch From Mouse* and set `always_show` on the `TouchControls` node.

**Tests (headless):**

```text
godot --headless --path . --script res://tests/run_tests.gd
```

The script exits with code 0 when all checks pass. Tests do not cover device feel, rendering or real multiplayer; test those manually.

## Project layout

```text
project.godot        Engine settings, Input Map, rendering config
scenes/main/         Application root (the only place that switches scenes)
scenes/menus/        Main menu
scenes/hub/          Flat hub shown after Play (same tileset, backdrop and lighting as the world) with a teleporter
scenes/world/        Side-scrolling parkour world, 2400 px wide, with two ponds (entered via the hub teleporter → Infinite mode)
scenes/player/       Placeholder cat (sprite and light)
scenes/ui/           Touch controls (joystick and buttons)
assets/              Art, fonts and the pixel UI theme (sources and licences: assets/ASSETS.md)
resources/           Godot resources (tileset)
scripts/<area>/      Scripts for each of the scene folders, plus scripts/session/
tests/               Headless test runner
tools/               Local, git-ignored tools (e.g. downloaded Godot binary)
```

> The current art (tiles, backgrounds, cat) is generated placeholder art that the pipeline was built around. Replace it with real assets (see `assets/ASSETS.md`).

> Multiplayer, profiles, cat classes, abilities, combat and game modes are not implemented yet. The first game mode and several gameplay details remain undecided.
