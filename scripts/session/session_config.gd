class_name SessionConfig
extends RefCounted
## Single place for session-wide limits. Networking/session code must read
## these values instead of using literals (see TD-015).

const MAX_PLAYERS: int = 8
