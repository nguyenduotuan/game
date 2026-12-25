class_name LanListener
extends Node
## Collects the parties announced by LanBeacon on the local network. Each party is a
## Dictionary: name, mode, players, max, port, version and the host's `address`. A party
## that stays silent for `EXPIRE_SECONDS` disappears from the list.

signal parties_changed

const EXPIRE_SECONDS := 3.5

var _socket: PacketPeerUDP
var _parties: Dictionary = {}


func start() -> Error:
	_socket = PacketPeerUDP.new()
	var error := _socket.bind(SessionConfig.DISCOVERY_PORT)
	if error != OK:
		_socket = null
	return error


func stop() -> void:
	if _socket != null:
		_socket.close()
		_socket = null
	_parties.clear()


## Parties currently visible, in the order they were first seen.
func parties() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for key: String in _parties:
		list.append(_parties[key]["info"])
	return list


func _process(_delta: float) -> void:
	if _socket == null:
		return
	var changed := false
	while _socket.get_available_packet_count() > 0:
		var text := _socket.get_packet().get_string_from_utf8()
		var address := _socket.get_packet_ip() # only valid after get_packet()
		var info := parse_announcement(text, address)
		if info.is_empty():
			continue
		var key := "%s:%d" % [address, info["port"]]
		changed = changed or not _parties.has(key) or _parties[key]["info"] != info
		_parties[key] = {"info": info, "seen": Time.get_ticks_msec()}
	var now := Time.get_ticks_msec()
	for key: String in _parties.keys():
		if now - int(_parties[key]["seen"]) > EXPIRE_SECONDS * 1000.0:
			_parties.erase(key)
			changed = true
	if changed:
		parties_changed.emit()


func _exit_tree() -> void:
	stop()


## Validates one received packet. Returns an empty Dictionary for anything that is not a
## well-formed announcement from a compatible build, so stray network traffic is ignored.
static func parse_announcement(text: String, address: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	if data.get("game") != "catgame" or int(data.get("version", -1)) != SessionConfig.PROTOCOL_VERSION:
		return {}
	var port := int(data.get("port", 0))
	var max_players := int(data.get("max", 0))
	var players := int(data.get("players", -1))
	if port < 1 or port > 65535 or max_players < 1 or max_players > SessionConfig.MAX_PLAYERS or players < 0:
		return {}
	return {
		"name": str(data.get("name", "?")).left(24),
		"mode": StringName(str(data.get("mode", ""))),
		"players": players,
		"max": max_players,
		"port": port,
		"version": SessionConfig.PROTOCOL_VERSION,
		"address": address,
	}
