extends Control
# The tools that change the roads. Each one plans a change, shows it on the map with its price, and makes it once
# the player agrees. The rules and prices are in the core.

signal changed

const UI := preload("res://ui.gd")
const Feel := preload("res://feel.gd")
const MapView := preload("res://map_view.gd")
const Effects := preload("res://effects.gd")
const TOOLS: Dictionary[String, String] = {"build": "Build", "demolish": "Demolish", "lanes": "Lanes", "one-way": "One-way", "lights": "Junction"}
const HINTS: Dictionary[String, String] = {
	"build": "Draw a road, straight or curved. Two fingers move the map.",
	"demolish": "Tap the road to remove.",
	"lanes": "Tap a road to change its lanes.",
	"one-way": "Tap a road. Tap it again to turn it round.",
	"lights": "Tap a junction to change who may go.",
}
const REACH := 40.0 # screen units a finger may miss, about 4 mm on the reference phone
const RING := 62.0 # wider than a fingertip, so that it shows around it
const HANDLE := 17.0 # screen units: what can be dragged once a road is drawn
const LANE := 3.5
const HEIGHTS: Array[String] = ["Road", "Bridge", "Tunnel"]
const SPACING := 5.0 # screen units between the points of a stroke
const GOOD := Color(0.16, 0.50, 0.96, 0.85)
const BAD := Color(0.90, 0.26, 0.22, 0.85)

var map: MapView
var core: TrafficCore
var tool := ""
var budget := INF
var lanes := 1 # of the next road, in each direction it has
var one_way := false
var turned := false # it leads against the stroke of the finger, which has been reversed
var tapped := -1 # the road of the last tap
var height := 0 # 1: bridge, -1: tunnel
var stroke := PackedVector2Array() # what the finger drew, on the map
var held := -1 # handle under the finger: 0 start, 1 middle, 2 end of the stroke
var reached := 0.0 # how far the finger could miss when it drew, in metres
var target := -1 # the road or junction that was tapped
var plan := {}
var working := false # a finger is down
var felt := "" # what the finger last clicked onto
var buttons: Dictionary[String, Button] = {}
var bar := HBoxContainer.new()
var hint := UI.panel(10) # what to do with the tool
var advice := UI.label("", 21)
var width_button := UI.button("", change_width)
var way_button := UI.button("", change_way, "oneway")
var height_button := UI.button("", change_height, "bridge")
var answer := UI.panel(10) # at the place of the plan: its price, and the choice
var message := UI.label("", 28)
var detail := UI.label("", 18, UI.SOFT)
var yes := UI.button("", agree, "yes", UI.GOOD)
var no := UI.button("", clear, "no")
var options := HBoxContainer.new() # other things to do with the road or junction that was tapped
var choices: Array[Dictionary] = []
var chosen := 0
var avoid: Control # the answer keeps clear of it
var undo_button := UI.tile("Undo", step_back.bind(true), "undo")
var redo_button := UI.tile("Redo", step_back.bind(false), "redo")
var ghost := MeshInstance2D.new() # the planned road


func _init(for_map: MapView) -> void:
	map = for_map
	core = map.core
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_END # the bar stays down when nothing is above it
	column.add_theme_constant_override("separation", 10)
	hint.size_flags_horizontal = SIZE_SHRINK_BEGIN
	var help := HBoxContainer.new()
	help.add_theme_constant_override("separation", 14)
	for part: Control in [height_button, way_button, width_button, advice]:
		part.custom_minimum_size.y = 40 if part == advice else 76
		help.add_child(part)
	hint.add_child(help)
	column.add_child(hint)
	for key in TOOLS:
		var button := UI.tile(TOOLS[key], choose.bind(key), key.replace("-", ""))
		buttons[key] = button
		bar.add_child(button)
	bar.add_theme_constant_override("separation", 8)
	bar.size_flags_horizontal = SIZE_SHRINK_BEGIN
	column.add_child(bar)
	add_child(column)
	column.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE, 12)
	column.grow_vertical = GROW_DIRECTION_BEGIN

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -4)
	for part: Control in [message, detail]:
		(part as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.add_child(part)
	no.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	no.custom_minimum_size.x = 84
	for part: Control in [no, words, yes]:
		row.add_child(part)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	options.add_theme_constant_override("separation", 8)
	options.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_child(options)
	stack.add_child(row)
	answer.add_child(stack)
	add_child(answer)

	ghost.material = MapView.shader_material(preload("res://works.gdshader"))
	map.marks.add_child(ghost)
	ghost.show_behind_parent = true
	map.pressed.connect(press)
	map.dragged.connect(aim)
	map.released.connect(release)
	map.gave_up.connect(let_go)
	map.marks.draw.connect(draw_marks)
	map.looked.connect(place_answer)
	choose("")


# Whether the player has a tool on this map.
func has(key: String) -> bool:
	return core.tools().is_empty() or core.tools().has(key)


# Call when another map has been opened.
func start_over() -> void:
	lanes = 1
	one_way = false
	height = 0
	for key in TOOLS:
		buttons[key].visible = has(key)
	way_button.visible = has("one-way")
	height_button.visible = has("bridge") or has("tunnel")
	tapped = -1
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
		UI.paint(buttons[name], UI.BLUE if name == tool else UI.PAPER)
	clear()


func clear() -> void:
	working = false
	held = -1
	turned = false
	stroke.clear()
	plan = {}
	target = -1
	choices.clear()
	felt = ""
	show_answer()


# The finger did not finish. A new stroke is forgotten, but a dot that was pulled stays where it got to.
func let_go() -> void:
	if held < 0:
		clear()
		return
	working = false
	held = -1
	even_out()
	show_answer()


func change_width() -> void:
	lanes = 3 - lanes
	plan_again()


func change_way() -> void:
	if one_way and stroke.size() > 1 and not turned:
		turned = true
		stroke.reverse()
	else:
		if turned:
			stroke.reverse()
		one_way = not one_way
		turned = false
	plan_again()


func change_height() -> void:
	var kinds := [0]
	for kind: Array in [["bridge", 1], ["tunnel", -1]]:
		if has(kind[0]):
			kinds.append(kind[1])
	height = kinds[(kinds.find(height) + 1) % kinds.size()]
	plan_again()


func plan_again() -> void:
	if plan and tool == "build":
		propose(plan_road())
	else:
		show_answer()


func plan_road() -> Dictionary:
	return core.plan_road(stroke, lanes, reached, int(one_way), height)


# ---------------------------------------------------------------- Planning

func reach() -> float:
	return REACH / map.world.scale.x


func press(at: Vector2) -> void:
	working = true
	held = handle_at(at)
	if held < 0:
		clear()
		working = true
		stroke = [at, at]
	aim(at)


func aim(at: Vector2) -> void:
	if tool == "build":
		draw_to(at)
		reached = reach()
		propose(plan_road())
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
	else:
		choices = road_choices(target) if tool == "lanes" else way_choices(target) if tool == "one-way" else junction_choices(target)
		show_choices()
		pick((chosen + 1) % choices.size() if tool == "one-way" and target == tapped else 0)
		tapped = target


# Other widths for a road.
func road_choices(road: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var flow := core.road_flow(road)
	var now := core.road_lanes(road)
	for count: int in [1, 2, 4] if flow else [1, 2]:
		if count != now:
			var text := "%d lane%s" % [count, "" if count == 1 else "s"]
			out.append({"lanes": count, "flow": flow, "text": text if flow else "%d + %d" % [count, count], "yes": "Make it " + text})
	if flow and now == 1 or not flow and now == 2: # the wider one, or the only one, comes first
		return out
	out.reverse()
	return out


# Other directions for a road. way: along the road on the map, for an arrow.
func way_choices(road: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var flow := core.road_flow(road)
	var now := core.road_lanes(road)
	var line := core.road_line(road)
	for way: int in [-flow] if flow else [1, -1]:
		out.append({"lanes": now if flow else now * 2, "flow": way, "text": "This way", "icon": "arrow", "way": (line[-1] - line[0]) * way,
				"yes": "Turn it round" if flow else "Make it one-way"})
	if flow:
		out.append({"lanes": maxi(floori(now / 2.0), 1), "flow": 0, "text": "Both ways", "icon": "lanes", "yes": "Open it both ways"})
	return out


# What a junction can become. The first one is what players want most often: lights, or none.
func junction_choices(node: int) -> Array[Dictionary]:
	var control := core.junction_control(node)
	var favoured := core.junction_favoured(node)
	var no_left := core.junction_no_left(node)
	var plain := favoured == Vector2.ZERO and not no_left
	var out: Array[Dictionary] = []
	if control != 1 or not plain:
		out.append({"control": 1, "text": "Lights", "icon": "lights", "yes": "Add lights" if control != 1 else "Equal green"})
	if control != 0 or not plain:
		out.append({"control": 0, "text": "Give way", "icon": "give_way", "yes": "Remove lights" if control == 1 else "Make it give way"})
	if control == 1 and plain:
		out.reverse()
	if control != 2 and has("roundabout"):
		out.append({"control": 2, "text": "Roundabout", "icon": "roundabout", "yes": "Build it"})
	if control != 2 and has("signs"):
		for way in core.junction_ways(node):
			if absf(way.dot(favoured)) < 0.8:
				out.append({"control": control, "favoured": way, "no_left": no_left, "icon": "arrow", "way": way,
						"text": "Longer green" if control == 1 else "Goes first", "yes": "Longer green" if control == 1 else "Let it go first"})
		out.append({"control": control, "favoured": favoured, "no_left": not no_left, "icon": "no_left",
				"text": "Left turns" if no_left else "No left", "yes": "Allow left turns" if no_left else "Forbid left turns"})
	return out


func show_choices() -> void:
	for old in options.get_children():
		options.remove_child(old)
		old.queue_free()
	for i in choices.size():
		var choice := choices[i]
		var button := UI.tile(choice.text, pick.bind(i), choice.get("icon", "lanes"))
		if choice.has("way"): # the arrow turns, the button does not
			var arrow := TextureRect.new()
			arrow.texture = button.icon
			arrow.modulate = UI.INK
			arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			arrow.mouse_filter = MOUSE_FILTER_IGNORE
			arrow.size = Vector2(38, 38)
			arrow.pivot_offset = arrow.size / 2
			arrow.rotation = (choice.way as Vector2).angle()
			button.add_child(arrow)
			button.icon = null
			button.text = "\n" + button.text
			button.resized.connect(func() -> void: arrow.position = Vector2((button.size.x - 38) / 2, 8))
		options.add_child(button)


func pick(index: int) -> void:
	chosen = index
	for i in options.get_child_count():
		UI.paint(options.get_child(i), UI.YELLOW if i == index else UI.PAPER)
	var choice := choices[index]
	if tool != "lights":
		propose(core.plan_lanes(target, choice.lanes, choice.flow))
	else:
		propose(core.plan_junction(target, choice.control, choice.get("favoured", Vector2.ZERO), choice.get("no_left", false)))


# Draws the stroke on, or pulls at one of its handles.
func draw_to(at: Vector2) -> void:
	if held < 0:
		var gap := SPACING / map.world.scale.x
		stroke[-1] = at
		if stroke[-2].distance_to(at) > gap:
			stroke.append(at)
		return
	var moved := at - handles()[held]
	for i in stroke.size():
		var t := i / (stroke.size() - 1.0)
		stroke[i] += moved * [1.0 - t, 4.0 * t * (1.0 - t), t][held]


# The start, the middle and the end of what was drawn.
func handles() -> PackedVector2Array:
	if tool != "build" or stroke.size() < 2:
		return []
	var middle := (stroke.size() - 1) / 2.0
	return [stroke[0], stroke[floori(middle)].lerp(stroke[ceili(middle)], 0.5), stroke[-1]]


func handle_at(at: Vector2) -> int:
	var best := -1
	var nearest := reach()
	var all := handles()
	for i in all.size():
		if all[i].distance_to(at) < nearest:
			nearest = all[i].distance_to(at)
			best = i
	return best


func release(_at: Vector2) -> void:
	working = false
	if tool == "build":
		if Effects.length(stroke) * map.world.scale.x < REACH:
			clear() # a tap
			return
		even_out()
	show_answer()
	if plan:
		UI.pop(answer)


# Fast and slow parts of a stroke count the same from now on, so that its handles pull evenly. Its ends move to
# where the road begins and ends.
func even_out() -> void:
	var total := Effects.length(stroke)
	var even := PackedVector2Array()
	for i in 25:
		even.append(Effects.along(stroke, total * i / 24.0))
	even[0] = plan.joins[0]
	even[-1] = plan.joins[-1]
	stroke = even
	reached = 0.01 # the ends have found their place


func propose(what: Dictionary) -> void:
	plan = what
	feel_joins()
	show_answer()


# A click whenever the finger finds something to join, or another road or junction.
func feel_joins() -> void:
	var now := str(target)
	if tool == "build":
		now = str(plan.joins.size())
		for end: Array in [[plan.joins[0], stroke[0]], [plan.joins[-1], stroke[-1]]]:
			now += "+" if (end[0] as Vector2).distance_to(end[1]) > 0.01 else "-"
	if now != felt and (tool != "build" or now.count("+") + int(now) > felt.count("+") + int(felt)):
		Feel.play("tick")
		Feel.buzz(12, 0.4)
	felt = now


func agree() -> void:
	var where := centre()
	var spent := core.cost()
	var before := Effects.survey(core)
	if not core.commit():
		return
	tapped = -1
	spent = core.cost() - spent
	var sound := "demolish" if tool == "demolish" else "build"
	Feel.play(sound)
	Feel.buzz(45, 0.8)
	if spent:
		Effects.price(map, map.to_screen(where) - Vector2(0, 40), money(-spent) if spent > 0 else "+" + money(-spent), UI.BAD if spent > 0 else UI.GOOD)
	if tool == "lights":
		map.effects.ring(where)
	show_new_roads(before)


func step_back(undo: bool) -> void:
	map.give_up()
	var before := Effects.survey(core)
	if core.undo() if undo else core.redo():
		Feel.play("undo", 0.0, 1.0 if undo else 1.25)
		show_new_roads(before)


func show_new_roads(before: Array[Dictionary]) -> void:
	map.show_roads()
	map.effects.compare(before, Effects.survey(core))
	clear()
	show_history()
	changed.emit()


# ---------------------------------------------------------------- Showing

func show_history() -> void:
	undo_button.disabled = not core.can_undo()
	redo_button.disabled = not core.can_redo()


func show_answer() -> void:
	hint.visible = tool != "" and not working
	width_button.visible = tool == "build"
	width_button.text = ("1 lane" if lanes == 1 else "2 lanes") + ("" if one_way else " each way")
	way_button.visible = width_button.visible and has("one-way")
	way_button.text = "Other way" if turned else "One-way" if one_way else "Two-way"
	UI.paint(way_button, UI.YELLOW if one_way else UI.PAPER)
	height_button.visible = width_button.visible and (has("bridge") or has("tunnel"))
	height_button.text = HEIGHTS[height]
	height_button.icon = load("res://icons/%s.svg" % ("tunnel" if height < 0 else "bridge" if height > 0 else "build"))
	UI.paint(height_button, UI.YELLOW if height else UI.PAPER)
	advice.visible = not way_button.visible # by then the player knows, and the room is needed for the map
	options.visible = choices.size() > 1 and not working
	advice.text = "Drag a dot to change the road." if plan and tool == "build" else HINTS.get(tool, "")
	bar.modulate.a = 0.35 if working else 1.0 # to see what is being drawn behind it
	answer.visible = not plan.is_empty()
	ghost.visible = answer.visible and tool != "lights"
	map.marks.queue_redraw()
	if not plan:
		return
	no.visible = not working
	yes.visible = no.visible and plan.problem == ""
	message.add_theme_color_override("font_color", UI.INK)
	detail.text = ""
	if plan.problem:
		message.text = "Not possible"
		detail.text = plan.problem.left(1).to_upper() + plan.problem.substr(1)
		message.add_theme_color_override("font_color", UI.BAD)
	else:
		message.text = "Free" if plan.cost == 0 else "+" + money(-plan.cost) if plan.cost < 0 else money(plan.cost)
		if plan.cost > 0 and core.cost() + plan.cost > budget:
			detail.text = "Over your budget"
			message.add_theme_color_override("font_color", UI.BAD)
		elif tool == "build" and plan.speed < 50:
			detail.text = "Tight bend: %d km/h" % plan.speed
		match tool:
			"build":
				yes.text = "Build it"
			"demolish":
				yes.text = "Remove it"
			"lanes", "one-way", "lights":
				yes.text = choices[chosen].yes
	detail.visible = detail.text != ""
	if ghost.visible:
		var line: PackedVector2Array = plan.line if tool == "build" else core.road_line(target)
		# In lanes each way, so a one-way road counts half.
		var width := lanes * (0.5 if one_way else 1.0) if tool == "build" else core.road_width(target) / 2 / LANE
		var arrows := one_way
		if choices:
			if choices[chosen].flow < 0:
				line.reverse()
			arrows = choices[chosen].flow != 0
			width = choices[chosen].lanes * (0.5 if choices[chosen].flow else 1.0)
		ghost.visible = line[0].distance_to(line[-1]) > 0.1
		if ghost.visible:
			ghost.mesh = MapView.strip(line, width)
		var look := ghost.material as ShaderMaterial
		look.set_shader_parameter("arrows", 1.0 if arrows and tool != "demolish" else 0.0)
		look.set_shader_parameter("half_width", width * LANE + 0.6)
		look.set_shader_parameter("paint", BAD if plan.problem or tool == "demolish" else GOOD)
	answer.reset_size()
	place_answer()


# Where to find a tool that is new.
func show_off(key: String) -> void:
	if buttons.has(key):
		var button := buttons[key]
		button.pivot_offset = button.size / 2
		var tween := button.create_tween()
		for i in 4:
			tween.tween_property(button, "scale", Vector2(1.18, 1.18), 0.3).set_trans(Tween.TRANS_SINE)
			tween.tween_property(button, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_SINE)


# The middle of what is planned.
func centre() -> Vector2:
	if tool == "lights":
		return core.junction_place(target)
	var line: PackedVector2Array = plan.line if tool == "build" else core.road_line(target)
	return Effects.along(line, Effects.length(line) / 2)


# Beside the plan, on the screen, clear of the other buttons and of the finger.
func place_answer() -> void:
	if not plan or not is_inside_tree():
		return
	var room := answer.get_combined_minimum_size()
	var at := map.to_screen(stroke[-1] if working and tool == "build" else centre()) - global_position
	at -= Vector2(room.x / 2, room.y + (110.0 if working else 60.0))
	var top := 112.0
	if at.y < top: # no room above it
		at.y += room.y + (220.0 if working else 120.0)
	var bottom := size.y - room.y - (112.0 if working else 200.0 if tool == "build" else 190.0)
	answer.position = at.clamp(Vector2(12, top), Vector2(maxf(size.x - room.x - 12, 12), maxf(bottom, top)))
	var spot := map.to_screen(centre()) - global_position
	if tool != "build" and Rect2(answer.position, room).grow(30).has_point(spot): # it can be tapped again
		answer.position.x = spot.x + 60 if spot.x < size.x / 2 else spot.x - room.x - 60
		answer.position.x = clampf(answer.position.x, 12, maxf(size.x - room.x - 12, 12))
	if avoid and avoid.get_rect().intersects(Rect2(answer.position, room)):
		answer.position.y = avoid.get_rect().end.y + 8


func draw_marks() -> void:
	if not plan:
		return
	var marks := map.marks
	var color := Color(BAD if plan.problem else GOOD, 1.0)
	var zoom := map.world.scale.x
	if tool == "lights":
		marks.draw_arc(core.junction_place(target), maxf(14.0, RING / zoom), 0, TAU, 48, color, 6 / zoom, true)
		return
	if tool != "build":
		return
	for place: Vector2 in plan.joins: # where it joins, or ends
		marks.draw_arc(place, (RING if working else 26.0) / zoom, 0, TAU, 48, color, 5 / zoom, true)
	if not working:
		var all := handles()
		all[1] = centre()
		for place in all:
			marks.draw_circle(place, HANDLE / zoom, Color.WHITE)
			marks.draw_circle(place, HANDLE * 0.6 / zoom, color)
