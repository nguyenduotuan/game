class_name Main
extends Node
## Application root and the single place that switches top-level scenes.
##
## Scenes never load each other directly; they emit signals (play_requested,
## exit_requested, ...) and this node decides what to show next. It also owns the local
## player profile and the chosen race, and hands them to the scenes that need them.
##
## Flow: main menu -> hub -> (teleporter) mode menu -> party menu -> race menu -> the mode
## (Infinite: world; PvP: map menu -> match). Back/Esc return one step.
##
## The "Cards" mode opens a card game menu instead of the party menu; a card game then follows
## party menu -> table (solo or LAN party) with no cat pick, and leaving the table returns to the
## card game menu.
##
## The party menu offers playing alone (the flow above) or a LAN party: the host opens a
## lobby, others join, and when the host starts, everyone picks a cat (the lobby screen
## shows the roster filling in), the host picks the PvP map, and the game starts for all.
## Main owns the NetSession and is the only place that reacts to its lifecycle.
##
## The hub is hosted as soon as it is shown (a NetSession in HUB_MODE): other cats can ask to
## visit it through the party menu's list and the host answers from the hub's letterbox. A
## visitor sees the host's hub and cannot pick games; when the host hosts a game from the
## teleporter, every hub member lands in that game's lobby.

const MAIN_MENU_SCENE: PackedScene = preload("res://scenes/menus/main_menu.tscn")
const HUB_SCENE: PackedScene = preload("res://scenes/hub/hub.tscn")
const MODE_MENU_SCENE: PackedScene = preload("res://scenes/menus/game_mode_menu.tscn")
const CARD_MENU_SCENE: PackedScene = preload("res://scenes/menus/card_game_menu.tscn")
const BLACKJACK_SCENE: PackedScene = preload("res://scenes/cardgames/blackjack_mode.tscn")
const POKER_SCENE: PackedScene = preload("res://scenes/cardgames/poker_mode.tscn")
const AUCTION_SCENE: PackedScene = preload("res://scenes/cardgames/blind_auction_mode.tscn")
const HAND_GAME_SCENE: PackedScene = preload("res://scenes/cardgames/hand_game_mode.tscn")
const WORLD_SCENE: PackedScene = preload("res://scenes/world/world.tscn")
const WAVE_SCENE: PackedScene = preload("res://scenes/wave/wave_mode.tscn")
const RACE_MENU_SCENE: PackedScene = preload("res://scenes/menus/race_select_menu.tscn")
const MAP_MENU_SCENE: PackedScene = preload("res://scenes/menus/map_select_menu.tscn")
const PVP_MATCH_SCENE: PackedScene = preload("res://scenes/pvp/pvp_match.tscn")
const PARTY_MENU_SCENE: PackedScene = preload("res://scenes/menus/party_menu.tscn")
const LOBBY_MENU_SCENE: PackedScene = preload("res://scenes/menus/lobby_menu.tscn")
const PROFILE_MENU_SCENE: PackedScene = preload("res://scenes/menus/profile_menu.tscn")
const PROGRESSION_MENU_SCENE: PackedScene = preload("res://scenes/menus/progression_menu.tscn")
const RESULTS_SCENE: PackedScene = preload("res://scenes/menus/results_menu.tscn")
const SOULMATE_SCENE: PackedScene = preload("res://scenes/soulmate/soulmate.tscn")
const SOULMATE_RESULTS_SCENE: PackedScene = preload("res://scenes/menus/soulmate_results_menu.tscn")
const HOST_LEFT_NOTICE_SECONDS := 2.0

## Background music per screen. A screen without its own track (profile, race and map
## menus) keeps whatever is playing, so each track runs through its whole screen group.
const MENU_MUSIC: AudioStream = preload("res://assets/audio/moonlit-resolve.mp3")
const HUB_MUSIC: AudioStream = preload("res://assets/audio/stroll-in-the-shadows.mp3")
const MODE_MENU_MUSIC: AudioStream = preload("res://assets/audio/unnamed-mondstadt-city-soundtrack-1.mp3")
const GAMEPLAY_MUSIC: AudioStream = preload("res://assets/audio/forlorn-child-of-archaic-winds.mp3")

## Where the local profile is stored (tests set a scratch path before the node enters the tree).
var profile_path: String = ProfileStore.DEFAULT_PATH

var _current_scene: Node
var _profile: PlayerProfile
var _race: CatRace
var _pending_mode: StringName = &""
## The host's setting of the pending card game (CardGames.option_settings), 0 when it has none.
var _card_option: int = 0
var _card_menu_back: Callable = Callable()
var _net: NetSession
## True while this player waits in someone else's hub for the host to host a game.
var _hub_guest: bool = false

@onready var _music: AudioStreamPlayer = $Music
@onready var _transition: ScreenTransition = $ScreenTransition


func _ready() -> void:
	_profile = ProfileStore.load_profile(profile_path)
	_race = _profile.chosen_race()
	_net = NetSession.new()
	_net.name = "NetSession"
	add_child(_net)
	_net.joined.connect(_on_party_joined)
	_net.join_failed.connect(_on_party_join_failed)
	_net.session_ended.connect(_on_party_ended)
	_net.phase_changed.connect(_on_party_phase_changed)
	_net.roster_changed.connect(_on_party_roster_changed)
	_net.game_starting.connect(_on_party_game_starting)
	show_main_menu()


func get_profile() -> PlayerProfile:
	return _profile


func show_main_menu() -> void:
	_hub_guest = false
	_net.leave()
	var menu := _switch_to(MAIN_MENU_SCENE) as MainMenu
	_play_music(MENU_MUSIC)
	menu.play_requested.connect(show_hub)
	menu.card_games_requested.connect(show_card_games_from_main_menu)
	menu.profile_requested.connect(show_profile)
	menu.quit_requested.connect(get_tree().quit)


func show_profile() -> void:
	_open_profile(show_main_menu)


func _open_profile(back: Callable) -> void:
	var menu := _switch_to(PROFILE_MENU_SCENE, func(scene: Node) -> void: (scene as ProfileMenu).profile = _profile) as ProfileMenu
	menu.name_changed.connect(_on_profile_name_changed)
	menu.back_requested.connect(back)


func _on_profile_name_changed(new_name: String) -> void:
	_profile.set_display_name(new_name)
	ProfileStore.save_profile(_profile, profile_path)


func show_hub() -> void:
	if not _net.is_active():
		_net.host(NetSession.HUB_MODE, SessionConfig.MAX_PLAYERS, _profile.display_name)
	var hub := _switch_to(HUB_SCENE, func(scene: Node) -> void:
		(scene as Hub).race = _race
		(scene as Hub).profile = _profile
		(scene as Hub).profile_path = profile_path
		(scene as Hub).net = _net) as Hub
	_play_music(HUB_MUSIC)
	hub.exit_requested.connect(show_main_menu)
	hub.mode_selection_requested.connect(func() -> void:
		if not _hub_guest:
			show_mode_menu())
	hub.join_answered.connect(func(id: int, accepted: bool) -> void:
		if accepted:
			_net.accept_join(id)
		else:
			_net.reject_join(id))
	hub.profile_requested.connect(_open_profile.bind(show_hub))
	hub.class_selection_requested.connect(show_class_menu)
	hub.progression_requested.connect(show_progression)
	hub.play_door_intro()


## The race menu opened from the hub's class shrine: choosing only remembers the class.
func show_class_menu() -> void:
	var menu := _switch_to(RACE_MENU_SCENE, _configure_race_menu) as RaceSelectMenu
	menu.select_race(_race)
	menu.race_selected.connect(func(race: CatRace) -> void:
		_remember_race(race)
		show_hub())
	menu.back_requested.connect(show_hub)


func show_progression() -> void:
	var menu := _switch_to(PROGRESSION_MENU_SCENE, func(scene: Node) -> void:
		(scene as ProgressionMenu).profile = _profile) as ProgressionMenu
	menu.level_claimed.connect(_on_level_claimed)
	menu.back_requested.connect(show_hub)


func _on_level_claimed(level: int) -> void:
	if _profile.claim_level(level):
		ProfileStore.save_profile(_profile, profile_path)


func _configure_race_menu(scene: Node) -> void:
	(scene as RaceSelectMenu).profile = _profile


func _remember_race(race: CatRace) -> void:
	_race = race
	if _profile.class_id != race.id:
		_profile.class_id = race.id
		ProfileStore.save_profile(_profile, profile_path)


func show_mode_menu() -> void:
	var menu := _switch_to(MODE_MENU_SCENE) as GameModeMenu
	_play_music(MODE_MENU_MUSIC)
	menu.mode_selected.connect(_on_mode_selected)
	menu.back_requested.connect(show_hub)


func show_card_menu() -> void:
	_show_card_menu(show_mode_menu)


func show_card_games_from_main_menu() -> void:
	_show_card_menu(show_main_menu)


func _show_card_menu(back: Callable) -> void:
	_card_menu_back = back
	_display_card_menu()


func _display_card_menu() -> void:
	var menu := _switch_to(CARD_MENU_SCENE) as CardGameMenu
	_play_music(MODE_MENU_MUSIC)
	menu.game_selected.connect(_on_card_game_selected)
	menu.back_requested.connect(_card_menu_back)


func show_party_menu(message: String = "") -> void:
	var menu := _switch_to(PARTY_MENU_SCENE, func(scene: Node) -> void:
		(scene as PartyMenu).mode = _pending_mode
		(scene as PartyMenu).mode_title = _mode_title()
		(scene as PartyMenu).option = _card_option) as PartyMenu
	menu.option_changed.connect(func(value: int) -> void: _card_option = value)
	if not message.is_empty():
		menu.show_status(message)
	menu.solo_requested.connect(_on_solo_requested.bind(menu))
	menu.host_requested.connect(_on_host_requested.bind(menu))
	menu.join_requested.connect(_on_join_requested.bind(menu))
	menu.back_requested.connect(_back_to_mode_selection)


func show_lobby() -> void:
	var menu := _switch_to(LOBBY_MENU_SCENE, func(scene: Node) -> void:
		(scene as LobbyMenu).session = _net
		(scene as LobbyMenu).mode_title = _mode_title()) as LobbyMenu
	menu.start_requested.connect(_on_lobby_start_requested)
	menu.friendly_fire_toggled.connect(_net.set_friendly_fire)
	menu.leave_requested.connect(_leave_party.bind(""))


func show_race_menu() -> void:
	var menu := _switch_to(RACE_MENU_SCENE, _configure_race_menu) as RaceSelectMenu
	if _race != null:
		menu.select_race(_race)
	menu.race_selected.connect(_on_race_selected)
	menu.back_requested.connect(_leave_party.bind("") if _net.in_party() else _back_to_mode_selection)


func show_map_menu() -> void:
	var menu := _switch_to(MAP_MENU_SCENE) as MapSelectMenu
	menu.map_selected.connect(show_pvp_match)
	menu.back_requested.connect(show_race_menu)


func show_world() -> void:
	var world := _switch_to(WORLD_SCENE, func(scene: Node) -> void:
		(scene as World).race = _race
		(scene as World).profile = _profile
		(scene as World).profile_path = profile_path
		(scene as World).net = _net if _net.in_party() else null) as World
	_play_music(GAMEPLAY_MUSIC)
	world.exit_requested.connect(_exit_to_hub)
	world.results_ready.connect(func(stats: MatchStats, wave_reached: int) -> void:
		_show_run_results(stats, wave_reached, world.result_entries(), world.local_id()))


## Solo Infinite: the wave-survival arena.
func show_wave_mode() -> void:
	var mode := _switch_to(WAVE_SCENE, func(scene: Node) -> void:
		(scene as WaveMode).race = _race
		(scene as WaveMode).profile = _profile
		(scene as WaveMode).profile_path = profile_path
		(scene as WaveMode).net = _net if _net.in_party() else null) as WaveMode
	_play_music(GAMEPLAY_MUSIC)
	mode.exit_requested.connect(_exit_to_hub)
	mode.results_ready.connect(func(stats: MatchStats, wave_reached: int) -> void:
		_show_run_results(stats, wave_reached, mode.result_entries(), mode.local_id()))


## The table of the pending card game: Blackjack and poker use the shared dealer table; hand games share one.
func show_card_table() -> void:
	var table: Node
	if _pending_mode == CardGames.BLACKJACK:
		table = _switch_to(BLACKJACK_SCENE, func(scene: Node) -> void:
			(scene as BlackjackMode).profile = _profile
			(scene as BlackjackMode).net = _net if _net.in_party() else null)
	elif _pending_mode == CardGames.POKER:
		table = _switch_to(POKER_SCENE, func(scene: Node) -> void:
			(scene as PokerMode).profile = _profile
			(scene as PokerMode).net = _net if _net.in_party() else null)
	elif _pending_mode == CardGames.BLIND_AUCTION:
		table = _switch_to(AUCTION_SCENE, func(scene: Node) -> void:
			(scene as BlindAuctionMode).profile = _profile
			(scene as BlindAuctionMode).net = _net if _net.in_party() else null)
	else:
		table = _switch_to(HAND_GAME_SCENE, func(scene: Node) -> void:
			(scene as HandGameMode).game_id = _pending_mode
			(scene as HandGameMode).option = _card_option
			(scene as HandGameMode).profile = _profile
			(scene as HandGameMode).net = _net if _net.in_party() else null)
	_play_music(HUB_MUSIC)
	table.exit_requested.connect(_exit_to_card_menu)


func show_soulmate() -> void:
	var soulmate := _switch_to(SOULMATE_SCENE, func(scene: Node) -> void:
		(scene as SoulmateMode).race = _race
		(scene as SoulmateMode).profile = _profile
		(scene as SoulmateMode).net = _net if _net.in_party() else null) as SoulmateMode
	_play_music(GAMEPLAY_MUSIC)
	soulmate.exit_requested.connect(_exit_to_hub)
	soulmate.completed.connect(_show_soulmate_results)


func _show_soulmate_results(stats: Dictionary) -> void:
	var menu := _switch_to(SOULMATE_RESULTS_SCENE, func(scene: Node) -> void:
		(scene as SoulmateResultsMenu).stats = stats) as SoulmateResultsMenu
	menu.hub_requested.connect(_exit_to_hub)


func show_pvp_match(arena: ArenaInfo) -> void:
	var pvp_match := _switch_to(PVP_MATCH_SCENE, func(scene: Node) -> void:
		(scene as PvpMatch).arena_info = arena
		(scene as PvpMatch).local_race = _race
		(scene as PvpMatch).profile = _profile
		(scene as PvpMatch).profile_path = profile_path
		(scene as PvpMatch).net = _net if _net.in_party() else null) as PvpMatch
	_play_music(GAMEPLAY_MUSIC)
	pvp_match.exit_requested.connect(_exit_to_hub)
	pvp_match.results_ready.connect(func(stats: MatchStats, winner_id: int) -> void:
		_show_pvp_results(stats, winner_id, arena, pvp_match.result_entries(), pvp_match.local_id()))


func _show_pvp_results(stats: MatchStats, winner_id: int, arena: ArenaInfo, entries: Array[ResultsEntry], local_id: int) -> void:
	var in_party := _net.in_party()
	var menu := _switch_to(RESULTS_SCENE, func(scene: Node) -> void:
		var results := scene as ResultsMenu
		results.kind = ResultsMenu.Kind.PVP
		results.stats = stats
		results.winner_id = winner_id
		results.entries = entries
		results.local_id = local_id
		results.allow_rematch = not in_party) as ResultsMenu
	menu.hub_requested.connect(_exit_to_hub)
	menu.rematch_requested.connect(show_pvp_match.bind(arena))


## The end of an Infinite run (solo or party): the same screen as PvP, with the wave reached.
func _show_run_results(stats: MatchStats, wave_reached: int, entries: Array[ResultsEntry], local_id: int) -> void:
	var in_party := _net.in_party()
	var menu := _switch_to(RESULTS_SCENE, func(scene: Node) -> void:
		var results := scene as ResultsMenu
		results.kind = ResultsMenu.Kind.RUN
		results.stats = stats
		results.wave_reached = wave_reached
		results.entries = entries
		results.local_id = local_id
		results.allow_rematch = not in_party
		results.rematch_text = "Retry") as ResultsMenu
	menu.hub_requested.connect(_exit_to_hub)
	menu.rematch_requested.connect(show_wave_mode)


func _on_mode_selected(mode_id: StringName) -> void:
	if mode_id == GameModeMenu.MODE_CARDS:
		show_card_menu()
	elif mode_id in [GameModeMenu.MODE_INFINITE, GameModeMenu.MODE_PVP, GameModeMenu.MODE_SOULMATE]:
		_pending_mode = mode_id
		show_party_menu()


func _on_card_game_selected(game_id: StringName) -> void:
	if CardGames.is_card_game(game_id):
		_pending_mode = game_id
		_card_option = int(CardGames.option_settings(game_id).get("default", 0))
		show_party_menu()


func _on_race_selected(race: CatRace) -> void:
	_remember_race(race)
	if _net.in_party():
		show_lobby()
		_net.choose_race(race.id)
	elif _pending_mode == GameModeMenu.MODE_PVP:
		show_map_menu()
	else:
		show_wave_mode()


func _on_solo_requested(menu: PartyMenu) -> void:
	if _pending_mode == CardGames.POKER:
		menu.show_status("Poker needs at least two players. Host or join a party.")
		return
	if _net.is_active() and _net.players.size() > 1:
		menu.show_status("Your hub members are waiting: host a party for them.")
		return
	_net.leave()
	if _is_card_game():
		show_card_table()
	else:
		show_race_menu()


## Card games start straight from the lobby; the other modes first let everyone pick a cat.
func _on_lobby_start_requested() -> void:
	if _is_card_game():
		_net.start_game()
	else:
		_net.begin_picking()


func _mode_title() -> String:
	if _is_card_game():
		return CardGames.title(_pending_mode)
	match _pending_mode:
		GameModeMenu.MODE_PVP:
			return "PvP"
		GameModeMenu.MODE_SOULMATE:
			return "Soulmate"
		_:
			return "Infinite"


func _is_card_game() -> bool:
	return CardGames.is_card_game(_pending_mode)


## Backing out of the party or cat menus returns to the menu the mode was picked in.
func _back_to_mode_selection() -> void:
	if _is_card_game():
		_display_card_menu()
	else:
		show_mode_menu()


func _exit_to_hub() -> void:
	_net.leave()
	show_hub()


func _exit_to_card_menu() -> void:
	_net.leave()
	_display_card_menu()


func _leave_party(message: String) -> void:
	_net.leave()
	show_party_menu(message)


func _on_host_requested(lobby_size: int, menu: PartyMenu) -> void:
	if _net.is_host() and _net.mode == NetSession.HUB_MODE:
		_net.open_party(_pending_mode, lobby_size)
		show_lobby()
	elif _net.host(_pending_mode, lobby_size, _profile.display_name) == OK:
		show_lobby()
	else:
		menu.show_status("Could not host (is the port in use?).")


func _on_join_requested(address: String, port: int, menu: PartyMenu) -> void:
	_hub_guest = false
	menu.show_status("Connecting... (a hub's host has to accept you)")
	if _net.join(address, _profile.display_name, port) != OK:
		menu.show_status("Invalid address.")


func _on_party_joined() -> void:
	if _net.mode == NetSession.HUB_MODE:
		_hub_guest = true
		show_hub()
		return
	_hub_guest = false
	_pending_mode = _net.mode
	show_lobby()


func _on_party_join_failed(reason: String) -> void:
	if _current_scene is PartyMenu:
		(_current_scene as PartyMenu).show_status(reason)


func _on_party_ended(reason: String) -> void:
	_hub_guest = false
	show_party_menu(reason)
	var notice_menu := _current_scene
	await get_tree().create_timer(HOST_LEFT_NOTICE_SECONDS).timeout
	if _current_scene == notice_menu:
		show_hub()


func _on_party_phase_changed(phase: int) -> void:
	if phase == NetSession.Phase.PICKING:
		show_race_menu()


## The host moves on once everyone picked a cat: straight into Infinite, or to the map menu for PvP.
func _on_party_roster_changed() -> void:
	if _hub_guest and _net.mode != NetSession.HUB_MODE and _net.phase == NetSession.Phase.LOBBY:
		_hub_guest = false
		_pending_mode = _net.mode
		show_lobby()
		return
	if not _net.is_host() or _net.phase != NetSession.Phase.PICKING or not _net.all_picked() or _current_scene is MapSelectMenu:
		return
	if _net.mode == GameModeMenu.MODE_PVP:
		var menu := _switch_to(MAP_MENU_SCENE) as MapSelectMenu
		menu.map_selected.connect(func(arena: ArenaInfo) -> void: _net.start_game({"arena": str(arena.id)}))
		menu.back_requested.connect(_leave_party.bind(""))
	else:
		_net.start_game()


func _on_party_game_starting(config: Dictionary) -> void:
	_pending_mode = _net.mode
	if not _is_card_game():
		_race = _net.race_of(_net.local_id())
	if _pending_mode == GameModeMenu.MODE_PVP:
		var arena := ArenaCatalog.find(StringName(str(config.get("arena", ""))))
		if arena == null:
			_leave_party("Unknown arena.")
			return
		show_pvp_match(arena)
	elif _pending_mode == GameModeMenu.MODE_SOULMATE:
		if _net.player_ids().size() != 2:
			_leave_party("Soulmate requires exactly two players.")
			return
		show_soulmate()
	elif _is_card_game():
		show_card_table()
	else:
		show_wave_mode()


## Replaces the current scene. `configure` runs on the new scene before it enters the tree,
## so it can read what Main hands it (race, profile ...) in its own `_ready`.
## A transition is played over the swap.
func _switch_to(scene: PackedScene, configure: Callable = Callable()) -> Node:
	var previous := _current_scene
	if previous != null:
		remove_child(previous)
		previous.queue_free()
	_current_scene = scene.instantiate()
	if configure.is_valid():
		configure.call(_current_scene)
	add_child(_current_scene)
	_transition.play(previous == null)
	return _current_scene


## A track that is already playing keeps going instead of restarting.
func _play_music(stream: AudioStream) -> void:
	if _music.stream == stream and _music.playing:
		return
	_music.stream = stream
	_music.play()
