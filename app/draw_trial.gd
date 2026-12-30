extends Control
# Trial B: draw straight roads with one finger, zoom and move with two. With `tries` on, it counts how often
# one stroke joins two roads.

signal closed

const UI := preload("res://ui.gd")
const Roads := preload("res://roads.gd")
const ROUNDS := 10
# Distances in screen units, where 100 is about 11 mm on the reference phone.
const SNAP := 40.0
const SHORTEST := 30.0
const ROAD_WIDTH := 26.0
const ASPHALT := Color(0.42, 0.46, 0.52)
const GOOD := Color(0.35, 0.85, 0.5)
const BAD := Color(0.95, 0.4, 0.35)

var tries: bool
var roads := Roads.new()
var zoom := 1.0
var offset := Vector2.ZERO # screen position of the world origin
var fingers := {} # finger index to screen position
var drawing := false
var start := Vector2.ZERO # world position, already snapped
var finish := {} # result of the last snap
var results: Array[bool] = []
var waiting := false
var title := UI.label()
var bar := HBoxContainer.new()
var undo_button := UI.button("Undo", undo)


func _init(count_tries: bool) -> void:
	tries = count_tries


func _ready() -> void:
	title.position = Vector2(20, 12)
	add_child(title)
	if not tries:
		undo_button.disabled = true
		bar.add_child(undo_button)
	bar.add_child(UI.button("Back", closed.emit))
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(bar)
	if tries:
		next_round.call_deferred()
	else:
		title.text = "One finger draws. Two fingers zoom and move."


func next_round() -> void:
	waiting = false
	roads = Roads.new()
	zoom = 1.0
	offset = Vector2.ZERO
	# The same ten layouts for everyone: a gap in the middle, at a different angle and length each time.
	var random := RandomNumberGenerator.new()
	random.seed = results.size() + 1
	var direction := Vector2.from_angle(random.randf_range(-0.7, 0.7))
	var middle := Vector2(size.x / 2, size.y / 2 + 30)
	var gap := random.randf_range(120, 330)
	for side: float in [-1.0, 1.0]:
		var near := middle + direction * side * gap / 2
		roads.add(near, near + Vector2(side, 0).rotated(random.randf_range(-0.7, 0.7)) * 200, 0)
	title.text = "Join the two roads with one stroke. Try %d of %d, joined %d" % [results.size() + 1, ROUNDS, results.count(true)]
	queue_redraw()


func undo() -> void:
	roads.undo()
	undo_button.disabled = roads.history.is_empty()
	queue_redraw()


func to_world(at: Vector2) -> Vector2:
	return (at - offset) / zoom


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var at: Vector2 = make_input_local(event).position
		if event.pressed:
			if not bar.get_rect().has_point(at):
				press(event.index, at)
		elif fingers.has(event.index):
			release(event.index, event.canceled)
	elif event is InputEventScreenDrag and fingers.has(event.index):
		move(event.index, make_input_local(event).position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		fingers.clear()
		drawing = false
		queue_redraw()


func press(index: int, at: Vector2) -> void:
	fingers[index] = at
	drawing = fingers.size() == 1 and not waiting and not finished()
	if drawing:
		finish = roads.snap(to_world(at), SNAP / zoom)
		start = finish.position
	queue_redraw()


func move(index: int, at: Vector2) -> void:
	if fingers.size() == 2:
		var other: Vector2 = fingers[fingers.keys()[1] if fingers.keys()[0] == index else fingers.keys()[0]]
		var before: Vector2 = fingers[index]
		var held := to_world((before + other) / 2)
		if before.distance_to(other) > 1.0:
			zoom = clampf(zoom * at.distance_to(other) / before.distance_to(other), 0.3, 4.0)
		offset = (at + other) / 2 - held * zoom
	fingers[index] = at
	if drawing:
		finish = roads.snap(to_world(at), SNAP / zoom)
	queue_redraw()


func release(index: int, canceled: bool) -> void:
	fingers.erase(index)
	if drawing and not canceled:
		finish_stroke()
	drawing = false
	queue_redraw()


func finish_stroke() -> void:
	if not long_enough():
		return # a tap, not a try
	var added := roads.add(start, finish.position, SHORTEST / zoom)
	undo_button.disabled = roads.history.is_empty()
	if not tries:
		return
	results.append(added and roads.connected(0, 2))
	waiting = true
	title.text = "Joined" if results.back() else "Not joined"
	await get_tree().create_timer(1.0).timeout
	if finished():
		title.text = "Joined first time: %d of %d. The goal is 8." % [results.count(true), ROUNDS]
		print(title.text)
	else:
		next_round()


func long_enough() -> bool:
	return start.distance_to(finish.position) >= SHORTEST / zoom


func finished() -> bool:
	return tries and results.size() == ROUNDS


func _draw() -> void:
	draw_set_transform(offset, 0, Vector2(zoom, zoom))
	for road in roads.roads:
		draw_road(roads.points[road.x], roads.points[road.y], ASPHALT)
	if waiting and roads.roads.size() > 2:
		var last: Vector2i = roads.roads.back()
		draw_road(roads.points[last.x], roads.points[last.y], GOOD if results.back() else BAD)
	for road in roads.roads:
		draw_dashed_line(roads.points[road.x], roads.points[road.y], Color(1, 1, 1, 0.7), 2, 12)
	if not drawing:
		return
	if long_enough():
		draw_road(start, finish.position, Color(GOOD, 0.6))
	# Rings are wider than a fingertip, so they show around it.
	for place: Dictionary in [roads.snap(start, 0.01), finish]:
		if place.kind != "free":
			draw_arc(place.position, 62 / zoom, 0, TAU, 48, GOOD, 6 / zoom, true)


func draw_road(from: Vector2, to: Vector2, color: Color) -> void:
	draw_line(from, to, color, ROAD_WIDTH)
	draw_circle(from, ROAD_WIDTH / 2, color)
	draw_circle(to, ROAD_WIDTH / 2, color)
