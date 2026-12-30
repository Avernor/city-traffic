extends Control
# Shows a new player how to solve the first level: what to press, and where to draw. It looks at what the player has
# done so far and not at the way there, so nothing can get out of step. A small traffic light does the talking.

signal finished

const UI := preload("res://ui.gd")
const Feel := preload("res://feel.gd")
const Main := preload("res://main.gd")
const FACE := Vector2(74, 118)
const TOP := 116.0 # below the buttons
const SIDE := 400.0 # what the traffic light and its words take of the right

var app: Main
var road: PackedVector2Array # to draw, on the map
var step := ""
var age := 0.0
var since := 0.0 # the last step
var bubble := UI.panel(14)
var words := UI.label("", 23)
var tested := false


func _init(for_app: Main, along: PackedVector2Array) -> void:
	app = for_app
	road = along
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	words.custom_minimum_size.x = 262
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(words)
	var skip := UI.button("Skip", leave)
	skip.custom_minimum_size = Vector2(110, 62)
	skip.size_flags_horizontal = SIZE_SHRINK_END
	skip.add_theme_font_size_override("font_size", 19)
	row.add_child(skip)
	bubble.add_child(row)
	bubble.hide()
	add_child(bubble)
	app.map.shields.append(bubble)


func leave() -> void:
	app.map.shields.erase(bubble)
	app.tools.show_answer() # with its hint
	finished.emit()
	queue_free()


# What the player should do next.
func next() -> String:
	var tools := app.tools
	if app.level.visible:
		return "" if not tested else "over"
	if app.test_steps >= 0:
		return "watch"
	if app.menu.visible:
		return ""
	if app.map.core.can_undo():
		return "test"
	if tools.working:
		return ""
	if tools.tool != "build":
		return "tool"
	if not tools.plan:
		return "draw"
	return "again" if tools.plan.problem else "agree"


func text() -> String:
	match step:
		"tool":
			return "Everyone has to squeeze through here. Let's give them another way! Tap Build."
		"draw":
			return "Draw a road along the dots with one finger. Two fingers move the map."
		"again":
			return "That doesn't fit there. Try once more, along the dots."
		"agree":
			return "Nice! You can still pull its dots. The price comes out of your budget. Press Build it."
		"test":
			return "Look, they are taking your road! Now see if it holds: start the rush-hour test."
		"watch":
			return "This is the whole rush hour, sped up. Keep the dial at or under the goal."
	return ""


# The button to press.
func target() -> Control:
	match step:
		"tool":
			return app.tools.buttons["build"]
		"agree":
			return app.tools.yes
		"test":
			return app.test_button
		"watch":
			return app.gauge
	return null


func _process(delta: float) -> void:
	if not app.paused: # a paused game need not be drawn again
		age += delta
		since += delta
		queue_redraw()
	tested = tested or app.test_steps >= 0
	var now := next()
	if now == "over":
		leave()
		return
	if now != step:
		step = now
		since = 0.0
		words.text = text()
		queue_redraw()
		bubble.visible = words.text != ""
		if step == "draw":
			show_road()
		if words.text:
			Feel.play("tick", -4.0)
			UI.pop(bubble)
	bubble.reset_size()
	bubble.position = Vector2(size.x - bubble.size.x - 12, TOP)
	app.tools.hint.hide() # it says the same


# Moves the camera so that the whole road to draw is on the screen.
func show_road() -> void:
	var area := Rect2(road[0], Vector2.ZERO)
	for p in road:
		area = area.expand(p)
	var free := Rect2(20, TOP, app.map.size.x - SIDE - 20, app.map.size.y - 2 * TOP)
	var zoom := clampf(minf(free.size.x / maxf(area.size.x, 1.0), (free.size.y - 40.0) / maxf(area.size.y, 1.0)), app.map.farthest, 5.0)
	app.map.fly(zoom, area.get_center() + (app.map.size / 2 - free.get_center()) / zoom, 0.7)


func _draw() -> void:
	if not bubble.visible or not step:
		return
	if step == "draw" or step == "again":
		draw_road()
	var button := target()
	if button and button.is_visible_in_tree():
		point_at(Rect2(button.global_position - global_position, button.size))
	face(bubble.position + Vector2(-FACE.x - 12, 4.0))


func point_at(r: Rect2) -> void:
	var beat := fmod(age, 1.1) / 1.1
	for ring: float in [beat, fmod(beat + 0.5, 1.0)]:
		var style := StyleBoxFlat.new()
		style.draw_center = false
		style.set_corner_radius_all(22)
		style.set_border_width_all(6)
		style.border_color = Color(UI.YELLOW, 1.0 - ring)
		draw_style_box(style, r.grow(4 + ring * 26))
	if step == "watch":
		return
	# An arrow that hops above it.
	var tip := Vector2(r.get_center().x, r.position.y - 16 - absf(sin(age * 4.0)) * 14)
	var shape := PackedVector2Array([tip, tip + Vector2(-26, -28), tip + Vector2(-10, -28), tip + Vector2(-10, -56), tip + Vector2(10, -56), tip + Vector2(10, -28), tip + Vector2(26, -28)])
	for thick: Array in [[12.0, UI.INK], [0.0, UI.YELLOW]]:
		if thick[0] > 0.0:
			draw_polyline(shape + PackedVector2Array([shape[0], shape[1]]), thick[1], thick[0], true)
		draw_colored_polygon(shape, thick[1])


# Dots along the way, and a fingertip that shows the movement.
func draw_road() -> void:
	var line := PackedVector2Array()
	for p in road:
		line.append(app.map.to_screen(p) - global_position + app.map.global_position)
	var long := app.Effects.length(line)
	var n := maxi(2, int(long / 26.0))
	for i in n + 1:
		var at := app.Effects.along(line, long * i / n)
		draw_circle(at, 9, UI.INK, true, -1.0, true)
		draw_circle(at, 6, UI.YELLOW, true, -1.0, true)
	var t := clampf(fmod(since, 2.6) / 1.7, 0.0, 1.0)
	var at := app.Effects.along(line, long * smoothstep(0.0, 1.0, t))
	var seen := 1.0 - smoothstep(2.0, 2.5, fmod(since, 2.6))
	draw_circle(at, 34, Color(1, 1, 1, 0.45 * seen), true, -1.0, true)
	draw_circle(at, 22, Color(1, 1, 1, 0.9 * seen), true, -1.0, true)


# A traffic light with eyes.
func face(at: Vector2) -> void:
	at.y += sin(age * 2.2) * 3.0
	var body := StyleBoxFlat.new()
	body.bg_color = UI.INK
	body.set_corner_radius_all(26)
	body.set_border_width_all(5)
	body.border_color = UI.PAPER
	body.shadow_color = Color(0.1, 0.2, 0.25, 0.25)
	body.shadow_size = 6
	draw_style_box(body, Rect2(at, FACE))
	var middle := at.x + FACE.x / 2
	var happy := step == "agree" or step == "test"
	var lit := 2 if happy else 0 if step == "again" else 1
	for i in 3:
		var color: Color = [Color("dc4b3e"), Color("ffc531"), Color("34c77b")][i]
		draw_circle(Vector2(middle, at.y + 27 + i * 32), 13, color if i == lit else color.darkened(0.62), true, -1.0, true)
	var open := 0.12 if fmod(age, 3.4) < 0.13 else 1.0 # blinks
	for side: float in [-1.0, 1.0]:
		var eye := Vector2(middle + side * 15, at.y + 38)
		draw_set_transform(eye, 0.0, Vector2(1.0, open))
		draw_circle(Vector2.ZERO, 11, Color.WHITE, true, -1.0, true)
		draw_circle(Vector2(3.5, 2.5 if step == "tool" or step == "agree" else 0.0), 5.5, UI.INK, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	draw_arc(Vector2(middle, at.y + 58), 13, 0.35 if step != "again" else PI + 0.5, PI - 0.35 if step != "again" else TAU - 0.5, 16, Color.WHITE, 4, true)
