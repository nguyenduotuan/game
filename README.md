# Cat Game

A small, multiplayer-first 2D pixel-art cat game built around a shared side-scrolling hub, selectable cat classes, and independently developed game modes.

## Current direction

- **Engine:** Godot 4.8-stable (confirmed 2026-12-19, TD-001)
- **Language:** Statically typed GDScript (confirmed 2026-12-19, TD-002)
- **Renderer:** Compatibility (OpenGL), chosen for mobile and older GPUs (TD-033)
- **Platforms:** PC and mobile from the first prototype (Android debug export configured; Linux, Windows and iOS not set up yet)
- **Visual style:** Pixel art
- **Internal resolution:** 480 × 270 (initial target)
- **Environment grid:** 16 × 16 pixels
- **Multiplayer:** Up to 8 players, host-authoritative
- **Connections:** LAN discovery and manual IP connection (implemented for Infinite and PvP; see *Playing with other people*)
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

**Controls (PC):** A/D or arrow keys move, Space/W/Up jump (hold to keep jumping), Shift sprint (hold), L dash (short, with a cooldown; RUN and DASH buttons on touch), K or left mouse click attack (the ATK button on touch), J or right mouse ability (placeholder), B opens the inventory (BAG on touch; click food to eat or gear to equip), E interact (in the hub, walk up to the teleporter rune to open the mode selection, or to the cat statue on the left to open your profile and choose your name), Esc goes back one step. Infinite is the same forest-wave mode solo or in a party: enemies walk in from the forest or drop onto ledges, waves get harder, and the host controls party waves and enemies. More players increase enemy count and health. You get 20 s of preparation between waves; press E / USE to skip it, in a party only the host can. Every run level offers three cards (12 buffs, each up to level 5; 2 ability slots, +1 per 5 profile levels, max 5), and one of six elements (fire, water, ground, air, poison, lightning) transforms your cat, adds a special (10 s cooldown, poison 1 s), and empowers every third attack; keys 1-3 pick a card. In Soulmate, press into a wall to climb, jump while touching a wall to wall-jump, and both players press E/USE at the shared heart to advance. On touch devices a virtual joystick and buttons appear and trigger the same Input Map actions; a USE button appears while something can be interacted with. To preview them on desktop, enable *Project Settings > Input Devices > Pointing > Emulate Touch From Mouse* and set `always_show` on the `TouchControls` node.

**Card games:** in the mode selection, **Cards** opens the card game menu. Blackjack is playable alone or in a LAN party (the same host/join flow as other modes): click or press Enter on **Hit** or **Stand** (Tab or the arrow keys move between them; everybody acts at the same time and the slowest players stand after 30 s), the dealer cat plays, and the next hand is dealt after a few seconds (**Deal** skips the wait for the host or a solo player). Texas Hold'em Poker is party-only for 2-8 players, with a rotating 5/10 blind, fixed-limit betting and private hole cards; the same dealer cat handles the table. Mau Mau, Uno and Go Fish are also available. Esc or **Leave** returns to the card game menu.

**Android (debug build, sideloading):** The `Android` preset in `export_presets.cfg` builds a debug-signed `arm64-v8a` APK (package `com.nguyenduotuan.catgame`, landscape, Android 36 SDK). It builds and is correctly signed, but it has **not been run on a device yet**, so treat it as untested.

./tools/Godot_v4.8-stable_linux.x86_64 --headless --path . --export-debug Android build/CatGame.apk

1. One-time setup: JDK 17, the Android SDK (`platform-tools`, `build-tools;36.1.0`, `platforms;android-36`), the Godot 4.8 export templates (*Editor > Manage Export Templates*) and a debug keystore. Set the JDK, SDK and keystore paths in *Editor Settings > Export > Android*.
2. Build: `godot --headless --path . --export-debug Android build/CatGame.apk` (or *Project > Export* in the editor). `build/` is git-ignored.
3. Install on a phone with USB debugging enabled: `adb install -r build/CatGame.apk`, or copy the APK to the phone and open it (allow installs from unknown sources). With a connected device you can also use the editor's one-click deploy button.
4. Play: touch controls appear automatically (joystick plus RUN, DASH, ATK, jump and USE buttons). LAN play needs the phone and host on the same Wi-Fi.

Release (Play Store) signing is not set up; it needs a private release keystore that must never be committed.

**iOS (free personal sideload):** The `ios-ipa` Codemagic workflow builds an unsigned device IPA for bundle ID `com.nguyenduotuan.catgame`; it does not require App Store signing assets. Download the artifact and use [Sideloadly](https://sideloadly.io/) on Windows to sign/install it with a free Apple ID. Free-signed apps need refreshing every 7 days and are limited to 3 active apps per device. Codemagic's macOS build minutes may have separate plan limits or costs. This is for personal testing only, not App Store or TestFlight distribution, and the workflow has not yet been run.

**Tests (headless):**

```text
godot --headless --path . --script res://tests/run_tests.gd
```

The script exits with code 0 when all checks pass. Tests do not cover device feel or rendering; test those manually. Real host/client processes over loopback (PvP, Infinite, Soulmate heart progression, a Blackjack round, full or started parties, the menu flow) run with:

```text
tests/run_net_tests.sh
```

It takes about a minute and uses fixed timings, so rerun it once if a check on slow hardware fails. After adding a `class_name`, run `godot --headless --path . --import` once so scripts and tests can see it.

The cat statue on the left of the hub opens the local profile editor to choose a name, which then appears small and light above your cat (and above every fighter in PvP). Completed local PvP matches against the bot show damage, kills, deaths and assists, with options to return to the hub or replay the same arena. Soulmate has three co-op levels and shared-heart progression; its results show time, knockouts and enemies defeated. Infinite is an endless forest-wave run with shared host-authoritative party enemies and per-player run-card builds; a party run ends when every cat is down. PvP and Infinite show the shared results screen; party results return to the hub.

## Playing with other people (LAN)

Up to 8 players can play Infinite, PvP or Blackjack together on one local network; Soulmate is for exactly 2 players. Every player needs the game running on their own computer, on the same network.

1. **Host:** in the hub press **E** at the teleporter, choose **Infinite**, **PvP** or **Soulmate** (or **Cards**, then **Blackjack**), set **PLAYERS** (2-8) where available and host a party. Soulmate fixes the party size to two and has no solo option. You are in the lobby; in Infinite you can turn **Friendly fire** on so players can hurt each other.
2. **Join:** do the same, but pick the host's party in **FOUND ON YOUR NETWORK**, or type the host's IP address (for example `192.168.0.12`) and press **Join**. A full party, a started game or a different game version is refused with a message.
3. **Start:** when everyone is in, the host presses **Start**. Everybody picks a cat; the lobby then shows every player's name and cat. For PvP the host chooses the map, and the game starts for everyone.
4. **PvP** is free-for-all with three lives each; the last cat standing wins. Leaving (Esc) leaves the party; if the host disconnects, clients see a notice and are returned to the hub. After a party match, the results screen goes back to the hub (there is no rematch yet).
5. **Soulmate** is a co-op platform mode: both cats climb, stack, fight turrets and avoid lava, spikes and shots; both must interact at each heart to advance through three levels.

Ports: UDP/ENet **24500** for the game and UDP **24501** for finding parties (both in `scripts/session/session_config.gd`). Allow them through the firewall on the host. If a network blocks broadcasts (some Wi-Fi), join by IP. Internet play works only if the host's router forwards port 24500. To try it on one computer, run two copies of the game and join `127.0.0.1` (only one copy can show the party list).

## Project layout

```text
project.godot        Engine settings, Input Map, rendering config
scenes/main/         Application root (the only place that switches scenes)
scenes/menus/        Main menu
scenes/hub/          Flat hub shown after Play (same tileset, backdrop and lighting as the world) with a teleporter
scenes/world/        Forest map (2400 px wide, ponds, hills, wildlife) used by Infinite and other world scenes
scenes/soulmate/     Two-player co-op platform levels
scenes/cardgames/    Card game tables (Blackjack), one scene per game
scenes/player/       Placeholder cat (sprite and light)
scenes/ui/           Touch controls (joystick and buttons)
assets/              Art, fonts and the pixel UI theme (sources and licences: assets/ASSETS.md)
resources/           Godot resources (tileset)
scripts/<area>/      Scripts for each of the scene folders, including items, profiles, soulmate and session systems
tests/               Headless test runner
tools/               Local, git-ignored tools (e.g. downloaded Godot binary)
```

> The current art (tiles, backgrounds, cat) is generated placeholder art that the pipeline was built around. Replace it with real assets (see `assets/ASSETS.md`).

> LAN multiplayer works as a first prototype (tested between processes on one computer, not yet between devices or on mobile). Local profiles, races, combat, solo and party Infinite waves, PvP against a bot, parties and the three-level Soulmate mode are available as prototypes; real-device playtests remain outstanding.
