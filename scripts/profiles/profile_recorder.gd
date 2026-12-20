class_name ProfileRecorder
extends Node
## Connects a cat to the local PlayerProfile during a game mode: restores the saved level
## and XP into the cat, and records kills, deaths and level progress back into the profile.
##
## It owns no rules (PlayerProfile does) and no file handling (ProfileStore does); it only
## listens to the cat's signals and saves after something worth keeping happened.
## Game modes add one recorder per local cat and report their own results
## (e.g. PvP wins) through `profile` directly.

var profile: PlayerProfile
var store_path: String = ProfileStore.DEFAULT_PATH


## Starts recording for the cat whose `Vitals` and `Attack` nodes are given.
func bind(new_profile: PlayerProfile, vitals: CatVitals, attack: CatAttack) -> void:
	profile = new_profile
	vitals.restore_progress(profile.level, profile.xp)
	vitals.xp_changed.connect(_on_xp_changed)
	vitals.died.connect(_on_died)
	attack.hit_landed.connect(_on_hit_landed)


func save() -> void:
	ProfileStore.save_profile(profile, store_path)


func _exit_tree() -> void:
	if profile != null:
		save()


func _on_xp_changed(xp: int, _needed: int, level: int) -> void:
	profile.record_progress(level, xp)


func _on_hit_landed(_target: Hittable, killed: bool) -> void:
	if killed:
		profile.record_kill()
		save()


func _on_died() -> void:
	profile.record_death()
	save()
