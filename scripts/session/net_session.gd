class_name NetSession
extends Node
## The networking boundary and lobby of a hosted party (TD-015, TD-021): ENet transport,
## the roster of players, the lobby phases and two generic message channels for game
## modes (`send_event` for reliable events, `send_state` for frequent unreliable updates).
## Game modes never use RPCs themselves; they listen to `game_event` and `cat_state_received`.
##
## The host is authoritative: it admits players (the lobby must be open and not full),
## owns the roster and decides when the party moves on. Clients only send requests.
## Peer ids double as player ids (the host is always 1). A joining player cannot enter once
## the host has started the game, and if the host leaves the session ends for everyone.
##
## A hub is a session in the `HUB_MODE` mode: visitors are not admitted at once but wait in
## `pending` until the host accepts or rejects them. When the host picks a game, `open_party`
## turns the hub into that game's lobby and everyone in it is placed into the party.
##
## Main owns one NetSession (a child named "NetSession", so RPC paths match on every peer).

signal roster_changed
signal requests_changed
signal joined
signal join_failed(reason: String)
signal session_ended(reason: String)
signal phase_changed(phase: int)
signal game_starting(config: Dictionary)
signal player_left(id: int)
signal game_event(sender_id: int, kind: StringName, data: Dictionary)
signal cat_state_received(sender_id: int, state: Dictionary)

enum Phase { LOBBY, PICKING, PLAYING }

const HOST_ID := 1
const HUB_MODE: StringName = &"hub"
const MAX_NAME_LENGTH := 16
const DENIAL_GRACE_SECONDS := 1.0

var mode: StringName = &""
var max_players: int = SessionConfig.MAX_PLAYERS
var friendly_fire: bool = false
var phase: Phase = Phase.LOBBY
## Player id -> {"name": String, "race": String}. "race" stays empty until the player picks.
var players: Dictionary = {}
## Host of a hub: peer id -> name of the visitors waiting to be accepted.
var pending: Dictionary = {}

var _peer: ENetMultiplayerPeer
var _hosting: bool = false
var _in_session: bool = false
var _local_peer_id: int = 0
var _local_name: String = ""
var _port: int = SessionConfig.GAME_PORT
var _beacon: LanBeacon


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


func is_active() -> bool:
	return _in_session


func is_host() -> bool:
	return _in_session and _hosting


## True in a game party; a hub (HUB_MODE) is only the place players gather before one.
func in_party() -> bool:
	return _in_session and mode != HUB_MODE


func local_id() -> int:
	return _local_peer_id if _in_session else 0


## Player ids in a stable order, so every peer builds its fighters the same way.
func player_ids() -> Array[int]:
	var ids: Array[int] = []
	for id: int in players:
		ids.append(id)
	ids.sort()
	return ids


func is_full() -> bool:
	return players.size() >= max_players


## True once every player has picked a race.
func all_picked() -> bool:
	for id: int in players:
		if str(players[id]["race"]).is_empty():
			return false
	return not players.is_empty()


func race_of(id: int) -> CatRace:
	return RaceCatalog.find(StringName(str(players[id]["race"]))) if players.has(id) else null


## Opens a party on this machine. `lobby_size` is the host's player limit (including the host).
func host(new_mode: StringName, lobby_size: int, player_name: String, port: int = SessionConfig.GAME_PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, SessionConfig.MAX_PLAYERS - 1)
	if error != OK:
		return error
	_peer = peer
	_port = port
	multiplayer.multiplayer_peer = peer
	_hosting = true
	_in_session = true
	_local_peer_id = HOST_ID
	mode = new_mode
	max_players = clampi(lobby_size, SessionConfig.MIN_PLAYERS_TO_START, SessionConfig.MAX_PLAYERS)
	_local_name = _clean_name(player_name)
	players = {HOST_ID: {"name": _local_name, "race": ""}}
	_beacon = LanBeacon.new()
	add_child(_beacon)
	_beacon.start(_announcement())
	roster_changed.emit()
	return OK


## Connects to a party. `joined` follows once the host accepts, `join_failed` otherwise.
func join(address: String, player_name: String, port: int = SessionConfig.GAME_PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, port)
	if error != OK:
		return error
	_peer = peer
	multiplayer.multiplayer_peer = peer
	_hosting = false
	_in_session = true
	_local_peer_id = 0
	_local_name = _clean_name(player_name)
	return OK


## Leaves (or, as the host, closes) the party. Safe to call at any time.
func leave() -> void:
	if _beacon != null:
		_beacon.queue_free()
		_beacon = null
	if _peer != null:
		multiplayer.multiplayer_peer = null
		_peer.close()
		_peer = null
	_hosting = false
	_in_session = false
	_local_peer_id = 0
	players = {}
	pending = {}
	phase = Phase.LOBBY
	friendly_fire = false


## Host of a hub: lets a waiting visitor in.
func accept_join(id: int) -> void:
	if not is_host() or not pending.has(id):
		return
	if is_full():
		reject_join(id, "The hub is full.")
		return
	players[id] = {"name": _clean_name(str(pending[id])), "race": ""}
	pending.erase(id)
	requests_changed.emit()
	_publish()


## Host of a hub: turns a waiting visitor away.
func reject_join(id: int, reason: String = "The host declined your request.") -> void:
	if not is_host() or not pending.has(id):
		return
	pending.erase(id)
	requests_changed.emit()
	_deny(id, reason)


## Host of a hub: the hub becomes the lobby of `new_mode` and every member is in the party.
func open_party(new_mode: StringName, lobby_size: int) -> bool:
	if not is_host() or mode != HUB_MODE or new_mode == HUB_MODE:
		return false
	for id: int in pending.keys():
		reject_join(id, "The host started a game.")
	mode = new_mode
	max_players = clampi(lobby_size, maxi(players.size(), SessionConfig.MIN_PLAYERS_TO_START), SessionConfig.MAX_PLAYERS)
	_publish()
	return true


func set_friendly_fire(enabled: bool) -> void:
	if is_host() and phase == Phase.LOBBY and enabled != friendly_fire:
		friendly_fire = enabled
		_publish()


## Host: closes the lobby and sends everyone to pick a cat.
func begin_picking() -> bool:
	if not is_host() or phase != Phase.LOBBY or players.size() < SessionConfig.MIN_PLAYERS_TO_START:
		return false
	for id: int in players:
		players[id]["race"] = ""
	_set_phase(Phase.PICKING)
	_publish()
	return true


## Any player: locks in a race. Only valid while the party is picking.
func choose_race(race_id: StringName) -> void:
	if not _in_session:
		return
	if is_host():
		_apply_pick(HOST_ID, str(race_id))
	else:
		_pick_race.rpc_id(HOST_ID, str(race_id))


## Host: starts the game for everyone once every player has picked (card games skip the picking). `config` is mode specific
## (PvP sends the arena id) and must only hold plain values.
func start_game(config: Dictionary = {}) -> bool:
	if not is_host() or not _can_start():
		return false
	_set_phase(Phase.PLAYING)
	_publish()
	_start.rpc(config)
	game_starting.emit(config)
	_stop_beacon()
	return true


## Reliable message to `target` (0 = everyone else, HOST_ID = the host). Never delivered to the sender.
func send_event(kind: StringName, data: Dictionary = {}, target: int = 0) -> void:
	if not _in_session:
		return
	if target == 0:
		_event.rpc(str(kind), data)
	elif players.has(target) and target != local_id():
		_event.rpc_id(target, str(kind), data)


## Frequent unreliable update to everyone else (a cat's position and pose).
func send_state(state: Dictionary) -> void:
	if _in_session and players.size() > 1:
		_state.rpc(state)


func _can_start() -> bool:
	if CardGames.is_card_game(mode):
		return phase == Phase.LOBBY and players.size() >= SessionConfig.MIN_PLAYERS_TO_START
	return phase == Phase.PICKING and all_picked()


func _clean_name(player_name: String) -> String:
	var cleaned := player_name.strip_edges().left(MAX_NAME_LENGTH)
	return cleaned if not cleaned.is_empty() else "Player"


func _announcement() -> Dictionary:
	return {
		"game": "catgame",
		"version": SessionConfig.PROTOCOL_VERSION,
		"name": "%s's %s" % [_local_name, "hub" if mode == HUB_MODE else "party"],
		"mode": str(mode),
		"players": players.size(),
		"max": max_players,
		"port": _port,
	}


func _stop_beacon() -> void:
	if _beacon != null:
		_beacon.stop()


func _set_phase(new_phase: Phase) -> void:
	if phase != new_phase:
		phase = new_phase
		phase_changed.emit(phase)


## Host: sends the roster and lobby settings to everyone and refreshes the announcement.
func _publish() -> void:
	_roster.rpc(_snapshot())
	if _beacon != null:
		_beacon.info = _announcement()
	roster_changed.emit()


func _snapshot() -> Dictionary:
	return {"mode": str(mode), "max": max_players, "ff": friendly_fire, "phase": int(phase), "players": players}


func _apply_pick(id: int, race_id: String) -> void:
	if phase != Phase.PICKING or not players.has(id) or RaceCatalog.find(StringName(race_id)) == null:
		return
	players[id]["race"] = race_id
	_publish()


func _on_connected_to_server() -> void:
	_local_peer_id = multiplayer.get_unique_id()
	_hello.rpc_id(HOST_ID, _local_name, SessionConfig.PROTOCOL_VERSION)


func _on_connection_failed() -> void:
	leave()
	join_failed.emit("Could not reach the party.")


func _on_server_disconnected() -> void:
	if not _in_session:
		return
	var was_admitted := players.has(_local_peer_id)
	leave()
	if was_admitted:
		session_ended.emit("The host left the party.")
	else:
		join_failed.emit("The host closed the connection.")


func _on_peer_disconnected(id: int) -> void:
	if is_host() and pending.erase(id):
		requests_changed.emit()
	if not is_host() or not players.has(id):
		return
	players.erase(id)
	player_left.emit(id)
	_publish()


@rpc("any_peer", "call_remote", "reliable")
func _hello(player_name: String, version: int) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	var denial := ""
	if players.has(id) or pending.has(id):
		return
	elif version != SessionConfig.PROTOCOL_VERSION:
		denial = "Different game version."
	elif phase != Phase.LOBBY:
		denial = "The game already started."
	elif is_full():
		denial = "The party is full."
	if not denial.is_empty():
		_deny(id, denial)
		return
	if mode == HUB_MODE:
		pending[id] = _clean_name(player_name)
		requests_changed.emit()
		return
	players[id] = {"name": _clean_name(player_name), "race": ""}
	_publish()


func _deny(id: int, reason: String) -> void:
	_denied.rpc_id(id, reason)
	# The refused player leaves by itself on receiving the reason; this is only a fallback.
	get_tree().create_timer(DENIAL_GRACE_SECONDS).timeout.connect(func() -> void:
		if _peer != null and not players.has(id):
			_peer.disconnect_peer(id))


@rpc("authority", "call_remote", "reliable")
func _denied(reason: String) -> void:
	if _in_session and not _hosting:
		leave()
		join_failed.emit(reason)


@rpc("authority", "call_remote", "reliable")
func _roster(snapshot: Dictionary) -> void:
	if not _in_session or _hosting:
		return
	var was_joined := players.has(multiplayer.get_unique_id())
	mode = StringName(str(snapshot.get("mode", "")))
	max_players = int(snapshot.get("max", max_players))
	friendly_fire = bool(snapshot.get("ff", false))
	players = snapshot.get("players", {})
	roster_changed.emit()
	if not was_joined and players.has(multiplayer.get_unique_id()):
		joined.emit()
	_set_phase(int(snapshot.get("phase", Phase.LOBBY)) as Phase)


@rpc("any_peer", "call_remote", "reliable")
func _pick_race(race_id: String) -> void:
	if is_host():
		_apply_pick(multiplayer.get_remote_sender_id(), race_id)


@rpc("authority", "call_remote", "reliable")
func _start(config: Dictionary) -> void:
	if _in_session and not _hosting:
		game_starting.emit(config)


@rpc("any_peer", "call_remote", "reliable")
func _event(kind: String, data: Dictionary) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if _in_session and players.has(sender):
		game_event.emit(sender, StringName(kind), data)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _state(state: Dictionary) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if _in_session and players.has(sender):
		cat_state_received.emit(sender, state)
