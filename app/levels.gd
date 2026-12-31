extends RefCounted
# The levels in the order in which they are played. What there is to solve is in core/scenarios; this is what the
# player reads. place: how it looks, see scenery.gd. lesson: the road that the guide shows on the first level.

const ALL: Array[Dictionary] = [
	{"chapter": "Country roads", "key": "village", "title": "One lane for all", "place": "village", "lesson": [Vector2(-170, -190), Vector2(170, -190)],
		"story": "Two village roads, and a single narrow lane that joins them. Everybody has to squeeze through it."},
	{"key": "redlights", "title": "Red, red, red", "place": "village",
		"story": "Someone sold this village three sets of traffic lights. Hardly anyone uses the side roads."},
	{"key": "sideroad", "title": "Nobody lets me out", "place": "village",
		"story": "The main road is never empty, so drivers from the farms wait for ever."},
	{"key": "morning", "title": "Everyone to work", "place": "village", "new": "one-way",
		"story": "In the morning the whole village drives east, on one lane. The other lane is nearly empty, and so is the back road."},
	{"key": "stagger", "title": "Two corners", "place": "village",
		"story": "Two side roads miss each other by a few metres, and the cars in between block both."},
	{"key": "funnel", "title": "The narrow bit", "place": "junction",
		"story": "A wide road squeezes through a gap between old houses, right where the station street joins."},
	{"key": "ladder", "title": "The missing rung", "place": "village",
		"story": "Two long roads run side by side. Only one street joins them, and it is at the far end."},
	{"key": "hamlet", "title": "Six roads, one tree", "place": "village",
		"story": "Everything meets at the old oak. It was fine with horses."},
	{"key": "estate", "title": "One way out", "place": "estate",
		"story": "Four hundred families, one exit, and a busy road in front of it."},
	{"chapter": "Old streets", "key": "junction", "title": "The crossroads", "place": "junction",
		"story": "Every morning this old town jams at its one crossing. The houses stand close."},
	{"key": "square", "title": "Cathedral square", "place": "oldtown",
		"story": "Four streets, four corners, and a cathedral that nobody will move. What if everyone drove round it the same way?"},
	{"key": "school", "title": "The school run", "place": "estate",
		"story": "Parents drop the children, turn around and go back the way they came."},
	{"key": "greenwave", "title": "Green for whom?", "place": "junction", "new": "signs",
		"story": "The lights give everybody the same time. The harbour street has four times as many cars."},
	{"key": "noleft", "title": "Everyone turns left", "place": "junction",
		"story": "One driver waits to turn left, and twenty wait behind."},
	{"key": "oldtown", "title": "Narrow streets", "place": "oldtown",
		"story": "Nothing can get wider here. But two narrow streets can share the work if each goes only one way."},
	{"key": "container", "title": "Two gates, one queue", "place": "industry",
		"story": "The lorries go in through one gate and out through the other, and meet themselves halfway."},
	{"key": "alleys", "title": "The alleys", "place": "oldtown",
		"story": "A web of alleys without a single sign. There is no room for a new road, only for new rules."},
	{"key": "priority", "title": "Who goes first?", "place": "oldtown",
		"story": "A wide, sleepy road has right of way over the street that everybody uses."},
	{"chapter": "Round and round", "key": "fiveways", "title": "Star square", "place": "fiveways", "new": "roundabout",
		"story": "Five streets meet, and each waits for the four others."},
	{"key": "ribbon", "title": "Ribbon town", "place": "desert",
		"story": "One endless road, ten little side roads, and everybody turns off somewhere."},
	{"key": "doubles", "title": "Double trouble", "place": "fiveways",
		"story": "Two crossings with lights stand so close that each fills the other."},
	{"key": "wrongway", "title": "Wrong way round", "place": "oldtown",
		"story": "Both one-way streets lead east. Whoever wants to go west has to take the back lane."},
	{"key": "skilift", "title": "First snow", "place": "snow",
		"story": "The whole town wants to go up to the lifts, and there is one place to turn off."},
	{"key": "oasis", "title": "The oasis", "place": "desert",
		"story": "Five desert tracks end at one well, and each driver goes once around the palm trees."},
	{"key": "hospital", "title": "Quiet, please", "place": "estate",
		"story": "The hospital stands in the middle of the only through road. Every car passes under its windows."},
	{"chapter": "Water", "key": "causeway", "title": "The harbour dam", "place": "coast", "new": "bridge",
		"story": "Lorries from the harbour and bathers for the beach share one dam."},
	{"key": "ferry", "title": "The ferry has retired", "place": "river",
		"story": "The ferry is gone, and the whole town drives round by the one old bridge. Build a new one, and keep it short: a bridge costs three times as much as a road."},
	{"key": "island", "title": "An island for two", "place": "river", "new": "tunnel",
		"story": "The island lives from its visitors, and at nine they all want to cross at the same time."},
	{"key": "canal", "title": "Behind the canal", "place": "river",
		"story": "A dead straight canal with three small bridges, and all traffic picks the middle one."},
	{"key": "oldnew", "title": "Bridge for sale", "place": "river",
		"story": "Two bridges, but the big one is a one-way street in the wrong direction every morning."},
	{"key": "frozen", "title": "The frozen lake", "place": "snow",
		"story": "The road around the lake is the only one. In winter nobody dares to cross the ice."},
	{"key": "locks", "title": "Two rivers", "place": "river",
		"story": "The town sits between two rivers. Each has one bridge, and they are at opposite ends."},
	{"key": "river", "title": "The old bridge", "place": "river",
		"story": "Half the town lives on one bank and works on the other. There is one bridge."},
	{"chapter": "Business", "key": "shift", "title": "Change of shift", "place": "industry",
		"story": "The early shift goes home, the late shift arrives, and both want the same gate."},
	{"key": "stadium", "title": "Final whistle", "place": "mall",
		"story": "The match is over. Everyone leaves at once, by the same narrow street."},
	{"key": "mall", "title": "Saturday at the mall", "place": "mall",
		"story": "One car park, one gate, and the sale has just begun."},
	{"key": "airport", "title": "Final call", "place": "airport",
		"story": "Runways on both sides, one road in the middle, and the plane leaves in twenty minutes."},
	{"key": "rails", "title": "Behind the tracks", "place": "industry",
		"story": "Warehouses block every short cut. The old tunnel under the yard has been closed for years."},
	{"key": "border", "title": "The border", "place": "desert",
		"story": "Four lanes arrive at a border post with one. Everybody waits, and the side roads wait longest."},
	{"chapter": "Four seasons", "key": "leaves", "title": "Wet leaves", "place": "autumn",
		"story": "Two winding roads cross in the forest. The trees may stay, but the crossing must go."},
	{"key": "shortcut", "title": "The clever short cut", "place": "autumn",
		"story": "A lane behind the vineyard brings everybody to the same two narrow ends. The farmer wants it closed, but then where would they all go?"},
	{"key": "harvest", "title": "Harvest home", "place": "autumn",
		"story": "Tractors, trailers and the wine festival. Three farms share one lane to the barns."},
	{"key": "promenade", "title": "The promenade", "place": "coast",
		"story": "Sea on one side, hotels on the other, and a single road between them for everyone."},
	{"key": "pass", "title": "The mountain pass", "place": "snow",
		"story": "The road crawls up, over and down again. A tunnel would be shorter, but it is not cheap."},
	{"key": "citadel", "title": "Inside the walls", "place": "oldtown",
		"story": "Four gates in a wall that has stood for eight hundred years. All roads lead through the middle."},
	{"chapter": "Fast roads", "key": "lanedrop", "title": "Two into one", "place": "motorway",
		"story": "Two lanes become one, just before two villages want to get on."},
	{"key": "slip", "title": "Exit 12", "place": "motorway",
		"story": "The motorway flows, but the road at the end of the exit does not, and the queue grows back."},
	{"key": "dumbbell", "title": "Under the flyover", "place": "motorway",
		"story": "Two crossings under one flyover, and the short street between them carries everybody."},
	{"key": "beltway", "title": "The broken ring", "place": "motorway",
		"story": "Somebody planned a ring road and ran out of money at two thirds."},
	{"key": "weave", "title": "Left or right?", "place": "motorway",
		"story": "Two fast roads join and part again after two hundred metres. Everybody has to change sides."},
	{"key": "toofar", "title": "The next exit is far", "place": "motorway",
		"story": "The motorway cuts the town in two. There is one bridge over it, and it is narrow."},
	{"key": "clover", "title": "Half a clover leaf", "place": "motorway",
		"story": "Two fast roads cross on two levels, and a single ramp joins them. Whoever wants to turn has to take it."},
	{"chapter": "The big city", "key": "neon", "title": "Neon street", "place": "night",
		"story": "Bars on both sides, taxis in both directions, and no room for another street."},
	{"key": "boulevard", "title": "The grand boulevard", "place": "centre",
		"story": "Four lanes, five traffic lights, and red at every single one."},
	{"key": "nightshift", "title": "Night at the docks", "place": "night",
		"story": "The container cranes never sleep. Neither do the drivers in the queue below them."},
	{"key": "downtown", "title": "Downtown", "place": "centre",
		"story": "Sixteen crossings, and all sixteen are full. In other big cities every second street goes one way, the next one the other way, and the outer ones go round anticlockwise."},
	{"key": "riverside", "title": "Both banks", "place": "centre",
		"story": "A city on two banks: three bridges, one of them closed, and offices everywhere."},
	{"key": "games", "title": "Opening ceremony", "place": "centre",
		"story": "Tonight the whole world is watching, and the whole world is stuck in front of the arena."},
	{"key": "capital", "title": "The capital", "place": "centre",
		"story": "Two rings, eight avenues, one government quarter, and every minister is late."},
]
const FREE: Array[Dictionary] = [
	{"chapter": "Free play", "key": "town", "title": "Small town", "place": "town"},
	{"key": "city", "title": "Busy city", "place": "city"},
]
# What the player reads in the first level that has a tool.
const TOOLS := {
	"one-way": "one-way roads. Touch a road and choose an arrow: then all its lanes lead that way.",
	"roundabout": "roundabouts. Touch a junction to build one. Nobody waits for a green light, but it needs space.",
	"signs": "signs. Touch a junction to give one road a longer green, let it go first, or forbid left turns.",
	"bridge": "bridges. They cross water and roads, and cost three times as much.",
	"tunnel": "tunnels. They pass under everything, and cost five times as much.",
}
const AHEAD := 3 # unsolved levels that are open at a time


static func find(key: String) -> Dictionary:
	for level in ALL + FREE:
		if level.key == key:
			return level
	return {}


# The name of its chapter, and the levels in that.
static func chapter(key: String) -> Dictionary:
	var out := {}
	for level in ALL:
		if level.has("chapter"):
			if out.get("levels", []).has(key):
				break
			out = {"name": level.chapter, "levels": []}
		out.levels.append(level.key)
	return out


# The level after this one, or an empty string.
static func after(key: String) -> String:
	for i in ALL.size() - 1:
		if ALL[i].key == key:
			return ALL[i + 1].key
	return ""
