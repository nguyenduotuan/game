class_name SessionConfig
extends RefCounted
## Single place for session-wide limits and network settings. Networking/session code must
## read these values instead of using literals (see TD-015).

const MAX_PLAYERS: int = 8
const MIN_PLAYERS_TO_START: int = 2
## ENet game port; LAN discovery announces on DISCOVERY_PORT (UDP broadcast).
const GAME_PORT: int = 24500
const DISCOVERY_PORT: int = 24501
## Bumped whenever messages change, so builds that cannot talk to each other refuse to join.
const PROTOCOL_VERSION: int = 1
