class_name NetCombat
extends Node
## Combat and cat replication of one multiplayer game (a child of the mode scene). The mode
## creates the cats and registers each one here; this node wires them to the NetSession.
##
## Host authority (TD-016): a client never applies a hit to another player. When its swipe,
## shot or slam touches another player's cat it sends a hit request; the host checks it
## (NetHitRules), applies it to its own copy of the victim, which runs the ordinary
## damage rules (defense, guard, health), and broadcasts the result. Clients only show
## the result and mirror the health the host sends.

const HEALTH_SYNC_SECONDS := 0.25
const LOCAL_COLOR := Color(0.96, 0.78, 0.45)
## Colours of the other players, in roster order.
const PLAYER_COLORS: Array[Color] = [
	Color(0.62, 0.78, 0.96), Color(0.96, 0.55, 0.55), Color(0.6, 0.9, 0.6), Color(0.85, 0.65, 0.95),
	Color(0.95, 0.9, 0.5), Color(0.5, 0.9, 0.9), Color(0.95, 0.7, 0.45), Color(0.8, 0.8, 0.85),
]

## False when players must not hurt each other (Infinite without friendly fire).
var hits_enabled: bool = true

var _session: NetSession
var _entries: Dictionary = {}
var _last_hit_msec: Dictionary = {}
var _health_timer: float = 0.0


class Entry:
	var id: int
	var cat: CatController
	var link: NetCatLink
	var hurtbox: CatHurtbox
	var vitals: CatVitals
	var race_state: CatRaceState


static func player_color(roster_index: int, is_local: bool) -> Color:
	return LOCAL_COLOR if is_local else PLAYER_COLORS[roster_index % PLAYER_COLORS.size()]


func setup(session: NetSession) -> void:
	_session = session
	_session.game_event.connect(_on_game_event)
	_session.cat_state_received.connect(_on_cat_state)


## Adds a player's cat. The cat of the local player is the only one simulated here.
func register(id: int, cat: CatController, display_name: String, color: Color) -> void:
	var entry := Entry.new()
	entry.id = id
	entry.cat = cat
	entry.hurtbox = cat.get_node("Hurtbox") as CatHurtbox
	entry.vitals = cat.get_node("Vitals") as CatVitals
	entry.race_state = cat.get_node("Race") as CatRaceState
	var is_local := id == _session.local_id()
	entry.link = NetCatLink.new()
	cat.add_child(entry.link)
	entry.link.setup(_session, is_local, cat)
	(cat.get_node("NameTag") as CatNameTag).show_name(display_name, color)
	if not is_local and not _session.is_host():
		entry.hurtbox.forward_hits = true
		entry.hurtbox.hit_forwarded.connect(_on_hit_forwarded.bind(id))
	if _session.is_host():
		entry.hurtbox.hit_resolved.connect(_on_hit_resolved.bind(id))
	_entries[id] = entry


func unregister(id: int) -> void:
	_entries.erase(id)


func link_of(id: int) -> NetCatLink:
	return (_entries[id] as Entry).link if _entries.has(id) else null


func _physics_process(delta: float) -> void:
	if _session == null or not _session.is_host():
		return
	_health_timer -= delta
	if _health_timer <= 0.0:
		_health_timer = HEALTH_SYNC_SECONDS
		var health: Dictionary = {}
		for id: int in _entries:
			health[id] = (_entries[id] as Entry).vitals.health
		_session.send_event(&"health", {"health": health})


## Client side: this peer's swipe or ability touched another player's cat.
func _on_hit_forwarded(damage: float, _attacker_position: Vector2, _attacker: Node, victim_id: int) -> void:
	_session.send_event(&"hit", {"victim": victim_id, "damage": damage}, NetSession.HOST_ID)


## Host side: a hit was applied to one of the cats; tell the other peers.
func _on_hit_resolved(final_damage: float, impulse: Vector2, killed: bool, victim_id: int) -> void:
	_session.send_event(&"hit_fx", {
		"victim": victim_id, "damage": final_damage, "impulse": impulse, "killed": killed,
		"health": (_entries[victim_id] as Entry).vitals.health,
	})


func _on_game_event(sender_id: int, kind: StringName, data: Dictionary) -> void:
	match kind:
		&"hit":
			if _session.is_host():
				_handle_hit_request(sender_id, data)
		&"hit_fx":
			if sender_id == NetSession.HOST_ID:
				_show_hit(data)
		&"health":
			if sender_id == NetSession.HOST_ID:
				_mirror_health(data)
		&"attack", &"ability":
			if _entries.has(sender_id):
				(_entries[sender_id] as Entry).link.present_event(kind, data)


func _on_cat_state(sender_id: int, state: Dictionary) -> void:
	if _entries.has(sender_id):
		(_entries[sender_id] as Entry).link.apply_state(state)


func _handle_hit_request(attacker_id: int, data: Dictionary) -> void:
	var victim_id: Variant = data.get("victim")
	var damage: Variant = data.get("damage")
	if not hits_enabled or not victim_id is int or not (damage is float or damage is int):
		return
	var attacker := _entries.get(attacker_id) as Entry
	var victim := _entries.get(victim_id) as Entry
	if attacker == null or victim == null or attacker_id == victim_id:
		return
	if not attacker.hurtbox.alive or attacker.vitals.is_dead():
		return
	var key := Vector2i(attacker_id, victim_id)
	var now := Time.get_ticks_msec()
	var distance := attacker.cat.global_position.distance_to(victim.hurtbox.hit_center())
	if not NetHitRules.is_plausible(attacker.race_state.race, float(damage), distance, now - int(_last_hit_msec.get(key, -NetHitRules.MIN_REPEAT_MSEC))):
		return
	_last_hit_msec[key] = now
	victim.hurtbox.take_hit(float(damage), attacker.cat.global_position, attacker.cat)


func _show_hit(data: Dictionary) -> void:
	var entry := _entries.get(data.get("victim")) as Entry
	if entry == null or not data.get("impulse") is Vector2:
		return
	entry.vitals.mirror_health(float(data.get("health", entry.vitals.health)))
	entry.hurtbox.present_hit(float(data.get("damage", 0.0)), bool(data.get("killed", false)), data["impulse"])


func _mirror_health(data: Dictionary) -> void:
	var health: Variant = data.get("health")
	if not health is Dictionary:
		return
	for id: Variant in health:
		var entry := _entries.get(id) as Entry
		if entry != null and entry.hurtbox.alive and (health[id] is float or health[id] is int):
			entry.vitals.mirror_health(float(health[id]))
