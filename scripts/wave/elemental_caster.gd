class_name ElementalCaster
extends Node
## The elemental half of a cat in the wave mode (a child of the cat): the element special
## (on the shared `ability_primary` action, 10 s cooldown, poison 1 s), the effect of every
## third basic attack, and the transformation into an elemental cat (tint and aura).
## Numbers: ElementRules and the RunBuild; moves: ElementEffect.

signal special_used

const AURA_SECONDS := 0.3
const TINT_STRENGTH := 0.55

var build: RunBuild

var _controller: CatController
var _visual: Node2D
var _attack: CatAttack
var _vitals: CatVitals
var _cooldown_left: float = 0.0
var _cooldown_total: float = 0.0
var _swings: int = 0
var _empowered_until_msec: int = 0
var _zapping: bool = false
var _aura_left: float = 0.0
var _form: StringName = &""
var _pose: CastPose


func setup(run_build: RunBuild, controller: CatController, visual: Node2D, attack: CatAttack, vitals: CatVitals) -> void:
	build = run_build
	_controller = controller
	_visual = visual
	_attack = attack
	_vitals = vitals
	_pose = CastPose.new()
	_pose.setup(visual)
	_attack.attack_started.connect(_on_swing)
	_attack.hit_landed.connect(_on_hit)


func cooldown_left() -> float:
	return _cooldown_left


## 0 when ready, 1 right after use.
func cooldown_ratio() -> float:
	return clampf(_cooldown_left / _cooldown_total, 0.0, 1.0) if _cooldown_total > 0.0 else 0.0


## Call after the build changed: shows the elemental cat once an element is chosen.
func refresh_form() -> void:
	if build.element == _form:
		return
	_form = build.element
	if _form == &"":
		_visual.modulate = Color.WHITE
		return
	var color := RunCatalog.card_color(_form)
	_visual.modulate = Color.WHITE.lerp(color, TINT_STRENGTH) * 1.15
	CombatFx.spark(_controller.get_parent(), _center(), true)
	CombatFx.burst(_controller.get_parent(), _center(), color, 24, Vector2.UP, -60.0)


func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	var requested := _controller.ability_requested
	_controller.ability_requested = false
	if requested and not _vitals.is_dead():
		use_special()
	if _form != &"" and not _vitals.is_dead():
		_aura_left -= delta
		if _aura_left <= 0.0:
			_aura_left = AURA_SECONDS
			CombatFx.burst(_controller.get_parent(), _center(), RunCatalog.card_color(_form), 2, Vector2.UP, -30.0)


## Casts the element special when one is chosen and it is off cooldown.
func use_special() -> bool:
	if build.element == &"" or _cooldown_left > 0.0:
		return false
	_cooldown_total = build.special_cooldown()
	_cooldown_left = _cooldown_total
	var element := build.element
	_pose.play(element)
	get_tree().create_timer(CastPose.windup_for(element)).timeout.connect(_release.bind(element))
	special_used.emit()
	return true


## The moment the special leaves the cat (mouth or tail), after its wind-up pose.
func _release(element: StringName) -> void:
	if _vitals.is_dead():
		_pose.stop()
		return
	var damage := float(ElementRules.SPECIAL_DAMAGE[element]) * build.element_damage_multiplier()
	var origin := _controller.global_position + Vector2(_facing() * 12.0, -10.0 if element in [&"fire", &"poison"] else -4.0)
	ElementEffect.cast(element, _attack, _controller, _facing(), damage,
			build.status_duration_multiplier(), build.status_strength_multiplier(), origin)


## Runs before the claw swipe is shown, so the swipe can already be tinted and fused.
func _on_swing() -> void:
	_swings += 1
	_attack.swipe_tint = Color.WHITE
	if build.element != &"" and _swings % ElementRules.THIRD_ATTACK_EVERY == 0:
		_empowered_until_msec = Time.get_ticks_msec() + int((_attack.strike_delay + ElementRules.EMPOWER_WINDOW) * 1000.0)
		_attack.swipe_tint = Color.WHITE.lerp(RunCatalog.card_color(build.element), 0.8)
		ElementSlash.spawn(_visual, build.element)


func _on_hit(target: Hittable, killed: bool) -> void:
	if killed or _zapping or Time.get_ticks_msec() > _empowered_until_msec or not target is EnemyHealth:
		return
	var enemy := target as EnemyHealth
	var element := build.element
	enemy.apply_status(ElementRules.third_attack_status(element), build.status_duration_multiplier(), build.status_strength_multiplier())
	CombatFx.burst(_controller.get_parent(), enemy.hit_center(), RunCatalog.card_color(element), 6, Vector2.UP, 100.0)
	match element:
		&"air":
			enemy.push(Vector2(_facing() * ElementRules.AIR_HIT_PUSH, 0.0))
		&"lightning":
			_chain_zap(enemy)


## Partial damage to the nearest enemies around the one that was hit.
func _chain_zap(source: EnemyHealth) -> void:
	_zapping = true
	var damage := ElementRules.ZAP_FRACTION * DamageRules.BASIC_ATTACK_DAMAGE * build.element_damage_multiplier()
	var origin := source.hit_center()
	var near := Hittable.in_circle(get_tree(), origin, ElementRules.ZAP_RADIUS, source.body())
	near.sort_custom(func(a: Hittable, b: Hittable) -> bool:
		return a.hit_center().distance_squared_to(origin) < b.hit_center().distance_squared_to(origin))
	for other in near.slice(0, ElementRules.ZAP_TARGETS):
		if other == source or other.body() == _controller:
			continue
		_attack.land_hit(other, damage)
		_draw_arc(origin, other.hit_center())
	_zapping = false


func _draw_arc(from: Vector2, to: Vector2) -> void:
	var line := Line2D.new()
	line.points = PackedVector2Array([from, (from + to) * 0.5 + Vector2(0.0, -3.0), to])
	line.width = 1.5
	line.default_color = Color(1.0, 1.0, 0.7)
	line.z_index = CombatFx.EFFECT_Z
	_controller.get_parent().add_child(line)
	line.create_tween().tween_callback(line.queue_free).set_delay(0.12)


func _facing() -> float:
	var facing := signf(_visual.scale.x)
	return facing if facing != 0.0 else 1.0


func _center() -> Vector2:
	return _controller.global_position + Vector2(0.0, -6.0)
