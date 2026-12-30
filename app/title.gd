extends Control
# The title screen, over a town that lives. Its road is drawn here, with cars that drive under the name.

signal started

const UI := preload("res://ui.gd")
const Feel := preload("res://feel.gd")
const MapView := preload("res://map_view.gd")
const NAME := "City Traffic"
const SIZE := 118 # of the letters
const CARS: Array[Color] = [Color("ed5449"), Color("3382e6"), Color("fcc433"), Color("29a899"), Color("fafaf5"), Color("9e78d9"), Color("f58c3d")]
const GAP := 96.0 # between the cars

var map: MapView
var age := 0.0 # seconds
var styles: Dictionary[Array, StyleBoxFlat] = {}
var start := UI.button("Play", leave, "", UI.YELLOW)
var sound_button := UI.button("", switch_to.bind("sound"))
var music_button := UI.button("", switch_to.bind("music"))


func _init(for_map: MapView) -> void:
	map = for_map
	mouse_filter = MOUSE_FILTER_STOP


func _ready() -> void:
	start.custom_minimum_size = Vector2(280, 104)
	start.add_theme_font_size_override("font_size", 44)
	add_child(start)
	start.set_anchors_and_offsets_preset(PRESET_CENTER)
	start.grow_horizontal = GROW_DIRECTION_BOTH
	start.position.y += 128
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(sound_button)
	row.add_child(music_button)
	add_child(row)
	row.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 12)
	row.grow_horizontal = GROW_DIRECTION_BEGIN
	row.grow_vertical = GROW_DIRECTION_BEGIN
	show_sound()
	start.modulate.a = 0.0
	start.create_tween().tween_property(start, "modulate:a", 1.0, 0.4).set_delay(0.9)


func leave() -> void:
	started.emit()


func switch_to(what: String) -> void:
	Feel.switch(what)
	show_sound()


func show_sound() -> void:
	sound_button.text = "Sound %s" % ("on" if Feel.on else "off")
	music_button.text = "Music %s" % ("on" if Feel.music_on else "off")


# The camera wanders in a slow loop.
func _process(delta: float) -> void:
	age += delta
	var reach := map.bounds.size * 0.17
	var at := map.bounds.get_center() + Vector2(sin(age * 0.05), sin(age * 0.037 + 1.0)) * reach
	map.show_at(MapView.OPENING * 0.75, map.size / 2 - at * MapView.OPENING * 0.75)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.20, 0.30, 0.22))
	var wide := UI.FONT.get_string_size(NAME, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
	var base := Vector2((size.x - wide) / 2, size.y * 0.42)
	draw_road(base.y + 44)
	var x := base.x
	for pass_ in 3: # shadow, rim, letters
		x = base.x
		for i in NAME.length():
			var t := clampf((age - 0.1 - i * 0.05) / 0.45, 0.0, 1.0)
			var drop := (1.0 - (1.0 + 2.7 * pow(t - 1.0, 3) + 1.7 * pow(t - 1.0, 2))) * -260.0 # overshoots a little
			var at := Vector2(x, base.y + drop + (sin(age * 1.6 + i * 0.5) * 3.0 if t >= 1.0 else 0.0))
			var letter := NAME[i]
			if pass_ == 0:
				draw_string_outline(UI.FONT, at + Vector2(0, 9), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 30, Color(0.08, 0.16, 0.24, 0.35 * t))
			elif pass_ == 1:
				draw_string_outline(UI.FONT, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 28, Color(UI.INK, minf(t * 3.0, 1.0)))
			else:
				draw_string(UI.FONT, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Color(UI.YELLOW if i < 4 else Color.WHITE, minf(t * 3.0, 1.0)))
			x += UI.FONT.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x


func draw_road(y: float) -> void:
	var there := size.x * clampf(age / 0.6, 0.0, 1.0)
	draw_rect(Rect2(0, y - 25, there, 50), Color("e7e0ce"))
	draw_rect(Rect2(0, y - 20, there, 40), Color("566172"))
	for i in int(there / 40.0) + 1:
		draw_rect(Rect2(i * 40, y - 1.5, 20, 3), Color(1, 1, 1, 0.85))
	if age < 0.6:
		return
	var n := int(size.x / GAP) + 3
	for side: int in [1, -1]:
		var moved := (age - 0.6) * (92.0 if side > 0 else 74.0)
		for i in n:
			var k := i + floori(moved / GAP) * -1 # the same car keeps its number while it drives
			if posmod(k * 7 + side, 5) == 0: # a hole in the traffic
				continue
			var x := i * GAP + fmod(moved, GAP) - GAP
			car(Vector2(x if side > 0 else size.x - x, y + 10 * side), side, CARS[posmod(k * 3 + side, CARS.size())])


func car(at: Vector2, side: int, paint: Color) -> void:
	box(at + Vector2(1.5, 2.5), Vector2(35, 14), 5, Color(0.08, 0.13, 0.20, 0.35))
	box(at, Vector2(35, 14), 5, paint)
	box(at - Vector2(2 * side, 0), Vector2(21, 11), 3, Color("213349"))
	box(at - Vector2(3 * side, 0), Vector2(12, 10), 3, paint.lightened(0.12))
	for lamp: float in [-4.5, 4.5]:
		box(at + Vector2(16 * side, lamp), Vector2(3, 3), 1, Color("fff6c8"))


func box(middle: Vector2, room: Vector2, radius: int, color: Color) -> void:
	if not styles.has([color, radius]):
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(radius)
		styles[[color, radius]] = style
	draw_style_box(styles[[color, radius]], Rect2(middle - room / 2, room))
