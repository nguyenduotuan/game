class_name BlackjackMode
extends Node2D
## A blackjack table with a dealer cat, alone or with friends over a LAN party.
##
## The host (or the only player of a solo game) owns a BlackjackRound and is the only one that
## deals, draws, pays and decides results; it sends every change as a full snapshot. Other players
## render the snapshot and send action requests (bet, hit, stand, double, split, insure), which
## the host validates. A round runs: betting, deal, insurance when the dealer shows an ace,
## everybody acts at the same time, the dealer plays, results show for a few seconds, and the next
## round opens. Every timed phase moves on by itself when somebody dawdles.
##
## Main sets `profile` and `net` before the node enters the tree (`net` stays null in a solo game).
## Players do not pick a cat: seats get one by their order at the table.

signal exit_requested

const SOLO_ID := NetSession.HOST_ID
## Seconds each timed phase lasts before the host moves it on.
const PHASE_SECONDS := {
	BlackjackRound.Phase.BETTING: 15.0,
	BlackjackRound.Phase.INSURANCE: 10.0,
	BlackjackRound.Phase.PLAYING: 30.0,
}
const FIRST_DEAL_SECONDS := 1.0
## The host does not wait for a player who never reports in.
const READY_TIMEOUT_SECONDS := 6.0
const DEALER_STEP_SECONDS := 0.8
const RESULT_SECONDS := 6.0

const EVENT_STATE := &"bj_state"
const EVENT_ACTION := &"bj_action"
const EVENT_READY := &"bj_ready"
const ACTION_HIT := "hit"
const ACTION_STAND := "stand"
const ACTION_DOUBLE := "double"
const ACTION_SPLIT := "split"
const ACTION_INSURE := "insure"
const ACTION_DECLINE := "decline"
const ACTION_BET_UP := "bet_up"
const ACTION_BET_DOWN := "bet_down"
const ACTION_BET := "bet"

var profile: PlayerProfile
var net: NetSession

var _round: BlackjackRound
var _snapshot: Dictionary = {}
var _turn_left: float = 0.0
var _timed_phase: int = -1
var _step_serial: int = 0
var _first_deal_scheduled: bool = false
var _players_ready: Dictionary = {}
var _sign_text: String = ""

@onready var _table: BlackjackTable = $Hands
@onready var _sign: Label = %SignLabel
@onready var _tally: Label = %TallyLabel
@onready var _actions: HBoxContainer = %Actions
@onready var _bet_down_button: Button = %BetDownButton
@onready var _bet_up_button: Button = %BetUpButton
@onready var _bet_button: Button = %BetButton
@onready var _hit_button: Button = %HitButton
@onready var _stand_button: Button = %StandButton
@onready var _double_button: Button = %DoubleButton
@onready var _split_button: Button = %SplitButton
@onready var _insure_button: Button = %InsureButton
@onready var _decline_button: Button = %DeclineButton
@onready var _next_button: Button = %NextButton
@onready var _leave_button: Button = %LeaveButton


func _ready() -> void:
	_table.set_players(_player_infos(), _local_id())
	_bet_down_button.pressed.connect(_request_action.bind(ACTION_BET_DOWN))
	_bet_up_button.pressed.connect(_request_action.bind(ACTION_BET_UP))
	_bet_button.pressed.connect(_request_action.bind(ACTION_BET))
	_hit_button.pressed.connect(_request_action.bind(ACTION_HIT))
	_stand_button.pressed.connect(_request_action.bind(ACTION_STAND))
	_double_button.pressed.connect(_request_action.bind(ACTION_DOUBLE))
	_split_button.pressed.connect(_request_action.bind(ACTION_SPLIT))
	_insure_button.pressed.connect(_request_action.bind(ACTION_INSURE))
	_decline_button.pressed.connect(_request_action.bind(ACTION_DECLINE))
	_next_button.pressed.connect(_open_betting)
	_leave_button.pressed.connect(exit_requested.emit)
	if net != null:
		net.game_event.connect(_on_net_event)
	if _is_authority():
		_round = BlackjackRound.new()
		for id in _player_ids():
			_round.add_seat(id)
		_players_ready[_local_id()] = true
		if net != null:
			net.player_left.connect(_on_player_left)
		_publish()
		_schedule(READY_TIMEOUT_SECONDS, _begin_first_round)
		_try_first_deal()
	else:
		net.send_event(EVENT_READY, {}, NetSession.HOST_ID)
		_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		exit_requested.emit()


func _process(delta: float) -> void:
	if not PHASE_SECONDS.has(_phase()):
		return
	_turn_left = maxf(0.0, _turn_left - delta)
	_refresh_sign()
	if _is_authority() and _turn_left <= 0.0:
		_round.timeout()
		_after_change()


func _phase() -> int:
	return int(_snapshot.get("phase", BlackjackRound.Phase.WAITING))


func _is_authority() -> bool:
	return net == null or net.is_host()


func _local_id() -> int:
	return SOLO_ID if net == null else net.local_id()


func _player_ids() -> Array[int]:
	if net == null:
		return [SOLO_ID]
	return net.player_ids()


## Every seat gets a cat by its place at the table; nobody picks one.
func _player_infos() -> Dictionary:
	var infos := {}
	var ids := _player_ids()
	for index in ids.size():
		var id := ids[index]
		var player_name := "You"
		if net != null:
			player_name = str(net.players[id]["name"])
		elif profile != null:
			player_name = profile.display_name
		infos[id] = {"name": player_name, "race": RaceCatalog.RACES[index % RaceCatalog.RACES.size()]}
	return infos


# ---------------------------------------------------------------- host: the round

func _try_first_deal() -> void:
	if _players_ready.size() >= _player_ids().size():
		_begin_first_round()


func _begin_first_round() -> void:
	if _first_deal_scheduled:
		return
	_first_deal_scheduled = true
	_schedule(FIRST_DEAL_SECONDS, _open_betting)


func _open_betting() -> void:
	_step_serial += 1 # cancels a result countdown when the host moves on early
	if _round == null or not _round.open_betting():
		return
	_after_change()


func _apply_action(id: int, action: String) -> void:
	var changed := false
	match action:
		ACTION_HIT:
			changed = _round.hit(id)
		ACTION_STAND:
			changed = _round.stand(id)
		ACTION_DOUBLE:
			changed = _round.double_down(id)
		ACTION_SPLIT:
			changed = _round.split(id)
		ACTION_INSURE:
			changed = _round.insure(id, true)
		ACTION_DECLINE:
			changed = _round.insure(id, false)
		ACTION_BET_UP:
			changed = _round.adjust_bet(id, 1)
		ACTION_BET_DOWN:
			changed = _round.adjust_bet(id, -1)
		ACTION_BET:
			changed = _round.confirm_bet(id)
	if changed:
		_after_change()


func _after_change() -> void:
	if int(_round.phase) != _timed_phase:
		_timed_phase = int(_round.phase)
		_turn_left = float(PHASE_SECONDS.get(_timed_phase, 0.0))
	_publish()
	if _round.phase == BlackjackRound.Phase.DEALER:
		_schedule(DEALER_STEP_SECONDS, _dealer_step)


func _dealer_step() -> void:
	var drew := _round.dealer_step()
	_publish()
	if drew:
		_schedule(DEALER_STEP_SECONDS, _dealer_step)
	else:
		_schedule(RESULT_SECONDS, _open_betting)


func _on_player_left(id: int) -> void:
	_round.remove_seat(id)
	_players_ready.erase(id)
	_after_change()
	_try_first_deal()


## Runs `callback` after `seconds`, unless another step was scheduled meanwhile.
func _schedule(seconds: float, callback: Callable) -> void:
	_step_serial += 1
	var serial := _step_serial
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if serial == _step_serial and is_inside_tree():
			callback.call())


func _publish() -> void:
	_snapshot = _round.snapshot()
	_snapshot["turn"] = _turn_left
	_apply_snapshot()
	if net != null:
		net.send_event(EVENT_STATE, _snapshot)


# ---------------------------------------------------------------- messages and display

func _request_action(action: String) -> void:
	if _is_authority():
		_apply_action(_local_id(), action)
	else:
		net.send_event(EVENT_ACTION, {"a": action}, NetSession.HOST_ID)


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
			if _is_authority():
				_players_ready[sender_id] = true
				net.send_event(EVENT_STATE, _snapshot, sender_id)
				_try_first_deal()


func _apply_snapshot() -> void:
	_table.show_snapshot(_snapshot)
	_refresh_ui()


func _local_seat() -> Dictionary:
	var seats: Dictionary = _snapshot.get("seats", {})
	return seats.get(_local_id(), {})


func _has_active_hand(seat: Dictionary) -> bool:
	for hand: Dictionary in seat.get("hands", []):
		if int(hand["state"]) == BlackjackRound.HandState.ACTIVE:
			return true
	return false


func _refresh_ui() -> void:
	var phase := _phase()
	var seat := _local_seat()
	var waiting_for_me := not seat.is_empty() and not bool(seat.get("ready", true))
	var betting := phase == BlackjackRound.Phase.BETTING and waiting_for_me
	var insuring := phase == BlackjackRound.Phase.INSURANCE and waiting_for_me
	var acting := phase == BlackjackRound.Phase.PLAYING and _has_active_hand(seat)
	for button: Button in [_bet_down_button, _bet_up_button, _bet_button]:
		button.visible = betting
	_bet_button.text = "Bet %d" % int(seat.get("bet", 0))
	_insure_button.visible = insuring
	_decline_button.visible = insuring
	_insure_button.text = "Insure %d" % (int(seat.get("bet", 0)) / 2)
	_hit_button.visible = acting
	_stand_button.visible = acting
	_double_button.visible = acting and bool(seat.get("can_double", false))
	_split_button.visible = acting and bool(seat.get("can_split", false))
	_next_button.visible = _is_authority() and phase == BlackjackRound.Phase.RESULTS
	_focus_first_visible_button()
	_tally.text = "CHIPS %d\nWIN %d\nLOSE %d\nPUSH %d" % [
		int(seat.get("chips", 0)), int(seat.get("wins", 0)), int(seat.get("losses", 0)), int(seat.get("pushes", 0))]
	_refresh_sign()


func _focus_first_visible_button() -> void:
	var first: Button = null
	for button: Button in _actions.get_children():
		if button.visible:
			if button.has_focus():
				return
			if first == null:
				first = button
	if first != null:
		first.grab_focus()


func _refresh_sign() -> void:
	var text := _sign_message()
	if text != _sign_text:
		_sign_text = text
		_sign.text = text


func _sign_message() -> String:
	var seat := _local_seat()
	var seconds := ceili(_turn_left)
	var ready := bool(seat.get("ready", true))
	match _phase():
		BlackjackRound.Phase.BETTING:
			return "Waiting for the others  %d" % seconds if ready else "Place your bet  %d" % seconds
		BlackjackRound.Phase.INSURANCE:
			return "Waiting for the others  %d" % seconds if ready else "Dealer shows an ace  %d" % seconds
		BlackjackRound.Phase.PLAYING:
			if _has_active_hand(seat):
				return "Your move  %d" % seconds
			return "Waiting for the others  %d" % seconds
		BlackjackRound.Phase.DEALER:
			return "The dealer plays..."
		BlackjackRound.Phase.RESULTS:
			return _result_text(seat)
	return "The dealer shuffles..."


func _result_text(seat: Dictionary) -> String:
	var hands: Array = seat.get("hands", [])
	var delta := int(seat.get("delta", 0))
	var money := "even" if delta == 0 else "%+d" % delta
	if hands.size() != 1:
		return "Split hands  %s" % money
	var hand: Dictionary = hands[0]
	match int(hand["outcome"]):
		BlackjackRules.Outcome.BLACKJACK:
			return "Blackjack!  %s" % money
		BlackjackRules.Outcome.WIN:
			return "You win!  %s" % money
		BlackjackRules.Outcome.PUSH:
			return "Push  %s" % money
		BlackjackRules.Outcome.LOSE:
			var lost := "Bust!" if int(hand["state"]) == BlackjackRound.HandState.BUST else "Dealer wins"
			return "%s  %s" % [lost, money]
	return ""
