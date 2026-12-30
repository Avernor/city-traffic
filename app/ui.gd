extends RefCounted
# Shared look of the screens. Buttons are at least 9 mm high on the reference phone.

const COLORS := {"pressed": Color(0.13, 0.4, 0.7), "disabled": Color(0.13, 0.16, 0.2)}


static func box(color: Color, margin: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(margin)
	b.set_content_margin_all(margin)
	return b


static func button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 76)
	b.add_theme_font_size_override("font_size", 28)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, box(COLORS.get(state, Color(0.2, 0.25, 0.32)), 12))
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	return b


static func label(text := "", size := 26) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Color(0.07, 0.09, 0.11, 0.85), 14))
	return p
