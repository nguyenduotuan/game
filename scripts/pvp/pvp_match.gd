class_name PvpMatch
extends Node2D
## A PvP match on one arena: every cat has three lives, loses one when its health reaches
## zero or it leaves the arena's blast zone, and comes back dropping from a balloon
## (RespawnCarrier) with a moment of protection. The last cat with lives left wins.
##
## This node owns the match lifecycle (TD-009): spawning the fighters, the rules wiring,
## respawns and the result. Lives and the winner are MatchRules; damage is the shared
## combat code. Alone, the opponent is a test bot (CatBotInput).
## Main sets `arena_info`, `local_race` and `profile` before the match enters the tree.
##
## With a NetSession (`net`) every player in the party is a fighter (ids are peer ids).
## The host runs the rules (lives, respawns, winner) and tells the others; clients show what
## the host decided. Damage and health come through NetCombat, which the host owns.

signal exit_requested
signal match_finished(local_won: bool)
signal results_ready(stats: MatchStats, winner_id: int)

const CAT_SCENE: PackedScene = preload("res://scenes/player/cat.tscn")
const RESPAWN_DELAY := 1.4
const SPAWN_PROTECTION := 2.0
const LOCAL_ID := 0
const BOT_ID := 1
const LOCAL_COLOR := Color(0.96, 0.78, 0.45)
const BOT_COLOR := Color(0.62, 0.78, 0.96)

var arena_info: ArenaInfo
var local_race: CatRace
var profile: PlayerProfile
## Where the profile is saved (Main sets it; tests use a scratch file).
var profile_path: String = ProfileStore.DEFAULT_PATH
## The bot's race; a random one when left empty.
var bot_race: CatRace
## The party this match is played in, or null when playing alone against the bot.
var net: NetSession

var rules: MatchRules
var stats: MatchStats
var finished: bool = false
var fighters: Array[Fighter] = []

var _arena: PvpArena
var _combat: NetCombat
var _ready_ids: Dictionary = {}

@onready var _camera: Camera2D = $Camera2D
@onready var _fighters_root: Node2D = $Fighters
@onready var _vitals_hud: VitalsHud = $UI/VitalsHud
@onready var _ability_hud: AbilityHud = $UI/AbilityHud
@onready var _pvp_hud: PvpHud = $UI/PvpHud
@onready var _touch_controls: TouchControls = $UI/TouchControls


## One cat in the match and where it is in its life cycle.
class Fighter:
	var id: int
	var display_name: String
	var is_local: bool
	var cat: CatController
	var vitals: CatVitals
	var hurtbox: CatHurtbox
	var abilities: CatAbilities
	var animator: CatAnimator
	## True while the cat is playing (not on a balloon, not waiting to respawn).
	var in_play: bool = false
	var lethal_attacker_id: int = MatchStats.NO_ATTACKER
	var color: Color = Color.WHITE
	## True once the player left the party mid-match.
	var gone: bool = false


func _ready() -> void:
	_arena = arena_info.scene.instantiate() as PvpArena
	add_child(_arena)
	move_child(_arena, 0)
	_camera.global_position = _arena.camera_center
	_touch_controls.get_node("BagButton").visible = false # there is no backpack in PvP
	_vitals_hud.set_hunger_visible(false)

	if net == null:
		var enemy_race := bot_race if bot_race != null else _random_bot_race()
		fighters.append(_make_fighter(LOCAL_ID, profile.display_name if profile != null else PlayerProfile.DEFAULT_NAME, local_race, true, LOCAL_COLOR))
		fighters.append(_make_fighter(BOT_ID, "Bot", enemy_race, false, BOT_COLOR))
	else:
		_combat = NetCombat.new()
		_combat.name = "NetCombat"
		add_child(_combat)
		_combat.setup(net)
		for index in net.player_ids().size():
			var id := net.player_ids()[index]
			var is_local := id == net.local_id()
			fighters.append(_make_fighter(id, str(net.players[id]["name"]), net.race_of(id), is_local,
					NetCombat.player_color(index, is_local)))
	var ids: Array[int] = []
	var names: Array[String] = []
	var colors: Array[Color] = []
	for fighter in fighters:
		ids.append(fighter.id)
		names.append(fighter.display_name)
		colors.append(fighter.color)
	rules = MatchRules.new(ids)
	stats = MatchStats.new(ids)
	_pvp_hud.setup(names, colors, MatchRules.LIVES_PER_CAT)
	if net == null:
		for fighter in fighters:
			_drop_in(fighter, _spawn_point_for(fighter))
	else:
		net.game_event.connect(_on_net_event)
		net.player_left.connect(_on_player_left)
		_report_ready()


func _physics_process(_delta: float) -> void:
	if finished or (net != null and not net.is_host()):
		return # in a party only the host decides who left the arena
	for fighter in fighters:
		if fighter.in_play and not _arena.blast_zone.has_point(fighter.cat.global_position):
			# Out of the arena: the same path as running out of health.
			fighter.vitals.take_damage(fighter.vitals.max_health * 100.0)


func _unhandled_input(event: InputEvent) -> void:
	# "pause" doubles as "leave" until a real pause menu exists; leaving early records no result.
	if event.is_action_pressed(&"pause"):
		exit_requested.emit()


## Names of the fighters by id.
func fighter_names() -> Dictionary:
	var names: Dictionary = {}
	for fighter in fighters:
		names[fighter.id] = fighter.display_name
	return names


## The fighters as the results screen shows them (name, cat, colour).
func result_entries() -> Array[ResultsEntry]:
	var entries: Array[ResultsEntry] = []
	for fighter in fighters:
		entries.append(ResultsEntry.new(fighter.id, fighter.display_name,
				fighter.cat.get_node("Race").race as CatRace, fighter.color))
	return entries


## The id of the player on this machine.
func local_id() -> int:
	return net.local_id() if net != null else LOCAL_ID


func fighter_by_id(id: int) -> Fighter:
	for fighter in fighters:
		if fighter.id == id:
			return fighter
	return null


func _random_bot_race() -> CatRace:
	var others: Array[CatRace] = []
	for race in RaceCatalog.RACES:
		if race != local_race:
			others.append(race)
	return others.pick_random()


func _make_fighter(id: int, display_name: String, race: CatRace, is_local: bool, color: Color) -> Fighter:
	var fighter := Fighter.new()
	fighter.id = id
	fighter.color = color
	fighter.display_name = display_name
	fighter.is_local = is_local
	var cat := CAT_SCENE.instantiate() as CatController
	fighter.cat = cat
	if not is_local:
		cat.get_node("LocalInput").free()
	_fighters_root.add_child(cat)
	fighter.vitals = cat.get_node("Vitals") as CatVitals
	fighter.vitals.hunger_enabled = false
	fighter.hurtbox = cat.get_node("Hurtbox") as CatHurtbox
	fighter.hurtbox.hit_applying.connect(_on_hit_applying.bind(fighter))
	fighter.abilities = cat.get_node("Abilities") as CatAbilities
	fighter.animator = cat.get_node("Visual/Animator") as CatAnimator
	var race_state := cat.get_node("Race") as CatRaceState
	race_state.apply(race)
	if net == null or net.is_host():
		fighter.vitals.died.connect(_on_cat_died.bind(fighter))
	if net != null:
		_combat.register(id, cat, display_name, color) # also shows the name tag
	else:
		(cat.get_node("NameTag") as CatNameTag).show_name(display_name, color)
	if is_local:
		_vitals_hud.bind(fighter.vitals)
		_ability_hud.bind(fighter.abilities, race_state)
		if profile != null:
			var recorder := ProfileRecorder.new()
			recorder.store_path = profile_path
			add_child(recorder)
			recorder.bind(profile, fighter.vitals, cat.get_node("Attack") as CatAttack)
	elif net == null:
		var bot := CatBotInput.new()
		bot.controller = cat
		bot.home_x = _arena.camera_center.x
		cat.add_child(bot)
		bot.target = fighters[0].cat
	return fighter


## Hangs the cat under a balloon that brings it to `spawn` and releases it.
func _drop_in(fighter: Fighter, spawn: Vector2) -> void:
	if finished or fighter.gone:
		return
	if _combat != null:
		_combat.link_of(fighter.id).reset()
	var cat := fighter.cat
	cat.visible = true
	cat.velocity = Vector2.ZERO
	cat.process_mode = Node.PROCESS_MODE_DISABLED
	fighter.hurtbox.alive = false
	fighter.animator.play(&"fall")
	(cat.get_node("Visual") as Node2D).scale.x = 1.0 if spawn.x < _arena.camera_center.x else -1.0
	var carrier := RespawnCarrier.new()
	add_child(carrier)
	carrier.start(cat, spawn)
	carrier.released.connect(_on_released.bind(fighter))


## The spawn point farthest from the cats that are in play (the first free one at the start).
func _spawn_point_for(fighter: Fighter) -> Vector2:
	var points := _arena.spawn_points()
	var best := points[fighters.find(fighter) % points.size()]
	var best_distance := -1.0
	for point in points:
		var nearest := INF
		for other in fighters:
			if other != fighter and other.in_play:
				nearest = minf(nearest, other.cat.global_position.distance_to(point))
		if nearest == INF:
			continue
		if nearest > best_distance:
			best_distance = nearest
			best = point
	return best


func _on_released(_cat: CatController, fighter: Fighter) -> void:
	if finished:
		return
	fighter.cat.process_mode = Node.PROCESS_MODE_INHERIT
	fighter.vitals.revive()
	fighter.abilities.reset_cooldowns()
	fighter.hurtbox.alive = true
	fighter.hurtbox.make_invulnerable(SPAWN_PROTECTION)
	fighter.in_play = true


func _on_cat_died(fighter: Fighter) -> void:
	if finished or not fighter.in_play:
		return
	stats.record_death(fighter.id, fighter.lethal_attacker_id, Time.get_ticks_msec())
	fighter.lethal_attacker_id = MatchStats.NO_ATTACKER
	var remaining := rules.lose_life(fighter.id)
	_present_down(fighter, remaining)
	if net != null:
		net.send_event(&"down", {"id": fighter.id, "lives": remaining})
	if rules.is_over():
		_finish()
	elif remaining > 0:
		get_tree().create_timer(RESPAWN_DELAY).timeout.connect(_respawn.bind(fighter))


## What everyone sees when a cat loses a life: it vanishes in a burst and the hearts update.
func _present_down(fighter: Fighter, remaining: int) -> void:
	fighter.in_play = false
	_pvp_hud.set_lives(fighters.find(fighter), remaining)
	var last_position := fighter.cat.global_position
	fighter.hurtbox.alive = false
	fighter.cat.process_mode = Node.PROCESS_MODE_DISABLED
	fighter.cat.visible = false
	var inside := _arena.blast_zone.intersection(Rect2(Vector2.ZERO, Vector2(480, 270)))
	CombatFx.spark(self, last_position.clamp(inside.position, inside.end), true)


## Alone or as the host: picks where the cat comes back and brings it.
func _respawn(fighter: Fighter) -> void:
	if finished or fighter.gone:
		return
	var spawn := _spawn_point_for(fighter)
	if net != null:
		net.send_event(&"respawn", {"id": fighter.id, "spawn": spawn})
	_drop_in(fighter, spawn)


func _on_hit_applying(damage: float, attacker: Node, victim: Fighter) -> void:
	var attacker_id := MatchStats.NO_ATTACKER
	for fighter in fighters:
		if fighter.cat == attacker:
			attacker_id = fighter.id
			break
	stats.record_hit(victim.id, attacker_id, damage, Time.get_ticks_msec())
	victim.lethal_attacker_id = attacker_id if damage >= victim.vitals.health else MatchStats.NO_ATTACKER


func _finish() -> void:
	finished = true
	var winner_id := rules.winner()
	if net != null:
		net.send_event(&"over", {"winner": winner_id, "totals": stats.totals})
	_conclude(winner_id)


func _conclude(winner_id: int) -> void:
	finished = true
	var local_won := winner_id == local_id()
	if profile != null:
		profile.record_pvp_result(local_won)
		ProfileStore.save_profile(profile, profile_path)
	if winner_id == MatchRules.NO_WINNER:
		_pvp_hud.show_banner("DRAW", Color.WHITE)
	elif local_won:
		_pvp_hud.show_banner("VICTORY!", LOCAL_COLOR)
	else:
		_pvp_hud.show_banner("DEFEAT", Color(0.95, 0.4, 0.35))
	match_finished.emit(local_won)
	_emit_results.call_deferred(winner_id)


func _emit_results(winner_id: int) -> void:
	if is_inside_tree():
		results_ready.emit(stats, winner_id)


# --- Party play -----------------------------------------------------------------------------

## Tells the host this peer has built the arena. Nobody drops in before everyone is ready.
func _report_ready() -> void:
	if net.is_host():
		_ready_ids[net.local_id()] = true
		_begin_when_ready()
	else:
		net.send_event(&"ready", {}, NetSession.HOST_ID)


func _begin_when_ready() -> void:
	if _ready_ids.has(-1):
		return # already started
	for fighter in fighters:
		if not fighter.gone and not _ready_ids.has(fighter.id):
			return
	_ready_ids[-1] = true
	var spawns: Dictionary = {}
	for fighter in fighters:
		spawns[fighter.id] = _arena.spawn_points()[fighters.find(fighter) % _arena.spawn_points().size()]
	net.send_event(&"go", {"spawns": spawns})
	_start_drops(spawns)


func _start_drops(spawns: Dictionary) -> void:
	for fighter in fighters:
		if spawns.get(fighter.id) is Vector2:
			_drop_in(fighter, spawns[fighter.id])


func _on_net_event(sender_id: int, kind: StringName, data: Dictionary) -> void:
	if net.is_host():
		if kind == &"ready":
			_ready_ids[sender_id] = true
			_begin_when_ready()
		return
	if sender_id != NetSession.HOST_ID:
		return
	var fighter := fighter_by_id(int(data.get("id", -1)))
	match kind:
		&"go":
			if data.get("spawns") is Dictionary:
				_start_drops(data["spawns"])
		&"down":
			if fighter != null and fighter.in_play and data.get("lives") is int:
				fighter.vitals.mirror_health(0.0)
				_present_down(fighter, data["lives"])
		&"respawn":
			if fighter != null and data.get("spawn") is Vector2:
				_drop_in(fighter, data["spawn"])
		&"left":
			if fighter != null:
				_remove_fighter(fighter)
		&"over":
			if data.get("totals") is Dictionary and data.get("winner") is int:
				stats.totals = data["totals"]
				_conclude(data["winner"])


## Host: a player left the party in the middle of the match.
func _on_player_left(id: int) -> void:
	var fighter := fighter_by_id(id)
	if fighter == null or fighter.gone:
		return
	net.send_event(&"left", {"id": id})
	_remove_fighter(fighter)
	rules.eliminate(id)
	if not finished and _ready_ids.has(-1) and rules.is_over():
		_finish()
	else:
		_begin_when_ready()


func _remove_fighter(fighter: Fighter) -> void:
	fighter.gone = true
	fighter.in_play = false
	_combat.unregister(fighter.id)
	_pvp_hud.set_lives(fighters.find(fighter), 0)
	fighter.hurtbox.alive = false
	fighter.cat.process_mode = Node.PROCESS_MODE_DISABLED
	fighter.cat.visible = false
