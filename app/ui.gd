extends RefCounted
# Shared look of the screens. Buttons are at least 9 mm high on the reference phone.

const Feel := preload("res://feel.gd")
const FONT := preload("res://fonts/fredoka.woff2")
const INK := Color("23324a")
const SOFT := Color("66758c") # less important text
const PAPER := Color("fffaf0")
const BLUE := Color("2f7de1")
const YELLOW := Color("ffc531")
const GOOD := Color("1f9d61")
const BAD := Color("dc4b3e")


# A rounded box with a thick lower edge, like a wooden tile.
static func box(color: Color, margin: int, edge := 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(18)
	b.set_content_margin_all(margin)
	b.border_width_bottom = edge
	b.border_color = color.darkened(0.2)
	b.shadow_color = Color(0.1, 0.2, 0.25, 0.22)
	b.shadow_size = 6
	b.shadow_offset = Vector2(0, 3)
	return b


static func button(text: String, action: Callable, icon := "", color := PAPER) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(96, 84)
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", 24)
	if icon:
		b.icon = load("res://icons/%s.svg" % icon)
		b.add_theme_constant_override("icon_max_width", 34)
	b.focus_mode = Control.FOCUS_NONE
	paint(b, color)
	b.pressed.connect(Feel.play.bind("click"))
	b.pressed.connect(action)
	return b


# Icon above a small word.
static func tile(text: String, action: Callable, icon: String, color := PAPER) -> Button:
	var b := button(text, action, icon, color)
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", 28)
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_constant_override("h_separation", 0)
	return b


static func paint(b: Button, color: Color) -> void:
	var ink := INK if color.get_luminance() > 0.6 else Color.WHITE
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var style := box(color, 10, 6)
		style.content_margin_top = 6
		style.content_margin_bottom = 6
		if state == "pressed": # the tile goes down
			style.border_width_bottom = 1
			style.border_width_top = 5
			style.border_color = Color.TRANSPARENT
			style.border_blend = false
			style.shadow_size = 0
			style.content_margin_top = 10
			style.content_margin_bottom = 2
		elif state == "disabled":
			style.bg_color.a = 0.55
			style.border_color.a = 0.3
			style.shadow_size = 0
		b.add_theme_stylebox_override(state, style)
	for item: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(item, ink)
	for item: String in ["font_disabled_color", "icon_disabled_color"]:
		b.add_theme_color_override(item, Color(ink, 0.35))


static func label(text := "", size := 24, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func panel(margin := 14) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(PAPER, margin))
	return p


# Lets something appear with a little jump.
static func pop(c: Control) -> void:
	if not c.is_inside_tree():
		return
	c.pivot_offset = c.size / 2
	c.scale = Vector2(0.8, 0.8)
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
