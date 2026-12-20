class_name ElementEffect
extends Node2D
## One elemental special in play: fireball, tsunami, ground spikes, tornado, lightning or
## poison spit. It moves, draws itself and deals its hits through the caster's
## CatAttack.land_hit(), so crits, lifesteal and experience work as for a claw hit.
## Numbers live in ElementRules; the cat's cast animation is CastPose. Create it with cast().

const WORLD_MASK := 1
const SPIKE_RISE := 0.12
const SPIKE_HOLD := 0.5
const SPIKE_DELAY := 0.07
const TORNADO_TICK := 0.25
const TORNADO_LIFE := 2.6
const TORNADO_GROW := 0.4
const TORNADO_FADE := 0.9
const TORNADO_SPEED := 95.0
const WAVE_LIFE := 1.9
const WAVE_RANGE := 170.0
const WAVE_RISE := 0.25
const WAVE_DIE_FROM := 0.55
const FIREBALL_TRAIL := 16
const BLAST_LIFE := 0.55

var kind: StringName = &""
var attack: CatAttack
var caster: Node2D
var facing: float = 1.0
var damage: float = 0.0
var duration_scale: float = 1.0
var strength_scale: float = 1.0
var color: Color = Color.WHITE

var _age: float = 0.0
var _life: float = 1.0
var _hit: Dictionary = {}
var _blocked: bool = false
var _exploded: bool = false
var _tick: float = 0.0
var _ember_wait: float = 0.0
var _trail: Array[Vector2] = []
var _spikes: Array[Vector2] = []
var _bolt: Array[Vector2] = []


## Starts the special of `element` at `origin` (mouth or tail of the cat), facing `facing_sign`.
## `hit_damage` is already scaled by the build's element power.
static func cast(element: StringName, from_attack: CatAttack, from_cat: Node2D, facing_sign: float,
		hit_damage: float, duration_mult: float, strength_mult: float, origin: Vector2) -> ElementEffect:
	var effect := ElementEffect.new()
	effect.kind = element
	effect.attack = from_attack
	effect.caster = from_cat
	effect.facing = facing_sign
	effect.damage = hit_damage
	effect.duration_scale = duration_mult
	effect.strength_scale = strength_mult
	effect.color = RunCatalog.card_color(element)
	effect.z_index = CombatFx.EFFECT_Z
	from_cat.get_parent().add_child(effect)
	effect.global_position = origin
	effect._begin()
	return effect


func _begin() -> void:
	match kind:
		&"fire":
			_life = 1.4
		&"water":
			_life = WAVE_LIFE
			scale.x = facing
		&"ground":
			_life = ElementRules.GROUND_SPIKES * SPIKE_DELAY + SPIKE_RISE + SPIKE_HOLD
			_plant_spikes()
		&"air":
			_life = TORNADO_LIFE
		&"poison":
			_life = 0.9
		&"lightning":
			_life = 0.4
			_zap()
	if kind != &"lightning" and kind != &"ground":
		CombatFx.burst(get_parent(), global_position, color, 8, Vector2(facing, -0.3), 40.0)


func _physics_process(delta: float) -> void:
	_age += delta
	match kind:
		&"fire":
			_step_fireball(delta)
		&"water":
			_step_wave(delta)
		&"ground":
			_step_spikes()
		&"air":
			_step_tornado(delta)
		&"poison":
			_step_spit(delta)
	if _age >= _life:
		queue_free()
	queue_redraw()


# --- Hitting --------------------------------------------------------------------------------

func _strike(target: Hittable, amount: float, status: Dictionary) -> void:
	if not is_instance_valid(attack):
		return
	attack.land_hit(target, amount)
	if target is EnemyHealth and not status.is_empty():
		(target as EnemyHealth).apply_status(status, duration_scale, strength_scale)


## True when floor or a wall lies on the straight line (also when `from` is already inside one).
func _is_blocked(from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, WORLD_MASK)
	query.hit_from_inside = true
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## Moves a projectile; returns what it touched (null when nothing or blocked by the ground).
func _advance(delta: float, speed: float, radius: float) -> Hittable:
	var step := Vector2(facing * speed * delta, 0.0)
	if _is_blocked(global_position, global_position + step):
		_blocked = true
		return null
	global_position += step
	var touched := Hittable.in_circle(get_tree(), global_position, radius, caster)
	return touched[0] if not touched.is_empty() else null


## Moves a ground-hugging effect sideways by `step_x`; ends it against a wall and returns true.
func _glide_blocked(step_x: float) -> bool:
	var low := global_position + Vector2(0.0, -6.0)
	if _is_blocked(low, low + Vector2(step_x + signf(step_x) * 4.0, 0.0)):
		CombatFx.burst(get_parent(), global_position, color, 6, Vector2(-facing, -0.4), 60.0)
		queue_free()
		return true
	global_position.x += step_x
	return false


## A short burst of the element's colour every `interval` seconds (embers, droplets).
func _shed(delta: float, interval: float, amount: int, gravity: float) -> void:
	_ember_wait -= delta
	if _ember_wait <= 0.0:
		_ember_wait = interval
		CombatFx.burst(get_parent(), global_position, color, amount, Vector2(-facing, -0.4), gravity)


# --- Fire: a flaming fireball that bursts into a visible blast ----------------------------

func _step_fireball(delta: float) -> void:
	if _exploded:
		return
	_trail.push_front(global_position)
	if _trail.size() > FIREBALL_TRAIL:
		_trail.pop_back()
	_shed(delta, 0.05, 2, -60.0)
	var touched := _advance(delta, 190.0, 5.0)
	if touched != null or _blocked:
		_explode(touched)


func _explode(direct: Hittable) -> void:
	_exploded = true
	_age = 0.0
	_life = BLAST_LIFE
	var status := ElementRules.special_status(kind)
	var blast := damage * ElementRules.FIRE_BLAST_FRACTION
	if direct != null:
		_strike(direct, damage, status)
	for target in Hittable.in_circle(get_tree(), global_position, ElementRules.FIRE_BLAST_RADIUS, caster):
		if not _is_blocked(global_position, target.hit_center()):
			_strike(target, blast, status)
	CombatFx.spark(get_parent(), global_position, true)
	CombatFx.burst(get_parent(), global_position, color, 24, Vector2.UP, 160.0)
	CombatFx.burst(get_parent(), global_position, Color(1.0, 0.85, 0.4), 12, Vector2.UP, 100.0)


# --- Water: a tail-whacked wave that rolls out and dies down at the end of its range --------

func _wave_height() -> float:
	var rise := clampf(_age / WAVE_RISE, 0.0, 1.0)
	var die := 1.0 - smoothstep(WAVE_DIE_FROM * WAVE_LIFE, WAVE_LIFE, _age)
	return rise * die


func _step_wave(delta: float) -> void:
	var left := 1.0 - _age / WAVE_LIFE
	if _glide_blocked(facing * (2.0 * WAVE_RANGE / WAVE_LIFE) * maxf(left, 0.0) * delta):
		return
	var height := _wave_height()
	_shed(delta, 0.08, 2, 120.0)
	if height < 0.3:
		return
	var zone := Rect2(global_position + Vector2(-8.0, -34.0 * height), Vector2(16.0, 38.0 * height))
	for target in Hittable.in_rect(get_tree(), zone, caster):
		if not _hit.has(target):
			_hit[target] = true
			_strike(target, damage, ElementRules.special_status(kind))


# --- Ground: cracks run ahead, then spikes rise one after another -------------------------

func _plant_spikes() -> void:
	var reached := global_position + Vector2(0.0, -6.0)
	for i in ElementRules.GROUND_SPIKES:
		var x := global_position.x + facing * (4.0 + i * ElementRules.GROUND_SPACING)
		var next := Vector2(x, reached.y)
		if _is_blocked(reached, next):
			break
		reached = next
		var query := PhysicsRayQueryParameters2D.create(Vector2(x, global_position.y - 24.0), Vector2(x, global_position.y + 48.0), WORLD_MASK)
		var found := get_world_2d().direct_space_state.intersect_ray(query)
		_spikes.append(found["position"] if not found.is_empty() else Vector2(x, global_position.y + 6.0))


func _step_spikes() -> void:
	for i in _spikes.size():
		if _age < i * SPIKE_DELAY or _hit.has(i):
			continue
		_hit[i] = true
		CombatFx.burst(get_parent(), _spikes[i], Color(0.8, 0.7, 0.5), 5, Vector2.UP, 160.0)
		CombatFx.burst(get_parent(), _spikes[i], color, 3, Vector2(facing, -1.0), 200.0)
		for target in Hittable.in_circle(get_tree(), _spikes[i] + Vector2(0.0, -8.0), 9.0, caster):
			_strike(target, damage, ElementRules.special_status(kind))


# --- Air: a tornado that grows, glides, throws enemies back and unwinds -----------------------

func _tornado_scale() -> float:
	var grow := smoothstep(0.0, TORNADO_GROW, _age)
	var unwind := smoothstep(0.0, TORNADO_FADE, _life - _age)
	return grow * unwind


func _step_tornado(delta: float) -> void:
	var glide := 1.0 - smoothstep(0.0, TORNADO_LIFE, _age)
	if _glide_blocked(facing * TORNADO_SPEED * (0.35 + 0.65 * glide) * smoothstep(0.0, 0.3, _age) * delta):
		return
	_tick -= delta
	if _tick > 0.0 or _tornado_scale() < 0.3:
		return
	_tick = TORNADO_TICK
	var reach := 18.0 * _tornado_scale()
	for target in Hittable.in_circle(get_tree(), global_position + Vector2(0.0, -10.0), reach, caster):
		_strike(target, damage, {})
		if target is EnemyHealth:
			(target as EnemyHealth).push(Vector2(facing * ElementRules.AIR_PUSH, -60.0))


# --- Poison: a fast spit ---------------------------------------------------------------------

func _step_spit(delta: float) -> void:
	_trail.push_front(global_position)
	if _trail.size() > 8:
		_trail.pop_back()
	var touched := _advance(delta, 220.0, 4.0)
	if touched != null:
		_strike(touched, damage, ElementRules.special_status(kind))
		CombatFx.burst(get_parent(), global_position, color, 10, Vector2.UP, 120.0)
		queue_free()
	elif _blocked:
		CombatFx.burst(get_parent(), global_position, color, 6, Vector2.UP, 120.0)
		queue_free()


# --- Lightning: a bolt chaining through the nearest enemies ---------------------------------

func _zap() -> void:
	var origin := caster.global_position + Vector2(0.0, -6.0)
	var candidates := Hittable.in_circle(get_tree(), origin, ElementRules.LIGHTNING_RANGE, caster)
	candidates.sort_custom(func(a: Hittable, b: Hittable) -> bool:
		return a.hit_center().distance_squared_to(origin) < b.hit_center().distance_squared_to(origin))
	_bolt.append(origin)
	for target in candidates.slice(0, ElementRules.LIGHTNING_TARGETS):
		_bolt.append(target.hit_center())
		_strike(target, damage, {})
		CombatFx.spark(get_parent(), target.hit_center(), true)
	if _bolt.size() == 1:
		_bolt.append(origin + Vector2(facing * 70.0, 0.0))
	global_position = Vector2.ZERO


# --- Drawing --------------------------------------------------------------------------------------

func _draw() -> void:
	match kind:
		&"fire":
			_draw_fire()
		&"water":
			_draw_wave()
		&"ground":
			_draw_spikes()
		&"air":
			_draw_tornado()
		&"poison":
			_draw_spit()
		&"lightning":
			_draw_bolt()


func _draw_fire() -> void:
	if _exploded:
		_draw_blast()
		return
	# A wavering, flaming path: older trail points are bigger, redder and fainter.
	for i in range(_trail.size() - 1, -1, -1):
		var age := float(i) / FIREBALL_TRAIL
		var wobble := Vector2(0.0, sin(_age * 30.0 + i * 0.9) * 2.5 * age)
		var radius := 5.0 * (1.0 - age * 0.7)
		var tone := Color(1.0, 0.85 - 0.5 * age, 0.3 - 0.2 * age, 0.55 * (1.0 - age))
		draw_circle(to_local(_trail[i]) + wobble, radius, tone)
	var flicker := 1.0 + 0.2 * sin(_age * 40.0)
	draw_circle(Vector2.ZERO, 7.0 * flicker, Color(color, 0.35))
	draw_circle(Vector2.ZERO, 5.0 * flicker, color)
	draw_circle(Vector2.ZERO, 2.8, Color(1.0, 0.95, 0.6))
	for i in 3:
		var tongue := Vector2(-facing * (6.0 + 3.0 * sin(_age * 25.0 + i)), (i - 1) * 3.0)
		draw_colored_polygon(PackedVector2Array([Vector2(0.0, (i - 1) * 2.0 - 2.0), tongue, Vector2(0.0, (i - 1) * 2.0 + 2.0)]), Color(color, 0.7))


## The blast with its damage radius shown as a glowing disc and ring.
func _draw_blast() -> void:
	var t := _age / _life
	var radius := ElementRules.FIRE_BLAST_RADIUS
	var fade := 1.0 - smoothstep(0.35, 1.0, t)
	var flash := 1.0 - smoothstep(0.0, 0.25, t)
	draw_circle(Vector2.ZERO, radius, Color(color, 0.2 * fade))
	draw_circle(Vector2.ZERO, radius * ease(minf(t * 3.0, 1.0), 0.3), Color(1.0, 0.8, 0.3, 0.35 * fade + 0.4 * flash))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(1.0, 0.7, 0.3, 0.9 * fade), 2.0)
	draw_arc(Vector2.ZERO, radius * ease(minf(t * 2.0, 1.0), 0.4), 0.0, TAU, 40, Color(1.0, 0.95, 0.7, 0.8 * fade), 1.5)
	for i in 10:
		var angle := TAU * i / 10.0 + 0.2
		var length := radius * (0.55 + 0.35 * sin(_age * 20.0 + i * 2.0)) * ease(minf(t * 3.0, 1.0), 0.4)
		draw_line(Vector2.from_angle(angle) * radius * 0.2, Vector2.from_angle(angle) * length, Color(1.0, 0.65, 0.25, 0.8 * fade), 2.0)


func _draw_wave() -> void:
	var height := _wave_height()
	if height <= 0.01:
		return
	var curl := sin(_age * 12.0) * 2.0 * height
	var crest := PackedVector2Array([
		Vector2(-9.0, 4.0), Vector2(-7.0, -10.0 * height), Vector2(-1.0, -24.0 * height - curl),
		Vector2(7.0, -31.0 * height), Vector2(12.0, -22.0 * height), Vector2(9.0, -10.0 * height), Vector2(8.0, 4.0)])
	draw_colored_polygon(crest, Color(color, 0.75))
	draw_polyline(crest, Color(0.92, 0.98, 1.0, 0.9), 1.5)
	draw_line(Vector2(-8.0, -6.0 * height), Vector2(8.0, -14.0 * height), Color(1.0, 1.0, 1.0, 0.45), 1.0)
	for i in 5:
		var drift := Vector2(-11.0 - i * 5.0, 3.0 - 3.0 * sin(_age * 10.0 + i) * height)
		draw_circle(drift, 2.0 * height + 0.3, Color(0.85, 0.95, 1.0, 0.6 * height))
	# Ripples left behind spread out as the wave runs out of strength.
	var ripple := 1.0 - height
	draw_arc(Vector2(-4.0, 3.0), 6.0 + 22.0 * ripple, PI, TAU, 10, Color(0.8, 0.93, 1.0, 0.55 * ripple * ripple), 1.5)


func _draw_spikes() -> void:
	for i in _spikes.size():
		var base := to_local(_spikes[i])
		var start := i * SPIKE_DELAY
		# The ground cracks just before the spike rises.
		var crack := clampf((_age - (start - 0.12)) / 0.12, 0.0, 1.0)
		if crack > 0.0 and _age < _life - 0.2:
			draw_polyline(PackedVector2Array([base + Vector2(-7.0, 1.0), base + Vector2(-2.0, 2.5), base + Vector2(3.0, 0.5), base + Vector2(8.0, 2.0)]), Color(0.2, 0.15, 0.1, 0.8 * crack), 1.5)
		var rise := clampf((_age - start) / SPIKE_RISE, 0.0, 1.0)
		var sink := clampf((_life - _age) / 0.2, 0.0, 1.0)
		var height := 18.0 * ease(rise, 0.3) * sink
		if height <= 0.0:
			continue
		draw_colored_polygon(PackedVector2Array([base + Vector2(-5.0, 1.0), base + Vector2(0.0, -height), base + Vector2(5.0, 1.0)]), color)
		draw_colored_polygon(PackedVector2Array([base + Vector2(-1.0, 1.0), base + Vector2(0.0, -height), base + Vector2(5.0, 1.0)]), color.darkened(0.3))
		draw_line(base + Vector2(-2.0, -2.0), base + Vector2(-0.5, -height + 3.0), color.lightened(0.4), 1.0)


func _draw_tornado() -> void:
	var size := _tornado_scale()
	if size <= 0.01:
		return
	for i in 8:
		var up := float(i) / 7.0
		var y := -float(i) * 5.0 * size
		var width := (3.0 + up * 15.0) * size
		var phase := _age * 14.0 + i * 1.1
		var sway := sin(phase) * 3.0 * size
		var alpha := (0.45 + 0.4 * (1.0 - up)) * size
		draw_line(Vector2(-width + sway, y), Vector2(width + sway, y), Color(color, alpha), 2.5 * size + 0.5)
		draw_line(Vector2(-width * 0.4 + sway, y - 0.5), Vector2(width * 0.4 + sway, y - 0.5), Color(1.0, 1.0, 1.0, alpha * 0.6), 1.0)
	for i in 5:
		var orbit := _age * 7.0 + i * TAU / 5.0
		var level := float(i) / 4.0
		draw_circle(Vector2(cos(orbit) * (6.0 + level * 14.0) * size, -level * 36.0 * size + sin(orbit) * 2.0), 1.2, Color(0.9, 0.95, 0.9, 0.8 * size))


func _draw_spit() -> void:
	for i in range(_trail.size() - 1, -1, -1):
		var age := float(i) / 8.0
		draw_circle(to_local(_trail[i]), 3.0 * (1.0 - age * 0.6), Color(color, 0.5 * (1.0 - age)))
	draw_circle(Vector2.ZERO, 3.8, color)
	draw_circle(Vector2(-1.0, -1.0), 1.4, Color(0.85, 1.0, 0.6))
	draw_circle(Vector2(-facing * 5.0, 2.0 + sin(_age * 30.0)), 1.2, Color(color, 0.7))


func _draw_bolt() -> void:
	var fade := clampf((_life - _age) / _life, 0.0, 1.0)
	var jitter := RandomNumberGenerator.new()
	jitter.seed = int(_age * 60.0)
	for i in range(1, _bolt.size()):
		var from := _bolt[i - 1]
		var to := _bolt[i]
		var points := PackedVector2Array([to_local(from)])
		var segments := 6
		for s in range(1, segments):
			var along := from.lerp(to, float(s) / segments)
			points.append(to_local(along + Vector2(jitter.randf_range(-5.0, 5.0), jitter.randf_range(-5.0, 5.0))))
		points.append(to_local(to))
		draw_polyline(points, Color(color, 0.5 * fade), 4.0)
		draw_polyline(points, Color(1.0, 1.0, 0.9, fade), 1.5)
		draw_circle(to_local(to), 5.0 * fade, Color(color, 0.4 * fade))
