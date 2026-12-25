class_name LanBeacon
extends Node
## Announces a hosted party on the local network: once per `INTERVAL` it broadcasts a small
## JSON packet that LanListener turns into the party list. It only advertises; joining
## still goes through NetSession.

const INTERVAL := 1.0

## What gets announced; the host updates it (e.g. the player count) while the lobby is open.
var info: Dictionary = {}

var _socket: PacketPeerUDP
var _timer: float = 0.0


func start(announcement: Dictionary) -> void:
	info = announcement
	_socket = PacketPeerUDP.new()
	_socket.set_broadcast_enabled(true)
	_socket.set_dest_address("255.255.255.255", SessionConfig.DISCOVERY_PORT)
	_timer = 0.0


func stop() -> void:
	if _socket != null:
		_socket.close()
		_socket = null


func _process(delta: float) -> void:
	if _socket == null:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = INTERVAL
		_socket.put_packet(JSON.stringify(info).to_utf8_buffer())


func _exit_tree() -> void:
	stop()
