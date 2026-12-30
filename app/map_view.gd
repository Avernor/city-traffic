extends Control
# The map: roads, stop lines and vehicles of a TrafficCore, moved with one finger and zoomed with two.
# While `drawing`, one finger is for the tools instead, and two fingers move and zoom.

# Places on the map, in metres. A second finger, or anything else that interrupts, ends in `gave_up`.
signal pressed(at: Vector2)
signal dragged(at: Vector2)
signal released(at: Vector2)
signal gave_up

# Zoom: screen units for a metre.
const CLOSEST := 14.0
const TAP := 14.0 # screen units a finger may slip
const OPENING := 6.0 # a car is 3 mm long on the reference phone
const HOUSE := 18.0 # metres, about

var core := TrafficCore.new()
var world := Node2D.new()
var opening := OPENING # zoom of the next map that opens
var houses := Node2D.new()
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
var shields: Array[Control] = [] # touches that start on these are not for the map


func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	roads.material = shader_material(preload("res://road.gdshader"))
	cars.material = shader_material(preload("res://car.gdshader"))
	for shapes: MultiMeshInstance2D in [bars, cars]:
		var square := QuadMesh.new()
		square.size = Vector2.ONE
		shapes.multimesh = MultiMesh.new()
		shapes.multimesh.transform_format = MultiMesh.TRANSFORM_2D
		shapes.multimesh.use_colors = true
		shapes.multimesh.mesh = square
	for layer: Node2D in [houses, roads, bars, cars, marks]:
		world.add_child(layer)
	houses.draw.connect(draw_houses)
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
	houses.queue_redraw()
	show_roads()
	look()
	return ""


# Call when the roads have changed.
func show_roads() -> void:
	roads.mesh = road_mesh()
	# Godot does not notice that the shapes moved, and would hide them where there were none at first.
	for shapes: MultiMeshInstance2D in [bars, cars]:
		RenderingServer.canvas_item_set_custom_rect(shapes.get_canvas_item(), true, bounds.grow(20))
	farthest = whole_map()
	show_step()
	show_cars(1.0)


# Call after every step of the core.
func show_step() -> void:
	fill(bars.multimesh, core.bars())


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


# Blocks of houses, where nothing can be built.
func draw_houses() -> void:
	for block: Rect2 in core.blocks():
		houses.draw_rect(block, Color(0.15, 0.22, 0.21))
		var count := (block.size / HOUSE).floor().max(Vector2.ONE)
		var plot := block.size / count
		for i in int(count.x * count.y):
			var place := Vector2(i % int(count.x), floorf(i / count.x))
			var roof := Rect2(block.position + place * plot, plot).grow(-1.5)
			var paint := Color(0.42, 0.29, 0.26).lerp(Color(0.33, 0.34, 0.38), fposmod(sin(i * 12.9 + block.position.x) * 43.7, 1.0))
			houses.draw_rect(roof, paint)
			# The side of the roof away from the light.
			var half := Vector2(roof.size.x, roof.size.y / 2) if i % 3 else Vector2(roof.size.x / 2, roof.size.y)
			houses.draw_rect(Rect2(roof.end - half, half), paint.darkened(0.25))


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


# Collects triangles for road.gdshader, which explains the values.
class Strips:
	const LANE := 3.5
	const MARGIN := 2.0 # beyond the asphalt: the kerb and a soft edge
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
	var middle := bounds.get_center()
	if not all:
		var nearest := INF
		for junction in core.junctions():
			var centre: Vector2 = junction.centre
			if centre.distance_to(bounds.get_center()) < nearest:
				nearest = centre.distance_to(bounds.get_center())
				middle = centre
	place(zoom, size / 2 - middle * zoom)


# Applies a zoom and the screen position of the world origin, and keeps the map in sight.
func place(zoom: float, origin: Vector2) -> void:
	world.scale = Vector2(zoom, zoom)
	var middle := ((size / 2 - origin) / zoom).clamp(bounds.position, bounds.end)
	world.position = size / 2 - middle * zoom
	marks.queue_redraw() # some marks keep their size on the screen
	(cars.material as ShaderMaterial).set_shader_parameter("far", clampf(remap(zoom, 1.0, 4.0, 1.0, 0.0), 0.0, 1.0))


func to_map(at: Vector2) -> Vector2:
	return (at - world.position) / world.scale


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var at: Vector2 = make_input_local(event).position
		if not event.pressed:
			lift(event.index, event.canceled)
		elif is_visible_in_tree() and not shields.any(func(c: Control) -> bool: return c.is_visible_in_tree() and c.get_global_rect().has_point(event.position)):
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
		place(world.scale.x, world.position + at - before)
	elif fingers.size() == 2:
		var keys := fingers.keys()
		var other: Vector2 = fingers[keys[1] if keys[0] == index else keys[0]]
		var zoom := world.scale.x
		var held := ((before + other) / 2 - world.position) / zoom
		if before.distance_to(other) > 1.0:
			zoom = clampf(zoom * at.distance_to(other) / before.distance_to(other), farthest * 0.8, maxf(CLOSEST, farthest))
		place(zoom, (at + other) / 2 - held * zoom)
