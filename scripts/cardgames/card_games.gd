class_name CardGames
extends RefCounted
## The ids of the card games. Scene-free, so the menu, Main and the session can all read them.
## Card games seat players as they are: nobody picks a cat for them.

const BLACKJACK: StringName = &"blackjack"
const POKER: StringName = &"poker"
const MAU_MAU: StringName = &"mau_mau"
const UNO: StringName = &"uno"
const GO_FISH: StringName = &"go_fish"
const BLIND_AUCTION: StringName = &"blind_auction"
const SKIP_BO: StringName = &"skip_bo"

## Games played with hands of cards around a table with no dealer (see HandGameRound).
const HAND_GAMES: Array[StringName] = [MAU_MAU, UNO, GO_FISH, SKIP_BO]


static func is_card_game(id: StringName) -> bool:
	return id in [BLACKJACK, POKER, BLIND_AUCTION] or id in HAND_GAMES


static func title(id: StringName) -> String:
	match id:
		BLACKJACK:
			return "Blackjack"
		POKER:
			return "Poker"
		MAU_MAU:
			return "Mau Mau"
		UNO:
			return "Uno"
		GO_FISH:
			return "Go Fish"
		BLIND_AUCTION:
			return "Blind Auction"
		SKIP_BO:
			return "Skip-Bo"
	return ""


## What the host may set before the table opens: {"label", "min", "max", "default"}, or {} when
## the game has nothing to set. It ends up in HandGameRound.option.
static func option_settings(id: StringName) -> Dictionary:
	match id:
		MAU_MAU:
			return {"label": "CARDS", "min": 3, "max": 10, "default": MauMauRound.HAND_SIZE}
		UNO:
			return {"label": "CARDS", "min": 3, "max": 10, "default": UnoRound.HAND_SIZE}
		SKIP_BO:
			return {"label": "STOCK", "min": SkipBoRound.MIN_STOCK, "max": SkipBoRound.MAX_STOCK, "default": SkipBoRound.DEFAULT_STOCK}
	return {}
