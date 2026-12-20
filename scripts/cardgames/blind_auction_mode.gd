class_name BlindAuctionMode
extends Node2D
## Blind Auction, one against a computer cat or one against a friend over a LAN party.
##
## The host (or the only player of a solo game) owns a BlindAuctionRound, validates every bid
## through it and sends each player a private snapshot: the opponent's committed bid is not in it
## until both have bid. The other player renders the snapshot and sends bid requests. A player who
## does not bid in time gets a computer bid. A seated player who leaves is replaced by a computer
## cat; any further players of the party only watch.
##
## Main sets `profile` and `net` before the node enters the tree (`net` stays null in a solo game).

signal exit_requested

const SOLO_ID := NetSession.HOST_ID
const BOT_ID := -1
const BOT_NAME := "Whiskers"
const FIRST_DEAL_SECONDS := 1.0
const READY_TIMEOUT_SECONDS := 6.0
const BID_SECONDS := 20.0
const BOT_SECONDS := 1.2
const REVEAL_SECONDS := 2.6
const MAX_NAME_LENGTH := 9

const EVENT_STATE := &"ba_state"
const EVENT_BID := &"ba_bid"
const EVENT_CONFIRM := &"ba_confirm"
const EVENT_READY := &"ba_ready"

var profile: PlayerProfile
var net: NetSession

var _round: BlindAuctionRound
var _snapshot: Dictionary = {}
var _names: Dictionary = {}
var _bot_ids: Array[int] = []
var _bid_left: float = 0.0
var _step_serial: int = 0
var _first_deal_scheduled: bool = false
var _players_ready: Dictionary = {}
var _sign_text: String = ""

@onready var _table: BlindAuctionTable = %AuctionTable
@onready var _sign: Label = %SignLabel
@onready var _tally: Label = %TallyLabel
@onready var _next_button: Button = %NextButton
@onready var _leave_button: Button = %LeaveButton


func _ready() -> void:
	_names = _human_names()
	_table.local_id = _local_id()
	_table.names = _names
	_table.bid_chosen.connect(_request_bid)
	_table.bid_confirmed.connect(_request_confirm)
	_next_button.text = "Again"
	_next_button.pressed.connect(_start_game)
	_leave_button.pressed.connect(exit_requested.emit)
	if net != null:
		net.game_event.connect(_on_net_event)
	if _is_authority():
		_round = BlindAuctionRound.new()
		for id in _player_ids().slice(0, 2):
			_round.add_seat(id)
		if _round.ids.size() < 2:
			_add_bot()
		_players_ready[_local_id()] = true
		if net != null:
			net.player_left.connect(_on_player_left)
		_schedule(READY_TIMEOUT_SECONDS, _begin_first_game)
		_try_first_deal()
	else:
		net.send_event(EVENT_READY, {}, NetSession.HOST_ID)
	_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		exit_requested.emit()


func _process(delta: float) -> void:
	if not _is_bidding():
		return
	_bid_left = maxf(0.0, _bid_left - delta)
	_refresh_sign()
	if _is_authority() and _bid_left <= 0.0:
		_bid_for_all_waiting()


func _is_bidding() -> bool:
	return int(_snapshot.get("round", 0)) > 0 and int(_snapshot.get("phase", -1)) == BlindAuctionRound.Phase.BIDDING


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


# ---------------------------------------------------------------- host: the round

func _add_bot() -> void:
	_bot_ids.append(BOT_ID)
	_names[BOT_ID] = BOT_NAME
	_round.add_seat(BOT_ID)


func _try_first_deal() -> void:
	if _players_ready.size() >= _player_ids().size():
		_begin_first_game()


func _begin_first_game() -> void:
	if _first_deal_scheduled:
		return
	_first_deal_scheduled = true
	_schedule(FIRST_DEAL_SECONDS, _start_game)


func _start_game() -> void:
	_step_serial += 1
	if _round.start():
		_after_change()


func _select(id: int, card: int) -> void:
	if _round.select(id, card):
		_publish()


func _confirm(id: int) -> void:
	if _round.confirm(id):
		_after_change()


func _submit(id: int, card: int) -> void:
	if _round.submit(id, card):
		_after_change()


func _bid_for_all_waiting() -> void:
	for id in _round.ids:
		if not _round.has_committed(id) and _is_bidding():
			_submit(id, _round.picked(id) if _round.picked(id) >= 0 else _round.bot_bid(id))


func _after_change() -> void:
	_bid_left = BID_SECONDS
	_publish()
	match _round.phase:
		BlindAuctionRound.Phase.REVEAL:
			_schedule(REVEAL_SECONDS, _leave_reveal)
		BlindAuctionRound.Phase.BIDDING:
			if _bot_ids.any(func(id: int) -> bool: return not _round.has_committed(id)):
				_schedule(BOT_SECONDS, _bot_bids)


func _leave_reveal() -> void:
	_round.advance()
	_after_change()


func _bot_bids() -> void:
	for id in _bot_ids:
		if not _round.has_committed(id):
			_submit(id, _round.bot_bid(id))


func _on_player_left(id: int) -> void:
	_players_ready.erase(id)
	if _round.ids.has(id):
		_bot_ids.append(id)
		_names[id] = "%s (cat)" % str(_names.get(id, "?"))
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
	snapshot["turn"] = _bid_left
	return snapshot


func _publish() -> void:
	_snapshot = _snapshot_for(_local_id())
	_apply_snapshot()
	if net != null:
		for id in net.player_ids():
			if id != _local_id():
				net.send_event(EVENT_STATE, _snapshot_for(id), id)


# ---------------------------------------------------------------- messages and display

func _request_bid(card: int) -> void:
	if _is_authority():
		_select(_local_id(), card)
	else:
		net.send_event(EVENT_BID, {"card": card}, NetSession.HOST_ID)


func _request_confirm() -> void:
	if _is_authority():
		_confirm(_local_id())
	else:
		net.send_event(EVENT_CONFIRM, {}, NetSession.HOST_ID)


func _on_net_event(sender_id: int, kind: StringName, data: Dictionary) -> void:
	match kind:
		EVENT_STATE:
			if not _is_authority() and sender_id == NetSession.HOST_ID:
				_snapshot = data
				_bid_left = float(data.get("turn", 0.0))
				_apply_snapshot()
		EVENT_BID:
			if _is_authority() and data.get("card") is int and not _bot_ids.has(sender_id):
				_select(sender_id, int(data["card"]))
		EVENT_CONFIRM:
			if _is_authority() and not _bot_ids.has(sender_id):
				_confirm(sender_id)
		EVENT_READY:
			if _is_authority():
				_players_ready[sender_id] = true
				if _round.game_number > 0:
					net.send_event(EVENT_STATE, _snapshot_for(sender_id), sender_id)
				_try_first_deal()


func _apply_snapshot() -> void:
	_names = _snapshot.get("names", _names)
	_table.names = _names
	_table.show_snapshot(_snapshot)
	_refresh_ui()


func _refresh_ui() -> void:
	var over := int(_snapshot.get("phase", -1)) == BlindAuctionRound.Phase.OVER
	_next_button.visible = _is_authority() and over and int(_snapshot.get("round", 0)) > 0
	_tally.text = "GAME %d\nPRIZES %d" % [int(_snapshot.get("round", 0)), int(_snapshot.get("left", 0)) + _snapshot.get("pool", []).size()]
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
	var me := _local_id()
	match int(_snapshot["phase"]):
		BlindAuctionRound.Phase.BIDDING:
			if not _snapshot["ids"].has(me):
				return "Watching  %d" % ceili(_bid_left)
			if bool(_snapshot["committed"].get(me, false)):
				return "Locked in. Waiting..."
			var ties := int(_snapshot["ties"])
			var prefix := "TIE x%d  " % ties if ties > 0 else ""
			return "%sPick, then confirm  %d" % [prefix, ceili(_bid_left)]
		BlindAuctionRound.Phase.REVEAL:
			var winner := int(_snapshot["reveal"].get("winner", 0))
			if winner == 0:
				return "Tie! Another prize"
			return "You win the pool!" if winner == me else "%s wins the pool" % _name_of(winner)
	return "Game over"
