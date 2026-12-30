extends RefCounted
# Shared look of the screens. Buttons are at least 9 mm high on the reference phone.

const COLORS := {"pressed": Color(0.13, 0.4, 0.7), "disabled": Color(0.13, 0.16, 0.2)}


static func button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 76)
	b.add_theme_font_size_override("font_size", 28)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = COLORS.get(state, Color(0.2, 0.25, 0.32))
		box.set_corner_radius_all(12)
		box.set_content_margin_all(12)
		b.add_theme_stylebox_override(state, box)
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
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.07, 0.09, 0.11, 0.85)
	box.set_corner_radius_all(14)
	box.set_content_margin_all(14)
	p.add_theme_stylebox_override("panel", box)
	return p
