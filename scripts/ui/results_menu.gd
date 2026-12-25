class_name ResultsMenu
extends Control
## The end screen of a PvP match or an Infinite run: every player's cat side by side with their
## name and numbers underneath, on a forest backdrop. The card size follows the player count
## (`layout_for`), so one to eight players always fit the 480 x 270 screen.
##
## Main sets `kind`, `stats`, `entries` and `local_id` (plus `winner_id` for PvP and
## `wave_reached` for a run) before the menu enters the tree, and listens to its signals.
## A party has no rematch yet: the party ends when players go back to the hub.

signal hub_requested
signal rematch_requested

enum Kind { PVP, RUN }

## [label, stat key] in the order shown under each cat.
const PVP_COLUMNS: Array = [["KILLS", "kills"], ["DEATHS", "deaths"], ["ASSISTS", "assists"],
		["DMG OUT", "damage_dealt"], ["DMG IN", "damage_received"]]
const RUN_COLUMNS: Array = [["KILLS", "kills"], ["DEATHS", "deaths"],
		["DMG OUT", "damage_dealt"], ["DMG IN", "damage_received"]]
## Stats where the highest number is shown in amber.
const BEST_KEYS: Array[String] = ["kills", "assists", "damage_dealt"]
const SCREEN_WIDTH := 480.0
const SIDE_MARGIN := 8.0
const WIN_COLOR := Color(0.957, 0.635, 0.349)
const LOSS_COLOR := Color(0.95, 0.4, 0.35)
const NEUTRAL_COLOR := Color(0.525, 0.753, 0.424)

var kind: Kind = Kind.PVP
var stats: MatchStats
var entries: Array[ResultsEntry] = []
var local_id: int = PvpMatch.LOCAL_ID
var winner_id: int = MatchRules.NO_WINNER
var wave_reached: int = 0
## Hides the rematch button (a party has no rematch).
var allow_rematch: bool = true
var rematch_text: String = "Rematch"


## How the cards look for `count` players. Fewer players get bigger cats and roomy
## "label ... number" rows; more players get smaller cats and a number above its label.
static func layout_for(count: int) -> Dictionary:
	var gap := 8.0 if count <= 4 else 4.0
	var max_width := 150.0
	var cat_scale := 3.0
	var stacked := false
	var name_font := 8
	if count >= 3:
		cat_scale = 2.0
		max_width = 112.0
	if count >= 5:
		stacked = true
		max_width = 76.0
	if count >= 7:
		cat_scale = 1.0
		name_font = 6
	var players := maxi(count, 1)
	var width := minf(max_width, (SCREEN_WIDTH - 2.0 * SIDE_MARGIN - gap * (players - 1)) / players)
	return {
		"card_width": floorf(width), "gap": int(gap), "cat_scale": cat_scale, "stacked": stacked,
		"margin": 3 if count >= 7 else 4, "name_font": name_font, "label_font": 6, "value_font": 8,
	}


func _ready() -> void:
	_fill_header()
	_fill_cards()
	var hub_button := %HubButton as Button
	var rematch_button := %RematchButton as Button
	hub_button.pressed.connect(hub_requested.emit)
	rematch_button.pressed.connect(rematch_requested.emit)
	rematch_button.text = rematch_text
	rematch_button.visible = allow_rematch
	(rematch_button if allow_rematch else hub_button).grab_focus()


func _fill_header() -> void:
	var title := %Title as Label
	var subtitle := %Subtitle as Label
	var color := NEUTRAL_COLOR
	if kind == Kind.RUN:
		title.text = "RUN OVER"
		subtitle.text = "REACHED WAVE %d" % wave_reached
	elif winner_id == MatchRules.NO_WINNER:
		title.text = "DRAW"
	elif winner_id == local_id:
		title.text = "VICTORY!"
		color = WIN_COLOR
	else:
		title.text = "DEFEAT"
		color = LOSS_COLOR
	title.add_theme_color_override(&"font_color", color)
	subtitle.visible = not subtitle.text.is_empty()


func _fill_cards() -> void:
	var cards := %Cards as HBoxContainer
	var layout := layout_for(entries.size())
	cards.add_theme_constant_override(&"separation", layout["gap"])
	var columns := PVP_COLUMNS if kind == Kind.PVP else RUN_COLUMNS
	for index in entries.size():
		var entry := entries[index]
		var card := ResultsCard.new()
		card.entry = entry
		card.values = stats.totals.get(entry.id, {})
		card.columns = columns
		card.layout = layout
		card.highlighted = kind == Kind.PVP and entry.id == winner_id
		card.tag = "WINNER" if card.highlighted else ("YOU" if entry.id == local_id else "")
		card.best_keys = _best_keys_of(entry.id)
		card.face_left = index * 2 >= entries.size() and entries.size() > 1
		card.delay = 0.08 * index
		cards.add_child(card)


## The stat keys in which `id` has the single highest (non-zero) number.
func _best_keys_of(id: int) -> Array[String]:
	var best: Array[String] = []
	if entries.size() < 2:
		return best
	for key in BEST_KEYS:
		var mine := float(stats.totals.get(id, {}).get(key, 0))
		var leads := mine > 0.0
		for entry in entries:
			if entry.id != id and float(stats.totals.get(entry.id, {}).get(key, 0)) >= mine:
				leads = false
		if leads:
			best.append(key)
	return best
