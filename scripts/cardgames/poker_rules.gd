class_name PokerRules
extends RefCounted
## Texas Hold'em hand ranking. A card uses CardDeck's encoding; best_hand accepts five or more
## cards and returns a lexicographically comparable category/kicker array.

enum Rank { HIGH_CARD, PAIR, TWO_PAIR, THREE_OF_A_KIND, STRAIGHT, FLUSH, FULL_HOUSE, FOUR_OF_A_KIND, STRAIGHT_FLUSH }


static func best_hand(cards: Array[int]) -> Array[int]:
	if cards.size() < 5:
		return []
	var best: Array[int] = []
	for a in range(cards.size() - 4):
		for b in range(a + 1, cards.size() - 3):
			for c in range(b + 1, cards.size() - 2):
				for d in range(c + 1, cards.size() - 1):
					for e in range(d + 1, cards.size()):
						var candidate := _rank_five([cards[a], cards[b], cards[c], cards[d], cards[e]])
						if beats(candidate, best):
							best = candidate
	return best


static func hand_name(hand: Array[int]) -> String:
	if hand.is_empty():
		return ""
	return [
		"High card", "Pair", "Two pair", "Three of a kind", "Straight", "Flush",
		"Full house", "Four of a kind", "Straight flush",
	][hand[0]]


static func _rank_five(cards: Array[int]) -> Array[int]:
	var ranks: Array[int] = []
	var counts: Dictionary = {}
	var flush := true
	var suit := CardDeck.suit_of(cards[0])
	for card in cards:
		var rank := _rank_value(card)
		ranks.append(rank)
		counts[rank] = int(counts.get(rank, 0)) + 1
		flush = flush and CardDeck.suit_of(card) == suit
	var straight_high := _straight_high(ranks)
	if flush and straight_high > 0:
		return _padded(Rank.STRAIGHT_FLUSH, [straight_high])

	var groups: Array[Dictionary] = []
	for rank: int in counts:
		groups.append({"count": int(counts[rank]), "rank": rank})
	groups.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		return int(left["count"]) > int(right["count"]) \
				or (left["count"] == right["count"] and left["rank"] > right["rank"]))
	if int(groups[0]["count"]) == 4:
		return _padded(Rank.FOUR_OF_A_KIND, [int(groups[0]["rank"]), int(groups[1]["rank"])])
	if int(groups[0]["count"]) == 3 and int(groups[1]["count"]) == 2:
		return _padded(Rank.FULL_HOUSE, [int(groups[0]["rank"]), int(groups[1]["rank"])])
	ranks.sort()
	ranks.reverse()
	if flush:
		return _padded(Rank.FLUSH, ranks)
	if straight_high > 0:
		return _padded(Rank.STRAIGHT, [straight_high])
	if int(groups[0]["count"]) == 3:
		var kickers: Array[int] = [int(groups[1]["rank"]), int(groups[2]["rank"])]
		return _padded(Rank.THREE_OF_A_KIND, [int(groups[0]["rank"])] + kickers)
	if int(groups[0]["count"]) == 2 and int(groups[1]["count"]) == 2:
		return _padded(Rank.TWO_PAIR, [
			int(groups[0]["rank"]), int(groups[1]["rank"]), int(groups[2]["rank"]),
		])
	if int(groups[0]["count"]) == 2:
		var pair_kickers: Array[int] = []
		for index in range(1, groups.size()):
			pair_kickers.append(int(groups[index]["rank"]))
		return _padded(Rank.PAIR, [int(groups[0]["rank"])] + pair_kickers)
	return _padded(Rank.HIGH_CARD, ranks)


static func _straight_high(ranks: Array[int]) -> int:
	var unique := ranks.duplicate()
	unique.sort()
	if unique.has(14):
		unique.push_front(1)
	var run := 1
	var high := 0
	for index in range(1, unique.size()):
		if unique[index] == unique[index - 1] + 1:
			run += 1
			if run >= 5:
				high = unique[index]
		else:
			run = 1
	return high


static func _rank_value(card: int) -> int:
	var rank := CardDeck.rank_of(card)
	return 14 if rank == 0 else rank + 1


static func _padded(category: Rank, values: Array) -> Array[int]:
	var result: Array[int] = [category]
	for value in values:
		result.append(int(value))
	while result.size() < 6:
		result.append(0)
	return result


static func beats(candidate: Array[int], current: Array[int]) -> bool:
	if current.is_empty():
		return true
	for index in candidate.size():
		if candidate[index] != current[index]:
			return candidate[index] > current[index]
	return false
