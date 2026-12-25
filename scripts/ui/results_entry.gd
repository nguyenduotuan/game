class_name ResultsEntry
extends RefCounted
## One player on the results screen: who they are and which cat is shown. The numbers come
## from the mode's MatchStats, looked up by `id`.

var id: int
var display_name: String
var race: CatRace
var color: Color


func _init(new_id: int, new_name: String, new_race: CatRace, new_color: Color) -> void:
	id = new_id
	display_name = new_name
	race = new_race if new_race != null else RaceCatalog.default_race()
	color = new_color
