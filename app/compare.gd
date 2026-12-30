extends Control
# After a win: the town as it was, beside the town as it is, in the same minutes of the rush hour. The line between them
# can be pulled.

const UI := preload("res://ui.gd")
const Feel := preload("res://feel.gd")
const MapView := preload("res://map_view.gd")
const FROM := 5400 # steps. Eighteen minutes into the test the queues are long
const UNTIL := 7500 # the end of the rush hour
const GRIP := 100.0 # width a finger can take hold of

var now: MapView
var old := MapView.new()
var left := Control.new() # what is seen of the old town
var grip := Control.new()
var signs: Array[PanelContainer] = [UI.panel(12), UI.panel(12)]
var steps := FROM
var cut := 1.0 # where the line is, as a share of the width


# before, after: the congestion in the two tests.
func _init(map: MapView, kind: String, key: String, before: float, after: float) -> void:
	now = map
	mouse_filter = MOUSE_FILTER_IGNORE
	left.clip_contents = true
	left.mouse_filter = MOUSE_FILTER_IGNORE
	old.scenery.choose(kind, key)
	left.add_child(old)
	grip.mouse_default_cursor_shape = CURSOR_HSIZE
	grip.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.button_mask:
			cut = clampf((grip.position.x + event.position.x) / size.x, 0.04, 0.96))
	grip.draw.connect(draw_grip)
	for i in 2:
		signs[i].add_child(UI.label(["Before: %d%%" % ceili(before), "Now: %d%%" % ceili(after)][i], 28, UI.BAD if i == 0 else UI.GOOD))
		signs[i].mouse_filter = MOUSE_FILTER_IGNORE
	for part: Control in [left, grip, signs[0], signs[1]]:
		add_child(part)


# Once this fills the screen. text: the level.
func start(text: String) -> void:
	old.size = size
	old.open(text)
	old.set_process_input(false)
	old.weather.hide()
	old.light = now.light
	old.detail = now.detail
	old.scenery.simplify(now.detail)
	for map: MapView in [old, now]:
		map.core.start_test(INF)
		for i in 30: # in parts, because that is how the drawing learns who has been waiting for long
			@warning_ignore("integer_division")
			map.core.run(FROM / 30)
		map.show_loads = true
	var zoom := clampf(now.filling() * 1.1, 1.3, 3.0)
	now.stop()
	old.place(zoom, size / 2 - old.inside(old.busiest(size / zoom * 0.7), zoom) * zoom)
	now.place(zoom, old.world.position)
	create_tween().tween_property(self, "cut", 0.5, 1.4).from(0.96).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).set_delay(0.8)
	_process(0.0)


func _process(delta: float) -> void:
	var more := mini(clampi(roundi(delta * 60.0), 1, 3) * 2, UNTIL - steps)
	steps += more
	old.size = size
	old.place(now.world.scale.x, now.world.position)
	left.size = Vector2(size.x * cut, size.y)
	for map: MapView in [old, now]:
		if more > 0:
			map.core.run(more)
			map.show_step()
		map.show_cars(1.0)
	grip.size = Vector2(GRIP, size.y)
	grip.position.x = size.x * cut - GRIP / 2
	grip.queue_redraw()
	signs[0].position = Vector2(size.x * cut - signs[0].size.x - 24, 24)
	signs[1].position = Vector2(size.x * cut + 24, 24)


func draw_grip() -> void:
	var middle := Vector2(GRIP / 2, size.y / 2)
	grip.draw_line(Vector2(middle.x, 0), Vector2(middle.x, size.y), Color.WHITE, 8)
	grip.draw_circle(middle, 34, Color.WHITE)
	for way: float in [-1.0, 1.0]:
		grip.draw_colored_polygon([middle + Vector2(24 * way, 0), middle + Vector2(9 * way, -13), middle + Vector2(9 * way, 13)], UI.INK)
