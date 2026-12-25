class_name RaceCatalog
extends RefCounted
## The list of playable races, in menu order. Explicit preloads (not a directory scan)
## so the list also works in exported builds.

const RACES: Array[CatRace] = [
	preload("res://resources/cat_races/tabby.tres"),
	preload("res://resources/cat_races/maine_coon.tres"),
	preload("res://resources/cat_races/siamese.tres"),
	preload("res://resources/cat_races/bengal.tres"),
	preload("res://resources/cat_races/russian_blue.tres"),
]
const DEFAULT_ID: StringName = &"tabby"


static func find(id: StringName) -> CatRace:
	for race in RACES:
		if race.id == id:
			return race
	return null


static func default_race() -> CatRace:
	return find(DEFAULT_ID)
