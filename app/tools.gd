extends Control
# The tools that change the roads. Each one plans a change, shows it on the map with its price, and makes it once
# the player agrees. The rules and prices are in the core.

signal changed

const UI := preload("res://ui.gd")
const MapView := preload("res://map_view.gd")
const TOOLS: Dictionary[String, String] = {"build": "Build", "demolish": "Demolish", "lanes": "Lanes", "lights": "Lights"}
const HINTS: Dictionary[String, String] = {
	"build": "Draw a road with one finger. Two fingers move the map.",
	"demolish": "Tap the road to remove.",
	"lanes": "Tap a road to change its lanes.",
	"lights": "Tap a junction to change its traffic lights.",
}
const REACH := 40.0 # screen units a finger may miss, about 4 mm on the reference phone
const RING := 62.0 # wider than a fingertip, so that it shows around it
const LANE := 3.5
const GOOD := Color(0.35, 0.85, 0.5, 0.65)
const BAD := Color(0.95, 0.4, 0.35, 0.65)

var map: MapView
var core: TrafficCore
var tool := ""
var budget := INF
var lanes := 1 # of the next road
var start := Vector2.ZERO
var target := -1 # the road or junction that was tapped
var plan := {}
var buttons: Dictionary[String, Button] = {}
var bar := HBoxContainer.new()
var answer := UI.panel() # what the tool says, and the choice
var message := UI.label()
var width_button := UI.button("", change_width)
var yes := UI.button("", agree)
var no := UI.button("Cancel", clear)
var undo_button := UI.button("Undo", step_back.bind(true))
var redo_button := UI.button("Redo", step_back.bind(false))


func _init(for_map: MapView) -> void:
	map = for_map
	core = map.core
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_END # the bar stays down when nothing is above it
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	for part: Control in [message, width_button, yes, no]:
		row.add_child(part)
	answer.add_child(row)
	answer.size_flags_horizontal = SIZE_SHRINK_BEGIN
	column.add_child(answer)
	for key in TOOLS:
		var button := UI.button(TOOLS[key], choose.bind(key))
		buttons[key] = button
		bar.add_child(button)
	bar.size_flags_horizontal = SIZE_SHRINK_BEGIN
	column.add_child(bar)
	add_child(column)
	column.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE, 12)
	column.grow_vertical = GROW_DIRECTION_BEGIN
	map.pressed.connect(press)
	map.dragged.connect(aim)
	map.released.connect(release)
	map.gave_up.connect(clear)
	map.marks.draw.connect(draw_marks)
	choose("")


# Call when another map has been opened.
func start_over() -> void:
	choose("")
	show_history()


static func money(amount: float) -> String:
	if absf(amount) < 1e6:
		return "%s$%dk" % ["-" if amount < 0 else "", roundi(absf(amount) / 1000)]
	return "%s$%.2fM" % ["-" if amount < 0 else "", absf(amount) / 1e6]


# Picks up a tool, or puts it down.
func choose(key: String) -> void:
	tool = "" if key == tool else key
	map.give_up()
	map.drawing = tool != ""
	for name in buttons:
		buttons[name].modulate = Color(0.55, 1.0, 0.75) if name == tool else Color.WHITE
	clear()


func clear() -> void:
	modulate.a = 1.0
	plan = {}
	target = -1
	show_answer()


func change_width() -> void:
	lanes = 3 - lanes
	if plan:
		var line: PackedVector2Array = plan.line
		propose(core.plan_road(line[0], line[-1], lanes, 0.01))
	else:
		show_answer()


# ---------------------------------------------------------------- Planning

func reach() -> float:
	return REACH / map.world.scale.x


func press(at: Vector2) -> void:
	start = at
	target = -1
	modulate.a = 0.35 # to see what is being drawn behind it
	aim(at)


func aim(at: Vector2) -> void:
	if tool == "build":
		propose(core.plan_road(start, at, lanes, reach()))
		return
	var found := core.junction_at(at, reach() * 1.5) if tool == "lights" else core.road_at(at, maxf(reach(), 2 * LANE))
	if found == target and found >= 0:
		return
	target = found
	if target < 0:
		plan = {}
		show_answer()
	elif tool == "demolish":
		propose(core.plan_demolition(target))
	elif tool == "lanes":
		propose(core.plan_lanes(target, 3 - core.road_lanes(target)))
	else:
		propose(core.plan_lights(target, not core.has_lights(target)))


func release(at: Vector2) -> void:
	modulate.a = 1.0
	if tool == "build" and start.distance_to(at) * map.world.scale.x < REACH:
		clear() # a tap


func propose(what: Dictionary) -> void:
	plan = what
	show_answer()


func agree() -> void:
	if core.commit():
		show_new_roads()


func step_back(undo: bool) -> void:
	if core.undo() if undo else core.redo():
		show_new_roads()


func show_new_roads() -> void:
	map.show_roads()
	clear()
	show_history()
	changed.emit()


# ---------------------------------------------------------------- Showing

func show_history() -> void:
	undo_button.disabled = not core.can_undo()
	redo_button.disabled = not core.can_redo()


func show_answer() -> void:
	answer.visible = tool != ""
	width_button.visible = tool == "build"
	width_button.text = "1 lane each way" if lanes == 1 else "2 lanes each way"
	no.visible = not plan.is_empty()
	yes.visible = no.visible and plan.problem == ""
	if not plan:
		message.text = HINTS.get(tool, "")
	elif plan.problem:
		message.text = "Not possible: %s." % plan.problem
	else:
		message.text = "Free" if plan.cost == 0 else "Gives back %s" % money(-plan.cost) if plan.cost < 0 else "Costs %s" % money(plan.cost)
		if plan.cost > 0 and core.cost() + plan.cost > budget:
			message.text += ", over your budget"
		match tool:
			"build":
				yes.text = "Build it"
			"demolish":
				yes.text = "Remove it"
			"lanes":
				yes.text = "Make it 1 lane" if core.road_lanes(target) == 2 else "Make it 2 lanes"
			"lights":
				yes.text = "Remove lights" if core.has_lights(target) else "Add lights"
	answer.reset_size()
	map.marks.queue_redraw()


func draw_marks() -> void:
	if not plan:
		return
	var marks := map.marks
	var color := BAD if plan.problem else GOOD
	var zoom := map.world.scale.x
	if tool == "lights":
		marks.draw_arc(core.junction_place(target), maxf(14.0, RING / zoom), 0, TAU, 48, color, 6 / zoom, true)
		return
	var line: PackedVector2Array = plan.line if tool == "build" else core.road_line(target)
	var width := (lanes if tool == "build" else core.road_lanes(target)) * 2 * LANE
	if line[0].distance_to(line[-1]) > 0.1:
		marks.draw_polyline(line, color, width)
	if tool == "build": # where it joins, or ends
		for place in line:
			marks.draw_arc(place, RING / zoom, 0, TAU, 48, color, 6 / zoom, true)
