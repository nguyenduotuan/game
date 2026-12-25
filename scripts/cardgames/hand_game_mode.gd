class_name HandGameMode
extends Node2D
## A table for the hand games without a dealer (Mau Mau, Uno, Go Fish, Skip-Bo), alone against computer
## cats or with friends over a LAN party.
##
## The host (or the only player of a solo game) owns a HandGameRound, validates every action
## through it, plays for the computer cats and sends each player a private snapshot (their own
## hand and only the card counts of the others). Other players render their snapshot and send
## action requests. A player who does not move within the turn time gets a computer move. When a
## round ends the winner is shown for a few seconds and the next round is dealt.
##
## Main sets `game_id`, `profile` and `net` before the node enters the tree (`net` stays null in a
## solo game). Nobody picks a cat for these games.

signal exit_requested

const SOLO_ID := NetSession.HOST_ID
const SOLO_BOTS := 2
const BOT_NAMES: Array[String] = ["Whiskers", "Mittens", "Biscuit", "Pumpkin", "Shadow", "Clover"]
const FIRST_DEAL_SECONDS := 1.0
## The host does not wait for a player who never reports in.
const READY_TIMEOUT_SECONDS := 6.0
const TURN_SECONDS := 30.0
const BOT_SECONDS := 1.0
const RESULT_SECONDS := 6.0
const MAX_NAME_LENGTH := 9
const POND_TABLE: Texture2D = preload("res://assets/cardgames/table_pond.png")

const EVENT_STATE := &"hg_state"
const EVENT_ACTION := &"hg_action"
const EVENT_READY := &"hg_ready"
## The keys of an action a client may send (all values are plain ints, "t" is a string).
const ACTION_INT_KEYS: Array[String] = ["card", "suit", "color", "target", "rank", "src", "slot", "pile"]

var game_id: StringName = CardGames.MAU_MAU
## The host's setting for the game (see CardGames.option_settings); 0 for the game's default.
var option: int = 0
var profile: PlayerProfile
var net: NetSession

var _round: HandGameRound
var _snapshot: Dictionary = {}
var _names: Dictionary = {}
var _bot_ids: Array[int] = []
var _turn_left: float = 0.0
var _turn_key: Array = []
var _step_serial: int = 0
var _first_deal_scheduled: bool = false
var _players_ready: Dictionary = {}
var _sign_text: String = ""

@onready var _table_sprite: Sprite2D = $Table
## A HandTable, or a SkipBoTable for Skip-Bo; both have `setup`, `show_snapshot`, `names` and `action_requested`.
@onready var _hand_table: Control = %HandTable
@onready var _sign: Label = %SignLabel
@onready var _tally: Label = %TallyLabel
@onready var _next_button: Button = %NextButton
@onready var _leave_button: Button = %LeaveButton


func _ready() -> void:
	if game_id == CardGames.GO_FISH:
		_table_sprite.texture = POND_TABLE
	if game_id == CardGames.SKIP_BO:
		_swap_in_skip_bo_table()
	_names = _human_names()
	_hand_table.call(&"setup", game_id, _names, _local_id())
	_hand_table.connect(&"action_requested", _request_action)
	_next_button.pressed.connect(_start_round)
	_leave_button.pressed.connect(exit_requested.emit)
	if net != null:
		net.game_event.connect(_on_net_event)
	if _is_authority():
		_round = _make_round()
		for id in _player_ids():
			_round.add_seat(id)
		if net == null:
			for _bot in SOLO_BOTS:
				_add_bot()
		_players_ready[_local_id()] = true
		if net != null:
			net.player_left.connect(_on_player_left)
		_publish()
		_schedule(READY_TIMEOUT_SECONDS, _begin_first_round)
		_try_first_deal()
	else:
		net.send_event(EVENT_READY, {}, NetSession.HOST_ID)
		_refresh_ui()


func _swap_in_skip_bo_table() -> void:
	var table := SkipBoTable.new()
	var parent := _hand_table.get_parent()
	parent.add_child(table)
	parent.move_child(table, _hand_table.get_index())
	_hand_table.queue_free()
	_hand_table = table


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		exit_requested.emit()


func _process(delta: float) -> void:
	if not _is_playing():
		return
	_turn_left = maxf(0.0, _turn_left - delta)
	_refresh_sign()
	var current := int(_snapshot.get("current", -1))
	if _is_authority() and _turn_left <= 0.0 and not _bot_ids.has(current):
		_play_for(current)


func _is_playing() -> bool:
	return int(_snapshot.get("phase", HandGameRound.Phase.RESULTS)) == HandGameRound.Phase.PLAYING


func _is_authority() -> bool:
	return net == null or net.is_host()


func _local_id() -> int:
	return SOLO_ID if net == null else net.local_id()


func _player_ids() -> Array[int]:
	if net == null:
		return [SOLO_ID]
	return net.player_ids()


func _human_names() -> Dictionary:
	var names := {}
	for id in _player_ids():
		if net != null:
			names[id] = str(net.players[id]["name"])
		else:
			names[id] = profile.display_name if profile != null else "You"
	return names


func _make_round() -> HandGameRound:
	var round: HandGameRound
	match game_id:
		CardGames.UNO:
			round = UnoRound.new()
		CardGames.GO_FISH:
			round = GoFishRound.new()
		CardGames.SKIP_BO:
			round = SkipBoRound.new()
		_:
			round = MauMauRound.new()
	round.option = option
	return round


# ---------------------------------------------------------------- host: the round

func _add_bot() -> void:
	var id := -(_bot_ids.size() + 1)
	_bot_ids.append(id)
	_names[id] = BOT_NAMES[(-id - 1) % BOT_NAMES.size()]
	_round.add_seat(id)


func _try_first_deal() -> void:
	if _players_ready.size() >= _player_ids().size():
		_begin_first_round()


func _begin_first_round() -> void:
	if _first_deal_scheduled:
		return
	_first_deal_scheduled = true
	_schedule(FIRST_DEAL_SECONDS, _start_round)


func _start_round() -> void:
	_step_serial += 1 # cancels a result countdown when the host moves on early
	while _round.order.size() < 2:
		_add_bot()
	if _round.start_round():
		_after_change()


func _apply_action(id: int, action: Dictionary) -> void:
	if _round.apply(id, action):
		_after_change()


## A computer move for a player who ran out of time.
func _play_for(id: int) -> void:
	_apply_action(id, _round.bot_action(id))
	_turn_left = TURN_SECONDS


func _after_change() -> void:
	var key := [_round.round_number, _round.current, int(_round.phase)]
	if key != _turn_key:
		_turn_key = key
		_turn_left = TURN_SECONDS
	_publish()
	if _round.phase == HandGameRound.Phase.RESULTS:
		_schedule(RESULT_SECONDS, _start_round)
	elif _bot_ids.has(_round.current):
		_schedule(BOT_SECONDS, _bot_move)


func _bot_move() -> void:
	_apply_action(_round.current, _round.bot_action(_round.current))


func _on_player_left(id: int) -> void:
	_round.remove_seat(id)
	_names.erase(id)
	_players_ready.erase(id)
	while _round.order.size() < 2:
		_add_bot()
	_after_change()
	_try_first_deal()


## Runs `callback` after `seconds`, unless another step was scheduled meanwhile.
func _schedule(seconds: float, callback: Callable) -> void:
	_step_serial += 1
	var serial := _step_serial
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if serial == _step_serial and is_inside_tree():
			callback.call())


func _snapshot_for(id: int) -> Dictionary:
	var snapshot := _round.snapshot_for(id)
	snapshot["names"] = _names
	snapshot["turn"] = _turn_left
	return snapshot


func _publish() -> void:
	_snapshot = _snapshot_for(_local_id())
	_apply_snapshot()
	if net != null:
		for id in net.player_ids():
			if id != _local_id():
				net.send_event(EVENT_STATE, _snapshot_for(id), id)


# ---------------------------------------------------------------- messages and display

func _request_action(action: Dictionary) -> void:
	if _is_authority():
		_apply_action(_local_id(), action)
	else:
		net.send_event(EVENT_ACTION, {"a": action}, NetSession.HOST_ID)


## Only plain whitelisted values get through to the rules.
func _clean_action(raw: Variant) -> Dictionary:
	var action := {}
	if not raw is Dictionary:
		return action
	var data := raw as Dictionary
	if not data.get("t") is String:
		return action
	action["t"] = str(data["t"])
	for key in ACTION_INT_KEYS:
		if data.get(key) is int:
			action[key] = int(data[key])
	return action


func _on_net_event(sender_id: int, kind: StringName, data: Dictionary) -> void:
	match kind:
		EVENT_STATE:
			if not _is_authority() and sender_id == NetSession.HOST_ID:
				_snapshot = data
				_turn_left = float(data.get("turn", 0.0))
				_names = data.get("names", _names)
				_apply_snapshot()
		EVENT_ACTION:
			if _is_authority():
				_apply_action(sender_id, _clean_action(data.get("a")))
		EVENT_READY:
			if _is_authority():
				_players_ready[sender_id] = true
				net.send_event(EVENT_STATE, _snapshot_for(sender_id), sender_id)
				_try_first_deal()


func _apply_snapshot() -> void:
	_names = _snapshot.get("names", _names)
	_hand_table.set(&"names", _names)
	_hand_table.call(&"show_snapshot", _snapshot)
	_refresh_ui()


func _refresh_ui() -> void:
	var results := int(_snapshot.get("phase", HandGameRound.Phase.RESULTS)) == HandGameRound.Phase.RESULTS
	_next_button.visible = _is_authority() and results and int(_snapshot.get("round", 0)) > 0
	var wins: Dictionary = _snapshot.get("wins", {})
	_tally.text = "ROUND %d\nWINS %d" % [int(_snapshot.get("round", 0)), int(wins.get(_local_id(), 0))]
	_refresh_sign()


func _refresh_sign() -> void:
	var text := _sign_message()
	if text != _sign_text:
		_sign_text = text
		_sign.text = text


func _name_of(id: int) -> String:
	return str(_names.get(id, "?")).left(MAX_NAME_LENGTH)


func _sign_message() -> String:
	if int(_snapshot.get("round", 0)) == 0:
		return "The cats shuffle..."
	if _is_playing():
		var current := int(_snapshot.get("current", -1))
		var seconds := ceili(_turn_left)
		return "Your turn  %d" % seconds if current == _local_id() else "%s's turn  %d" % [_name_of(current), seconds]
	var winners: Array = _snapshot.get("winners", [])
	if winners.has(_local_id()):
		return "You win!" if winners.size() == 1 else "A tie, you share it!"
	if winners.size() == 1:
		return "%s wins" % _name_of(int(winners[0]))
	return "A tie!" if winners.size() > 1 else "Round over"
