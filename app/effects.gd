extends Node2D
# Short movements on the map that answer what the player does. They only decorate: the roads have changed already.

const MapView := preload("res://map_view.gd")
const UI := preload("res://ui.gd")
const UNCOVER := 0.55 # seconds
const CRUMBLE := 0.8

var noise: Texture2D


# Roads as they are, to compare later.
static func survey(core: TrafficCore) -> Array[Dictionary]:
	var roads: Array[Dictionary] = []
	for i in core.road_count():
		roads.append(MapView.road_of(core, i))
	return roads


# Shows how the roads became what they are now.
func compare(before: Array[Dictionary], after: Array[Dictionary]) -> void:
	for road in missing(after, before):
		uncover(road)
	for road in missing(before, after):
		crumble(road)


# Those of `some` that are not in `others`, not even as a part of a longer road.
static func missing(some: Array[Dictionary], others: Array[Dictionary]) -> Array[Dictionary]:
	var known := {}
	for road in others:
		known[[road.line, road.lanes, road.flow, road.height]] = true
	var out: Array[Dictionary] = []
	for road in some:
		if known.has([road.line, road.lanes, road.flow, road.height]):
			continue
		var line: PackedVector2Array = road.line
		@warning_ignore("integer_division")
		var k := line.size() / 2
		var place := (line[k - 1] + line[k]) / 2
		if not others.any(func(o: Dictionary) -> bool: return o.lanes == road.lanes and o.height == road.height and beside(place, o.line)):
			out.append(road)
	return out


static func beside(place: Vector2, line: PackedVector2Array) -> bool:
	for i in range(1, line.size()):
		if Geometry2D.get_closest_point_to_segment(place, line[i - 1], line[i]).distance_to(place) < 1.0:
			return true
	return false


func strip(road: Dictionary, kind: int, seconds: float) -> MeshInstance2D:
	var shape := MeshInstance2D.new()
	shape.mesh = MapView.strip(road.line, road.half / 3.5)
	var look := MapView.shader_material(preload("res://works.gdshader"))
	look.set_shader_parameter("kind", kind)
	look.set_shader_parameter("noise", noise)
	look.set_shader_parameter("half_width", road.half + 1.0)
	look.set_shader_parameter("length_m", length(road.line))
	shape.material = look
	add_child(shape)
	var tween := shape.create_tween()
	tween.tween_method(func(t: float) -> void: look.set_shader_parameter("done", t), 0.0, 1.0, seconds)
	tween.tween_callback(shape.queue_free)
	return shape


static func length(line: PackedVector2Array) -> float:
	var sum := 0.0
	for i in range(1, line.size()):
		sum += line[i - 1].distance_to(line[i])
	return sum


func uncover(road: Dictionary) -> void:
	strip(road, 1, UNCOVER)
	var line: PackedVector2Array = road.line
	# Dust where the work has got to.
	var dust := puff(line[0], 26, Color(0.93, 0.87, 0.72, 0.9), road.half)
	dust.one_shot = false
	dust.explosiveness = 0.0
	dust.lifetime = 0.5
	dust.local_coords = false
	var total := length(line)
	var tween := dust.create_tween()
	tween.tween_method(func(t: float) -> void: dust.position = along(line, t * total), 0.0, 1.0, UNCOVER)
	tween.tween_callback(func() -> void: dust.emitting = false)
	for end: Vector2 in [line[0], line[-1]]:
		ring(end, UNCOVER if end == line[-1] else 0.0)


func crumble(road: Dictionary) -> void:
	strip(road, 2, CRUMBLE)
	var line: PackedVector2Array = road.line
	var total := length(line)
	for i in mini(int(total / 22.0) + 1, 14):
		puff(along(line, (i + 0.5) * total / minf(int(total / 22.0) + 1, 14)), 7, Color(0.62, 0.60, 0.56, 0.9), road.lanes * 3.0)


static func along(line: PackedVector2Array, distance: float) -> Vector2:
	for i in range(1, line.size()):
		var piece := line[i - 1].distance_to(line[i])
		if distance <= piece:
			return line[i - 1].move_toward(line[i], distance)
		distance -= piece
	return line[-1]


func leaves(places: PackedVector2Array) -> void:
	for i in mini(places.size(), 16):
		puff(places[i], 9, Color(0.40, 0.68, 0.36), 3.0)


# A ring that spreads from a place.
func ring(at: Vector2, delay := 0.0, color := Color.WHITE, reach := 16.0) -> void:
	var circle := Line2D.new()
	for i in 33:
		circle.add_point(Vector2.from_angle(i * TAU / 32))
	circle.default_color = color
	circle.width = 0.22
	circle.position = at
	circle.scale = Vector2(3, 3)
	circle.modulate.a = 0.0
	add_child(circle)
	var tween := circle.create_tween()
	tween.tween_interval(delay)
	tween.tween_property(circle, "modulate:a", 1.0, 0.01)
	tween.tween_property(circle, "scale", Vector2(reach, reach), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(circle, "modulate:a", 0.0, 0.45)
	tween.tween_callback(circle.queue_free)


# A block of houses comes down.
func dust(block: Rect2) -> void:
	for i in 3:
		puff(block.position + block.size * Vector2(0.2 + 0.3 * i, 0.5), 24, Color("cbb89a"), minf(block.size.x, block.size.y) * 0.4)


func puff(at: Vector2, amount: int, color: Color, spread: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = at
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.9
	p.lifetime = 0.7
	p.texture = dot()
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = spread
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 14.0
	p.damping_min = 12.0
	p.damping_max = 18.0
	p.scale_amount_min = 0.06
	p.scale_amount_max = 0.16
	p.color = color
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


static var _dot: GradientTexture2D


static func dot() -> Texture2D:
	if not _dot:
		_dot = GradientTexture2D.new()
		_dot.width = 32
		_dot.height = 32
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(1.0, 0.5)
		_dot.gradient = Gradient.new()
		_dot.gradient.set_color(0, Color.WHITE)
		_dot.gradient.set_color(1, Color(1, 1, 1, 0))
		_dot.gradient.add_point(0.8, Color.WHITE)
	return _dot


# A price that floats up from the place where the money went.
static func price(on: Control, at: Vector2, text: String, color: Color, stay := 0.0) -> void:
	var tag := UI.label(text, 38, color)
	tag.add_theme_color_override("font_outline_color", Color.WHITE)
	tag.add_theme_constant_override("outline_size", 12)
	on.add_child(tag)
	tag.position = at - tag.get_minimum_size() / 2
	UI.pop(tag)
	var tween := tag.create_tween()
	tween.tween_property(tag, "position:y", tag.position.y - 90, 1.3 + stay).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(tag, "modulate:a", 0.0, 0.5).set_delay(0.8 + stay)
	tween.tween_callback(tag.queue_free)


static func confetti(on: Control) -> void:
	for side: float in [0.0, 1.0]:
		var p := CPUParticles2D.new()
		p.position = on.size * Vector2(side, 0.75)
		p.amount = 90
		p.one_shot = true
		p.explosiveness = 0.75
		p.lifetime = 2.6
		p.direction = Vector2(0.75 - 1.5 * side, -1)
		p.spread = 26.0
		p.gravity = Vector2(0, 620)
		p.initial_velocity_min = 550.0
		p.initial_velocity_max = 1050.0
		p.damping_min = 60.0
		p.damping_max = 160.0
		p.angular_velocity_min = -500.0
		p.angular_velocity_max = 500.0
		p.angle_max = 360.0
		p.scale_amount_min = 7.0
		p.scale_amount_max = 14.0
		var paints := Gradient.new()
		paints.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		paints.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8])
		paints.colors = PackedColorArray([Color("ffc531"), Color("e3674f"), Color("2f7de1"), Color("1f9d61"), Color("9b6fd6")])
		p.color_initial_ramp = paints
		on.add_child(p)
		p.emitting = true
		p.finished.connect(p.queue_free)
