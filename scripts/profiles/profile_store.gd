class_name ProfileStore
extends RefCounted
## Reads and writes the local profile as versioned JSON in the user data directory.
## It never throws on bad data: a missing file gives a fresh profile, and a broken file
## is kept as `<name>.broken` (so nothing is silently lost) before a fresh profile is used.

const DEFAULT_PATH := "user://profile.json"


static func load_profile(path: String = DEFAULT_PATH) -> PlayerProfile:
	if not FileAccess.file_exists(path):
		return PlayerProfile.new()
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		_keep_broken_copy(path)
		return PlayerProfile.new()
	return PlayerProfile.from_dict(parsed)


## Writes to a temporary file first and then renames it, so a crash cannot leave half a profile.
static func save_profile(profile: PlayerProfile, path: String = DEFAULT_PATH) -> bool:
	var temp_path := path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(profile.to_dict(), "\t"))
	file.close()
	return DirAccess.rename_absolute(temp_path, path) == OK


static func _keep_broken_copy(path: String) -> void:
	DirAccess.copy_absolute(path, path + ".broken")
