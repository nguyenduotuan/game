class_name PlayerProfile
extends RefCounted
## One local player's saved progression (TD-022/TD-023): name, level, kills, PvP wins,
## Infinite levels completed and the best streaks. Pure data and rules: no files, no
## nodes. ProfileStore reads and writes it as versioned JSON; loading never trusts the
## file (from_dict repairs missing or malformed fields).

const VERSION := 3
const MAX_NAME_LENGTH := 12
const DEFAULT_NAME := "Cat"

var display_name: String = DEFAULT_NAME
var level: int = 1
var xp: int = 0
var kills: int = 0
var pvp_wins: int = 0
## Counted when Infinite gets a real level structure; stored (0) from the start.
var infinite_levels_completed: int = 0
## Most kills in a row without dying (animals in Infinite, cats in PvP).
var best_kill_streak: int = 0
var best_pvp_win_streak: int = 0
var best_infinite_streak: int = 0
## Streaks still running; they persist so a win streak can span sessions.
var current_pvp_win_streak: int = 0
var current_infinite_streak: int = 0
var inventory: PlayerInventory = PlayerInventory.new()
## The chosen cat class (CatRace.id); remembered between sessions.
var class_id: StringName = RaceCatalog.DEFAULT_ID
## Levels whose LevelRewards were claimed.
var claimed_levels: Array[int] = []

## Kills since the cat last died. Per session, so it is not saved.
var current_kill_streak: int = 0


## Trims, shortens and falls back to the default so a name is always displayable.
static func clean_name(raw: String) -> String:
	var cleaned := raw.strip_edges().substr(0, MAX_NAME_LENGTH).strip_edges()
	return cleaned if not cleaned.is_empty() else DEFAULT_NAME


## Builds a profile from loaded JSON data. Missing or wrongly typed fields get defaults.
static func from_dict(data: Variant) -> PlayerProfile:
	var profile := PlayerProfile.new()
	if not (data is Dictionary):
		return profile
	var values: Dictionary = data
	var raw_name: Variant = values.get("name")
	profile.display_name = clean_name(raw_name) if raw_name is String else DEFAULT_NAME
	profile.level = maxi(1, _count(values, "level", 1))
	profile.xp = _count(values, "xp", 0)
	profile.kills = _count(values, "kills", 0)
	profile.pvp_wins = _count(values, "pvp_wins", 0)
	profile.infinite_levels_completed = _count(values, "infinite_levels_completed", 0)
	profile.best_kill_streak = _count(values, "best_kill_streak", 0)
	profile.best_pvp_win_streak = _count(values, "best_pvp_win_streak", 0)
	profile.best_infinite_streak = _count(values, "best_infinite_streak", 0)
	profile.current_pvp_win_streak = _count(values, "current_pvp_win_streak", 0)
	profile.current_infinite_streak = _count(values, "current_infinite_streak", 0)
	profile.inventory = PlayerInventory.from_dict(values.get("inventory", {}))
	var raw_class: Variant = values.get("class")
	if raw_class is String and RaceCatalog.find(StringName(raw_class)) != null:
		profile.class_id = StringName(raw_class)
	var raw_claimed: Variant = values.get("claimed_levels")
	if raw_claimed is Array:
		for entry: Variant in raw_claimed:
			if (entry is int or (entry is float and is_finite(entry))) and int(entry) >= 1 \
					and not profile.claimed_levels.has(int(entry)):
				profile.claimed_levels.append(int(entry))
	return profile


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"name": display_name,
		"level": level,
		"xp": xp,
		"kills": kills,
		"pvp_wins": pvp_wins,
		"infinite_levels_completed": infinite_levels_completed,
		"best_kill_streak": best_kill_streak,
		"best_pvp_win_streak": best_pvp_win_streak,
		"best_infinite_streak": best_infinite_streak,
		"current_pvp_win_streak": current_pvp_win_streak,
		"current_infinite_streak": current_infinite_streak,
		"inventory": inventory.to_dict(),
		"class": str(class_id),
		"claimed_levels": claimed_levels.duplicate(),
	}


func set_display_name(raw: String) -> void:
	display_name = clean_name(raw)


func record_progress(new_level: int, new_xp: int) -> void:
	level = maxi(1, new_level)
	xp = maxi(0, new_xp)


## Claims the rewards of `reward_level`; false if not reached, already claimed or empty.
func claim_level(reward_level: int) -> bool:
	if reward_level > level or claimed_levels.has(reward_level) or not LevelRewards.has_reward(reward_level):
		return false
	claimed_levels.append(reward_level)
	return true


## The remembered class, falling back to the default if it is unknown or locked.
func chosen_race() -> CatRace:
	var race := RaceCatalog.find(class_id)
	if race == null or not LevelRewards.is_race_unlocked(self, race):
		return RaceCatalog.default_race()
	return race


func record_kill() -> void:
	kills += 1
	current_kill_streak += 1
	best_kill_streak = maxi(best_kill_streak, current_kill_streak)


## The cat died (or lost a life): the kill streak and the Infinite streak start over.
func record_death() -> void:
	current_kill_streak = 0
	current_infinite_streak = 0


func record_pvp_result(won: bool) -> void:
	if won:
		pvp_wins += 1
		current_pvp_win_streak += 1
		best_pvp_win_streak = maxi(best_pvp_win_streak, current_pvp_win_streak)
	else:
		current_pvp_win_streak = 0


func record_infinite_completed() -> void:
	infinite_levels_completed += 1
	current_infinite_streak += 1
	best_infinite_streak = maxi(best_infinite_streak, current_infinite_streak)


## A whole, non-negative number from `values[key]`; anything else gives `fallback`.
static func _count(values: Dictionary, key: String, fallback: int) -> int:
	var value: Variant = values.get(key)
	if value is int or (value is float and is_finite(value)):
		return maxi(0, int(value))
	return fallback
