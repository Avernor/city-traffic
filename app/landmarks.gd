extends RefCounted
# The building each level is remembered by. It takes the place of the houses on one block of the map, so that it is in
# the way of new roads just as they were. Everything is drawn with the walls, roofs and shadows of scenery.gd.

const Scenery := preload("res://scenery.gd")
const ROUND := 14 # corners of what is round
const STONE := Color("d9cdb4")
const CREAM := Color("f6efe0")
const TILES := Color("c9544a")
const RED := Color("e0483e")
const GREY := Color("8b939c")
const LAWN := Color("9ed173")
const LAKE := Color("5bb8dc")
const GOLD := Color("f3c94d")
# For each level: what stands there, and a place on or near its block. "mountains" takes every block up to that far
# from the middle.
const ALL := {
	"village": ["church", Vector2(-60, -230)],
	"redlights": ["windmill", Vector2(300, 90)],
	"sideroad": ["windmill", Vector2(237, 232)],
	"stagger": ["church", Vector2(60, -60)],
	"funnel": ["church", Vector2(-130, -210)],
	"ladder": ["barn", Vector2(0, 0)],
	"hamlet": ["oak", Vector2(129, 178)],
	"estate": ["playground", Vector2(0, -70)],
	"junction": ["townhall", Vector2(-48, 67)],
	"greenwave": ["church", Vector2(0, -150)],
	"noleft": ["townhall", Vector2(0, 0)],
	"square": ["cathedral", Vector2(0, 0)],
	"wrongway": ["church", Vector2(0, -160)],
	"fiveways": ["fountain", Vector2(0, 150)],
	"doubles": ["church", Vector2(-100, -100)],
	"school": ["school", Vector2(107, -20)],
	"oasis": ["oasis", Vector2(210, 97)],
	"hospital": ["hospital", Vector2(0, 70)],
	"skilift": ["lift", Vector2(-375, 115)],
	"causeway": ["lighthouse", Vector2(90, -121)],
	"ferry": ["church", Vector2(-45, 285)],
	"island": ["castle", Vector2(30, 116)],
	"canal": ["windmill", Vector2(0, 250)],
	"oldnew": ["townhall", Vector2(150, 0)],
	"locks": ["castle", Vector2(200, 100)],
	"river": ["church", Vector2(-270, -110)],
	"shift": ["factory", Vector2(-60, 0)],
	"stadium": ["stadium", Vector2(-90, 0)],
	"container": ["crane", Vector2(125, 51)],
	"rails": ["crane", Vector2(0, 0)],
	"border": ["border", Vector2(0, 36)],
	"harvest": ["barn", Vector2(-354, 145)],
	"promenade": ["carousel", Vector2(30, -84)],
	"pass": ["mountains", Vector2(230, 0)],
	"lanedrop": ["petrol", Vector2(100, -60)],
	"slip": ["petrol", Vector2(114, -297)],
	"dumbbell": ["petrol", Vector2(0, 150)],
	"beltway": ["stadium", Vector2(0, 0)],
	"weave": ["windmill", Vector2(0, 100)],
	"toofar": ["church", Vector2(100, 150)],
	"nightshift": ["crane", Vector2(-40, 59)],
	"priority": ["townhall", Vector2(0, -200)],
	"oldtown": ["church", Vector2(-100, 250)],
	"alleys": ["fountain", Vector2(-340, 150)],
	"ribbon": ["petrol", Vector2(0, 58)],
	"frozen": ["church", Vector2(-370, 120)],
	"leaves": ["church", Vector2(200, 10)],
	"shortcut": ["windmill", Vector2(-255, 210)],
	"citadel": ["castle", Vector2(-300, 100)],
	"clover": ["petrol", Vector2(-540, 310)],
	"neon": ["carousel", Vector2(110, 190)],
	"boulevard": ["arch", Vector2(110, 140)],
	"downtown": ["skyscraper", Vector2(0, 0)],
	"riverside": ["cathedral", Vector2(-520, 290)],
	"games": ["stadium", Vector2(-520, 100)],
	"capital": ["palace", Vector2(0, 0)]}

var town: Scenery
var turning := PackedVector2Array() # the part that turns: corners, relative to `axle`
var turning_heights := PackedVector2Array()
var turning_colors := PackedColorArray()
var axle := Vector2.ZERO


func _init(on: Scenery) -> void:
	town = on


# The blocks of a level that a landmark takes.
static func sites(level: String, blocks: Array[Rect2]) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not ALL.has(level) or blocks.is_empty():
		return out
	var near: Vector2 = ALL[level][1]
	if ALL[level][0] == "mountains":
		out.assign(blocks.filter(func(b: Rect2) -> bool: return b.get_center().length() < near.x))
		return out
	var best := blocks[0]
	for b in blocks:
		if b.get_center().distance_to(near) < best.get_center().distance_to(near):
			best = b
	return [best]


func build(level: String, block: Rect2) -> void:
	var at := block.get_center()
	var first := [town.points.size(), town.ground_marks.size(), town.shadows.size(), town.places.size()]
	call(ALL[level][0], block.grow(-5.0), at)
	# Smaller where the block is small: a road may pass right beside it.
	var fit := 1.0
	for p in outline(first):
		var away := (p - at).abs()
		fit = minf(fit, minf(block.size.x / 2.0 / maxf(away.x, 0.1), block.size.y / 2.0 / maxf(away.y, 0.1)))
	if fit < 1.0:
		var smaller := Transform2D(0.0, Vector2(fit, fit), 0.0, at - at * fit)
		for i in range(first[0], town.points.size()):
			town.points[i] = smaller * town.points[i]
			town.heights[i].x *= fit
		for i in range(first[1], town.ground_marks.size()):
			town.ground_marks[i][0] = smaller * (town.ground_marks[i][0] as PackedVector2Array)
		for i in range(first[2], town.shadows.size()):
			town.shadows[i] = smaller * town.shadows[i]
		for i in range(first[3], town.places.size()):
			town.places[i] = smaller * town.places[i]
			town.sizes[i] *= fit
		for i in turning.size():
			turning[i] *= fit
			turning_heights[i].x *= fit
		axle = smaller * axle
	for i in range(town.places.size() - 1, first[3] - 1, -1):
		if on_roof(town.places[i], first[0]):
			town.places.remove_at(i)
			town.sizes.remove_at(i)


# Everything that was drawn since `first`, except shadows. What turns: its whole circle.
func outline(first: Array) -> PackedVector2Array:
	var out := town.points.slice(first[0]) + town.places.slice(first[3])
	for i in range(first[1], town.ground_marks.size()):
		out.append_array(town.ground_marks[i][0])
	if turning:
		var reach := swing()
		out.append_array([axle - Vector2(reach, reach), axle + Vector2(reach, reach)])
	return out


func swing() -> float:
	return Array(turning).reduce(func(most: float, p: Vector2) -> float: return maxf(most, p.length()), 0.0)


func on_roof(at: Vector2, first: int) -> bool:
	if turning and at.distance_to(axle) < swing() + 2.0:
		return true
	for i in range(first, town.points.size(), 3):
		if Geometry2D.point_is_inside_triangle(at, town.points[i], town.points[i + 1], town.points[i + 2]):
			return true
	return false


# ---------------------------------------------------------------- Shapes

static func circle(at: Vector2, r: Vector2, count := ROUND) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in count:
		out.append(at + Vector2.from_angle(TAU * i / count) * r)
	return out


# How bright a wall is that looks this way: the sun is in the north-west.
static func bright(way: Vector2) -> float:
	return 0.86 + 0.14 * way.normalized().dot(-Scenery.SUN.normalized())


# A ring of walls or slopes from one outline up to another. `other`: the colour of every second piece.
func skirt(low: PackedVector2Array, h0: float, high: PackedVector2Array, h1: float, color: Color, other := color) -> void:
	var middle := Vector2.ZERO
	for p in low:
		middle += p / low.size()
	for i in low.size():
		var j := (i + 1) % low.size()
		var tone := color if i % 2 == 0 else other
		town.face([low[i], low[j], high[j], high[i]], [h0, h0, h1, h1], tone * bright((low[i] + low[j]) / 2.0 - middle), [-1.0, -1.0, -1.0, -1.0])


func top(outline: PackedVector2Array, h: float, color: Color) -> void:
	for i in range(1, outline.size() - 1, 2):
		var last := outline[mini(i + 2, outline.size() - 1)]
		town.face([outline[0], outline[i], outline[i + 1], last], [h, h, h, h], color, [-1.0, -1.0, -1.0, -1.0])


func shadow(outline: PackedVector2Array, h: float) -> void:
	var corners: Array[Vector2] = []
	corners.assign(Array(outline))
	town.shadows.append(Geometry2D.convex_hull(town.shade(corners, h)))


func drum(at: Vector2, r: float, h0: float, h1: float, wall: Color, roof: Color, narrower := 1.0) -> void:
	var low := circle(at, Vector2(r, r))
	var high := circle(at, Vector2(r, r) * narrower)
	if h0 == 0.0:
		shadow(low, h1)
	skirt(low, h0, high, h1, wall)
	top(high, h1, roof)


func cone(at: Vector2, r: float, h0: float, h1: float, color: Color, other := color) -> void:
	var tip := PackedVector2Array()
	tip.resize(ROUND)
	tip.fill(at)
	skirt(circle(at, Vector2(r, r)), h0, tip, h1, color, other)


func pyramid(r: Rect2, h0: float, h1: float, color: Color) -> void:
	var tip := PackedVector2Array()
	tip.resize(4)
	tip.fill(r.get_center())
	skirt(PackedVector2Array(Scenery.corners(r)), h0, tip, h1, color)


# A long roof with its ridge along the longer side, on walls.
func hall(r: Rect2, h: float, ridge: float, wall: Color, roof: Color) -> void:
	town.walls(r, h, wall)
	shadow(PackedVector2Array(Scenery.corners(r)), ridge)
	var c := Scenery.corners(r.grow(0.8))
	if r.size.x < r.size.y: # turned, so that the ridge goes from c[0]c[3] to c[1]c[2]
		c = [c[1], c[2], c[3], c[0]]
	var a := (c[0] + c[3]) / 2.0
	var b := (c[1] + c[2]) / 2.0
	var down := c[0].distance_to(c[3]) / 2.0
	town.face([c[0], c[1], b, a], [h, h, ridge, ridge], roof * bright(c[0] - c[3]), [down, down, 0.0, 0.0])
	town.face([c[3], c[2], b, a], [h, h, ridge, ridge], roof * bright(c[3] - c[0]), [down, down, 0.0, 0.0])


func spire(at: Vector2, wide: float, h: float, tip: float, wall: Color, roof: Color) -> void:
	var r := Rect2(at - Vector2(wide, wide) / 2.0, Vector2(wide, wide))
	town.walls(r, h, wall)
	shadow(PackedVector2Array(Scenery.corners(r)), tip)
	pyramid(r.grow(0.8), h, tip, roof)


func flat(outline: PackedVector2Array, color: Color) -> void:
	town.ground_marks.append([outline, color])


func trees_around(at: Vector2, r: Vector2, count: int, size: float) -> void:
	for p in circle(at, r, count):
		town.tree(p, size * town.random.randf_range(0.85, 1.15))


# A blade or a piece of cloth that turns. The corners are relative to the axle.
func turn(corners: Array[Vector2], h: float, color: Color) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		turning.append(corners[i])
		turning_heights.append(Vector2(h, -1.0))
		turning_colors.append(color)


# A part of the block, in shares of it.
static func part(r: Rect2, x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(r.position + r.size * Vector2(x, y), r.size * Vector2(w, h))


# The part of a block with these sides at most, around its middle.
static func inside(r: Rect2, wide: float, deep: float) -> Rect2:
	var size := r.size.min(Vector2(wide, deep) if r.size.x >= r.size.y else Vector2(deep, wide))
	return Rect2(r.get_center() - size / 2.0, size)


# ---------------------------------------------------------------- Landmarks

func church(r: Rect2, at: Vector2) -> void:
	flat(Scenery.rounded(r, 8.0), town.look_of.yard)
	var nave := inside(r, 46.0, 17.0)
	var along := Vector2(1, 0) if nave.size.x > nave.size.y else Vector2(0, 1)
	hall(nave, 9.0, 15.0, CREAM, TILES)
	spire(at - along * (nave.size.length() / 2.0 - 3.0), 11.0, 18.0, 31.0, CREAM, Color("5b7f8f"))
	for p in Scenery.corners(r.grow(-5.0)):
		town.tree(p, 4.0)


func cathedral(r: Rect2, at: Vector2) -> void:
	flat(Scenery.rounded(r, 10.0), Color("e9dfc8"))
	for i in 6: # a pattern on the square
		flat(circle(at + Vector2(0, r.size.y * 0.36), Vector2(20, 9) * (1.0 - i / 6.0), 24), Color("d8c9a8") if i % 2 == 0 else Color("efe7d4"))
	var roof := Color("5f8f88")
	hall(Rect2(at + Vector2(-17, -62), Vector2(34, 96)), 15.0, 25.0, STONE, roof)
	hall(Rect2(at + Vector2(-44, -34), Vector2(88, 25)), 15.0, 24.0, STONE, roof)
	drum(at + Vector2(0, -21), 13.0, 22.0, 27.0, CREAM, roof)
	cone(at + Vector2(0, -21), 14.0, 27.0, 37.0, Color("6fa39b"))
	for side: float in [-1.0, 1.0]:
		spire(at + Vector2(side * 16, 36), 15.0, 25.0, 40.0, STONE, roof)
		for i in 5:
			town.tree(at + Vector2(side * (r.size.x / 2.0 - 7.0), -60 + i * 28), 5.0)


func townhall(r: Rect2, at: Vector2) -> void:
	flat(Scenery.rounded(r, 8.0), Color("e9dfc8"))
	var house := inside(r, 62.0, 28.0)
	hall(house, 12.0, 20.0, CREAM, TILES)
	spire(at, 12.0, 25.0, 34.0, STONE, Color("5b7f8f"))
	trees_around(at, r.size / 2.0 - Vector2(5, 5), 8, 4.5)


func oak(r: Rect2, at: Vector2) -> void:
	flat(Scenery.rounded(r, 10.0), town.look_of.yard)
	flat(circle(at, Vector2(18, 18), 24), Color("e2cf9f"))
	for i in 8:
		var way := Vector2.from_angle(TAU * i / 8.0)
		flat(circle(at + way * 15.0, Vector2(1.6, 1.6), 8), Color("a5713f"))
	town.tree(at, 19.0)
	trees_around(at, r.size / 2.0 - Vector2(3, 3), 6, 2.6)


func windmill(r: Rect2, at: Vector2) -> void:
	for i in 5: # flower beds
		flat(Scenery.rounded(part(r, 0.02, 0.04 + i * 0.2, 0.96, 0.11), 1.0), [RED, GOLD, Color("f08fb0"), CREAM, Color("a678c8")][i])
	flat(circle(at, Vector2(15, 15), 20), LAWN)
	drum(at, 9.0, 0.0, 16.0, CREAM, STONE, 0.66)
	cone(at, 7.0, 16.0, 22.0, Color("8a5a44"))
	axle = at
	for i in 4:
		var way := Vector2.from_angle(TAU * i / 4.0)
		var side := way.orthogonal()
		turn([way * 2.0 - side * 0.5, way * 21.0 - side * 0.5, way * 21.0 + side * 0.5, way * 2.0 + side * 0.5], 24.0, Color("6b4a3a"))
		turn([way * 6.0 + side * 0.5, way * 21.0 + side * 0.5, way * 21.0 + side * 4.6, way * 6.0 + side * 4.6], 24.0, Color("fffaf0"))


func barn(r: Rect2, at: Vector2) -> void:
	flat(Scenery.rounded(r, 6.0), Color("dcc58d"))
	hall(inside(part(r, 0.0, 0.0, 0.7, 0.62), 44.0, 26.0), 10.0, 18.0, Color("b8473c"), Color("7d5a4a"))
	var silo := part(r, 0.84, 0.25, 0, 0).position
	drum(silo, 6.0, 0.0, 17.0, Color("d5dade"), GREY)
	cone(silo, 6.4, 17.0, 21.0, RED)
	for i in 9: # hay
		drum(at + Vector2(-r.size.x * 0.38 + (i % 5) * 8.0, r.size.y * 0.26 + floorf(i / 5.0) * 8.0), 3.0, 0.0, 3.0, Color("e6c358"), Color("f4dc82"))


func playground(r: Rect2, at: Vector2) -> void:
	flat(Scenery.rounded(r, 12.0), town.look_of.yard)
	var pond := at + Vector2(-r.size.x * 0.24, r.size.y * 0.12)
	flat(circle(pond, Vector2(19, 13), 20), Color("ece2c8"))
	flat(circle(pond, Vector2(17, 11), 20), LAKE)
	var sand := Rect2(at + Vector2(6, -22), Vector2(36, 28))
	flat(Scenery.rounded(sand, 7.0), Color("f1dd9f"))
	spire(sand.position + Vector2(9, 9), 7.0, 6.0, 10.0, Color("4aa3df"), RED)
	town.lid(Rect2(sand.position + Vector2(13, 7), Vector2(13, 4)), 3.0, GOLD) # a slide
	town.lid(Rect2(sand.position + Vector2(6, 19), Vector2(22, 1.4)), 4.0, RED) # swings
	flat(circle(at + Vector2(20, 26), Vector2(8, 8), 20), Color("f08fb0"))
	flat(circle(at + Vector2(20, 26), Vector2(5, 5), 20), CREAM)
	trees_around(at, r.size / 2.0 - Vector2(5, 5), 13, 4.8)


func fountain(r: Rect2, at: Vector2) -> void:
	flat(Scenery.rounded(r, 10.0), town.look_of.yard)
	for wide in 4:
		var way := Vector2.from_angle(PI / 4.0 + PI / 2.0 * wide)
		flat(PackedVector2Array([at + way.orthogonal() * 3.0, at + way * r.size.length() * 0.42 + way.orthogonal() * 3.0, at + way * r.size.length() * 0.42 - way.orthogonal() * 3.0, at - way.orthogonal() * 3.0]), Color("ece2c8"))
	flat(circle(at, Vector2(24, 24), 28), Color("ece2c8"))
	drum(at, 15.0, 0.0, 2.5, STONE, STONE)
	top(circle(at, Vector2(13, 13)), 2.6, LAKE)
	drum(at, 6.0, 2.6, 7.0, STONE, Color("a5dcf0"), 1.1)
	drum(at, 2.4, 7.0, 11.0, STONE, Color("e6f7fc"))
	trees_around(at, r.size / 2.0 - Vector2(6, 6), 12, 4.5)


func school(r: Rect2, at: Vector2) -> void:
	flat(Scenery.rounded(r, 6.0), Color("d9b28c"))
	town.slab(part(r, 0.03, 0.05, 0.94, 0.26), 9.0, Color("f0b65a"), Color("d9774f"))
	town.slab(part(r, 0.03, 0.31, 0.22, 0.55), 9.0, Color("f0b65a"), Color("d9774f"))
	var yard := part(r, 0.32, 0.42, 0.62, 0.5)
	flat(Scenery.rounded(yard, minf(yard.size.x, yard.size.y) / 2.0), Color("c8553d")) # a running track
	flat(Scenery.rounded(yard.grow(-4.5), minf(yard.size.x, yard.size.y) / 2.0), Color("85c466"))
	flat(circle(yard.get_center(), Vector2(4, 4), 18), CREAM)
	flat(circle(yard.get_center(), Vector2(3.3, 3.3), 18), Color("85c466"))


func hospital(r: Rect2, at: Vector2) -> void:
	flat(Scenery.rounded(r, 8.0), Color("cfd6d8"))
	for box: Rect2 in [part(r, 0.04, 0.08, 0.2, 0.84), part(r, 0.42, 0.08, 0.2, 0.84)]:
		town.slab(box, 15.0, Color("eef4f6"), Color("dfe8eb"))
	var link := part(r, 0.24, 0.33, 0.18, 0.34)
	town.slab(link, 11.0, Color("eef4f6"), Color("f7fafa"))
	var middle := link.get_center()
	town.lid(Rect2(middle - Vector2(9, 3), Vector2(18, 6)), 12.5, RED)
	town.lid(Rect2(middle - Vector2(3, 9), Vector2(6, 18)), 12.6, RED)
	var pad := part(r, 0.82, 0.36, 0, 0).position
	flat(circle(pad, Vector2(19, 19), 28), GREY)
	flat(circle(pad, Vector2(17, 17), 28), CREAM)
	flat(circle(pad, Vector2(15.6, 15.6), 28), GREY)
	var hull := circle(pad, Vector2(3.6, 6.5))
	shadow(hull, 5.0)
	skirt(hull, 1.0, circle(pad, Vector2(2.6, 5.0)), 5.0, RED)
	top(circle(pad, Vector2(2.6, 5.0)), 5.0, CREAM)
	town.lid(Rect2(pad + Vector2(-0.7, 5), Vector2(1.4, 10)), 4.0, RED)
	axle = pad
	for i in 2:
		var way := Vector2.from_angle(PI / 2.0 * i)
		var side := way.orthogonal() * 0.5
		turn([way * -11.0 - side, way * 11.0 - side, way * 11.0 + side, way * -11.0 + side], 6.5, Color("49525c"))
	town.park(part(r, 0.68, 0.74, 0.29, 0.2))


func stadium(r: Rect2, at: Vector2) -> void:
	var size := inside(r, 170.0, 104.0).size / 2.0
	flat(Scenery.rounded(r, 8.0), Color("cdd2d2"))
	var outer := circle(at, size, 28)
	var rim := circle(at, size - Vector2(5, 5), 28)
	var inner := circle(at, size * 0.62, 28)
	flat(inner, Color("6fb653"))
	var pitch := Rect2(at - size * 0.42, size * 0.84)
	for i in 7:
		if i % 2 == 0:
			flat(PackedVector2Array(Scenery.corners(part(pitch, 0, i / 7.0, 1, 1 / 7.0))), Color("83c963"))
	flat(PackedVector2Array(Scenery.corners(Rect2(pitch.position.x, at.y - 0.4, pitch.size.x, 0.8))), CREAM)
	flat(circle(at, Vector2(6, 6), 20), CREAM)
	flat(circle(at, Vector2(5.2, 5.2), 20), Color("6fb653"))
	shadow(outer, 15.0)
	skirt(outer, 0.0, outer, 15.0, Color("e8ebec"))
	skirt(rim, 13.0, inner, 1.5, Color("3f7fd0"), Color("5a97e0"))
	skirt(outer, 15.0, rim, 15.0, Color("f7f8f8"))


func oasis(r: Rect2, at: Vector2) -> void:
	flat(circle(at, r.size * 0.44, 24), Color("a9c46a"))
	flat(circle(at, r.size * 0.34, 24), Color("f1e0ae"))
	flat(circle(at, r.size * 0.29, 24), LAKE)
	flat(circle(at - Vector2(3, 3), r.size * 0.18, 24), Color("7fcbe6"))
	trees_around(at, r.size * 0.42, 14, 5.0)
	spire(r.position + Vector2(9, 9), 11.0, 3.0, 11.0, CREAM, Color("e9a94c"))
	spire(r.end - Vector2(9, 9), 11.0, 3.0, 11.0, CREAM, RED)


func lift(r: Rect2, at: Vector2) -> void:
	var from := Vector2(at.x, r.end.y - 12.0)
	var to := Vector2(at.x, r.position.y + 10.0)
	flat(Scenery.rounded(Rect2(at.x - 16, r.position.y, 32, r.size.y), 8.0), Color("fdfefe"))
	hall(Rect2(to - Vector2(13, 8), Vector2(26, 16)), 9.0, 15.0, Color("a5713f"), Color("eef3f7"))
	hall(Rect2(from - Vector2(15, 9), Vector2(30, 18)), 10.0, 17.0, Color("a5713f"), Color("eef3f7"))
	for side: float in [-6.0, 6.0]:
		town.lid(Rect2(at.x + side - 0.3, to.y, 0.6, from.y - to.y), 13.0, Color("49525c"))
	for i in 3:
		var y := lerpf(to.y, from.y, (i + 1) / 4.0)
		town.slab(Rect2(at.x - 1, y - 1, 2, 2), 12.5, GREY)
		town.lid(Rect2(at.x - 7.5, y - 0.7, 15, 1.4), 13.2, GREY)
		for side: float in [-6.0, 6.0]:
			var cabin := Rect2(at.x + side - 2, y + side * 1.4 - 2.5, 4, 5)
			town.walls(cabin, 11.0, RED)
			town.lid(cabin, 11.0, RED.lightened(0.15))
	trees_around(at, r.size / 2.0 - Vector2(3, 3), 12, 4.5)


func castle(r: Rect2, at: Vector2) -> void:
	flat(Scenery.rounded(r, 12.0), town.look_of.yard)
	var yard := inside(r, 66.0, 58.0)
	flat(PackedVector2Array(Scenery.corners(yard)), Color("e2d6b8"))
	var c := Scenery.corners(yard)
	for i in 4:
		var wall := Rect2(c[i], Vector2.ZERO).expand(c[(i + 1) % 4]).grow(2.2)
		town.walls(wall, 9.0, STONE)
		town.lid(wall, 9.0, STONE.lightened(0.15))
		shadow(PackedVector2Array(Scenery.corners(wall)), 9.0)
	town.slab(Rect2(at - Vector2(11, 14), Vector2(22, 22)), 17.0, STONE, STONE.darkened(0.08))
	spire(at + Vector2(7, -10), 9.0, 22.0, 32.0, STONE, Color("4a6fa5"))
	for p in c:
		drum(p, 6.5, 0.0, 14.0, STONE, STONE)
		cone(p, 7.4, 14.0, 24.0, Color("4a6fa5"))
	trees_around(at, r.size / 2.0 - Vector2(3, 3), 10, 3.8)


func lighthouse(r: Rect2, at: Vector2) -> void:
	flat(circle(at, r.size * 0.46, 11), Color("b9b4a6"))
	flat(circle(at, r.size * 0.38, 9), Color("d2ccba"))
	hall(Rect2(at + Vector2(8, -6), Vector2(20, 12)), 6.0, 10.0, CREAM, TILES)
	var wide := 8.0
	for i in 5:
		drum(at, wide, i * 5.0, i * 5.0 + 5.0, RED if i % 2 else CREAM, CREAM, 0.9)
		wide *= 0.9
	drum(at, 6.4, 25.0, 25.6, GREY, GREY)
	drum(at, 3.4, 25.6, 29.0, GOLD, GOLD)
	cone(at, 4.4, 29.0, 33.0, RED)
	trees_around(at, r.size * 0.45, 6, 3.0)


func factory(r: Rect2, at: Vector2) -> void:
	town.works(r)
	for i in 3:
		var foot := at + Vector2(i * 15.0 - 15.0, -4.0)
		for k in 4:
			drum(foot, 4.4 - k * 0.4, k * 6.0, k * 6.0 + 6.0, RED if k % 2 else CREAM, Color("49525c"), 0.92)


func crane(r: Rect2, at: Vector2) -> void:
	town.works(r)
	var wide := r.size.x >= r.size.y
	var reach := (r.size.y if wide else r.size.x) / 2.0 + 3.0
	var beam := Vector2(0, 1) if wide else Vector2(1, 0)
	var across := beam.orthogonal()
	for k: float in [-0.25, 0.25]:
		var foot := at + across * k * maxf(r.size.x, r.size.y)
		for side: float in [-5.0, 5.0]:
			var a := foot + across * side
			var bar := Rect2(a - beam * reach, Vector2.ZERO).expand(a + beam * reach).grow(0.9)
			shadow(PackedVector2Array(Scenery.corners(bar)), 18.0)
			for end: float in [-1.0, 1.0]:
				town.walls(Rect2(a + beam * end * reach - Vector2(1, 1), Vector2(2, 2)), 18.0, GOLD.darkened(0.2))
			town.lid(bar, 18.0, GOLD)
		var cabin := Rect2(foot - Vector2(6, 6) + beam * reach * k, Vector2(12, 12))
		town.lid(cabin, 19.5, Color("e6853c"))
		town.lid(cabin.grow(-2.5), 21.0, Color("f7f8f8"))


func border(r: Rect2, at: Vector2) -> void:
	flat(PackedVector2Array(Scenery.corners(r)), Color("c2c6c4"))
	for i in 5:
		var gate := part(r, 0.08 + i * 0.19, 0.12, 0.08, 0.76)
		town.slab(Rect2(gate.position, Vector2(gate.size.x, 10)), 6.0, Color("f7f8f8"), Color("4a6fa5"))
		for k in 6:
			flat(PackedVector2Array(Scenery.corners(Rect2(gate.end.x + k * 2.2, gate.position.y + 12.0, 2.2, 1.6))), RED if k % 2 else Color("fbfbf8"))
	town.lid(part(r, 0.03, 0.18, 0.94, 0.26), 11.0, Color("5b7fb5"))
	town.lid(part(r, 0.05, 0.24, 0.90, 0.14), 11.4, Color("86a8d8"))
	shadow(PackedVector2Array(Scenery.corners(part(r, 0.03, 0.18, 0.94, 0.26))), 11.0)
	town.park(part(r, 0.05, 0.62, 0.9, 0.34))


func carousel(r: Rect2, at: Vector2) -> void:
	flat(Scenery.rounded(r, 10.0), Color("f1dfb8"))
	drum(at, 21.0, 0.0, 2.0, Color("b98a5c"), Color("d9b48a"))
	drum(at, 3.0, 2.0, 12.0, GOLD, GOLD)
	shadow(circle(at, Vector2(21, 21)), 12.0)
	axle = at
	for i in 16:
		var a := Vector2.from_angle(TAU * i / 16.0) * 21.0
		var b := Vector2.from_angle(TAU * (i + 1) / 16.0) * 21.0
		for k: int in [0, 1, 2, 0, 2, 3]: # a tent, so its corners are not all at one height
			turning.append([Vector2.ZERO, a, b, Vector2.ZERO][k])
			turning_heights.append(Vector2([20.0, 11.0, 11.0, 20.0][k], -1.0))
			turning_colors.append(RED if i % 2 else Color("fff6e4"))
	var paints: Array[Color] = [Color("4aa3df"), GOLD, Color("f08fb0"), Color("7cc576")]
	for i in 4 if minf(r.size.x, r.size.y) > 65.0 else 0:
		var foot := Scenery.corners(r.grow(-11.0))[i]
		spire(foot, 13.0, 5.0, 11.0, CREAM, paints[i])
	trees_around(at, r.size / 2.0 - Vector2(3, 3), 8, 3.6)


func petrol(r: Rect2, at: Vector2) -> void:
	flat(Scenery.rounded(r, 6.0), Color("b9bfc4"))
	town.slab(part(r, 0.06, 0.06, 0.6, 0.24), 7.0, CREAM, Color("dfe5e8"))
	town.lid(part(r, 0.06, 0.27, 0.6, 0.03), 7.4, RED)
	for i in 3:
		for k in 2:
			town.slab(Rect2(at + Vector2(-18 + i * 18, 4 + k * 12), Vector2(3, 4)), 3.0, GOLD)
	var roof := Rect2(at + Vector2(-27, 0), Vector2(54, 22))
	shadow(PackedVector2Array(Scenery.corners(roof)), 11.0)
	town.lid(roof, 11.0, RED)
	town.lid(roof.grow(-2.0), 11.2, Color("fbfbf8"))
	drum(part(r, 0.85, 0.2, 0, 0).position, 2.0, 0.0, 18.0, GREY, GREY)
	drum(part(r, 0.85, 0.2, 0, 0).position, 6.0, 18.0, 21.0, RED, GOLD)


func mountains(r: Rect2, at: Vector2) -> void:
	var count := 9
	var foot := PackedVector2Array()
	var line := PackedVector2Array()
	var tip := PackedVector2Array()
	var peak := at + Vector2(town.random.randf_range(-6, 6), town.random.randf_range(-6, 6))
	for i in count:
		var way := Vector2.from_angle(TAU * i / count)
		foot.append(at + way * r.size * town.random.randf_range(0.5, 0.62))
		line.append(peak + way * r.size * (town.random.randf_range(0.34, 0.42) if i % 2 else town.random.randf_range(0.14, 0.2)))
		tip.append(peak)
	var h := town.random.randf_range(24.0, 34.0)
	shadow(foot, h * 0.6)
	skirt(foot, 0.0, line, h * 0.55, Color("a3aebb"), Color("8f9bab"))
	skirt(line, h * 0.55, tip, h, Color("ffffff"), Color("eaf1f7"))


func palace(r: Rect2, at: Vector2) -> void:
	flat(Scenery.rounded(r, 10.0), Color("e9dfc8"))
	var roof := Color("5f8f88")
	var wide := r.size.x * 0.8
	hall(Rect2(at.x - wide / 2.0, r.position.y + 14, wide, 26), 15.0, 22.0, CREAM, roof)
	for side: float in [-1.0, 1.0]:
		hall(Rect2(at.x + side * (wide / 2.0 - 12) - 12, r.position.y + 14, 24, r.size.y * 0.5), 15.0, 21.0, CREAM, roof)
		spire(Vector2(at.x + side * (wide / 2.0 - 12), r.position.y + 27), 17.0, 22.0, 33.0, CREAM, roof)
		for k in 2:
			var bed := Rect2(at.x + side * 24 - 15, at.y + 14 + k * 32, 30, 24)
			flat(Scenery.rounded(bed, 4.0), LAWN)
			flat(circle(bed.get_center(), Vector2(8, 6), 18), [RED, GOLD][k])
	drum(Vector2(at.x, r.position.y + 27), 15.0, 15.0, 27.0, CREAM, STONE)
	cone(Vector2(at.x, r.position.y + 27), 15.6, 27.0, 40.0, GOLD, Color("e5b63c"))
	flat(circle(at + Vector2(0, 2), Vector2(11, 11), 24), STONE)
	flat(circle(at + Vector2(0, 2), Vector2(9, 9), 24), LAKE)
	trees_around(at, r.size / 2.0 - Vector2(5, 5), 18, 4.6)


func arch(r: Rect2, at: Vector2) -> void:
	flat(Scenery.rounded(r, 10.0), town.look_of.yard)
	flat(circle(at, Vector2(26, 26), 28), Color("ece2c8"))
	for side: float in [-1.0, 1.0]:
		town.walls(Rect2(at + Vector2(side * 11 - 5, -8), Vector2(10, 16)), 14.0, STONE)
	var crown := Rect2(at - Vector2(17, 9), Vector2(34, 18))
	shadow(PackedVector2Array(Scenery.corners(crown)), 20.0)
	town.slab(crown, 20.0, STONE, CREAM)
	town.lid(Rect2(at - Vector2(5, 3), Vector2(10, 6)), 24.0, GOLD)
	trees_around(at, r.size / 2.0 - Vector2(5, 5), 12, 4.6)


func skyscraper(r: Rect2, at: Vector2) -> void:
	flat(Scenery.rounded(r, 8.0), Color("ddd8ca"))
	var wide := minf(r.size.x, r.size.y) * 0.72
	var h := 0.0
	for i in 4:
		var floor_ := Rect2(at - Vector2(wide, wide) / 2.0, Vector2(wide, wide))
		if i == 0:
			shadow(PackedVector2Array(Scenery.corners(floor_)), 40.0)
		town.walls(floor_, h + 13.0, Color("4f86a8").lightened(i * 0.1)) # from the ground, and the lower roof hides that
		town.lid(floor_, h + 13.0, [Color("8fb9cf"), Color("a9cbdc"), Color("c5dee9"), Color("e2f0f5")][i])
		h += 13.0
		wide *= 0.7
	spire(at, 3.0, h, h + 16.0, GREY, RED)
	trees_around(at, r.size / 2.0 - Vector2(4, 4), 8, 4.0)
