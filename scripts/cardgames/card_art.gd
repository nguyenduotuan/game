class_name CardArt
extends RefCounted
## Looks up playing card textures in assets/cardgames/cards.png (13 columns of ranks, one row per
## suit, plus the card back in the last row). Layout comes from assets/placeholder/generate_cardgames.py.

const SHEET: Texture2D = preload("res://assets/cardgames/cards.png")
const CARD_SIZE := Vector2i(32, 44)
const BACK_ROW := 4
## The Uno deck (see UnoRound): colour rows, value columns; row 4 holds the wilds and the back.
const UNO_SHEET: Texture2D = preload("res://assets/cardgames/uno_cards.png")
const UNO_SPECIAL_ROW := 4
const UNO_BACK_COLUMN := 2

static var _cache: Dictionary = {}


## The face of `card` (see CardDeck), or the back for a face-down card (CardDeck.HIDDEN).
static func texture_for(card: int) -> Texture2D:
	if card == CardDeck.HIDDEN:
		return _cell(0, BACK_ROW)
	return _cell(CardDeck.rank_of(card), CardDeck.suit_of(card))


## The face of an Uno card (see UnoRound), or the Uno back for CardDeck.HIDDEN.
static func uno_texture_for(card: int) -> Texture2D:
	if card == CardDeck.HIDDEN:
		return _cell(UNO_BACK_COLUMN, UNO_SPECIAL_ROW, UNO_SHEET)
	if card == UnoRound.WILD:
		return _cell(0, UNO_SPECIAL_ROW, UNO_SHEET)
	if card == UnoRound.WILD_FOUR:
		return _cell(1, UNO_SPECIAL_ROW, UNO_SHEET)
	return _cell(UnoRound.value_of(card), UnoRound.color_of(card), UNO_SHEET)


static func _cell(column: int, row: int, sheet: Texture2D = SHEET) -> Texture2D:
	var key := row * CardDeck.RANKS_PER_SUIT + column + (1000 if sheet == UNO_SHEET else 0)
	if not _cache.has(key):
		var texture := AtlasTexture.new()
		texture.atlas = sheet
		texture.region = Rect2(Vector2i(column, row) * CARD_SIZE, CARD_SIZE)
		_cache[key] = texture
	return _cache[key]
