extends Node2D
# What moves on the map without being traffic: boats on the water, birds and balloons above everything.
# There are two of these, one below the roads and one above. They only decorate.

const Scenery := preload("res://scenery.gd")
const SAILS: Array[Color] = [Color("fbfbf5"), Color("ed6a5a"), Color("ffc531"), Color("5aa9c4")]
const KNOT := 3.0 # metres a second

var high := false
var area := Rect2()
var boats: Array[Dictionary] = [] # at, to, color
var lakes: Array[PackedVector2Array] = [] # where a boat may be
var flock := {} # at, way, birds
var next_flock := 6.0 # seconds
var balloon := {} # at, way, color
var now := 0.0
var random := RandomNumberGenerator.new()


func _init(above: bool) -> void:
	high = above


# For another map.
func settle(bounds: Rect2, waters: Array) -> void:
	area = bounds
	boats.clear()
	lakes.clear()
	flock = {}
	random.seed = 11
	balloon = {"at": bounds.position + bounds.size * Vector2(0.2, 0.75), "way": Vector2(2.2, -0.9), "color": SAILS[1 + random.randi() % 3]}
	for water: PackedVector2Array in waters:
		for lake in Geometry2D.offset_polygon(water, -11.0):
			lakes.append(lake)
			var box := Rect2(lake[0], Vector2.ZERO)
			for p in lake:
				box = box.expand(p)
			for i in mini(maxi(1, int(box.get_area() / 9000.0)), 7 - boats.size()):
				var at := somewhere(lake, box)
				if at != Vector2.INF:
					boats.append({"lake": lake, "box": box, "at": at, "to": at, "ahead": Vector2.RIGHT, "color": SAILS[random.randi() % 4]})
	queue_redraw()


func somewhere(lake: PackedVector2Array, box: Rect2) -> Vector2:
	for i in 12:
		var at := box.position + box.size * Vector2(random.randf(), random.randf())
		if area.has_point(at) and Geometry2D.is_point_in_polygon(at, lake):
			return at
	return Vector2.INF


func live(delta: float) -> void:
	if not visible:
		return
	now += delta
	if high:
		fly(delta)
	else:
		sail(delta)
	queue_redraw()


func sail(delta: float) -> void:
	for boat in boats:
		if boat.at.distance_to(boat.to) < 4.0:
			var to := somewhere(boat.lake, boat.box)
			# Only straight over the water.
			if to != Vector2.INF and Geometry2D.intersect_polyline_with_polygon([boat.at, to], boat.lake).size() == 1 \
					and Geometry2D.clip_polyline_with_polygon([boat.at, to], boat.lake).is_empty():
				boat.to = to
			continue
		boat.ahead = (boat.ahead as Vector2).slerp((boat.to - boat.at).normalized(), 1.0 - exp(-0.8 * delta)).normalized()
		boat.at = (boat.at as Vector2).move_toward(boat.to, KNOT * delta)


func fly(delta: float) -> void:
	balloon.at += balloon.way * delta
	if not area.grow(120).has_point(balloon.at):
		balloon.at = Vector2(area.position.x - 60, area.position.y + area.size.y * random.randf_range(0.3, 1.0))
	next_flock -= delta
	if next_flock < 0.0 and not flock:
		var way := Vector2.from_angle(random.randf_range(0, TAU))
		var birds := PackedVector2Array()
		for i in random.randi_range(3, 7): # a wedge
			birds.append(Vector2(-3.4 * ceili(i / 2.0), 3.2 * ceili(i / 2.0) * (1 if i % 2 else -1)) + Vector2(random.randf(), random.randf()))
		var middle := area.position + area.size * Vector2(random.randf_range(0.3, 0.7), random.randf_range(0.3, 0.7))
		flock = {"at": middle - way * area.size.length() * 0.6, "way": way, "birds": birds}
	if flock:
		flock.at += flock.way * 17.0 * delta
		if (flock.at - area.get_center()).dot(flock.way) > area.size.length() * 0.6:
			flock = {}
			next_flock = random.randf_range(8.0, 25.0)


func _draw() -> void:
	if not high:
		for boat in boats:
			draw_boat(boat)
		return
	if flock:
		for shadow: bool in [true, false]:
			for i in (flock.birds as PackedVector2Array).size():
				var bird: Vector2 = flock.at + flock.birds[i].rotated(flock.way.angle())
				draw_bird(bird + (Scenery.SUN * 22.0 if shadow else Vector2.ZERO), flock.way, now * 9.0 + i * 1.3, shadow)
	if balloon:
		draw_balloon()


func draw_boat(boat: Dictionary) -> void:
	var ahead: Vector2 = boat.ahead
	var turn := Transform2D(ahead.angle() + 0.05 * sin(now * 1.3 + boat.box.size.x), boat.at)
	for wake: float in [1.0, -1.0]:
		draw_colored_polygon(turn * PackedVector2Array([Vector2(1, 0.8 * wake), Vector2(-11, 3.4 * wake), Vector2(-9, 1.4 * wake)]), Color(1, 1, 1, 0.35))
	var hull := PackedVector2Array([Vector2(4.6, 0), Vector2(2.2, 1.6), Vector2(-3.2, 1.5), Vector2(-3.6, 0), Vector2(-3.2, -1.5), Vector2(2.2, -1.6)])
	draw_colored_polygon(Transform2D(0.0, Vector2(1.0, 1.4)) * (turn * hull), Color(0.05, 0.2, 0.3, 0.3))
	draw_colored_polygon(turn * hull, Color("fffaf0"))
	draw_colored_polygon(turn * (Transform2D(0.0, Vector2(0.7, 0.68), 0.0, Vector2.ZERO) * hull), Color("b9814f"))
	draw_colored_polygon(turn * PackedVector2Array([Vector2(2.6, 0), Vector2(-0.6, 2.4), Vector2(-3.0, 2.2), Vector2(-0.4, 0.2)]), boat.color)


func draw_bird(at: Vector2, way: Vector2, beat: float, shadow: bool) -> void:
	var open := 1.55 + 0.55 * sin(beat)
	var turn := Transform2D(way.angle(), at)
	var color := Color(0.1, 0.2, 0.24, 0.16) if shadow else Color("fdfdfa")
	draw_colored_polygon(turn * PackedVector2Array([Vector2(1.5, 0), Vector2(0.1, 0.34), Vector2(-1.3, 0), Vector2(0.1, -0.34)]), color)
	for side: float in [1.0, -1.0]:
		draw_colored_polygon(turn * PackedVector2Array([Vector2(0.7, 0.1 * side), Vector2(-0.5, open * side), Vector2(-0.4, 0.1 * side)]), color if shadow else color.darkened(0.06 if side > 0 else 0.0))


func draw_balloon() -> void:
	var at: Vector2 = balloon.at
	var r := 9.0
	draw_circle(at + Scenery.SUN * 46.0, r * 0.9, Color(0.1, 0.2, 0.24, 0.14), true, -1.0, true)
	draw_rect(Rect2(at + Vector2(-1.6, r * 0.9), Vector2(3.2, 2.8)), Color("a3703f"))
	draw_circle(at, r, balloon.color, true, -1.0, true)
	for stripe: Array in [[0.62, Color("fffaf0")], [0.3, balloon.color]]:
		var shape := PackedVector2Array()
		for i in 25:
			var a := i * TAU / 24.0
			shape.append(at + Vector2(cos(a) * r * stripe[0], sin(a) * r))
		draw_colored_polygon(shape, stripe[1])
	draw_circle(at + Vector2(-3.2, -3.6), 2.0, Color(1, 1, 1, 0.35), true, -1.0, true)
