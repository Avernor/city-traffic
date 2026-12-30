extends RefCounted
# Everything around the roads that is only there to look at: meadows, houses, trees and the clouds at the edge.
# Houses stand only where the core has a block, because the player learns from them where nothing can be built.

const Landmarks := preload("res://landmarks.gd")
const TALLEST := 12.0 # metres of shadow at most
const BEYOND := 2600.0 # how far the land goes on
const SUN := Vector2(0.5, 0.65) # length of a shadow for each metre of height
const BRICK: Array[Color] = [Color("e3674f"), Color("d98548"), Color("c9544a"), Color("3f8f96"), Color("e9a94c"), Color("6a7fa8")]
const SLATE: Array[Color] = [Color("7d8794"), Color("949ba3"), Color("8a7f78"), Color("a8a39a")]
const WALLS: Array[Color] = [Color("fbf0d8"), Color("f3dcc0"), Color("e9ecec")]
const PATH := Color("ece2c8")
const SAND := Color("f1e0ae")
# How a kind of place looks. buildings: how build_block fills a block. grass: from low to high patches.
const TOWN := {
	"buildings": "houses", "plot": 19.0, "flat": 0.2, "roofs": BRICK, "yard": Color("cfe3a0"),
	"grass": [Color("97c871"), Color("a8d57e"), Color("bede8b")], "green": [Color("3d8554"), Color("6bb366"), Color("5c8f45"), Color("9ec257")],
	"woods": 1.0, "fields": 0, "light": Color.WHITE, "tune": "morning", "falls": "", "dark": false}
const PLACES := {
	"junction": {},
	"town": {},
	"village": {"plot": 24.0, "flat": 0.0, "fields": 9, "woods": 1.2, "roofs": [Color("d98548"), Color("c9544a"), Color("b8763f")]},
	"estate": {"plot": 17.0, "flat": 0.0, "roofs": [Color("e3674f"), Color("e07a5f"), Color("d0604c")], "yard": Color("c2e08f")},
	"oldtown": {"plot": 14.0, "flat": 0.08, "woods": 0.5, "roofs": [Color("c9544a"), Color("d98548"), Color("b5533f"), Color("e0955c")], "yard": Color("e6d9b8"), "light": Color("fff3e0"), "tune": "harbour",
		"grass": [Color("a6c878"), Color("b7d387"), Color("cbdc98")]},
	"fiveways": {"plot": 21.0, "flat": 0.45, "woods": 1.7},
	"river": {"plot": 18.0, "tune": "harbour"},
	"mall": {"buildings": "mall", "woods": 0.7},
	"coast": {"plot": 16.0, "flat": 0.4, "woods": 0.5, "tune": "harbour", "yard": Color("eadfb4"), "roofs": [Color("3f8f96"), Color("5aa9c4"), Color("e9a94c"), Color("f0f2f0")],
		"grass": [Color("b9cf7c"), Color("cfd98c"), Color("e6dda4")], "green": [Color("3f8a5c"), Color("7dbb6a"), Color("6f9a4a"), Color("b4c766")]},
	"industry": {"buildings": "sheds", "woods": 0.35, "yard": Color("cfcabb"), "light": Color("f6f3ee"), "tune": "downtown",
		"grass": [Color("9db27a"), Color("aebd86"), Color("c0c896")]},
	"motorway": {"tune": "downtown", "plot": 24.0, "fields": 14, "woods": 1.3, "grass": [Color("8fc56d"), Color("a5d37a"), Color("c5dd86")]},
	"airport": {"tune": "downtown", "buildings": "airport", "woods": 0.4, "yard": Color("c9cdd0"), "grass": [Color("a4c77c"), Color("b3d188"), Color("c6da97")]},
	"centre": {"buildings": "towers", "plot": 25.0, "woods": 0.45, "yard": Color("ddd8ca"), "tune": "downtown", "roofs": SLATE,
		"grass": [Color("a9c98b"), Color("b8d397"), Color("c8dba4")]},
	"snow": {"plot": 20.0, "flat": 0.0, "woods": 1.4, "falls": "snow", "light": Color("eef5ff"), "yard": Color("e3ebf1"), "tune": "lanterns",
		"roofs": [Color("f2f6f9"), Color("dfe8ef"), Color("c9675a"), Color("eef3f7")],
		"grass": [Color("dbe6ee"), Color("e9f0f5"), Color("f7fafc")], "green": [Color("3f7a68"), Color("e6eff3"), Color("4f8570"), Color("d3e2e6")]},
	"desert": {"tune": "downtown", "plot": 21.0, "flat": 0.85, "woods": 0.3, "light": Color("fff5e2"), "yard": Color("e8cf9c"), "roofs": [Color("c9704a"), Color("e0a565"), Color("d8c09a")],
		"grass": [Color("e0b878"), Color("ebc98c"), Color("f4dba4")], "green": [Color("5f8a4c"), Color("8fae5c"), Color("7a8f4a"), Color("b3b866")]},
	"autumn": {"plot": 21.0, "flat": 0.1, "woods": 1.8, "fields": 6, "falls": "leaves", "light": Color("fff4e4"), "yard": Color("d9cf92"),
		"grass": [Color("b5bd6a"), Color("c8c977"), Color("dcd48a")], "green": [Color("b8542f"), Color("e58a3c"), Color("b98a2b"), Color("efc048")]},
	"night": {"plot": 18.0, "flat": 0.4, "woods": 0.8, "dark": true, "light": Color("7d8ec4"), "tune": "lanterns"},
	"city": {},
	"crossing": {}}

var look_of := TOWN # the place that is shown
var level := "" # and its key, for the landmark
var ground := MeshInstance2D.new()
var fields := MeshInstance2D.new()
var water := MeshInstance2D.new() # with its beaches
var islands := MeshInstance2D.new() # in roundabouts
var yards := MeshInstance2D.new() # and their shadows
var houses := MeshInstance2D.new()
var mill := MeshInstance2D.new() # the part of a landmark that turns
var tree_shadows := MultiMeshInstance2D.new()
var trees := MultiMeshInstance2D.new()
var haze := MeshInstance2D.new()
var raised: ShaderMaterial
var tall: Array[ShaderMaterial] = [] # what leans
var blocks: Array[Rect2] = []
var sold: Array = [] # those of the blocks whose houses made way for a road
var shadows: Array[PackedVector2Array] = []
var woodless: Array[Rect2] = [] # fields
var shores: Array[PackedVector2Array] = [] # of the water, with a beach
var ground_marks := [] # [shape, colour]: what lies flat on a block
var places := PackedVector2Array() # of trees
var sizes := PackedFloat32Array()
var random := RandomNumberGenerator.new()
var noise := NoiseTexture2D.new()

# The house mesh while it is made.
var points := PackedVector2Array()
var heights := PackedVector2Array()
var colors := PackedColorArray()


func _init() -> void:
	noise.width = 256
	noise.height = 256
	noise.seamless = true
	noise.generate_mipmaps = true
	var kind := FastNoiseLite.new()
	kind.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	kind.frequency = 0.012
	kind.fractal_octaves = 3
	noise.noise = kind
	ground.material = material(preload("res://ground.gdshader"))
	haze.material = material(preload("res://haze.gdshader"))
	for part: MeshInstance2D in [ground, haze]:
		(part.material as ShaderMaterial).set_shader_parameter("noise", noise)
	water.material = material(preload("res://water.gdshader"))
	(water.material as ShaderMaterial).set_shader_parameter("noise", noise)
	houses.material = material(preload("res://raised.gdshader"))
	mill.material = houses.material
	houses.add_child(mill)
	var tree := preload("res://tree.gdshader")
	trees.material = material(tree)
	tree_shadows.material = material(tree)
	(tree_shadows.material as ShaderMaterial).set_shader_parameter("shadow", true)
	tall = [houses.material, trees.material]


static func material(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	return m


# Before a map is opened: what kind of place it is.
func choose(key: String, for_level := "") -> void:
	level = for_level
	look_of = TOWN.merged(PLACES.get(key, {}), true)


# For another map. `bounds`: of its roads.
func build(core: TrafficCore, bounds: Rect2) -> void:
	random.seed = 7
	blocks.assign(core.blocks())
	var land := bounds.grow(BEYOND)
	ground.mesh = plain([land])
	var inner := bounds.grow(-70)
	haze.mesh = plain([
		Rect2(land.position, Vector2(land.size.x, inner.position.y - land.position.y)),
		Rect2(land.position.x, inner.end.y, land.size.x, land.end.y - inner.end.y),
		Rect2(land.position.x, inner.position.y, inner.position.x - land.position.x, inner.size.y),
		Rect2(inner.end.x, inner.position.y, land.end.x - inner.end.x, inner.size.y)])
	(haze.material as ShaderMaterial).set_shader_parameter("inside", Vector4(bounds.position.x, bounds.position.y, bounds.end.x, bounds.end.y))
	places.clear()
	woodless.clear()
	sizes.clear()
	var paint := ground.material as ShaderMaterial
	for i in 3:
		paint.set_shader_parameter(["low", "mid", "high"][i], look_of.grass[i])
	for i in 4:
		(trees.material as ShaderMaterial).set_shader_parameter(["dark_a", "light_a", "dark_b", "light_b"][i], look_of.green[i])
	(houses.material as ShaderMaterial).set_shader_parameter("dark", 1.0 if look_of.dark else 0.0)
	build_blocks()
	flood(core.waters())
	plough(bounds)
	plant(bounds)
	build_yards()


# Beaches, foam and water that gets deeper.
func flood(waters: Array) -> void:
	points.clear()
	heights.clear()
	colors.clear()
	shores.clear()
	var bands := [[7.0, SAND], [2.5, SAND.darkened(0.10)], [0.8, Color(1, 1, 1, 0.9)], [-0.8, Color("8fdcdc")], [-7.0, Color("6cc9d6")], [-18.0, Color("54b4cf")], [-38.0, Color("469fc4")]]
	var ice: bool = look_of.falls == "snow"
	if ice:
		bands = [[7.0, Color("fbfdfe")], [2.5, Color("e4eef4")], [0.0, Color("b9d7e6")], [-1.5, Color("cfe7f2")], [-9.0, Color("dcf0f8")], [-30.0, Color("e7f6fb")]]
	for i in bands.size():
		for area: PackedVector2Array in waters:
			for shape in Geometry2D.offset_polygon(area, bands[i][0], Geometry2D.JOIN_ROUND):
				if i == 0:
					shores.append(shape)
				for k in Geometry2D.triangulate_polygon(shape):
					points.append(shape[k])
					heights.append(Vector2(1.0 if i > 2 else 0.0, 1.0 if i == 2 else 0.0) if not ice else Vector2.ZERO)
					colors.append(bands[i][1])
	if ice:
		for area: PackedVector2Array in waters:
			skaters(area)
	water.mesh = mesh_of(points, heights, colors)


# And the lines they leave.
func skaters(area: PackedVector2Array) -> void:
	var middle := Vector2.ZERO
	for p in area:
		middle += p / area.size()
	for i in 34:
		var at := middle.lerp(area[random.randi() % area.size()], sqrt(random.randf()) * 0.8)
		var way := Vector2.from_angle(random.randf() * TAU)
		if i % 2:
			var line := way.orthogonal() * 0.35
			var far := at + way * random.randf_range(8.0, 26.0)
			fan(PackedVector2Array([at - line, far, at + line]), Color("ffffff"))
		else:
			fan(rounded(Rect2(at - Vector2(0.6, 0.4), Vector2(3.2, 3.2)), 1.6), Color(0.1, 0.2, 0.3, 0.25))
			fan(rounded(Rect2(at - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), 1.5), BRICK[random.randi() % BRICK.size()])
	heights.resize(points.size())


func in_water(at: Vector2) -> bool:
	return shores.any(func(s: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(at, s))


# Call when the roads have changed. Each: {centre, radius} of the middle of the ring road.
func plant_islands(rounds: Array) -> void:
	points.clear()
	colors.clear()
	for ring: Dictionary in rounds:
		var r: float = ring.radius - 2.9
		for band: Array in [[r, Color("b9b5a7")], [r - 0.7, PATH], [r - 2.0, look_of.grass[0]], [r * 0.55, look_of.grass[2]]]:
			if band[0] > 0.5:
				fan(disc(ring.centre, band[0]), band[1])
		for i in 12: # flowers
			var at: Vector2 = ring.centre + Vector2.from_angle(i * TAU / 12.0) * r * 0.62
			fan(disc(at, 0.8), [Color("ed6a5a"), Color("ffc531"), Color("fbf7ee")][i % 3])
	islands.mesh = mesh_of(points, PackedVector2Array(), colors)


static func disc(centre: Vector2, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 28:
		out.append(centre + Vector2.from_angle(i * TAU / 28.0) * radius)
	return out


static func plain(rects: Array) -> ArrayMesh:
	var corners := PackedVector2Array()
	for r: Rect2 in rects:
		var a := r.position
		var b := Vector2(r.end.x, r.position.y)
		var c := Vector2(r.position.x, r.end.y)
		corners.append_array([a, b, r.end, a, r.end, c])
	return mesh_of(corners)


static func mesh_of(corners: PackedVector2Array, uvs := PackedVector2Array(), paint := PackedColorArray()) -> ArrayMesh:
	var m := ArrayMesh.new()
	if corners.is_empty():
		return m
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	if uvs:
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	if paint:
		arrays[Mesh.ARRAY_COLOR] = paint
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


# ---------------------------------------------------------------- Houses

func build_blocks() -> void:
	points.clear()
	heights.clear()
	colors.clear()
	shadows.clear()
	ground_marks.clear()
	var landmark := Landmarks.new(self)
	var special := Landmarks.sites(level, blocks)
	for block in blocks:
		if block in sold:
			continue
		random.seed = hash(block) # the others look the same when one is sold
		if block in special:
			landmark.build(level, block)
			continue
		match look_of.buildings:
			"sheds":
				works(block)
			"mall":
				mall(block)
			"airport":
				terminal(block)
			_:
				homes(block)
		for i in int(block.get_area() / 420.0): # bushes along the edge
			var along := random.randf()
			var side := random.randi() % 4
			var edge := block.grow(-1.4)
			var at := Vector2(along, float(side % 2)) if side < 2 else Vector2(float(side % 2), along)
			tree(edge.position + edge.size * at, random.randf_range(1.1, 1.7))
	houses.mesh = mesh_of(points, heights, colors)
	random.seed = 7
	mill.mesh = mesh_of(landmark.turning, landmark.turning_heights, landmark.turning_colors)
	mill.position = landmark.axle


func homes(block: Rect2) -> void:
	var towers: bool = look_of.buildings == "towers"
	var count := (block.size / float(look_of.plot)).floor().max(Vector2.ONE)
	var plot := block.size / count
	for y in int(count.y):
		for x in int(count.x):
			var site := Rect2(block.position + Vector2(x, y) * plot, plot).grow(-2.6)
			if count.x * count.y > 6 and random.randf() < 0.1: # a garden
				for i in 3:
					tree(site.position + site.size * Vector2(random.randf(), random.randf()), random.randf_range(2.5, 4.0))
			elif towers:
				tower(site.grow(-random.randf_range(0.0, 1.5)))
			else:
				house(site)


func tower(site: Rect2) -> void:
	var h := random.randf_range(11.0, 18.0)
	var tones: Array[Color] = [Color("e9dfcc"), Color("c98f6f"), Color("8fb9cc"), Color("d9d3c7"), Color("b9674f"), Color("6f9fb8")]
	var tone := tones[random.randi() % tones.size()]
	slab(site, h, tone, tone.lightened(0.12))
	if random.randf() < 0.35: # a garden on the roof
		lid(site.grow(-3.5), h + 0.5, Color("8fc06a"))
	elif random.randf() < 0.5: # a smaller part on top
		var top := site.grow(-minf(site.size.x, site.size.y) * 0.24)
		lid(top.grow(0.7), h + 0.5, tone.darkened(0.25))
		lid(top, h + 6.0, tone.lightened(0.25))


# Halls with skylights, and stacks of containers.
func works(block: Rect2) -> void:
	var inner := block.grow(-4.0)
	var along_x := inner.size.x > inner.size.y
	var hall := inner
	if along_x:
		hall.size.y *= 0.62
	else:
		hall.size.x *= 0.62
	var n := maxi(1, int(maxf(hall.size.x, hall.size.y) / 48.0))
	for i in n:
		var part := hall
		if along_x:
			part.size.x = hall.size.x / n - 4.0
			part.position.x += i * hall.size.x / n
		else:
			part.size.y = hall.size.y / n - 4.0
			part.position.y += i * hall.size.y / n
		var tone: Color = SLATE[random.randi() % 4].lerp([Color("8fb3c9"), Color("d9b48a"), Color("a9c2a2")][random.randi() % 3], 0.45)
		slab(part, random.randf_range(8.0, 11.0), tone.lightened(0.3), tone)
		var top := 11.0
		var k := part.position.x + 5.0
		while k < part.end.x - 4.0:
			lid(Rect2(k, part.position.y + 3.0, 2.2, part.size.y - 6.0), top, tone.lightened(0.45))
			k += 8.0
	var yard := inner
	if along_x:
		yard.position.y = hall.end.y + 3.0
		yard.size.y = inner.end.y - yard.position.y
	else:
		yard.position.x = hall.end.x + 3.0
		yard.size.x = inner.end.x - yard.position.x
	var size := Vector2(12.0, 2.6) if along_x else Vector2(2.6, 12.0)
	var y := yard.position.y
	while y + size.y < yard.end.y:
		var x := yard.position.x
		while x + size.x < yard.end.x:
			if random.randf() < 0.65:
				slab(Rect2(Vector2(x, y), size), random.randf_range(2.6, 5.4), BRICK[random.randi() % BRICK.size()])
			x += size.x + 1.0
		y += size.y + 1.0


# One large building with a full car park.
func mall(block: Rect2) -> void:
	var inner := block.grow(-4.0)
	if minf(inner.size.x, inner.size.y) < 30.0:
		homes(block)
		return
	var building := Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.55))
	slab(building, 9.0, Color("f6efe0"), Color("e4e6e3"))
	lid(building.grow(-6.0), 9.5, Color("d2dadb"))
	lid(Rect2(building.get_center() - Vector2(9, 5), Vector2(18, 10)), 12.0, Color("8cc3d6")) # a glass roof
	lid(Rect2(building.position.x + 3, building.end.y - 4, building.size.x - 6, 3), 9.6, Color("e3674f"))
	park(Rect2(inner.position.x, building.end.y + 5.0, inner.size.x, inner.end.y - building.end.y - 5.0))


func park(area: Rect2) -> void:
	mark(area, Color("8b939c"))
	var y := area.position.y + 1.0
	while y + 5.0 < area.end.y:
		var x := area.position.x + 1.5
		while x + 2.6 < area.end.x:
			mark(Rect2(x - 0.5, y, 0.2, 5.0), Color("dfe2e0"))
			if random.randf() < 0.75:
				var car := Rect2(x, y + 0.3, 1.9, 4.4)
				var paint: Color = [Color("fafaf5"), Color("ed5449"), Color("3382e6"), Color("fcc433"), Color("29a899"), Color("404d66")][random.randi() % 6]
				mark(Rect2(car.position + Vector2(0.4, 0.5), car.size), Color(0.1, 0.16, 0.2, 0.3))
				mark(car, paint)
				mark(Rect2(car.position + Vector2(0.2, 1.1), Vector2(1.5, 2.4)), Color("213349"))
				mark(Rect2(car.position + Vector2(0.25, 1.7), Vector2(1.4, 1.3)), paint.lightened(0.1))
			x += 2.8
		y += 11.0 if int((y - area.position.y) / 5.0) % 2 else 5.4


# A terminal with aeroplanes in front of it.
func terminal(block: Rect2) -> void:
	var inner := block.grow(-4.0)
	if minf(inner.size.x, inner.size.y) < 45.0:
		homes(block)
		return
	mark(inner, Color("b9bfc4"))
	var building := Rect2(inner.position, Vector2(inner.size.x, minf(inner.size.y * 0.3, 26.0)))
	slab(building, 10.0, Color("cfe3ea"), Color("eef1f1"))
	lid(Rect2(building.position.x + 4, building.get_center().y - 2, building.size.x - 8, 4), 11.0, Color("8cc3d6"))
	var x := inner.position.x + 22.0
	while x + 20.0 < inner.end.x:
		mark(Rect2(x - 0.3, building.end.y, 0.6, inner.end.y - building.end.y), Color("f3cf4d"))
		plane(Vector2(x, building.end.y + 24.0), BRICK[random.randi() % BRICK.size()])
		x += 40.0


func plane(nose_down_from: Vector2, stripe: Color) -> void:
	for pass_ in 2: # its shadow first
		var at := nose_down_from + (Vector2(4, 5) if pass_ == 0 else Vector2.ZERO)
		var white := Color(0.1, 0.16, 0.2, 0.28) if pass_ == 0 else Color("fbfbf8")
		var body := rounded(Rect2(at + Vector2(-2.1, -17), Vector2(4.2, 34)), 2.1)
		var wings := PackedVector2Array([at + Vector2(0, -5), at + Vector2(17, 6), at + Vector2(17, 9), at + Vector2(0, 3), at + Vector2(-17, 9), at + Vector2(-17, 6)])
		var tail := PackedVector2Array([at + Vector2(0, 11), at + Vector2(6.5, 16), at + Vector2(6.5, 18), at + Vector2(0, 15.5), at + Vector2(-6.5, 18), at + Vector2(-6.5, 16)])
		for shape: PackedVector2Array in [wings, tail, body]:
			ground_marks.append([shape, white if shape == body or pass_ == 0 else Color("dfe5e8")])
		if pass_:
			ground_marks.append([rounded(Rect2(at + Vector2(-0.5, 10), Vector2(1.0, 8)), 0.4), stripe])
			ground_marks.append([rounded(Rect2(at + Vector2(-1.4, -15.4), Vector2(2.8, 1.4)), 0.6), Color("213349")])


# Something flat on the ground of a block.
func mark(area: Rect2, color: Color) -> void:
	ground_marks.append([PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]), color])


static func corners(r: Rect2) -> Array[Vector2]:
	return [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]


# A flat piece of roof.
func lid(r: Rect2, h: float, color: Color) -> void:
	face(corners(r), [h, h, h, h], color, [-1.0, -1.0, -1.0, -1.0])


func walls(r: Rect2, h: float, color: Color) -> void:
	var c := corners(r)
	var light: Array[float] = [0.92, 0.80, 0.74, 0.98] # north, east, south, west: the sun is in the north-west
	for i in 4:
		var long := c[i].distance_to(c[(i + 1) % 4])
		face([c[i], c[(i + 1) % 4], c[(i + 1) % 4], c[i]], [0.0, 0.0, h, h], color * light[i], [-2.0, -2.0 - long, -2.0 - long, -2.0])


func shade(c: Array[Vector2], h: float) -> PackedVector2Array:
	var outline := PackedVector2Array(c)
	for p in c:
		outline.append(p + SUN * minf(h, TALLEST))
	return outline


# A building with a flat roof.
func slab(r: Rect2, h: float, wall: Color, roof := Color.TRANSPARENT) -> void:
	walls(r, h, wall)
	if roof.a == 0.0:
		roof = wall.darkened(0.06)
	lid(r, h, roof.lightened(0.18))
	lid(r.grow(-0.9), h, roof)
	if minf(r.size.x, r.size.y) > 7.0:
		for i in 1 + int(r.get_area() / 260.0):
			var at := r.position + (r.size - Vector2(6, 6)) * Vector2(random.randf(), random.randf()) + Vector2(2, 2)
			lid(Rect2(at, Vector2(random.randf_range(1.6, 3.0), random.randf_range(1.6, 2.6))), h + 1.0, roof.lightened(0.4))
	shadows.append(Geometry2D.convex_hull(shade(corners(r), h)))


func house(site: Rect2) -> void:
	var wide := site.size.x > site.size.y if absf(site.size.x - site.size.y) > 3.0 else random.randf() < 0.5
	var shrink := Vector2(random.randf_range(0.0, 1.2), random.randf_range(1.5, 3.5))
	var r := site.grow_individual(-shrink.x, -shrink.y, -shrink.x, -shrink.y) if wide else site.grow_individual(-shrink.y, -shrink.x, -shrink.y, -shrink.x)
	var wall := WALLS[random.randi() % WALLS.size()]
	if random.randf() < look_of.flat:
		slab(r, random.randf_range(9.0, 14.0), wall, Color("bcc4ca"))
		return
	var roof: Color = look_of.roofs[random.randi() % look_of.roofs.size()]
	var h := random.randf_range(5.0, 8.0)
	var top := h + 4.0
	walls(r, h, wall)
	var outline := shade(corners(r), h)
	var middle := r.get_center()
	var e := r.grow(0.7) # the eaves
	var c := corners(e)
	var a := Vector2(e.position.x, middle.y) if wide else Vector2(middle.x, e.position.y)
	var b := Vector2(e.end.x, middle.y) if wide else Vector2(middle.x, e.end.y)
	var down := (e.size.y if wide else e.size.x) / 2.0
	if wide:
		face([c[0], c[1], b, a], [h, h, top, top], roof.lightened(0.10), [down, down, 0.0, 0.0])
		face([c[3], c[2], b, a], [h, h, top, top], roof.darkened(0.16), [down, down, 0.0, 0.0])
	else:
		face([c[0], c[3], b, a], [h, h, top, top], roof.lightened(0.10), [down, down, 0.0, 0.0])
		face([c[1], c[2], b, a], [h, h, top, top], roof.darkened(0.16), [down, down, 0.0, 0.0])
	for ridge in [a, b]:
		outline.append(ridge + SUN * top)
	var chimney := a.lerp(b, 0.25) + (Vector2(0, down * 0.35) if wide else Vector2(down * 0.35, 0))
	var s := 0.8
	lid(Rect2(chimney - Vector2(s, s), Vector2(s, s) * 2.0), top, Color("8d5b4c"))
	shadows.append(Geometry2D.convex_hull(outline))


func face(corners: Array, height: Array, color: Color, down: Array) -> void:
	color.a = 1.0
	for i: int in [0, 1, 2, 0, 2, 3]:
		points.append(corners[i])
		heights.append(Vector2(height[i], down[i]))
		colors.append(color)


# One mesh, because hundreds of separate shapes would each be a call to the graphics chip.
func build_yards() -> void:
	points.clear()
	colors.clear()
	for block in blocks:
		if block in sold:
			continue
		fan(rounded(block, 5.0), PATH)
		fan(rounded(block.grow(-1.2), 4.0), look_of.yard)
	for mark_: Array in ground_marks:
		fan(mark_[0], mark_[1])
	for shape in shadows:
		fan(shape, Color(0.10, 0.22, 0.24, 0.24))
	yards.mesh = mesh_of(points, PackedVector2Array(), colors)


func fan(shape: PackedVector2Array, color: Color) -> void:
	for i in range(2, shape.size()):
		points.append_array([shape[0], shape[i - 1], shape[i]])
		colors.append_array([color, color, color])


static func rounded(r: Rect2, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var inner := r.grow(-minf(radius, minf(r.size.x, r.size.y) / 2.0))
	var corners: Array[Vector2] = [inner.end, Vector2(inner.position.x, inner.end.y), inner.position, Vector2(inner.end.x, inner.position.y)]
	for c in 4:
		for i in 7:
			out.append(corners[c] + Vector2.from_angle((c + i / 6.0) * PI / 2.0) * (r.end.x - inner.end.x))
	return out


# ---------------------------------------------------------------- Trees

func tree(at: Vector2, radius: float) -> void:
	places.append(at)
	sizes.append(radius)


# Fields with their furrows, away from the middle of the map.
func plough(bounds: Rect2) -> void:
	points.clear()
	colors.clear()
	var crops: Array[Color] = [Color("e8cf72"), Color("d9b95c"), Color("a9c95a"), Color("c7b27a"), Color("8fbf5a")]
	for i in int(look_of.fields):
		var size := Vector2(random.randf_range(60, 120), random.randf_range(45, 85))
		var at := bounds.position + (bounds.size - size) * Vector2(random.randf(), random.randf())
		var field := Rect2(at, size)
		if blocks.any(func(b: Rect2) -> bool: return b.grow(8).intersects(field)) or woodless.any(func(f: Rect2) -> bool: return f.intersects(field)) or field.grow(20).has_point(bounds.get_center()) or corners(field).any(in_water) or in_water(field.get_center()):
			continue
		var crop := crops[random.randi() % crops.size()]
		fan(rounded(field, 6.0), crop)
		var y := field.position.y + 4.0
		while y < field.end.y - 3.0:
			fan(rounded(Rect2(field.position.x + 3.0, y, field.size.x - 6.0, 1.7), 0.8), crop.darkened(0.12))
			y += 4.6
		woodless.append(field)
	fields.mesh = mesh_of(points, PackedVector2Array(), colors)


# Small woods with meadows between them.
func plant(bounds: Rect2) -> void:
	var woods := FastNoiseLite.new()
	woods.frequency = 0.007
	woods.seed = 3
	var area := bounds.grow(40)
	var step := maxf(11.0, sqrt(area.get_area() / 6000.0))
	var y := area.position.y
	while y < area.end.y:
		var x := area.position.x
		while x < area.end.x:
			var at := Vector2(x, y) + Vector2(random.randf(), random.randf()) * step
			var chance := smoothstep(0.12, 0.42, woods.get_noise_2dv(at)) * 0.85 * float(look_of.woods) + 0.03
			if random.randf() < chance and not blocks.any(func(b: Rect2) -> bool: return b.grow(6).has_point(at)) and not woodless.any(func(f: Rect2) -> bool: return f.has_point(at)) and not in_water(at):
				tree(at, random.randf_range(3.0, 5.6))
			x += step
		y += step


# Trees stand aside for roads. Returns those that had to go since the last time.
func clear_roads(core: TrafficCore, was_standing := PackedByteArray()) -> Dictionary:
	var hidden := core.on_roads(places, 4.5)
	var buffer := PackedFloat32Array()
	var gone := PackedVector2Array()
	for i in places.size():
		if hidden[i]:
			if was_standing.size() == places.size() and was_standing[i]:
				gone.append(places[i])
			hidden[i] = 0
			continue
		hidden[i] = 1
		var d := sizes[i] * 2.2
		buffer.append_array([d, 0, 0, places[i].x, 0, d, 0, places[i].y, fposmod(places[i].x * 0.37, 1.0), fposmod(places[i].y * 0.73, 1.0), 0, 1])
	for shapes: MultiMeshInstance2D in [tree_shadows, trees]:
		@warning_ignore("integer_division")
		shapes.multimesh.instance_count = buffer.size() / 12
		if buffer:
			shapes.multimesh.buffer = buffer
	return {"standing": hidden, "gone": gone}


# Less to draw, for a phone that cannot keep up. 0: everything, 1: no shadows of trees and a still haze, 2: plain meadows too.
func simplify(level: int) -> void:
	tree_shadows.visible = level < 1
	(haze.material as ShaderMaterial).set_shader_parameter("simple", level >= 1)
	(ground.material as ShaderMaterial).set_shader_parameter("simple", level >= 2)


# Lets the wind blow.
func breathe(now: float) -> void:
	(haze.material as ShaderMaterial).set_shader_parameter("now", now)
	(trees.material as ShaderMaterial).set_shader_parameter("now", now)
	(water.material as ShaderMaterial).set_shader_parameter("now", now)
	mill.rotation = now * 0.7


# The camera has moved.
func look(middle: Vector2, zoom: float) -> void:
	for m in tall:
		m.set_shader_parameter("middle", middle)
		m.set_shader_parameter("lean", minf(zoom / 1100.0, 0.009))
