extends SceneTree
## One side of the two-process multiplayer test (see tests/run_net_tests.sh).
##
##   godot --headless --path . --script res://tests/net_peer.gd -- host|client pvp|infinite|soulmate|blackjack|poker|mau_mau
##   godot --headless --path . --script res://tests/net_peer.gd -- latecomer full|started
##   godot --headless --path . --script res://tests/net_peer.gd -- host_ui|client_ui
##
## The *_ui roles play a whole PvP party through the real Main scene and its menus (party
## menu, lobby, cat pick, map pick, match, results) using the default game port.
##
## The host opens a party on loopback, the client joins, both pick a cat, the host starts
## the game and the client attacks the host's cat. Each side checks what it sees and exits
## with code 0 when everything held, 1 otherwise. A latecomer is a third player trying to
## get into a full lobby (`full`) or a game that already started (`started`).

const PORT := 24611
const LOBBY_HOLD_SECONDS := 6.0

var _failures: int = 0
var _session: NetSession
var _role: String = ""
var _mode: StringName = &"pvp"
var _done_from_client: bool = false
var _prep_ready_from_client: bool = false
var _game_config: Dictionary = {}
var _started: bool = false
var _latecomer_expects: String = "full"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_role = args[0] if args.size() > 0 else "host"
	_mode = StringName(args[1]) if args.size() > 1 else &"pvp"
	_latecomer_expects = args[1] if _role == "latecomer" and args.size() > 1 else "full"
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	if condition:
		print("  ok   [%s] %s" % [_role, description])
	else:
		_failures += 1
		printerr("  FAIL [%s] %s" % [_role, description])


## Waits until `condition` is true; false after `seconds` of real time.
func _until(condition: Callable, seconds: float = 10.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() > deadline:
			return false
		await process_frame
	return true


func _finish() -> void:
	print("[%s] %s (%d failure(s))" % [_role, "FAILED" if _failures > 0 else "PASSED", _failures])
	quit(1 if _failures > 0 else 0)


func _run() -> void:
	if _role.ends_with("_ui"):
		await _run_ui()
		_finish()
		return
	_session = NetSession.new()
	_session.name = "NetSession"
	root.add_child(_session)
	_session.game_starting.connect(func(config: Dictionary) -> void:
		_game_config = config
		_started = true)
	_session.game_event.connect(func(_sender: int, kind: StringName, _data: Dictionary) -> void:
		if kind == &"done":
			_done_from_client = true
		elif kind == &"prep_ready":
			_prep_ready_from_client = true)
	if _role == "host":
		await _run_host()
	elif _role == "latecomer":
		await _run_latecomer()
	else:
		await _run_client()
	_finish()


func _pick_and_start() -> void:
	_session.choose_race(&"tabby" if _role == "host" else &"siamese")


func _run_host() -> void:
	_check(_session.host(_mode, 2, "Hosty", PORT) == OK, "the host opens a party")
	_check(await _until(func() -> bool: return _session.players.size() == 2, 20.0), "a player joins")
	if _mode == &"pvp":
		# Stay in the lobby for a while so a third player can try the full party.
		await create_timer(LOBBY_HOLD_SECONDS).timeout
		_check(_session.players.size() == 2, "a full party stays at its limit")
	if _mode == &"infinite":
		_session.set_friendly_fire(true)
	var config := {"arena": str(ArenaCatalog.ARENAS[0].id)} if _mode == &"pvp" else {}
	if CardGames.is_card_game(_mode):
		_check(_session.start_game(), "the host starts a card game straight from the lobby")
	else:
		_check(_session.begin_picking(), "the host closes the lobby to pick cats")
		_pick_and_start()
		_check(await _until(func() -> bool: return _session.all_picked()), "everyone picked a cat")
		_check(_session.start_game(config), "the host starts the game")
	await _play()


func _scene(main: Node) -> Node:
	return main.get_child(main.get_child_count() - 1)


func _scene_is(main: Node, scene_class: Variant, seconds: float = 20.0) -> bool:
	return await _until(func() -> bool: return is_instance_of(_scene(main), scene_class), seconds)


func _run_ui() -> void:
	var scratch := "user://net_test_%s.json" % _role
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	main.set(&"profile_path", scratch)
	root.add_child(main)
	await process_frame
	var is_host_role := _role == "host_ui"
	if is_host_role:
		main.get("_profile").set_display_name("Hosty")
	else:
		main.get("_profile").set_display_name("Clienty")
	main.show_mode_menu()
	await process_frame
	(_scene(main) as GameModeMenu).mode_selected.emit(GameModeMenu.MODE_PVP)
	_check(await _scene_is(main, PartyMenu), "a mode opens the party menu")
	if is_host_role:
		(_scene(main) as PartyMenu).host_requested.emit(2)
	else:
		await create_timer(2.0).timeout # the host needs a moment to open its party
		(_scene(main) as PartyMenu).join_requested.emit("127.0.0.1", SessionConfig.GAME_PORT)
	_check(await _scene_is(main, LobbyMenu), "hosting or joining opens the lobby")
	var net := main.get("_net") as NetSession
	_check(await _until(func() -> bool: return net.players.size() == 2), "both players are in the lobby")
	_check(_find_label(_scene(main), "Hosty *") or _find_label(_scene(main), "Hosty (you) *"), "the lobby lists the host")
	if is_host_role:
		_check(_find_button(_scene(main), "Start").visible, "the host sees the Start button")
		(_scene(main) as LobbyMenu).start_requested.emit()
	else:
		_check(not _find_button(_scene(main), "Start").visible, "a guest has no Start button")
	_check(await _scene_is(main, RaceSelectMenu), "starting sends everyone to pick a cat")
	if is_host_role:
		_check(await _until(func() -> bool:
			for player: Dictionary in net.players.values():
				if str(player.get("name", "")) == "Clienty":
					return not str(player.get("race", "")).is_empty()
			return false
		, 20.0), "the guest picks a cat first")
		(_scene(main) as RaceSelectMenu).race_selected.emit(RaceCatalog.find(&"tabby"))
		_check(await _scene_is(main, MapSelectMenu), "once everyone picked, the host chooses the map")
		(_scene(main) as MapSelectMenu).map_selected.emit(ArenaCatalog.ARENAS[0])
	else:
		(_scene(main) as RaceSelectMenu).race_selected.emit(RaceCatalog.find(&"siamese"))
		_check(await _scene_is(main, LobbyMenu), "after picking, the roster screen is shown")
	_check(await _scene_is(main, PvpMatch), "the match starts for everyone")
	var pvp := _scene(main) as PvpMatch
	_check(pvp.net == net and pvp.fighters.size() == 2, "both players are fighters")
	var names := pvp.fighter_names()
	_check(names.values().has("Hosty") and names.values().has("Clienty"), "fighters carry the players' names")
	_check(await _until(func() -> bool: return pvp.fighters.all(func(f: PvpMatch.Fighter) -> bool: return f.in_play), 20.0), "everyone drops in")
	if is_host_role:
		var attacker := pvp.fighter_by_id(NetSession.HOST_ID)
		var victim := pvp.fighter_by_id(2) if pvp.fighter_by_id(2) != null else pvp.fighters[1]
		var outcome := {"over": false, "winner": -2}
		pvp.match_finished.connect(func(_won: bool) -> void:
			outcome["over"] = true
			outcome["winner"] = pvp.rules.winner())
		var frames := 0
		while not outcome["over"] and frames < 3000:
			if victim.in_play:
				victim.hurtbox.make_invulnerable(0.0)
				(attacker.cat.get_node("Attack") as CatAttack).land_hit(victim.hurtbox, 1000.0)
			await physics_frame
			frames += 1
		_check(outcome["over"] and outcome["winner"] == NetSession.HOST_ID, "the host's side ends the match with the last cat standing")
	_check(await _scene_is(main, ResultsMenu), "both players get the results")
	var results := _scene(main) as ResultsMenu
	_check(_find_label(results, "Hosty") and _find_label(results, "Clienty"), "results list both players")
	_check(_find_label(results, "VICTORY!" if is_host_role else "DEFEAT"), "the winner and loser see their outcome")
	_check(not (results.get_node("%RematchButton") as Button).visible, "a party has no rematch yet")
	if is_host_role:
		results.hub_requested.emit()
		await process_frame
		_check(_scene(main) is Hub and not net.in_party(), "the host returns to the hub and ends the party")
	else:
		_check(await _scene_is(main, PartyMenu), "the host leaving shows the party status screen")
		_check(_find_label(_scene(main), "The host left the party."), "the guest sees that the host left")
		_check(await _scene_is(main, Hub, 5.0), "the guest is automatically returned to the hub")
		_check(not net.in_party(), "the guest session is closed")
	main.queue_free()
	await process_frame
	for suffix in ["", ".tmp", ".broken"]:
		if FileAccess.file_exists("user://net_test_%s.json%s" % [_role, suffix]):
			DirAccess.remove_absolute("user://net_test_%s.json%s" % [_role, suffix])


func _find_label(node: Node, text: String) -> bool:
	for label in node.find_children("*", "Label", true, false):
		if (label as Label).text == text:
			return true
	return false


func _find_button(node: Node, text: String) -> Button:
	for child in node.find_children("*", "Button", true, false):
		if (child as Button).text == text:
			return child as Button
	return null


func _run_latecomer() -> void:
	var reason := [""]
	_session.join_failed.connect(func(why: String) -> void: reason[0] = why)
	_check(_session.join("127.0.0.1", "Late", PORT) == OK, "the latecomer connects")
	var expected := "The party is full." if _latecomer_expects == "full" else "The game already started."
	_check(await _until(func() -> bool: return not reason[0].is_empty(), 10.0) and reason[0] == expected, "the latecomer is refused: %s" % reason[0])
	_check(not _session.is_active(), "a refused player is not in the session")


func _run_client() -> void:
	var joined := [false]
	_session.joined.connect(func() -> void: joined[0] = true)
	_check(_session.join("127.0.0.1", "Clienty", PORT) == OK, "the client connects")
	_check(await _until(func() -> bool: return joined[0], 20.0), "the host accepts the client")
	if not CardGames.is_card_game(_mode):
		_check(await _until(func() -> bool: return _session.phase == NetSession.Phase.PICKING), "the client is sent to pick a cat")
		_pick_and_start()
	_check(await _until(func() -> bool: return _started, 20.0), "the client is told the game starts")
	await _play()


func _make_game() -> Node:
	var node: Node
	if _mode == &"pvp":
		var match_scene := (load("res://scenes/pvp/pvp_match.tscn") as PackedScene).instantiate() as PvpMatch
		match_scene.arena_info = ArenaCatalog.find(StringName(str(_game_config.get("arena", ArenaCatalog.ARENAS[0].id))))
		match_scene.local_race = _session.race_of(_session.local_id())
		match_scene.net = _session
		node = match_scene
	elif _mode == &"blackjack":
		var table := (load("res://scenes/cardgames/blackjack_mode.tscn") as PackedScene).instantiate() as BlackjackMode
		table.net = _session
		node = table
	elif _mode == &"poker":
		var table := (load("res://scenes/cardgames/poker_mode.tscn") as PackedScene).instantiate() as PokerMode
		table.net = _session
		node = table
	elif CardGames.is_card_game(_mode):
		var hand_game := (load("res://scenes/cardgames/hand_game_mode.tscn") as PackedScene).instantiate() as HandGameMode
		hand_game.game_id = _mode
		hand_game.net = _session
		node = hand_game
	elif _mode == &"soulmate":
		var soulmate := (load("res://scenes/soulmate/soulmate.tscn") as PackedScene).instantiate() as SoulmateMode
		soulmate.race = _session.race_of(_session.local_id())
		soulmate.net = _session
		node = soulmate
	elif _mode == &"infinite":
		var wave := (load("res://scenes/wave/wave_mode.tscn") as PackedScene).instantiate() as WaveMode
		wave.race = _session.race_of(_session.local_id())
		wave.net = _session
		node = wave
	else:
		var world := (load("res://scenes/world/world.tscn") as PackedScene).instantiate() as World
		world.race = _session.race_of(_session.local_id())
		world.net = _session
		node = world
	root.add_child(node)
	return node


func _play() -> void:
	var game := _make_game()
	if _mode == &"blackjack":
		await _play_blackjack(game as BlackjackMode)
		return
	if _mode == &"poker":
		await _play_poker(game as PokerMode)
		return
	if CardGames.is_card_game(_mode):
		await _play_hand_game(game as HandGameMode)
		return
	if _mode == &"soulmate":
		var soulmate := game as SoulmateMode
		var completions: Array[Dictionary] = []
		soulmate.completed.connect(func(stats: Dictionary) -> void: completions.append(stats))
		_check(soulmate.get("_cats").size() == 2, "both cats are in Soulmate")
		await _complete_soulmate_levels(soulmate)
		_check(completions.size() == 1 and completions[0]["levels"] == SoulmateMode.LEVELS.size(), "both peers receive shared completion stats")
		if _role == "client":
			_session.send_event(&"done", {}, NetSession.HOST_ID)
		else:
			_check(await _until(func() -> bool: return _done_from_client), "the client verified Soulmate completion")
		await create_timer(0.3).timeout
		_session.leave()
		game.queue_free()
		return
	if _mode == &"infinite":
		await _play_infinite(game as WaveMode)
		return
	var host_cat: CatController
	var client_cat: CatController
	var host_hurtbox: CatHurtbox
	var host_vitals: CatVitals
	var client_vitals: CatVitals
	if _mode == &"pvp":
		var pvp := game as PvpMatch
		var host_fighter := pvp.fighter_by_id(NetSession.HOST_ID)
		var client_fighter := pvp.fighter_by_id(_other_id())
		_check(pvp.fighters.size() == 2, "both players are fighters")
		_check(await _until(func() -> bool: return host_fighter.in_play and client_fighter.in_play, 20.0), "both cats drop in after everyone is ready")
		host_cat = host_fighter.cat
		client_cat = client_fighter.cat
		host_hurtbox = host_fighter.hurtbox
		host_vitals = host_fighter.vitals
		client_vitals = client_fighter.vitals
		await _until(func() -> bool: return host_cat.is_on_floor() if _role == "host" else client_cat.is_on_floor(), 10.0)
		await _until(func() -> bool: return not host_hurtbox.is_invulnerable() and not client_fighter.hurtbox.is_invulnerable(), 10.0)
	else:
		var world := game as World
		var host_node := world._cats[NetSession.HOST_ID] as CatController
		var client_node := world._cats[_other_id()] as CatController
		host_cat = host_node
		client_cat = client_node
		host_hurtbox = host_cat.get_node("Hurtbox") as CatHurtbox
		host_vitals = host_cat.get_node("Vitals") as CatVitals
		client_vitals = client_cat.get_node("Vitals") as CatVitals
		_check(world._cats.size() == 2, "both players' cats are in the world")
		await _until(func() -> bool: return host_cat.is_on_floor() if _role == "host" else client_cat.is_on_floor(), 10.0)

	# Movement replicates: the client walks right and the host sees its copy follow.
	if _role == "client":
		_check(_session.friendly_fire == (_mode == &"infinite"), "the client knows the friendly fire setting")
		client_cat.get_node("LocalInput").free() # the test drives the cat itself
		var start_x := client_cat.global_position.x
		client_cat.move_direction = 1.0
		await _until(func() -> bool: return client_cat.global_position.x > start_x + 40.0, 5.0)
		client_cat.move_direction = 0.0
		_check(client_cat.global_position.x > start_x + 40.0, "the client's cat walks")
	else:
		var start_x := client_cat.global_position.x
		_check(await _until(func() -> bool: return absf(client_cat.global_position.x - start_x) > 30.0, 8.0), "the host sees the client's cat move")
		await create_timer(0.5).timeout

	# The client claws the host's cat: the host decides the damage and tells everyone.
	if _role == "client":
		var visual := client_cat.get_node("Visual") as Node2D
		var attack_time := Time.get_ticks_msec()
		while host_vitals.health >= host_vitals.max_health and Time.get_ticks_msec() - attack_time < 8000:
			client_cat.global_position = host_cat.global_position + Vector2(-14.0, 0.0)
			client_cat.velocity = Vector2.ZERO
			visual.scale.x = 1.0
			client_cat.attack_requested = true
			await create_timer(0.3).timeout
		_check(host_vitals.health < host_vitals.max_health, "the client sees the host's cat lose health (%.1f)" % host_vitals.health)
		_session.send_event(&"done", {}, NetSession.HOST_ID)
	else:
		_check(await _until(func() -> bool: return host_vitals.health < host_vitals.max_health, 12.0), "the host's cat took the client's hit (%.1f)" % host_vitals.health)
		_check(await _until(func() -> bool: return _done_from_client, 12.0), "the client finished its checks")
		# The client now leaves; the host carries on without it.
		_check(await _until(func() -> bool: return _session.players.size() == 1, 8.0), "the host notices the client leaving")
		if _mode == &"pvp":
			var pvp := game as PvpMatch
			_check(await _until(func() -> bool: return pvp.finished, 5.0) and pvp.rules.winner() == NetSession.HOST_ID, "the match ends with the remaining player winning")
		elif _mode != &"infinite":
			_check(not (game as World)._cats.has(_other_id()) and (game as World)._cats.size() == 1, "the leaver's cat is removed from the world")
	await create_timer(0.3).timeout
	_session.leave()
	game.queue_free()


func _card(rank: int) -> int:
	return rank


func _snapshot_of(table: BlackjackMode) -> Dictionary:
	return table.get("_snapshot")


func _seat_of(table: BlackjackMode, id: int) -> Dictionary:
	return _snapshot_of(table).get("seats", {}).get(id, {})


## Host and client play one round of blackjack at the same table: both bet, the client's Hit goes
## to the host, which deals; both see the dealer's play and their own result.
func _play_blackjack(table: BlackjackMode) -> void:
	var client_id := _other_id()
	var host_id := NetSession.HOST_ID
	var phase := func() -> int: return int(_snapshot_of(table).get("phase", -1))
	if _role == "host":
		var round := table.get("_round") as BlackjackRound
		# Host 10 + 7, client 5 + 6, dealer 10 + 7 (stands); the client's hit is a 10 for 21.
		round.deck = CardDeck.stacked([_card(9), _card(4), _card(9), _card(6), _card(5), _card(6), _card(9)])
		round.reshuffle_below = 0
	_check(await _until(func() -> bool: return phase.call() == BlackjackRound.Phase.BETTING, 20.0), "both players see betting open")
	(table.get_node("%BetButton") as Button).pressed.emit()
	_check(await _until(func() -> bool: return phase.call() == BlackjackRound.Phase.PLAYING, 20.0), "both players see the round being dealt once every bet is in")
	_check(_snapshot_of(table).get("order", []) == [host_id, client_id], "both players sit at the table")
	var dealer: Array = _snapshot_of(table).get("dealer", [])
	_check(dealer.size() == 2 and int(dealer[1]) == CardDeck.HIDDEN, "the dealer's second card is hidden from everybody")
	_check(not (table.get_node("%NextButton") as Button).visible, "nobody can go on early during a round")
	if _role == "client":
		_check(_seat_of(table, client_id).get("hands", [{}])[0].get("cards", []) == [_card(4), _card(5)], "the client sees its own hand")
		(table.get_node("%HitButton") as Button).pressed.emit()
		_check(await _until(func() -> bool: return int(_seat_of(table, client_id).get("hands", [{}])[0].get("total", 0)) == 21, 10.0), "the host deals the client's hit")
		_check(int(_seat_of(table, client_id).get("hands", [{}])[0].get("state", -1)) == BlackjackRound.HandState.STOOD, "21 stands automatically")
		_check(await _until(func() -> bool: return phase.call() == BlackjackRound.Phase.RESULTS, 20.0), "the client sees the dealer play and the results")
		_check(int(_seat_of(table, client_id).get("hands", [{}])[0].get("outcome", -1)) == BlackjackRules.Outcome.WIN, "the client's 21 beats the dealer's 17")
		_check(table.get_node("%SignLabel").text == "You win!  +10" and table.get_node("%TallyLabel").text == "CHIPS 210\nWIN 1\nLOSE 0\nPUSH 0", "the client sees its result")
		_check(not (table.get_node("%NextButton") as Button).visible, "a guest cannot go on early")
		_session.send_event(&"done", {}, host_id)
	else:
		_check(await _until(func() -> bool: return int(_seat_of(table, client_id).get("hands", [{}])[0].get("total", 0)) == 21, 15.0), "the host sees the client's hit")
		(table.get_node("%StandButton") as Button).pressed.emit()
		_check(await _until(func() -> bool: return phase.call() == BlackjackRound.Phase.RESULTS, 20.0), "the host sees the results")
		_check(int(_seat_of(table, host_id).get("hands", [{}])[0].get("outcome", -1)) == BlackjackRules.Outcome.PUSH, "the host's 17 pushes against the dealer's 17")
		_check(_snapshot_of(table).get("dealer", []) == [_card(9), _card(6)], "the dealer's hand is revealed")
		_check(await _until(func() -> bool: return _done_from_client, 15.0), "the client finished its checks")
		_check(await _until(func() -> bool: return _session.players.size() == 1, 8.0), "the host notices the client leaving")
		await process_frame
		_check(_snapshot_of(table).get("order", []) == [host_id], "the leaver's seat is removed")
	await create_timer(0.3).timeout
	_session.leave()
	table.queue_free()


## Play a heads-up hand and verify that private cards stay local until the board showdown.
func _play_poker(table: PokerMode) -> void:
	var host_id := NetSession.HOST_ID
	var client_id := _other_id()
	var my_id := _session.local_id()
	var opponent_id := client_id if my_id == host_id else host_id
	var snapshot := func() -> Dictionary: return table.get("_snapshot")
	var phase := func() -> int: return int(snapshot.call().get("phase", -1))
	if _role == "host":
		var round := table.get("_round") as PokerRound
		round.deck = CardDeck.stacked([
			1, 15, 0, 38, 47, 13, 25, 24, 42, 23, 41, 22,
		])
	_check(await _until(func() -> bool: return phase.call() == PokerRound.Phase.PREFLOP, 20.0), "both peers see the Poker hand start")
	var view: Dictionary = snapshot.call()
	var my_cards: Array = view["seats"][my_id]["hands"][0]["cards"]
	var other_cards: Array = view["seats"][opponent_id]["hands"][0]["cards"]
	_check(my_cards.size() == 2 and not my_cards.has(CardDeck.HIDDEN), "a player sees their private hole cards")
	_check(other_cards == [CardDeck.HIDDEN, CardDeck.HIDDEN], "the other player's hole cards are hidden")
	if _role == "host":
		_check(await _until(func() -> bool: return int(snapshot.call().get("to_act", -1)) == host_id, 10.0), "the button acts first pre-flop")
		table.call("_request_action", "call")
		_check(await _until(func() -> bool: return int(snapshot.call().get("to_act", -1)) == client_id, 10.0), "the client's big blind receives its option")
	else:
		_check(await _until(func() -> bool: return int(snapshot.call().get("to_act", -1)) == client_id, 10.0), "the client receives its big-blind option")
		table.call("_request_action", "check")
	_check(await _until(func() -> bool: return phase.call() == PokerRound.Phase.FLOP, 10.0), "both players see the flop")
	for street: int in [PokerRound.Phase.FLOP, PokerRound.Phase.TURN, PokerRound.Phase.RIVER]:
		_check(await _until(func() -> bool:
			return phase.call() == street and int(snapshot.call().get("to_act", -1)) == my_id, 10.0),
			"the current player gets to act on street %d" % street)
		table.call("_request_action", "check")
	_check(await _until(func() -> bool: return phase.call() == PokerRound.Phase.RESULTS, 10.0), "the river showdown reaches both peers")
	view = snapshot.call()
	_check(view["seats"][my_id]["hands"][0]["cards"].size() == 2
			and view["seats"][opponent_id]["hands"][0]["cards"].size() == 2
			and not view["seats"][opponent_id]["hands"][0]["cards"].has(CardDeck.HIDDEN),
			"live hole cards are revealed at showdown")
	_check(int(view["seats"][my_id]["pushes"]) == 1 and int(view["seats"][my_id]["chips"]) == PokerRound.STARTING_CHIPS,
			"the shared royal-flush board splits the pot")
	if _role == "client":
		_session.send_event(&"done", {}, host_id)
	else:
		_check(await _until(func() -> bool: return _done_from_client, 15.0), "the client finished its Poker checks")
		_check(await _until(func() -> bool: return _session.players.size() == 1, 8.0), "the host notices the Poker client leaving")
	await create_timer(0.3).timeout
	_session.leave()
	table.queue_free()


## Host and client sit at a Mau Mau table: each sees only their own hand, the host moves, then
## the client's draw reaches the host.
func _play_hand_game(table: HandGameMode) -> void:
	var client_id := _other_id()
	var host_id := NetSession.HOST_ID
	var snapshot := func() -> Dictionary: return table.get("_snapshot")
	var my_id := host_id if _role == "host" else client_id
	_check(await _until(func() -> bool: return int(snapshot.call().get("phase", -1)) == HandGameRound.Phase.PLAYING, 20.0), "both players see the round being dealt")
	var view: Dictionary = snapshot.call()
	_check(view.get("order", []) == [host_id, client_id] and (view["hand"] as Array).size() == MauMauRound.HAND_SIZE, "both players sit at the table with a full hand")
	_check(view["counts"][_other_id()] == MauMauRound.HAND_SIZE and not view.has("hands"), "a player only sees the card count of the other")
	_check(int(view["current"]) == host_id, "the first player starts")
	if _role == "host":
		var round := table.get("_round") as HandGameRound
		for _step in 20:
			if round.current != host_id:
				break
			table.call("_request_action", round.bot_action(host_id))
		_check(round.current == client_id, "the host's move passes the turn")
		_check(await _until(func() -> bool: return _done_from_client, 20.0), "the client finished its checks")
		_check(await _until(func() -> bool: return _session.players.size() == 1, 8.0), "the host notices the client leaving")
		await process_frame
		_check((snapshot.call()["order"] as Array).size() >= 2 and not (snapshot.call()["order"] as Array).has(client_id), "the leaver's seat is removed and a cat takes the empty chair")
	else:
		_check(await _until(func() -> bool: return int(snapshot.call().get("current", -1)) == my_id, 20.0), "the client sees the host's move and gets the turn")
		var before := int(snapshot.call()["counts"][my_id])
		table.call("_request_action", {"t": "draw"})
		_check(await _until(func() -> bool: return int(snapshot.call()["counts"][my_id]) > before, 10.0), "the host deals the client's drawn card")
		_session.send_event(&"done", {}, host_id)
	await create_timer(0.3).timeout
	_session.leave()
	table.queue_free()


func _play_infinite(mode: WaveMode) -> void:
	var host_cat := mode._cats[NetSession.HOST_ID] as CatController
	var client_cat := mode._cats[_other_id()] as CatController
	var local_cat := mode._cats[_session.local_id()] as CatController
	_check(mode._cats.size() == 2, "both players' cats are in the wave mode")
	await _until(func() -> bool: return local_cat.is_on_floor(), 10.0)
	if _role == "client":
		client_cat.get_node("LocalInput").free()
		var start_x := client_cat.global_position.x
		client_cat.move_direction = 1.0
		_check(await _until(func() -> bool: return client_cat.global_position.x > start_x + 40.0, 5.0), "the client's cat walks")
		client_cat.move_direction = 0.0
	else:
		_check(await _until(func() -> bool: return absf(client_cat.global_position.x - mode._map.player_start.x) > 30.0, 8.0), "the host sees the client's cat move")
	_check(await _until(func() -> bool:
		return mode.wave == 1 and mode._enemies_by_id.size() == WaveRules.enemy_count(1, 2), 15.0),
			"the host spawns the player-scaled first wave")
	if _role == "client":
		_check(mode._enemies_by_id.size() == WaveRules.enemy_count(1, 2), "the client receives every first-wave enemy")
	else:
		var enemy := mode._enemies_by_id.values()[0] as WaveEnemy
		_check(enemy.players == 2 and is_equal_approx(enemy.health.max_health, float(WaveRules.stats_for(enemy.kind, 1, 2)["health"])),
				"party enemies use the shared wave rules with co-op health scaling")
	await _check_wave_preparation(mode)

	var host_vitals := host_cat.get_node("Vitals") as CatVitals
	var client_vitals := client_cat.get_node("Vitals") as CatVitals
	if _role == "client":
		var visual := client_cat.get_node("Visual") as Node2D
		var attack_time := Time.get_ticks_msec()
		while host_vitals.health >= host_vitals.max_health and Time.get_ticks_msec() - attack_time < 8000:
			client_cat.global_position = host_cat.global_position + Vector2(-14.0, 0.0)
			client_cat.velocity = Vector2.ZERO
			visual.scale.x = 1.0
			client_cat.attack_requested = true
			await create_timer(0.3).timeout
		_check(host_vitals.health < host_vitals.max_health, "the host-authoritative enemy can hurt the host cat")
		_session.send_event(&"done", {}, NetSession.HOST_ID)
	else:
		_check(await _until(func() -> bool: return host_vitals.health < host_vitals.max_health, 12.0), "the host-authoritative enemy can hurt the host cat")
		await create_timer(0.5).timeout
		_check(await _until(func() -> bool: return _done_from_client, 12.0), "the client finished its wave checks")
		_check(await _until(func() -> bool: return _session.players.size() == 1, 8.0), "the host notices the client leaving")
		_check(not mode._cats.has(_other_id()) and mode._cats.size() == 1, "the leaver's cat is removed from the wave mode")
	await create_timer(0.3).timeout
	_session.leave()
	mode.queue_free()


## The host clears the wave: both peers count the preparation down, only the host can skip it.
func _check_wave_preparation(mode: WaveMode) -> void:
	var skip_event := InputEventAction.new()
	skip_event.action = &"interact"
	skip_event.pressed = true
	if _role == "host":
		for enemy_id: int in mode._enemies_by_id.keys():
			var enemy := mode._enemies_by_id[enemy_id] as WaveEnemy
			mode.net.send_event(&"enemy_removed", {"id": enemy_id, "attacker": MatchStats.NO_ATTACKER})
			enemy.queue_free()
		mode._enemies_by_id.clear()
		mode.phase = WaveMode.Phase.FIGHTING
		mode._queue.clear()
		mode._clear_wave()
		_check(await _until(func() -> bool: return _prep_ready_from_client, 8.0), "the client saw the countdown and could not skip it")
		_check(mode._prep.is_active() and mode.wave == 1, "the preparation is still running after the client tried to skip it")
		mode._unhandled_input(skip_event)
		_check(mode.wave == 2 and not mode._prep.is_active(), "the host skips the preparation and the next wave starts")
	else:
		_check(await _until(func() -> bool: return mode._prep.is_active(), 5.0), "the client sees the host's preparation countdown")
		await process_frame
		_check(mode._prep.left > 15.0 and mode._prep.is_active(), "the client sees the preparation countdown")
		mode._unhandled_input(skip_event)
		_check(mode._prep.is_active() and mode.wave == 1, "a client cannot skip the preparation")
		_session.send_event(&"prep_ready", {}, NetSession.HOST_ID)
		_check(await _until(func() -> bool: return mode.wave == 2 and not mode._prep.is_active(), 8.0), "the client sees the next wave start when the host skips")


func _complete_soulmate_levels(soulmate: SoulmateMode) -> void:
	var cats: Dictionary = soulmate.get("_cats")
	var local_cat := cats[_session.local_id()] as CatController
	var partner_id := _other_id()
	var partner_cat := cats[partner_id] as CatController
	for stage in SoulmateMode.LEVELS.size():
		var deadline := Time.get_ticks_msec() + 20000
		var requested := false
		var partner_near_since := 0
		while int(soulmate.get("_stage_index")) == stage and not bool(soulmate.get("_finished")) and Time.get_ticks_msec() < deadline:
			var heart: Vector2 = soulmate.get("_heart_position")
			local_cat.global_position = heart
			local_cat.velocity = Vector2.ZERO
			if partner_cat.global_position.distance_to(heart) <= SoulmateMode.HEART_RADIUS:
				if partner_near_since == 0:
					partner_near_since = Time.get_ticks_msec()
			else:
				partner_near_since = 0
			if not requested and partner_near_since > 0 and Time.get_ticks_msec() - partner_near_since >= 400:
				soulmate.call("_request_heart_interaction")
				requested = true
			await physics_frame
		_check(int(soulmate.get("_stage_index")) > stage or bool(soulmate.get("_finished")), "both players interact at the level %d heart" % (stage + 1))


func _other_id() -> int:
	for id in _session.player_ids():
		if id != NetSession.HOST_ID:
			return id
	return -1
