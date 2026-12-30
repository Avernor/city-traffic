extends CPUParticles2D
# Snow or leaves that drift over the screen.

const Scenery := preload("res://scenery.gd")


# kind: "snow", "leaves" or nothing.
func fall(kind: String) -> void:
	emitting = kind != ""
	visible = emitting
	if not emitting:
		return
	var leaves := kind == "leaves"
	amount = 26 if leaves else 90
	lifetime = 9.0
	preprocess = 9.0
	emission_shape = EMISSION_SHAPE_RECTANGLE
	direction = Vector2(0.45, 1)
	spread = 18.0
	gravity = Vector2.ZERO
	initial_velocity_min = 45.0
	initial_velocity_max = 95.0
	angular_velocity_min = -140.0 if leaves else 0.0
	angular_velocity_max = 140.0 if leaves else 0.0
	angle_max = 360.0
	scale_amount_min = 0.5
	scale_amount_max = 1.0
	texture = flake(leaves)
	var paints := Gradient.new()
	paints.colors = PackedColorArray([Color("d9602f"), Color("f0b43c")]) if leaves else PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.75)])
	color_initial_ramp = paints
	settle()
	restart()


static func flake(leaf: bool) -> ImageTexture:
	var image := Image.create(16, 16, true, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var p := (Vector2(x, y) - Vector2(7.5, 7.5)) / 7.5
			var d := absf(p.x) + p.y * p.y * 0.9 + absf(p.y) * 0.1 if leaf else p.length()
			image.set_pixel(x, y, Color(1, 1, 1, clampf((1.0 - d) * (4.0 if leaf else 2.0), 0.0, 1.0)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _ready() -> void:
	emitting = false
	(get_parent() as Control).resized.connect(settle)


func settle() -> void:
	var room := (get_parent() as Control).size
	position = room / 2 - Vector2(room.x * 0.1, room.y * 0.35)
	emission_rect_extents = room * 0.75
