extends Control
# Congestion as a dial with the goal on it, and during the rush-hour test how it went, minute by minute.

const UI := preload("res://ui.gd")
const Feel := preload("res://feel.gd")
const FROM := deg_to_rad(150)
const SWEEP := deg_to_rad(240)

var goal := 45.0
var value := 0.0: # what it should show
	set(v):
		value = v
		if not visible:
			shown = v
var shown := 0.0 # what it shows on its way there
var history := PackedFloat32Array() # for each minute of the test


func _init() -> void:
	custom_minimum_size = Vector2(132, 112)
	mouse_filter = MOUSE_FILTER_IGNORE


static func paint(percent: float, target: float) -> Color:
	if percent <= target:
		return UI.GOOD
	return Color("f2a01f").lerp(UI.BAD, clampf((percent - target) / 30.0, 0.0, 1.0))


func _process(delta: float) -> void:
	if absf(value - shown) > 0.05:
		var above := shown > goal
		shown = lerpf(shown, value, 1.0 - exp(-5.0 * delta))
		if above and shown <= goal and history.is_empty() and is_visible_in_tree():
			UI.pop(self)
			Feel.play("star", -6.0)
		queue_redraw()


func _draw() -> void:
	var middle := Vector2(66, 62)
	var r := 48.0
	draw_arc(middle, r, FROM, FROM + SWEEP, 48, Color("e6dfcd"), 13, true)
	draw_arc(middle, r, FROM, FROM + SWEEP * clampf(shown / 100.0, 0.01, 1.0), 48, paint(shown, goal), 13, true)
	var mark := Vector2.from_angle(FROM + SWEEP * goal / 100.0)
	draw_line(middle + mark * (r - 10), middle + mark * (r + 10), UI.INK, 4, true)
	text("%d%%" % roundi(shown), middle + Vector2(0, 11), 33, UI.INK)
	text("goal %d%%" % goal, middle + Vector2(0, 46), 17, UI.SOFT)
	for i in history.size():
		var h := maxf(history[i] * 0.9, 3.0)
		draw_rect(Rect2(146 + i * 11, 104 - h, 8, h), paint(history[i], goal))
	if history:
		draw_dashed_line(Vector2(142, 104 - goal * 0.9), Vector2(146 + 25 * 11, 104 - goal * 0.9), UI.INK, 2, 7)


func text(words: String, at: Vector2, font_size: int, color: Color) -> void:
	draw_string(UI.FONT, at - Vector2(60, 0), words, HORIZONTAL_ALIGNMENT_CENTER, 120, font_size, color)


func start_history() -> void:
	history.clear()
	custom_minimum_size.x = 146 + 25 * 11
	queue_redraw()


func add(percent: float) -> void:
	history.append(percent)
	queue_redraw()


func end_history() -> void:
	history.clear()
	custom_minimum_size.x = 132
	queue_redraw()
