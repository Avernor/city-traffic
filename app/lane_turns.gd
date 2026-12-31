extends PanelContainer
# The lanes entering one junction, one approach at a time.

signal closed
signal submitted(approach: Dictionary, masks: PackedInt32Array)
signal marked

const UI := preload("res://ui.gd")
const MOVEMENTS := [1, 2, 4] # left, straight, right, as in Network
const DIRECTIONS := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]

var approaches: Array[Dictionary] = []
var selected := -1
var masks := PackedInt32Array()
var title := UI.label("", 24)
var approach_row := HBoxContainer.new()
var lane_rows := VBoxContainer.new()
var message := UI.label("", 21, UI.BAD)
var automatic := UI.button("Automatic", reset_turns)
var apply_button := UI.button("Apply", apply_turns, "yes", UI.GOOD)
var movement_buttons: Array[Button] = []


func _ready() -> void:
	add_theme_stylebox_override("panel", UI.box(UI.PAPER, 10))
	var column := VBoxContainer.new()
	column.add_child(title)
	column.add_child(approach_row)
	column.add_child(lane_rows)
	column.add_child(message)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	for button: Button in [UI.button("Cancel", closed.emit), automatic, apply_button]:
		actions.add_child(button)
	column.add_child(actions)
	add_child(column)
	hide()


func open(ways: Array[Dictionary]) -> void:
	approaches = ways
	selected = -1
	for old in approach_row.get_children():
		approach_row.remove_child(old)
		old.queue_free()
	for i in approaches.size():
		var away: Vector2 = approaches[i].direction
		var compass: String = DIRECTIONS[posmod(roundi(rad_to_deg(away.angle()) / 45.0), DIRECTIONS.size())]
		var button := UI.button("%d · %s" % [i + 1, compass], select_approach.bind(i))
		button.custom_minimum_size = Vector2(70, 72)
		approach_row.add_child(button)
	show()
	select_approach(0)


func select_approach(index: int) -> void:
	if index == selected:
		return
	selected = index
	var approach := approaches[index]
	masks = approach.masks.duplicate()
	title.text = "Lane turns · approach %d" % (index + 1)
	for i in approach_row.get_child_count():
		UI.paint(approach_row.get_child(i) as Button, UI.BLUE if i == index else UI.PAPER)
	for old in lane_rows.get_children():
		lane_rows.remove_child(old)
		old.queue_free()
	movement_buttons.clear()
	for lane in masks.size():
		var row := HBoxContainer.new()
		var name := UI.label("Lane %d%s" % [lane + 1, " (kerb)" if lane == 0 and masks.size() > 1 else ""], 21)
		name.custom_minimum_size.x = 128
		row.add_child(name)
		for i in MOVEMENTS.size():
			var button := UI.button(["Left", "Straight", "Right"][i], flip_turn.bind(lane, MOVEMENTS[i]))
			button.custom_minimum_size.y = 68
			button.disabled = (int(approach.available) & MOVEMENTS[i]) == 0
			row.add_child(button)
			movement_buttons.append(button)
		lane_rows.add_child(row)
	automatic.disabled = approach.automatic
	refresh()
	reset_size()
	marked.emit()


func flip_turn(lane: int, movement: int) -> void:
	masks[lane] ^= movement
	refresh()


func refresh() -> void:
	for lane in masks.size():
		for i in MOVEMENTS.size():
			UI.paint(movement_buttons[lane * MOVEMENTS.size() + i], UI.BLUE if (masks[lane] & MOVEMENTS[i]) != 0 else UI.PAPER)
	var missing := masks.has(0)
	apply_button.disabled = missing or masks == approaches[selected].masks
	message.text = "Each lane needs a direction" if missing else ""
	message.visible = message.text != ""


func apply_turns() -> void:
	if not apply_button.disabled:
		submitted.emit(approaches[selected], masks)


func reset_turns() -> void:
	submitted.emit(approaches[selected], PackedInt32Array())


func refuse(problem: String) -> void:
	message.text = problem.left(1).to_upper() + problem.substr(1)
	message.show()
	reset_size()


func pick_marker(at: Vector2, reach: float) -> void:
	var nearest := -1
	for i in approaches.size():
		var distance := at.distance_to(approaches[i].marker)
		if distance < reach:
			nearest = i
			reach = distance
	if nearest >= 0:
		select_approach(nearest)


func draw_markers(marks: Node2D, zoom: float) -> void:
	for i in approaches.size():
		var at: Vector2 = approaches[i].marker
		marks.draw_set_transform(at, 0, Vector2.ONE / zoom)
		marks.draw_circle(Vector2.ZERO, 16, UI.BLUE if i == selected else UI.INK, true, -1.0, true)
		marks.draw_string(UI.FONT, Vector2(-14, 7), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 28, 19, Color.WHITE)
	marks.draw_set_transform(Vector2.ZERO)
