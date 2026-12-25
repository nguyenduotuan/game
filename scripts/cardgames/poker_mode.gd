class_name PokerMode
extends Node2D
## Host-authoritative Texas Hold'em. The existing card table and dealer cat are presentation only;
## PokerRound owns every chip, card and legal action.

signal exit_requested

const SOLO_ID := NetSession.HOST_ID
const TURN_SECONDS := 30.0
const READY_TIMEOUT_SECONDS := 6.0
const RESULT_SECONDS := 6.0
const EVENT_STATE := &"poker_state"
const EVENT_ACTION := &"poker_action"
const EVENT_READY := &"poker_ready"

var profile: PlayerProfile
var net: NetSession

var _round: PokerRound
var _snapshot: Dictionary = {}
var _turn_left: float = 0.0
var _players_ready: Dictionary = {}
var _step_serial: int = 0
var _result_round: int = -1

@onready var _table: BlackjackTable = $Hands
@onready var _sign: Label = %SignLabel
@onready var _tally: Label = %TallyLabel
@onready var _actions: HBoxContainer = %Actions
@onready var _check_call_button: Button = %HitButton
@onready var _fold_button: Button = %StandButton
@onready var _raise_button: Button = %DoubleButton
@onready var _next_button: Button = %NextButton
@onready var _leave_button: Button = %LeaveButton


func _ready() -> void:
	_table.set_players(_player_infos(), _local_id())
	_fold_button.pressed.connect(_request_action.bind("fold"))
	_raise_button.pressed.connect(_request_action.bind("raise"))
	_next_button.pressed.connect(_open_next_hand)
	_leave_button.pressed.connect(exit_requested.emit)
	if net != null:
		net.game_event.connect(_on_net_event)
	if _is_authority():
		_round = PokerRound.new()
		for id in _player_ids():
			_round.add_seat(id)
		_players_ready[_local_id()] = true
		if net != null:
			net.player_left.connect(_on_player_left)
		_publish()
		if _player_ids().size() >= 2:
			_schedule(READY_TIMEOUT_SECONDS, _begin_first_hand)
			_try_first_hand()
	else:
		net.send_event(EVENT_READY, {}, NetSession.HOST_ID)
		_refresh_ui()
	_check_call_button.pressed.connect(_on_check_call_pressed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		exit_requested.emit()


func _process(delta: float) -> void:
	if not _is_betting_phase():
		return
	_turn_left = maxf(0.0, _turn_left - delta)
	_refresh_sign()
	if _is_authority() and _turn_left <= 0.0:
		_round.timeout()
		_after_change()


func _local_id() -> int:
	return SOLO_ID if net == null else net.local_id()


func _is_authority() -> bool:
	return net == null or net.is_host()


func _player_ids() -> Array[int]:
	var ids: Array[int] = []
	if net == null:
		ids.append(SOLO_ID)
	else:
		ids = net.player_ids()
	return ids


func _player_infos() -> Dictionary:
	var infos: Dictionary = {}
	var ids: Array[int] = []
	if net == null:
		ids.append(SOLO_ID)
	else:
		ids = net.player_ids()
	for index in ids.size():
		var id := ids[index]
		var player_name := "You" if net == null else str(net.players[id]["name"])
		if net == null and profile != null:
			player_name = profile.display_name
		infos[id] = {"name": player_name, "race": RaceCatalog.RACES[index % RaceCatalog.RACES.size()]}
	return infos


func _is_betting_phase() -> bool:
	return int(_snapshot.get("phase", PokerRound.Phase.WAITING)) in [
		PokerRound.Phase.PREFLOP, PokerRound.Phase.FLOP, PokerRound.Phase.TURN, PokerRound.Phase.RIVER,
	]


func _try_first_hand() -> void:
	if _players_ready.size() >= _player_ids().size():
		_begin_first_hand()


func _begin_first_hand() -> void:
	if _round == null or _round.phase != PokerRound.Phase.WAITING:
		return
	_open_next_hand()


func _open_next_hand() -> void:
	if not _is_authority():
		return
	_step_serial += 1
	if not _round.open_hand():
		_publish()
		return
	_after_change()


func _request_action(action: String) -> void:
	if _is_authority():
		_apply_action(_local_id(), action)
	elif net != null:
		net.send_event(EVENT_ACTION, {"a": action}, NetSession.HOST_ID)


func _on_check_call_pressed() -> void:
	_request_action("check" if bool(_snapshot.get("can_check", false)) else "call")


func _apply_action(id: int, action: String) -> void:
	if _round.act(id, action):
		_after_change()


func _after_change() -> void:
	_turn_left = TURN_SECONDS if _round.is_betting() else 0.0
	_publish()
	if _round.phase == PokerRound.Phase.RESULTS and _result_round != _round.round_number:
		_result_round = _round.round_number
		_schedule(RESULT_SECONDS, _open_next_hand)


func _on_player_left(id: int) -> void:
	_round.remove_seat(id)
	_players_ready.erase(id)
	_after_change()


func _schedule(seconds: float, callback: Callable) -> void:
	_step_serial += 1
	var serial := _step_serial
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if serial == _step_serial and is_inside_tree():
			callback.call())


func _publish() -> void:
	_snapshot = _round.snapshot(_local_id())
	_snapshot["turn"] = _turn_left
	_apply_snapshot()
	if net != null and _is_authority():
		for id in _player_ids():
			if id != _local_id():
				var recipient_snapshot := _round.snapshot(id)
				recipient_snapshot["turn"] = _turn_left
				net.send_event(EVENT_STATE, recipient_snapshot, id)


func _on_net_event(sender_id: int, kind: StringName, data: Dictionary) -> void:
	match kind:
		EVENT_STATE:
			if not _is_authority() and sender_id == NetSession.HOST_ID:
				_snapshot = data
				_turn_left = float(data.get("turn", 0.0))
				_apply_snapshot()
		EVENT_ACTION:
			if _is_authority():
				_apply_action(sender_id, str(data.get("a", "")))
		EVENT_READY:
			if _is_authority() and _round.seats.has(sender_id):
				_players_ready[sender_id] = true
				var recipient_snapshot := _round.snapshot(sender_id)
				recipient_snapshot["turn"] = _turn_left
				net.send_event(EVENT_STATE, recipient_snapshot, sender_id)
				_try_first_hand()


func _apply_snapshot() -> void:
	_table.show_snapshot(_snapshot)
	_refresh_ui()


func _local_seat() -> Dictionary:
	var seat_data: Dictionary = _snapshot.get("seats", {})
	return seat_data.get(_local_id(), {})


func _refresh_ui() -> void:
	var betting := _is_betting_phase()
	var acting := betting and int(_snapshot.get("to_act", -1)) == _local_id()
	var seat := _local_seat()
	for button in _actions.get_children():
		button.visible = false
	_check_call_button.visible = acting and (
		bool(_snapshot.get("can_check", false)) or bool(_snapshot.get("can_call", false)))
	_check_call_button.text = "Check" if bool(_snapshot.get("can_check", false)) else "Call %d" % int(_snapshot.get("call_amount", 0))
	_fold_button.visible = acting
	_raise_button.visible = acting and bool(_snapshot.get("can_raise", false))
	_raise_button.text = "Bet %d" % int(_snapshot.get("raise_amount", 0)) \
			if int(_snapshot.get("call_amount", 0)) == 0 else "Raise %d" % int(_snapshot.get("raise_amount", 0))
	_next_button.visible = _is_authority() and int(_snapshot.get("phase", -1)) == PokerRound.Phase.RESULTS
	_tally.text = "CHIPS %d\nWIN %d\nLOSE %d\nPUSH %d\nPOT %d" % [
		int(seat.get("chips", 0)), int(seat.get("wins", 0)),
		int(seat.get("losses", 0)), int(seat.get("pushes", 0)), int(_snapshot.get("pot", 0)),
	]
	_focus_first_visible_button()
	_refresh_sign()


func _focus_first_visible_button() -> void:
	for button: Button in _actions.get_children():
		if button.visible:
			if not button.has_focus():
				button.grab_focus()
			return


func _refresh_sign() -> void:
	_sign.text = _sign_message()


func _sign_message() -> String:
	var phase := int(_snapshot.get("phase", PokerRound.Phase.WAITING))
	var seat := _local_seat()
	if phase == PokerRound.Phase.RESULTS:
		var delta := int(seat.get("delta", 0))
		match str(seat.get("outcome", "")):
			"WIN":
				return "You win  +%d" % delta
			"SPLIT":
				return "Split pot"
			_:
				return "You lose  %d" % absi(delta)
	if phase == PokerRound.Phase.WAITING:
		return "Waiting for players..."
	var streets := {
		PokerRound.Phase.PREFLOP: "Pre-flop",
		PokerRound.Phase.FLOP: "Flop",
		PokerRound.Phase.TURN: "Turn",
		PokerRound.Phase.RIVER: "River",
	}
	if int(_snapshot.get("to_act", -1)) == _local_id():
		return "%s  Your move  %d" % [streets.get(phase, "Poker"), ceili(_turn_left)]
	return "%s  Waiting..." % streets.get(phase, "Poker")
