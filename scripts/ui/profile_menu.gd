class_name ProfileMenu
extends Control
## Shows the local player's profile (class, level, kills, PvP wins, Infinite levels and the best
## streaks) and lets them rename it. Presentation only: it forwards the new name as
## `name_changed`; Main saves it through ProfileStore.

signal name_changed(new_name: String)
signal back_requested

## Set by Main before the menu enters the tree.
var profile: PlayerProfile

@onready var _name_edit: LineEdit = %NameEdit
@onready var _stats: GridContainer = %Stats
@onready var _back_button: Button = %BackButton


## Label and value of every stat row, in display order.
static func stat_rows(shown: PlayerProfile) -> Array[Array]:
	return [
		["CLASS", shown.chosen_race().display_name],
		["LEVEL", str(shown.level)],
		["EXP", "%d/%d" % [shown.xp, CatVitals.xp_needed_for(shown.level)]],
		["KILLS", str(shown.kills)],
		["PVP WON", str(shown.pvp_wins)],
		["INFINITE LEVELS", str(shown.infinite_levels_completed)],
		["BEST KILL STREAK", str(shown.best_kill_streak)],
		["BEST PVP STREAK", str(shown.best_pvp_win_streak)],
		["BEST INFINITE STREAK", str(shown.best_infinite_streak)],
	]


func _ready() -> void:
	_name_edit.max_length = PlayerProfile.MAX_NAME_LENGTH
	_name_edit.text = profile.display_name
	_name_edit.text_submitted.connect(_on_name_submitted)
	_name_edit.focus_exited.connect(_commit_name)
	_back_button.pressed.connect(_on_back_pressed)
	for row in stat_rows(profile):
		var label := Label.new()
		label.text = row[0]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_color_override(&"font_color", Color(0.72, 0.78, 0.72))
		_stats.add_child(label)
		var value := Label.new()
		value.text = row[1]
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_stats.add_child(value)
	_back_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _on_name_submitted(_text: String) -> void:
	_commit_name()
	_name_edit.release_focus()


func _commit_name() -> void:
	var cleaned := PlayerProfile.clean_name(_name_edit.text)
	_name_edit.text = cleaned
	if cleaned != profile.display_name:
		name_changed.emit(cleaned)


func _on_back_pressed() -> void:
	_commit_name()
	back_requested.emit()
