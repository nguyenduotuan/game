class_name ArenaCatalog
extends RefCounted
## The PvP maps, in menu order. Explicit preloads (not a directory scan) so the list also
## works in exported builds.

const ARENAS: Array[ArenaInfo] = [
	preload("res://resources/arenas/forest_glade.tres"),
	preload("res://resources/arenas/snowy_peaks.tres"),
	preload("res://resources/arenas/sunset_rooftops.tres"),
]


static func find(id: StringName) -> ArenaInfo:
	for arena in ARENAS:
		if arena.id == id:
			return arena
	return null
