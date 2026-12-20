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

## Games played with hands of cards around a table with no dealer (see HandGameRound).
const HAND_GAMES: Array[StringName] = [MAU_MAU, UNO, GO_FISH]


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
	return ""
