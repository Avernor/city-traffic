extends RefCounted
# The levels in the order in which they are played. What there is to solve is in core/scenarios; this is what the
# player reads. place: how it looks, see scenery.gd. lesson: the road that the guide shows on the first level.

const ALL: Array[Dictionary] = [
	{"chapter": "Country roads", "key": "village", "title": "One lane for all", "place": "village", "lesson": [Vector2(-170, -190), Vector2(170, -190)],
		"story": "Two village roads, and a single narrow lane that joins them. Everybody has to squeeze through it."},
	{"key": "junction", "title": "The crossroads", "place": "junction",
		"story": "Every morning this old town jams at its one crossing. The houses stand close."},
	{"key": "estate", "title": "One way out", "place": "estate",
		"story": "Four hundred families, one exit, and a busy road in front of it."},
	{"chapter": "Old streets", "key": "oldtown", "title": "Narrow streets", "place": "oldtown",
		"story": "Nothing can get wider here. But two narrow streets can share the work if each goes only one way."},
	{"key": "fiveways", "title": "Star square", "place": "fiveways",
		"story": "Five streets meet, and each waits for the four others."},
	{"chapter": "Water", "key": "river", "title": "The old bridge", "place": "river",
		"story": "Half the town lives on one bank and works on the other. There is one bridge."},
]
const FREE: Array[Dictionary] = [
	{"chapter": "Free play", "key": "town", "title": "Small town", "place": "town"},
	{"key": "city", "title": "Busy city", "place": "city"},
]
const AHEAD := 3 # unsolved levels that are open at a time


static func find(key: String) -> Dictionary:
	for level in ALL + FREE:
		if level.key == key:
			return level
	return {}


# The level after this one, or an empty string.
static func after(key: String) -> String:
	for i in ALL.size() - 1:
		if ALL[i].key == key:
			return ALL[i + 1].key
	return ""
