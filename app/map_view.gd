extends Control
# The map: roads, stop lines and vehicles of a TrafficCore, moved with one finger and zoomed with two.
# While `drawing`, one finger is for the tools instead, and two fingers move and zoom.

# Places on the map, in metres. A second finger, or anything else that interrupts, ends in `gave_up`.
signal pressed(at: Vector2)
signal dragged(at: Vector2)
signal released(at: Vector2)
signal gave_up
signal looked # the camera has moved

const Scenery := preload("res://scenery.gd")
const Effects := preload("res://effects.gd")
const Feel := preload("res://feel.gd")

# Zoom: screen units for a metre.
const CLOSEST := 14.0
const TAP := 14.0 # screen units a finger may slip
const OPENING := 6.0 # a car is 3 mm long on the reference phone
const FRICTION := 5.0 # of a map that was thrown: the share of its speed it loses in a second
const MOST_BUBBLES := 24
const WATCHED := 180 # frames
const LATE := 0.022 # seconds, at 60 frames a second

var core := TrafficCore.new()
var world := Node2D.new()
var opening := OPENING # zoom of the next map that opens
var scenery := Scenery.new()
var effects := Effects.new()
var roads := MeshInstance2D.new()
var bars := MultiMeshInstance2D.new()
var cars := MultiMeshInstance2D.new()
var bounds := Rect2()
var farthest := 1.0 # zoom that shows the whole map
var fingers := {} # finger index to screen position
var drawing := false
var stroke := -1 # the finger that is drawing
var stroke_start := Vector2.ZERO
var stroke_begun := false
var marks := Node2D.new() # for the tools to draw on
var bubbles := Node2D.new() # over drivers who have had enough
var standing := PackedByteArray() # the trees
var speed := Vector2.ZERO # screen units a second, of a map that was thrown
var moved_at := 0 # when the finger last moved it, in ms
var flight: Tween
var still := false # nothing moves by itself, so that a paused game need not be drawn again
var wind := 0.0 # seconds
var detail := 0 # what is left out to keep up, see Scenery.simplify
var slow := 0 # frames that came late, of the last WATCHED
var watched := 0
var shields: Array[Control] = [] # touches that start on these are not for the map


func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	roads.material = shader_material(preload("res://road.gdshader"))
	cars.material = shader_material(preload("res://car.gdshader"))
	bars.material = shader_material(preload("res://bar.gdshader"))
	for shapes: MultiMeshInstance2D in [bars, cars, scenery.trees, scenery.tree_shadows]:
		var square := QuadMesh.new()
		square.size = Vector2.ONE
		shapes.multimesh = MultiMesh.new()
		shapes.multimesh.transform_format = MultiMesh.TRANSFORM_2D
		shapes.multimesh.use_colors = true
		shapes.multimesh.mesh = square
	effects.noise = scenery.noise
	for layer: Node2D in [scenery.ground, scenery.fields, scenery.water, scenery.yards, roads, scenery.tree_shadows, bars, cars, scenery.houses, scenery.trees, effects, scenery.haze, bubbles, marks]:
		world.add_child(layer)
	bubbles.draw.connect(draw_bubbles)
	add_child(world)
	resized.connect(look)


static func shader_material(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	return m


# Shows a scenario. Returns what is wrong with it, or an empty string.
func open(text: String) -> String:
	var problem := core.load(text)
	if problem:
		return problem
	standing.clear()
	show_roads()
	look()
	return ""


# Call when the roads have changed.
func show_roads() -> void:
	roads.mesh = road_mesh()
	if standing.is_empty(): # another map
		scenery.build(core, bounds)
	var cleared := scenery.clear_roads(core, standing)
	standing = cleared.standing
	effects.leaves(cleared.gone)
	# Godot does not notice that the shapes moved, and would hide them where there were none at first.
	for shapes: MultiMeshInstance2D in [bars, cars, scenery.trees, scenery.tree_shadows]:
		RenderingServer.canvas_item_set_custom_rect(shapes.get_canvas_item(), true, bounds.grow(20))
	farthest = whole_map()
	show_step()
	show_cars(1.0)


# Call after every step of the core.
func show_step() -> void:
	fill(bars.multimesh, core.bars())
	bubbles.queue_redraw()


# t: position between the last two steps.
func show_cars(t: float) -> void:
	fill(cars.multimesh, core.vehicles(t))


static func fill(shapes: MultiMesh, buffer: PackedFloat32Array) -> void:
	@warning_ignore("integer_division")
	var count := buffer.size() / 12
	if shapes.instance_count != count:
		shapes.instance_count = count
	if count:
		shapes.buffer = buffer


func draw_bubbles() -> void:
	var zoom := world.scale.x
	if zoom < 1.4: # too many to see anything else
		return
	var r := 12.0 / zoom
	var angry := core.fed_up()
	for i in mini(angry.size(), MOST_BUBBLES):
		var at := angry[i] - Vector2(0, 2.4 * r)
		bubbles.draw_colored_polygon([at + Vector2(-0.45, 0.7) * r, at + Vector2(0.45, 0.7) * r, at + Vector2(0, 1.6) * r], Color.WHITE)
		bubbles.draw_circle(at, r, Color.WHITE)
		bubbles.draw_circle(at, r * 0.8, Color("dc4b3e"))
		bubbles.draw_rect(Rect2(at + Vector2(-0.13, -0.5) * r, Vector2(0.26, 0.58) * r), Color.WHITE)
		bubbles.draw_circle(at + Vector2(0, 0.38) * r, 0.16 * r, Color.WHITE)


# ---------------------------------------------------------------- Roads

func road_mesh() -> ArrayMesh:
	var strips := Strips.new()
	bounds = Rect2(core.road_line(0)[0], Vector2.ZERO)
	for under: bool in [true, false]:
		for junction in core.junctions():
			strips.junction(junction, under)
		for i in core.road_count():
			var line := core.road_line(i)
			strips.road(line, core.road_lanes(i), core.road_open(i, 0), core.road_open(i, 1), under)
			for p in line:
				bounds = bounds.expand(p)
	return strips.mesh()


# One road alone, without its pavement.
static func strip(line: PackedVector2Array, lanes: int) -> ArrayMesh:
	var strips := Strips.new()
	strips.strip(line, lanes, false, [], -1)
	return strips.mesh()


# Collects triangles for road.gdshader, which explains the values.
class Strips:
	const LANE := 3.5
	const MARGIN := 2.6 # beyond the asphalt: the pavement and a soft edge
	const FADE := 25.0 # as long as the cars take to appear
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func road(line: PackedVector2Array, lanes: int, open_start: bool, open_end: bool, under: bool) -> void:
		# shortcut: a first piece shorter than FADE fades over its own length, upgrade if edited maps look wrong there.
		if open_start and line[0].distance_to(line[1]) > FADE + 1.0:
			line.insert(1, line[0] + (line[1] - line[0]).limit_length(FADE))
		if open_end and line[-1].distance_to(line[-2]) > FADE + 1.0:
			line.insert(line.size() - 1, line[-1] + (line[-2] - line[-1]).limit_length(FADE))
		strip(line, lanes, under, [0] if open_start else [], line.size() - 1 if open_end else -1)

	func junction(j: Dictionary, under: bool) -> void:
		var corners: PackedVector2Array = j.corners
		if not under: # the kerb only shows outside, where the strips reach
			for i in range(0, corners.size(), 2):
				triangle(j.centre, corners[i], corners[i + 1])
		for path: PackedVector2Array in j.paths:
			if not under:
				for i in range(1, path.size()):
					triangle(j.centre, path[i - 1], path[i])
			strip(path, 0, under, [], -1)

	func strip(line: PackedVector2Array, lanes: int, under: bool, clear: Array, clear_end: int) -> void:
		var half := maxf(lanes, 0.5) * LANE + MARGIN
		var along := 0.0
		for i in line.size():
			var before := (line[maxi(i, 1)] - line[maxi(i, 1) - 1]).normalized()
			var after := (line[mini(i, line.size() - 2) + 1] - line[mini(i, line.size() - 2)]).normalized()
			var middle := (before + after).normalized()
			var right := middle.orthogonal() * -1.0 * (half / maxf(middle.dot(after), 0.3))
			if i > 0:
				along += line[i].distance_to(line[i - 1])
				var n := points.size()
				indices.append_array([n - 2, n - 1, n, n - 1, n + 1, n])
			var opacity := 0.0 if clear.has(i) or i == clear_end else 1.0
			for side: float in [1.0, -1.0]:
				points.append(line[i] + right * side)
				uvs.append(Vector2(along, half * side))
				colors.append(Color(lanes / 2.0, 1.0 if under else 0.0, 0.0, opacity))

	func triangle(a: Vector2, b: Vector2, c: Vector2) -> void:
		for p: Vector2 in [a, b, c]:
			indices.append(points.size())
			points.append(p)
			uvs.append(Vector2.ZERO)
			colors.append(Color(0, 0, 0, 1))

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return m


# ---------------------------------------------------------------- Moving and zooming

func whole_map() -> float:
	return minf(size.x / bounds.size.x, size.y / bounds.size.y) * 0.95


# Shows the junction nearest to the middle of the map, or all of it.
func look(all := false) -> void:
	if not bounds.has_area() or size.x <= 0.0 or size.y <= 0.0:
		return
	farthest = whole_map()
	drop_fingers()
	var zoom := farthest if all else maxf(farthest, opening)
	place(zoom, size / 2 - (bounds.get_center() if all else main_junction()) * zoom)


# The place of the one nearest to the middle of the map.
func main_junction() -> Vector2:
	var middle := bounds.get_center()
	var nearest := INF
	for junction in core.junctions():
		var centre: Vector2 = junction.centre
		if centre.distance_to(bounds.get_center()) < nearest:
			nearest = centre.distance_to(bounds.get_center())
			middle = centre
	return middle


# Flies to a zoom around a place on the map. Any other movement ends the flight.
func fly(zoom: float, middle: Vector2, seconds: float) -> void:
	stop()
	var from := to_map(size / 2)
	var start := world.scale.x
	flight = create_tween()
	flight.tween_method(func(t: float) -> void:
		var now := start * pow(zoom / start, t)
		show_at(now, size / 2 - from.lerp(middle, t) * now), 0.0, 1.0, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func stop() -> void:
	speed = Vector2.ZERO
	if flight:
		flight.kill()


# Applies a zoom and the screen position of the world origin, and keeps the map in sight.
func place(zoom: float, origin: Vector2) -> void:
	stop()
	show_at(zoom, origin)


func show_at(zoom: float, origin: Vector2) -> void:
	world.scale = Vector2(zoom, zoom)
	var middle := ((size / 2 - origin) / zoom).clamp(bounds.position, bounds.end)
	world.position = size / 2 - middle * zoom
	marks.queue_redraw() # some marks keep their size on the screen
	bubbles.queue_redraw()
	scenery.look(global_position + size / 2, zoom)
	looked.emit()
	(cars.material as ShaderMaterial).set_shader_parameter("far", clampf(remap(zoom, 1.0, 4.0, 1.0, 0.0), 0.0, 1.0))


func to_map(at: Vector2) -> Vector2:
	return (at - world.position) / world.scale


# Leaves out decoration for good when most frames of a few seconds come late.
func keep_up(delta: float) -> void:
	watched += 1
	slow += int(delta > LATE)
	if watched < WATCHED:
		return
	if slow > WATCHED / 2.0 and detail < 2:
		detail += 1
		scenery.simplify(detail)
	watched = 0
	slow = 0


func to_screen(at: Vector2) -> Vector2:
	return world.position + at * world.scale


# The wind, and a map that was thrown slides on.
func _process(delta: float) -> void:
	if not still:
		wind += delta
		scenery.breathe(wind)
		keep_up(delta)
	if speed != Vector2.ZERO and fingers.is_empty():
		show_at(world.scale.x, world.position + speed * delta)
		speed *= exp(-FRICTION * delta)
		if speed.length() < 8.0:
			speed = Vector2.ZERO


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var at: Vector2 = make_input_local(event).position
		if not event.pressed:
			lift(event.index, event.canceled)
		elif is_visible_in_tree() and not shields.any(func(c: Control) -> bool: return c.is_visible_in_tree() and c.get_global_rect().has_point(event.position)):
			stop()
			if drawing and fingers.is_empty():
				stroke = event.index
				stroke_start = at
			elif stroke >= 0:
				give_up()
			fingers[event.index] = at
	elif event is InputEventScreenDrag and fingers.has(event.index):
		move(event.index, make_input_local(event).position)


# Nothing is drawn before the finger has clearly moved: it may be the first of two.
func draw_to(at: Vector2) -> void:
	if not stroke_begun and at.distance_to(stroke_start) > TAP:
		stroke_begun = true
		pressed.emit(to_map(stroke_start))
	if stroke_begun:
		dragged.emit(to_map(at))


func lift(index: int, canceled: bool) -> void:
	if index == stroke:
		if canceled:
			give_up()
		else:
			if not stroke_begun:
				pressed.emit(to_map(stroke_start))
			stroke = -1
			stroke_begun = false
			released.emit(to_map(fingers[index]))
	fingers.erase(index)
	if canceled or drawing or not fingers.is_empty() or Time.get_ticks_msec() - moved_at > 60:
		speed = Vector2.ZERO


func give_up() -> void:
	if stroke_begun:
		gave_up.emit()
	stroke = -1
	stroke_begun = false


func drop_fingers() -> void:
	give_up()
	fingers.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		drop_fingers()


func move(index: int, at: Vector2) -> void:
	var before: Vector2 = fingers[index]
	fingers[index] = at
	if index == stroke:
		draw_to(at)
	elif fingers.size() == 1 and not drawing:
		show_at(world.scale.x, world.position + at - before)
		var now := Time.get_ticks_msec()
		speed = speed.lerp((at - before) * 1000.0 / maxf(now - moved_at, 4.0), 0.5).limit_length(4000.0) if now - moved_at < 100 else Vector2.ZERO
		moved_at = now
	elif fingers.size() == 2:
		var keys := fingers.keys()
		var other: Vector2 = fingers[keys[1] if keys[0] == index else keys[0]]
		var zoom := world.scale.x
		var held := ((before + other) / 2 - world.position) / zoom
		if before.distance_to(other) > 1.0:
			zoom = clampf(zoom * at.distance_to(other) / before.distance_to(other), farthest * 0.8, maxf(CLOSEST, farthest))
		place(zoom, (at + other) / 2 - held * zoom)
