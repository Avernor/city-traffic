extends Control
# The levels as stops along one winding road, through the kinds of places they are in. Solved ones show their stars,
# a few are open, and the rest is under lock.

signal picked(key: String)
signal closed

const UI := preload("res://ui.gd")
const Levels := preload("res://levels.gd")
const Progress := preload("res://progress.gd")
const Tools := preload("res://tools.gd")
const Scenery := preload("res://scenery.gd")
const Stars := preload("res://level.gd").Stars
const TOP := 100.0 # under the heading
const STEP := 214.0 # from stop to stop
const SIGN := 92.0

var scroll := ScrollContainer.new()
var road := HBoxContainer.new()
var total := UI.label("", 30, Color.WHITE)
var cards: Dictionary[String, Button] = {}


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	road.add_theme_constant_override("separation", 0)
	road.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.add_child(road)
	var bar := PanelContainer.new()
	var style := UI.box(UI.INK, 10)
	style.set_corner_radius_all(0)
	style.content_margin_left = 24
	bar.add_theme_stylebox_override("panel", style)
	add_child(bar)
	bar.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	bar.z_index = 3
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	var heading := UI.label("Choose a level", 38, Color.WHITE)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(heading)
	var star := TextureRect.new()
	star.texture = preload("res://icons/star.svg")
	star.modulate = UI.YELLOW
	star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(star)
	top.add_child(total)
	var back := UI.button("Back", closed.emit)
	back.custom_minimum_size.y = 76
	top.add_child(back)
	bar.add_child(top)


# Brings the road up to date and shows it at `key`.
func open(key: String) -> void:
	for old in road.get_children():
		road.remove_child(old)
		old.queue_free()
	cards.clear()
	total.text = "%d of %d" % [Progress.total(), Levels.ALL.size() * 3]
	var all := Levels.ALL + Levels.FREE
	for i in all.size():
		var stop := Stop.new(all[i], i, all[mini(i + 1, all.size() - 1)], i < Levels.ALL.size(), all.size() - 1 == i)
		stop.sign_button.pressed.connect(picked.emit.bind(all[i].key))
		cards[all[i].key] = stop.sign_button
		road.add_child(stop)
	show()
	await get_tree().process_frame
	if cards.has(key) and visible:
		var stop := cards[key].get_parent() as Control
		scroll.scroll_horizontal = int(stop.position.x + STEP / 2 - scroll.size.x / 2)


# One level with the land around it.
class Stop:
	extends Control
	var level: Dictionary
	var place: Dictionary
	var after: Dictionary # the next place
	var from := 0.0 # along the road
	var number := 0
	var last := false
	var is_open := false
	var is_next := false
	var stars := 0
	var scored := false
	var way := Control.new() # over the land of all stops
	var words := Control.new() # over the road of all stops
	var sign_button := Button.new()
	var random := RandomNumberGenerator.new()

	# How far down the road is at a place along it.
	static func height(x: float, tall: float) -> float:
		return TOP + (tall - TOP) * (0.5 + 0.17 * sin(x * 0.0095) + 0.07 * sin(x * 0.0231 + 1.0))

	func _init(which: Dictionary, index: int, following: Dictionary, has_stars: bool, at_end: bool) -> void:
		level = which
		number = index + 1
		scored = has_stars
		last = at_end
		from = index * STEP
		place = Scenery.TOWN.merged(Scenery.PLACES.get(which.get("place", which.key), {}), true)
		after = Scenery.TOWN.merged(Scenery.PLACES.get(following.get("place", following.key), {}), true)
		is_open = Progress.is_open(which.key)
		stars = Progress.stars(which.key)
		is_next = scored and is_open and stars == 0 and Progress.next() == which.key
		custom_minimum_size.x = STEP
		size_flags_vertical = SIZE_EXPAND_FILL
		mouse_filter = MOUSE_FILTER_PASS
		sign_button.mouse_filter = MOUSE_FILTER_PASS # a finger that starts here can still scroll
		sign_button.focus_mode = Control.FOCUS_NONE
		sign_button.disabled = not is_open
		sign_button.text = str(number) if is_open and scored else ""
		if not is_open or not scored:
			sign_button.icon = load("res://icons/%s.svg" % ("play" if is_open else "lock"))
			sign_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sign_button.add_theme_constant_override("icon_max_width", 36)
		sign_button.add_theme_font_override("font", UI.FONT)
		sign_button.add_theme_font_size_override("font_size", 40)
		UI.paint(sign_button, UI.YELLOW if is_next else UI.GOOD if stars else UI.PAPER)
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			var style := sign_button.get_theme_stylebox(state) as StyleBoxFlat
			style.set_corner_radius_all(int(SIGN / 2))
			if state == "disabled":
				style.bg_color = Color("c3cbc8")
				style.border_color = Color("9aa6a4")
		sign_button.pressed.connect(UI.Feel.play.bind("click"))
		way.draw.connect(draw_road)
		words.draw.connect(draw_words)
		for part: Control in [way, words, sign_button]:
			part.z_index = 1 if part == way else 2
			add_child(part)
		way.mouse_filter = MOUSE_FILTER_IGNORE
		words.mouse_filter = MOUSE_FILTER_IGNORE
		resized.connect(settle)

	func settle() -> void:
		sign_button.size = Vector2(SIGN, SIGN)
		sign_button.position = Vector2(STEP - SIGN, 0) / 2 + Vector2(0, middle() - SIGN / 2)
		way.size = size # what has no size is not drawn once its corner is off the screen
		words.size = size
		for part: Control in [self, way, words]:
			part.queue_redraw()

	func middle() -> float:
		return height(from + STEP / 2, size.y)

	func _draw() -> void:
		random.seed = number * 77
		# The land, which turns into the next kind on the way.
		var end: float = STEP * (6.0 if last else 1.0)
		for i in 3:
			var y := size.y * i / 3.0
			var a: Color = place.grass[2 - i]
			var b: Color = after.grass[2 - i]
			draw_polygon([Vector2(0, y), Vector2(STEP * 0.75, y), Vector2(end, y), Vector2(end, size.y), Vector2(STEP * 0.75, size.y), Vector2(0, size.y)], [a, a, b, b, a, a])
		var spots := PackedVector2Array()
		for i in 9:
			var at := Vector2(random.randf_range(14, STEP - 14), random.randf_range(TOP + 20, size.y - 14))
			var words := Rect2(8, middle() - SIGN / 2 - 10, STEP - 16, SIGN + 92)
			if absf(at.y - height(from + at.x, size.y)) > 62.0 and not words.has_point(at) and (not level.has("chapter") or at.y > TOP + 80):
				spots.append(at)
		if last:
			for i in 24:
				spots.append(Vector2(random.randf_range(STEP, end), random.randf_range(TOP + 20, size.y - 14)))
		for i in spots.size():
			if i % 3 == 0 and not last and place.buildings != "none":
				house(spots[i])
			else:
				tree(spots[i], random.randf_range(11, 19))

	func draw_words() -> void:
		var y := middle() + SIGN / 2 + 8
		if scored and is_open:
			for i in 3:
				var shape := Stars.shape(Vector2(STEP / 2 + (i - 1) * 34, y + 13), 16, 0.0)
				var rim := shape + PackedVector2Array([shape[0], shape[1]])
				words.draw_polyline(rim, UI.INK, 7, true)
				words.draw_colored_polygon(shape, UI.YELLOW if i < stars else Color("f1ead8"))
			y += 32
		var ink := UI.INK if is_open else Color(UI.INK, 0.6)
		words.draw_multiline_string_outline(UI.FONT, Vector2(6, y + 20), level.title, HORIZONTAL_ALIGNMENT_CENTER, STEP - 12, 22, 2, 9, Color(1, 1, 1, 0.85))
		words.draw_multiline_string(UI.FONT, Vector2(6, y + 20), level.title, HORIZONTAL_ALIGNMENT_CENTER, STEP - 12, 22, 2, ink)
		if stars and Progress.best(level.key) >= 0.0: # the record
			y += UI.FONT.get_multiline_string_size(level.title, HORIZONTAL_ALIGNMENT_CENTER, STEP - 12, 22, 2).y
			var record := "Record " + Tools.money(Progress.best(level.key))
			words.draw_string_outline(UI.FONT, Vector2(6, y + 18), record, HORIZONTAL_ALIGNMENT_CENTER, STEP - 12, 18, 8, Color(1, 1, 1, 0.85))
			words.draw_string(UI.FONT, Vector2(6, y + 18), record, HORIZONTAL_ALIGNMENT_CENTER, STEP - 12, 18, UI.GOOD.darkened(0.25))
		if level.has("chapter"):
			var wide := UI.FONT.get_string_size(level.chapter, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 44
			words.draw_style_box(UI.box(Color("a8703e"), 8, 6), Rect2(12, TOP + 14, wide, 48))
			words.draw_string(UI.FONT, Vector2(34, TOP + 46), level.chapter, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("fff6e0"))

	func draw_road() -> void:
		var end := STEP * (6.0 if last else 1.0)
		var line := PackedVector2Array()
		var x := -STEP if number == 1 else -4.0
		while x < end + 14.0:
			line.append(Vector2(x, height(from + x, size.y)))
			x += 10.0
		for band: Array in [[52.0, Color("b9b5a7")], [48.0, Color("e7e0ce")], [38.0, Color("566172")]]:
			way.draw_polyline(line, band[1], band[0], true)
		for i in range(0, line.size() - 2, 4):
			way.draw_line(line[i], line[i + 2], Color(1, 1, 1, 0.8), 3, true)

	func tree(at: Vector2, r: float) -> void:
		var i := (random.randi() % 2) * 2
		draw_circle(at + Vector2(0.5, 0.65) * r, r * 0.95, Color(0.1, 0.22, 0.24, 0.22), true, -1.0, true)
		draw_circle(at, r, place.green[i], true, -1.0, true)
		draw_circle(at - Vector2(0.18, 0.2) * r, r * 0.66, place.green[i + 1], true, -1.0, true)

	func house(at: Vector2) -> void:
		var r := Rect2(at - Vector2(21, 15), Vector2(42, 30))
		var roof: Color = place.roofs[random.randi() % place.roofs.size()]
		draw_rect(Rect2(r.position + Vector2(9, 11), r.size), Color(0.1, 0.22, 0.24, 0.22))
		draw_rect(r, roof.lightened(0.1))
		draw_rect(Rect2(r.position + Vector2(0, 15), Vector2(42, 15)), roof.darkened(0.16))
