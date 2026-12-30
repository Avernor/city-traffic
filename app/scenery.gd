extends RefCounted
# Everything around the roads that is only there to look at: meadows, houses, trees and the clouds at the edge.
# Houses stand only where the core has a block, because the player learns from them where nothing can be built.

const PLOT := 19.0 # metres, about
const BEYOND := 900.0 # how far the land goes on
const SUN := Vector2(0.5, 0.65) # length of a shadow for each metre of height
const ROOFS: Array[Color] = [Color("e3674f"), Color("d98548"), Color("c9544a"), Color("3f8f96"), Color("e9a94c"), Color("6a7fa8")]
const WALLS: Array[Color] = [Color("fbf0d8"), Color("f3dcc0"), Color("e9ecec")]
const YARD := Color("cfe3a0")
const PATH := Color("ece2c8")

var ground := MeshInstance2D.new()
var yards := MeshInstance2D.new() # and their shadows
var houses := MeshInstance2D.new()
var tree_shadows := MultiMeshInstance2D.new()
var trees := MultiMeshInstance2D.new()
var haze := MeshInstance2D.new()
var raised: ShaderMaterial
var tall: Array[ShaderMaterial] = [] # what leans
var blocks: Array[Rect2] = []
var shadows: Array[PackedVector2Array] = []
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
	houses.material = material(preload("res://raised.gdshader"))
	var tree := preload("res://tree.gdshader")
	trees.material = material(tree)
	tree_shadows.material = material(tree)
	(tree_shadows.material as ShaderMaterial).set_shader_parameter("shadow", true)
	tall = [houses.material, trees.material]


static func material(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	return m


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
	sizes.clear()
	build_houses()
	plant(bounds)
	build_yards()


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

func build_houses() -> void:
	points.clear()
	heights.clear()
	colors.clear()
	shadows.clear()
	for block in blocks:
		var count := (block.size / PLOT).floor().max(Vector2.ONE)
		var plot := block.size / count
		for y in int(count.y):
			for x in int(count.x):
				var site := Rect2(block.position + Vector2(x, y) * plot, plot).grow(-2.6)
				if count.x * count.y > 6 and random.randf() < 0.1: # a garden
					for i in 3:
						tree(site.position + site.size * Vector2(random.randf(), random.randf()), random.randf_range(2.5, 4.0))
					continue
				house(site)
		for i in int(block.get_area() / 420.0): # bushes along the edge
			var along := random.randf()
			var side := random.randi() % 4
			var edge := block.grow(-1.4)
			var at := Vector2(along, float(side % 2)) if side < 2 else Vector2(float(side % 2), along)
			tree(edge.position + edge.size * at, random.randf_range(1.1, 1.7))
	houses.mesh = mesh_of(points, heights, colors)


func house(site: Rect2) -> void:
	var wide := site.size.x > site.size.y if absf(site.size.x - site.size.y) > 3.0 else random.randf() < 0.5
	var shrink := Vector2(random.randf_range(0.0, 1.2), random.randf_range(1.5, 3.5))
	var r := site.grow_individual(-shrink.x, -shrink.y, -shrink.x, -shrink.y) if wide else site.grow_individual(-shrink.y, -shrink.x, -shrink.y, -shrink.x)
	var wall := WALLS[random.randi() % WALLS.size()]
	var roof := ROOFS[random.randi() % ROOFS.size()]
	var flat_roof := random.randf() < 0.2
	var h := random.randf_range(9.0, 14.0) if flat_roof else random.randf_range(5.0, 8.0)
	var top := h + (0.0 if flat_roof else 4.0)
	var c: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var light: Array[float] = [0.92, 0.80, 0.74, 0.98] # north, east, south, west: the sun is in the north-west
	for i in 4:
		face([c[i], c[(i + 1) % 4], c[(i + 1) % 4], c[i]], [0.0, 0.0, h, h], wall * light[i], [-1.0, -1.0, -1.0, -1.0])
	var outline := PackedVector2Array(c)
	for p in c:
		outline.append(p + SUN * h)
	var middle := r.get_center()
	if flat_roof:
		face(c, [h, h, h, h], Color("d5d9dc"), [-1.0, -1.0, -1.0, -1.0])
		var rim := r.grow(-0.9)
		face([rim.position, Vector2(rim.end.x, rim.position.y), rim.end, Vector2(rim.position.x, rim.end.y)], [h, h, h, h], Color("bcc4ca"), [-1.0, -1.0, -1.0, -1.0])
		var box := Rect2(middle + Vector2(random.randf_range(-3, 1), random.randf_range(-3, 1)), Vector2(2.6, 2.0))
		face([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)], [h + 1, h + 1, h + 1, h + 1], Color("eef1f2"), [-1.0, -1.0, -1.0, -1.0])
	else:
		var e := r.grow(0.7) # the eaves
		c = [e.position, Vector2(e.end.x, e.position.y), e.end, Vector2(e.position.x, e.end.y)]
		var a := Vector2(e.position.x, middle.y) if wide else Vector2(middle.x, e.position.y)
		var b := Vector2(e.end.x, middle.y) if wide else Vector2(middle.x, e.end.y)
		var down := (e.size.y if wide else e.size.x) / 2.0
		if wide:
			face([c[0], c[1], b, a], [h, h, top, top], roof.lightened(0.10), [down, down, 0.0, 0.0])
			face([c[3], c[2], b, a], [h, h, top, top], roof.darkened(0.16), [down, down, 0.0, 0.0])
		else:
			face([c[0], c[3], b, a], [h, h, top, top], roof.lightened(0.10), [down, down, 0.0, 0.0])
			face([c[1], c[2], b, a], [h, h, top, top], roof.darkened(0.16), [down, down, 0.0, 0.0])
		outline.append(a + SUN * top)
		outline.append(b + SUN * top)
		var chimney := a.lerp(b, 0.25) + (Vector2(0, down * 0.35) if wide else Vector2(down * 0.35, 0))
		var s := 0.8
		face([chimney + Vector2(-s, -s), chimney + Vector2(s, -s), chimney + Vector2(s, s), chimney + Vector2(-s, s)], [top, top, top, top], Color("8d5b4c"), [-1.0, -1.0, -1.0, -1.0])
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
		fan(rounded(block, 5.0), PATH)
		fan(rounded(block.grow(-1.2), 4.0), YARD)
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
			var chance := smoothstep(0.12, 0.42, woods.get_noise_2dv(at)) * 0.85 + 0.03
			if random.randf() < chance and not blocks.any(func(b: Rect2) -> bool: return b.grow(6).has_point(at)):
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


# The camera has moved.
func look(middle: Vector2, zoom: float) -> void:
	for m in tall:
		m.set_shader_parameter("middle", middle)
		m.set_shader_parameter("lean", minf(zoom / 1100.0, 0.009))
