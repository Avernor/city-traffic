extends Control
# The map: roads, stop lines and vehicles of a TrafficCore, moved with one finger and zoomed with two.
# While `drawing`, one finger is for the tools instead, and two fingers move and zoom.

# Places on the map, in metres. A second finger, or anything else that interrupts, ends in `gave_up`.
signal tapped(at: Vector2) # while not `drawing`
signal pressed(at: Vector2)
signal dragged(at: Vector2)
signal released(at: Vector2)
signal gave_up
signal looked # the camera has moved

const Scenery := preload("res://scenery.gd")
const Weather := preload("res://weather.gd")
const Life := preload("res://life.gd")
const Effects := preload("res://effects.gd")
const Feel := preload("res://feel.gd")

# Zoom: screen units for a metre.
const CLOSEST := 14.0
const RIM := 80.0 # screen units: a finger that draws this close to the edge pulls the map along
const RIM_SPEED := 420.0 # screen units a second
const TAP := 14.0 # screen units a finger may slip
const OPENING := 6.0 # a car is 3 mm long on the reference phone
const FRICTION := 5.0 # of a map that was thrown: the share of its speed it loses in a second
const MOST_BUBBLES := 24
const WIDE := 2.3 # of a phone: width for each height
const EDGE := 130.0 # metres
const CLOUDS := 40.0 # metres beyond the land that a finger can pull into sight, because a road may lie along its edge
const HOPE := 45.0 # seconds after a change in which happy faces are its reward. Later they would praise a jam
const RELIEF := 1.3 # seconds a happy face is seen
const WATCHED := 180 # frames
const LATE := 0.022 # seconds, at 60 frames a second

var core := TrafficCore.new()
var world := Node2D.new()
var opening := OPENING # zoom of the next map that opens
var scenery := Scenery.new()
var effects := Effects.new()
var weather := Weather.new()
var boats := Life.new(false)
var birds := Life.new(true)
var roads := MeshInstance2D.new()
var bars := MultiMeshInstance2D.new()
var cars := MultiMeshInstance2D.new()
var tunnels := MeshInstance2D.new()
var tunnel_cars := MultiMeshInstance2D.new()
var decks := MeshInstance2D.new() # bridges
var deck_cars := MultiMeshInstance2D.new()
var loads := MeshInstance2D.new() # how slow the traffic is
var deck_loads := MeshInstance2D.new()
var show_loads := false:
	set(on):
		show_loads = on
		loads.visible = on
		deck_loads.visible = on
		loads_age = INF
var loads_age := INF # seconds
var light := Color.WHITE: # of the day. The shaders know it, the rest is tinted here
	set(color):
		light = color
		RenderingServer.global_shader_parameter_set("light", color)
		for plain: CanvasItem in [scenery.fields, scenery.yards, scenery.islands, boats, birds]:
			plain.modulate = color
var bounds := Rect2()
var land := Rect2() # that is seen
var farthest := 1.0 # zoom that shows the whole map
var fingers := {} # finger index to screen position
var drawing := false
var stroke := -1 # the finger that is drawing
var stroke_start := Vector2.ZERO
var stroke_begun := false
var tap_start := Vector2.INF # where a finger went down that has not moved
var marks := Node2D.new() # for the tools to draw on
var faces := Node2D.new() # over drivers who can go on at last
var changed_at := -INF # when the player last changed the roads
var relief: Array[Dictionary] = [] # at, age
var bubbles := Node2D.new() # over drivers who have had enough
var standing := PackedByteArray() # the trees
var speed := Vector2.ZERO # screen units a second, of a map that was thrown
var moved_at := 0 # when the finger last moved it, in ms
var flight: Tween
var still := false: # nothing moves by itself, so that a paused game need not be drawn again
	set(on):
		still = on
		weather.visible = not on and weather.emitting # even particles that stand still would be drawn again
var locked := false # while a card stands beside the map
var card := 0.0 # where the card ends that it is locked beside
var wind := 0.0 # seconds
var detail := 0 # what is left out to keep up, see Scenery.simplify
var slow := 0 # frames that came late, of the last WATCHED
var watched := 0
var shields: Array[Control] = [] # touches that start on these are not for the map


# Of a row of buttons only those that are shown, with the gaps between them.
static func covers(c: Control, at: Vector2) -> bool:
	if not c.is_visible_in_tree() or not c.get_global_rect().grow(4).has_point(at):
		return false
	return not c is BoxContainer or c.get_children().any(func(part: Control) -> bool: return part.visible and part.get_global_rect().grow(4).has_point(at))


func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	for part: MeshInstance2D in [roads, decks, tunnels]:
		part.material = shader_material(preload("res://road.gdshader"))
	bars.material = shader_material(preload("res://bar.gdshader"))
	for shapes: MultiMeshInstance2D in [bars, cars, scenery.trees, scenery.tree_shadows]:
		var square := QuadMesh.new()
		square.size = Vector2.ONE
		shapes.multimesh = MultiMesh.new()
		shapes.multimesh.transform_format = MultiMesh.TRANSFORM_2D
		shapes.multimesh.use_colors = true
		shapes.multimesh.mesh = square
	for part: MeshInstance2D in [loads, deck_loads]:
		part.material = shader_material(preload("res://jam.gdshader"))
		part.hide()
	# The same cars three times, and each time only those of one height are drawn.
	for i in 3:
		var some: MultiMeshInstance2D = [cars, deck_cars, tunnel_cars][i]
		some.multimesh = cars.multimesh
		some.material = shader_material(preload("res://car.gdshader"))
		(some.material as ShaderMaterial).set_shader_parameter("height", i)
	effects.noise = scenery.noise
	for layer: Node2D in [scenery.ground, scenery.fields, scenery.water, boats, scenery.yards, tunnels, tunnel_cars, roads, scenery.islands, loads, scenery.tree_shadows, bars, cars, decks, deck_loads, deck_cars, scenery.houses, scenery.trees, effects, birds, scenery.haze, faces, bubbles, marks]:
		world.add_child(layer)
	bubbles.draw.connect(draw_bubbles)
	faces.draw.connect(draw_faces)
	add_child(world)
	add_child(weather)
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
	relief.clear()
	show_roads()
	changed_at = -INF
	look()
	return ""


# Call when the roads have changed.
func show_roads() -> void:
	draw_roads()
	loads_age = INF
	changed_at = wind
	var sold := core.bought(false)
	if standing.is_empty(): # another map
		scenery.sold = sold
		land = land_around()
		scenery.build(core, land)
		for some: MultiMeshInstance2D in [cars, deck_cars, tunnel_cars]:
			(some.material as ShaderMaterial).set_shader_parameter("night", 1.0 if scenery.look_of.dark else 0.0)
		weather.fall(scenery.look_of.falls if detail < 1 else "")
		for some: Life in [boats, birds]:
			some.settle(land, core.waters() if scenery.look_of.falls != "snow" else [])
	elif sold != scenery.sold: # houses come down, or come back
		for block: Rect2 in sold:
			if not block in scenery.sold:
				effects.dust(block)
		scenery.sold = sold
		scenery.build(core, land)
		standing.clear()
	scenery.plant_islands(core.roundabouts())
	var cleared := scenery.clear_roads(core, standing)
	standing = cleared.standing
	effects.leaves(cleared.gone)
	# Godot does not notice that the shapes moved, and would hide them where there were none at first.
	for shapes: MultiMeshInstance2D in [bars, cars, deck_cars, tunnel_cars, scenery.trees, scenery.tree_shadows]:
		RenderingServer.canvas_item_set_custom_rect(shapes.get_canvas_item(), true, bounds.grow(20))
	farthest = whole_map()
	show_step()
	show_cars(1.0)


# The land that is seen. Where no road leaves the map it goes on, so that a narrow map fills a wide screen.
func land_around() -> Rect2:
	var spare := bounds.size.max(Vector2(bounds.size.y * WIDE, bounds.size.x / WIDE)) - bounds.size
	spare = spare.max(Vector2(EDGE, EDGE)) # clear of the clouds, for a road along the edge
	var grow := [spare.x, spare.y, spare.x, spare.y] # left, top, right, bottom
	for i in core.road_count():
		var line := core.road_line(i)
		for end in 2:
			if core.road_open(i, end):
				var out := line[0] - line[1] if end == 0 else line[-1] - line[-2]
				grow[(0 if out.x < 0.0 else 2) if absf(out.x) > absf(out.y) else 1 if out.y < 0.0 else 3] = 0.0
	return bounds.grow_individual(grow[0], grow[1], grow[2], grow[3])


# Call after every step of the core.
func show_step() -> void:
	fill(bars.multimesh, core.bars())
	bubbles.queue_redraw()
	for at in core.relieved():
		if wind - changed_at < HOPE and relief.size() < MOST_BUBBLES and not relief.any(func(f: Dictionary) -> bool: return f.at.distance_to(at) < 30.0 / world.scale.x):
			relief.append({"at": at, "age": 0.0})
			if to_screen(at).clamp(Vector2.ZERO, size) == to_screen(at):
				Feel.play("relief", -13.0, randf_range(0.9, 1.25))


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


func draw_faces() -> void:
	var zoom := world.scale.x
	for face in relief:
		var t: float = face.age / RELIEF
		var r := 15.0 / zoom * (1.0 + 0.5 * sin(minf(t * 4.0, 1.0) * PI)) * minf(t * 8.0, 1.0)
		var at: Vector2 = face.at - Vector2(0, (30.0 + 46.0 * t) / zoom)
		var a := 1.0 - smoothstep(0.7, 1.0, t)
		faces.draw_circle(at, r, Color(1, 1, 1, a), true, -1.0, true)
		faces.draw_circle(at, r * 0.84, Color(Color("34c77b"), a), true, -1.0, true)
		for side: float in [-0.3, 0.3]:
			faces.draw_circle(at + Vector2(side, -0.2) * r, 0.11 * r, Color(1, 1, 1, a))
		faces.draw_arc(at + Vector2(0, 0.02) * r, 0.42 * r, 0.3, PI - 0.3, 10, Color(1, 1, 1, a), 0.13 * r, true)


func draw_bubbles() -> void:
	var zoom := world.scale.x
	if zoom < 1.4: # too many to see anything else
		return
	var r := 12.0 / zoom
	var angry := core.fed_up()
	var shown := PackedVector2Array()
	for car in angry:
		var at := car - Vector2(0, 2.4 * r)
		if Array(shown).any(func(o: Vector2) -> bool: return o.distance_to(at) < 2.6 * r): # not over each other
			continue
		shown.append(at)
		if shown.size() > MOST_BUBBLES:
			break
		bubbles.draw_colored_polygon([at + Vector2(-0.45, 0.7) * r, at + Vector2(0.45, 0.7) * r, at + Vector2(0, 1.6) * r], Color.WHITE)
		bubbles.draw_circle(at, r, Color.WHITE)
		bubbles.draw_circle(at, r * 0.8, Color("dc4b3e"))
		bubbles.draw_rect(Rect2(at + Vector2(-0.13, -0.5) * r, Vector2(0.26, 0.58) * r), Color.WHITE)
		bubbles.draw_circle(at + Vector2(0, 0.38) * r, 0.16 * r, Color.WHITE)


# ---------------------------------------------------------------- Roads

# What there is to know about a road to draw it.
static func road_of(traffic: TrafficCore, i: int) -> Dictionary:
	var flow := traffic.road_flow(i)
	return {"line": traffic.road_line(i), "lanes": traffic.road_lanes(i) * (1 if flow else 2), "half": traffic.road_width(i) / 2.0,
		"flow": flow, "height": traffic.road_height(i)}


func draw_roads() -> void:
	var on_ground := Strips.new()
	var above := Strips.new()
	var below := Strips.new()
	bounds = Rect2(core.road_line(0)[0], Vector2.ZERO)
	var all: Array[Dictionary] = []
	var ring := 0.0 # half the width of the roads in roundabouts
	for i in core.road_count():
		var road := road_of(core, i)
		for p: Vector2 in road.line:
			bounds = bounds.expand(p)
		if core.road_ring(i): # a true circle takes the place of its pieces
			ring = road.half + 1.2 # wide enough for the bends of the pieces
			continue
		road.line = Strips.fading(road.line, core.road_open(i, 0), core.road_open(i, 1))
		road.clear = [0 if core.road_open(i, 0) else -1, road.line.size() - 1 if core.road_open(i, 1) else -1]
		all.append(road)
	for place: Dictionary in core.roundabouts():
		var circle := PackedVector2Array()
		for i in 49: # against the clock
			circle.append(place.centre + Vector2.from_angle(-i * TAU / 48.0) * place.radius)
		all.append({"line": circle, "lanes": 1, "half": ring, "flow": 1, "height": 0})
	for road in all:
		if road.height > 0:
			above.shadow(road)
	for under: bool in [true, false]:
		for junction in core.junctions():
			on_ground.junction(junction, under)
		for road in all:
			(on_ground if road.height == 0 else above if road.height > 0 else below).road(road, under)
	roads.mesh = on_ground.mesh()
	decks.mesh = above.mesh()
	tunnels.mesh = below.mesh()
	deck_cars.visible = not above.points.is_empty()
	tunnel_cars.visible = not below.points.is_empty()


# Colours every road by its traffic.
func wash(values: PackedFloat32Array) -> void:
	var low := Strips.new()
	var high := Strips.new()
	var rings := core.roundabouts()
	for i in core.road_count():
		var road := road_of(core, i)
		if core.road_ring(i):
			road.line = bent(road.line, rings)
		(high if road.height > 0 else low).strip(road.line, road.half, Color(values[i], 0.0, 0.0), [])
	loads.mesh = low.mesh()
	deck_loads.mesh = high.mesh()
	loads_age = 0.0


# A piece of a ring as a part of the circle.
static func bent(line: PackedVector2Array, rings: Array) -> PackedVector2Array:
	var centre := Vector2.INF
	for ring: Dictionary in rings:
		if line[0].distance_to(ring.centre) < line[0].distance_to(centre):
			centre = ring.centre
	var out := PackedVector2Array([line[0]])
	for i in range(1, line.size()):
		for k in range(1, 7):
			out.append(centre + (line[i - 1] - centre).slerp(line[i] - centre, k / 6.0))
	return out


# One road alone, without its pavement. lanes: each way, so a one-way road counts half of its own.
static func strip(line: PackedVector2Array, lanes: float) -> ArrayMesh:
	var strips := Strips.new()
	strips.road({"line": line, "lanes": 0, "half": lanes * Strips.LANE, "flow": 0, "height": 0}, false)
	return strips.mesh()


# Collects triangles for road.gdshader, which explains the values.
class Strips:
	const LANE := 3.5
	const MARGIN := 2.6 # beyond the asphalt: the pavement and a soft edge
	const FADE := 25.0 # as long as the cars take to appear
	const DECK := 6.0 # metres: height of a bridge
	const RAMP := 20.0
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var rooms := PackedFloat32Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	# With a corner where a road that leaves the map starts to fade.
	static func fading(line: PackedVector2Array, open_start: bool, open_end: bool) -> PackedVector2Array:
		# shortcut: a first piece shorter than FADE fades over its own length, upgrade if edited maps look wrong there.
		if open_start and line[0].distance_to(line[1]) > FADE + 1.0:
			line.insert(1, line[0] + (line[1] - line[0]).limit_length(FADE))
		if open_end and line[-1].distance_to(line[-2]) > FADE + 1.0:
			line.insert(line.size() - 1, line[-1] + (line[-2] - line[-1]).limit_length(FADE))
		return line

	static func length(line: PackedVector2Array) -> float:
		var sum := 0.0
		for i in range(1, line.size()):
			sum += line[i - 1].distance_to(line[i])
		return sum

	func road(r: Dictionary, under: bool) -> void:
		var place := 1 if r.height > 0 else 2 if r.height < 0 else 0
		var flow := 1 if r.flow > 0 else 2 if r.flow < 0 else 0
		strip(r.line, r.half, Color(r.lanes / 8.0, 1.0 if under else 0.0, (flow + 3 * place) / 8.0), r.get("clear", []))

	func junction(j: Dictionary, under: bool) -> void:
		var corners: PackedVector2Array = j.corners
		if not under: # the kerb only shows outside, where the strips reach
			for i in range(0, corners.size(), 2):
				triangle(j.centre, corners[i], corners[i + 1])
		for path: PackedVector2Array in j.paths:
			if not under:
				for i in range(1, path.size()):
					triangle(j.centre, path[i - 1], path[i])
			strip(path, LANE / 2.0, Color(0.0, 1.0 if under else 0.0, 0.0), [])

	# Of a bridge, on what is below it.
	func shadow(r: Dictionary) -> void:
		var line := PackedVector2Array()
		var points_in: PackedVector2Array = r.line
		for i in range(1, points_in.size()):
			var n := maxi(1, int(points_in[i - 1].distance_to(points_in[i]) / 7.0))
			for k in n:
				line.append(points_in[i - 1].lerp(points_in[i], float(k) / n))
		line.append(points_in[-1])
		var total := length(line)
		var along := 0.0
		var fallen := PackedVector2Array()
		for i in line.size():
			if i:
				along += line[i].distance_to(line[i - 1])
			fallen.append(line[i] + Scenery.SUN * DECK * smoothstep(0.0, RAMP, minf(along, total - along)))
		strip(fallen, r.half + 1.0, Color(0.0, 0.0, 1.0), [])

	func strip(line: PackedVector2Array, edge: float, look: Color, clear: Array) -> void:
		var half := edge + MARGIN
		var along := 0.0
		var total := length(line)
		for i in line.size():
			var before := (line[maxi(i, 1)] - line[maxi(i, 1) - 1]).normalized()
			var after := (line[mini(i, line.size() - 2) + 1] - line[mini(i, line.size() - 2)]).normalized()
			var middle := (before + after).normalized()
			var right := middle.orthogonal() * -1.0 * (half / maxf(middle.dot(after), 0.3))
			if i > 0:
				along += line[i].distance_to(line[i - 1])
				var n := points.size()
				indices.append_array([n - 2, n - 1, n, n - 1, n + 1, n])
			look.a = 0.0 if clear.has(i) else 1.0
			for side: float in [1.0, -1.0]:
				points.append(line[i] + right * side)
				uvs.append(Vector2(along, half * side))
				rooms.append_array([edge, total])
				colors.append(look)

	func triangle(a: Vector2, b: Vector2, c: Vector2) -> void:
		for p: Vector2 in [a, b, c]:
			indices.append(points.size())
			points.append(p)
			uvs.append(Vector2.ZERO)
			rooms.append_array([LANE, 0.0])
			colors.append(Color(0, 0, 0, 1))

	func mesh() -> ArrayMesh:
		var m := ArrayMesh.new()
		if points.is_empty():
			return m
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_CUSTOM0] = rooms
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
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
	if locked:
		look_beside(card)
		return
	var zoom := farthest if all else maxf(farthest, opening)
	place(zoom, size / 2 - (bounds.get_center() if all else main_junction()) * zoom)


# Fills the screen with the map, with its jam to the right of a card that ends at `right`.
func look_beside(right: float) -> void:
	stop()
	card = right
	var zoom := filling() * 1.1
	var free := Vector2(size.x - right, size.y)
	show_at(zoom, size / 2 - inside(busiest(free / zoom) - Vector2(right / 2, 0) / zoom, zoom) * zoom, true)


# Zoom at which nothing is seen beyond the land.
func filling() -> float:
	return maxf(size.x / land.size.x, size.y / land.size.y)


# All of it on a small map. On a large one so close that a finger finds its road.
func wide() -> float:
	return maxf(filling() * 1.1, 1.6)


# The nearest middle of the screen that shows no more than `beyond` metres outside the land.
func inside(middle: Vector2, zoom: float, beyond := 0.0) -> Vector2:
	var free := land.grow(beyond).grow_individual(-size.x / 2 / zoom, -size.y / 2 / zoom, -size.x / 2 / zoom, -size.y / 2 / zoom).abs()
	return middle.clamp(free.position, free.end)


# The middle of the longest queue that fits into a window of this many metres. `quiet` if nobody waits.
func busiest(window: Vector2, quiet := main_junction()) -> Vector2:
	const CELL := 30.0
	var cells := {} # to the waiting there
	var cars_now := core.vehicles(1.0)
	for i in range(0, cars_now.size(), 12):
		if cars_now[i + 10] > 0.0:
			var cell := (Vector2(cars_now[i + 3], cars_now[i + 7]) / CELL).round() * CELL
			cells[cell] = cells.get(cell, 0.0) + cars_now[i + 10]
	var most := 2.0 # one or two are no jam
	var middle := quiet
	for at: Vector2 in cells:
		var waiting := 0.0
		var sum := Vector2.ZERO
		for other: Vector2 in cells:
			if absf(other.x - at.x) < window.x / 2 and absf(other.y - at.y) < window.y / 2:
				waiting += cells[other]
				sum += other * cells[other]
		if waiting > most:
			most = waiting
			middle = sum / waiting
	return middle


# For every frame of the rush-hour test: the camera pulls back from where it was and drifts to where the jam is.
func follow(place: Vector2, zoom: float, delta: float) -> void:
	var now := lerpf(world.scale.x, zoom, 1.0 - exp(-delta * 1.6))
	var middle := to_map(size / 2).lerp(inside(place, zoom), 1.0 - exp(-delta * 1.1))
	show_at(now, size / 2 - middle * now)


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


func show_at(zoom: float, origin: Vector2, beyond := false) -> void:
	world.scale = Vector2(zoom, zoom)
	var middle := (size / 2 - origin) / zoom
	if not beyond:
		middle = inside(middle, zoom, CLOUDS)
	world.position = size / 2 - middle * zoom
	marks.queue_redraw() # some marks keep their size on the screen
	bubbles.queue_redraw()
	faces.queue_redraw()
	scenery.look(global_position + size / 2, zoom)
	looked.emit()
	for some: MultiMeshInstance2D in [cars, deck_cars, tunnel_cars]:
		(some.material as ShaderMaterial).set_shader_parameter("far", clampf(remap(zoom, 1.0, 4.0, 1.0, 0.0), 0.0, 1.0))


func to_map(at: Vector2) -> Vector2:
	return (at - world.position) / world.scale


# Call for every frame of ordinary play. Leaves out decoration for good when most frames of a few seconds come late.
func keep_up(delta: float) -> void:
	watched += 1
	slow += int(delta > LATE)
	if watched < WATCHED:
		return
	if slow > WATCHED / 2.0 and detail < 2:
		detail += 1
		scenery.simplify(detail)
		birds.visible = detail < 2
		weather.fall("")
	watched = 0
	slow = 0


func to_screen(at: Vector2) -> Vector2:
	return world.position + at * world.scale


# The wind, and a map that was thrown slides on.
func _process(delta: float) -> void:
	loads_age += 0.0 if still else delta
	if show_loads and loads_age > 1.0:
		wash(core.road_loads())
	if not still:
		wind += delta
		scenery.breathe(wind)
		boats.live(delta)
		if relief:
			for face in relief:
				face.age += delta
			relief = relief.filter(func(f: Dictionary) -> bool: return f.age < RELIEF)
			faces.queue_redraw()
		birds.live(delta)
	if stroke_begun:
		pull_along(delta)
	if speed != Vector2.ZERO and fingers.is_empty():
		show_at(world.scale.x, world.position + speed * delta)
		speed *= exp(-FRICTION * delta)
		if speed.length() < 8.0:
			speed = Vector2.ZERO


# A road may lead further than the screen.
func pull_along(delta: float) -> void:
	var at: Vector2 = fingers[stroke]
	if at.distance_to(stroke_start) < 2 * RIM: # it may have begun at the edge
		return
	var pull := Vector2.ZERO
	for axis in 2:
		pull[axis] = clampf((RIM - at[axis]) / RIM, 0.0, 1.0) - clampf((at[axis] - size[axis] + RIM) / RIM, 0.0, 1.0)
	if pull:
		var before := world.position
		show_at(world.scale.x, world.position + pull * RIM_SPEED * delta)
		stroke_start += world.position - before # it stays where it is on the map
		dragged.emit(to_map(at))


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var at: Vector2 = make_input_local(event).position
		if not event.pressed:
			lift(event.index, event.canceled)
		elif is_visible_in_tree() and not locked and not shields.any(covers.bind(event.position)):
			stop()
			if drawing and fingers.is_empty():
				stroke = event.index
				stroke_start = at
			elif stroke >= 0:
				give_up()
			tap_start = at if fingers.is_empty() and not drawing else Vector2.INF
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
	elif fingers.has(index) and tap_start.is_finite() and not canceled:
		tapped.emit(to_map(tap_start))
	tap_start = Vector2.INF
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
	if tap_start.distance_to(at) > TAP:
		tap_start = Vector2.INF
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
