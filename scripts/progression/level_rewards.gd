class_name LevelRewards
extends RefCounted
## The level reward track: what each player level offers. Static rules, no nodes.
## Class unlocks come from CatRace.unlock_level; skill slots from RunCatalog's slot rule.
## Levels without a reward are kept as empty slots for future rewards (money etc.).
## Rewards only apply once claimed (PlayerProfile.claimed_levels).

const TRACK_LENGTH := 20
const KIND_CLASS: StringName = &"class"
const KIND_SKILL_SLOT: StringName = &"skill_slot"


## Rewards offered at `level`: Array of {"kind": StringName, "race": CatRace (class only)}.
static func rewards_at(level: int) -> Array[Dictionary]:
	var rewards: Array[Dictionary] = []
	for race in RaceCatalog.RACES:
		if race.unlock_level > 1 and race.unlock_level == level:
			rewards.append({"kind": KIND_CLASS, "race": race})
	if level > 1 and RunCatalog.slots_for_level(level) > RunCatalog.slots_for_level(level - 1):
		rewards.append({"kind": KIND_SKILL_SLOT})
	return rewards


static func has_reward(level: int) -> bool:
	return not rewards_at(level).is_empty()


## Reward levels the profile has reached but not claimed yet, lowest first.
static func claimable_levels(profile: PlayerProfile) -> Array[int]:
	var levels: Array[int] = []
	for level in range(2, mini(profile.level, TRACK_LENGTH) + 1):
		if has_reward(level) and not profile.claimed_levels.has(level):
			levels.append(level)
	return levels


static func is_race_unlocked(profile: PlayerProfile, race: CatRace) -> bool:
	return race.unlock_level <= 1 or (profile != null and profile.claimed_levels.has(race.unlock_level))


## Skill slots: the base slots plus one per claimed skill-slot reward.
static func skill_slots(profile: PlayerProfile) -> int:
	var slots := RunCatalog.BASE_SLOTS
	if profile != null:
		for level in profile.claimed_levels:
			for reward in rewards_at(level):
				if reward["kind"] == KIND_SKILL_SLOT:
					slots += 1
	return mini(slots, RunCatalog.MAX_SLOTS)


static func describe(reward: Dictionary) -> String:
	if reward["kind"] == KIND_CLASS:
		return "%s CLASS" % (reward["race"] as CatRace).display_name.to_upper()
	return "+1 SKILL SLOT"
