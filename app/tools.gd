extends Control
# What the player does to the roads. A touch on a road or a junction offers everything it can become, each with its
# price, and a tap makes it so: undo is free. A new road is drawn first and built once the player agrees. The rules and
# prices are in the core.

signal changed
signal shown # other things are on the screen now

const UI := preload("res://ui.gd")
const Feel := preload("res://feel.gd")
const MapView := preload("res://map_view.gd")
const Effects := preload("res://effects.gd")
const Progress := preload("res://progress.gd")
const LaneTurns := preload("res://lane_turns.gd")
const RIM := 12.0 # metres of land that stay free at the edge of the map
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
var tool := "" # or "build"
var picked := "" # what was touched: "road", "junction" or nothing
var budget := INF
var lanes := 1 # of the next road, in each direction it has
var one_way := false
var height := 0 # 1: bridge, -1: tunnel
var curved := false
var stroke := PackedVector2Array() # what the finger drew, on the map
var held := -1 # handle under the finger: 0 start, 1 middle, 2 end of the stroke
var reached := 0.0 # how far the finger could miss when it drew, in metres
var target := -1 # its number
var plan := {}
var working := false # a finger is down
var felt := "" # what the finger last clicked onto
var build_button := UI.tile("Build", choose.bind("build"), "build")
var shape_button := UI.tile("Straight", change_shape, "build")
var road_type_button := UI.tile("Road type", toggle_road_picker, "lanes")
var road_picker := UI.panel(8)
var road_types: Array[Button] = []
var road_heights: Array[Button] = []
var reverse_button := UI.button("Reverse direction", reverse_road, "arrow")
var bar := HBoxContainer.new()
var advice := UI.label("", 21)
var hint := UI.panel(8) # around it. Fingers go through
var answer := UI.panel(6) # in the corner: the price and the choice
var message := UI.label("", 26)
var detail := UI.label("", 18, UI.SOFT)
var yes := UI.button("Build it", agree, "yes", UI.GOOD)
var no := UI.button("", clear, "no")
var options := HBoxContainer.new() # what the road or junction can become
var choices: Array[Dictionary] = []
var whole := false # street, not only one piece of it
var undo_button := UI.tile("Undo", step_back.bind(true), "undo")
var redo_button := UI.tile("Redo", step_back.bind(false), "redo")
var ghost := MeshInstance2D.new() # the planned road
var angle_box := UI.box(UI.PAPER, 0)
var lane_turns := LaneTurns.new()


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
	hint.mouse_filter = MOUSE_FILTER_IGNORE
	hint.add_child(advice)
	column.add_child(hint)
	make_road_picker()
	column.add_child(road_picker)
	for button: Button in [build_button, shape_button, road_type_button]:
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
	for part: Label in [message, detail]:
		part.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.add_child(part)
	no.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	no.custom_minimum_size.x = 84
	options.add_theme_constant_override("separation", 8)
	for part: Control in [no, words, options, yes]:
		row.add_child(part)
	answer.add_child(row)
	add_child(answer)
	answer.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 12)
	answer.grow_horizontal = GROW_DIRECTION_BEGIN
	answer.grow_vertical = GROW_DIRECTION_BEGIN
	add_child(lane_turns)
	lane_turns.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 12)
	lane_turns.grow_horizontal = GROW_DIRECTION_BEGIN
	lane_turns.grow_vertical = GROW_DIRECTION_BEGIN
	lane_turns.closed.connect(close_lane_turns)
	lane_turns.submitted.connect(apply_lane_turns)
	lane_turns.marked.connect(map.marks.queue_redraw)

	ghost.material = MapView.shader_material(preload("res://works.gdshader"))
	map.marks.add_child(ghost)
	ghost.show_behind_parent = true
	map.tapped.connect(touch)
	map.pressed.connect(press)
	map.dragged.connect(aim)
	map.released.connect(release)
	map.gave_up.connect(let_go)
	map.marks.draw.connect(draw_marks)
	choose("")


# Whether the player has a tool on this map.
func has(key: String) -> bool:
	return core.tools().is_empty() or core.tools().has(key)


# Call when another map has been opened.
func start_over() -> void:
	whole = false
	lanes = 1
	one_way = false
	height = 0
	curved = false
	build_button.visible = has("build")
	show_history()
	choose("")


static func money(amount: float) -> String:
	if absf(amount) < 1e6:
		return "%s$%dk" % ["-" if amount < 0 else "", roundi(absf(amount) / 1000)]
	return "%s$%.2fM" % ["-" if amount < 0 else "", absf(amount) / 1e6]


# Picks up a tool, or puts it down.
func choose(key: String) -> void:
	tool = "" if key == tool else key
	map.give_up()
	map.drawing = tool != ""
	UI.paint(build_button, UI.BLUE if tool else UI.PAPER)
	build_button.text = "Done" if tool else "Build"
	build_button.icon = load("res://icons/%s.svg" % ("yes" if tool else "build"))
	if tool and map.world.scale.x > map.wide() * 1.3: # to see where the road could lead
		map.fly(map.wide(), map.inside(map.to_map(map.size / 2), map.wide()), 0.6)
	clear()


func clear() -> void:
	working = false
	held = -1
	road_picker.hide()
	lane_turns.hide()
	stroke.clear()
	plan = {}
	target = -1
	picked = ""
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


func make_road_picker() -> void:
	var column := VBoxContainer.new()
	var types := HBoxContainer.new()
	for count in range(1, 3):
		road_types.append(UI.button("Two-way\n%d each way" % count, choose_road_type.bind(count, false), "lanes"))
	for count in range(1, 5):
		road_types.append(UI.button("One-way\n%d lane%s" % [count, "" if count == 1 else "s"], choose_road_type.bind(count, true), "oneway"))
	for button in road_types:
		types.add_child(button)
	column.add_child(types)
	var levels := HBoxContainer.new()
	for elevation: int in [0, 1, -1]:
		var button := UI.button(HEIGHTS[elevation], choose_road_height.bind(elevation), ["build", "bridge", "tunnel"][elevation])
		road_heights.append(button)
		levels.add_child(button)
	levels.add_child(reverse_button)
	column.add_child(levels)
	road_picker.size_flags_horizontal = SIZE_SHRINK_BEGIN
	road_picker.add_child(column)
	road_picker.hide()


func toggle_road_picker() -> void:
	if road_picker.visible:
		road_picker.hide()
		return
	for i in road_types.size():
		var as_one_way := i >= 2
		var count := i - 1 if as_one_way else i + 1
		road_types[i].visible = not as_one_way or has("one-way")
		UI.paint(road_types[i], UI.BLUE if as_one_way == one_way and count == lanes else UI.PAPER)
	road_heights[0].visible = has("bridge") or has("tunnel")
	road_heights[1].visible = has("bridge")
	road_heights[2].visible = has("tunnel")
	UI.paint(road_heights[0], UI.BLUE if height == 0 else UI.PAPER)
	UI.paint(road_heights[1], UI.BLUE if height == 1 else UI.PAPER)
	UI.paint(road_heights[2], UI.BLUE if height == -1 else UI.PAPER)
	reverse_button.visible = one_way and not plan.is_empty()
	(reverse_button.get_parent() as Control).visible = road_heights[0].visible or reverse_button.visible
	road_picker.show()


func choose_road_type(count: int, in_one_direction: bool) -> void:
	lanes = count
	one_way = in_one_direction
	road_picker.hide()
	plan_again()


func choose_road_height(elevation: int) -> void:
	height = elevation
	road_picker.hide()
	plan_again()


func reverse_road() -> void:
	stroke.reverse()
	road_picker.hide()
	plan_again()


func change_shape() -> void:
	curved = not curved
	if plan:
		if not curved:
			stroke = [stroke[0], stroke[-1]]
		plan_again()
		even_out()
	else:
		show_answer()


func plan_again() -> void:
	if plan and tool == "build":
		propose(plan_road())
	else:
		show_answer()


func plan_road() -> Dictionary:
	return core.plan_road(stroke, lanes, reached, int(one_way), height, not curved)


# ---------------------------------------------------------------- Planning

func reach() -> float:
	return REACH / map.world.scale.x


func press(at: Vector2) -> void:
	road_picker.hide()
	working = true
	held = handle_at(at)
	if held < 0:
		clear()
		working = true
		stroke = [at, at]
	aim(at)


func aim(at: Vector2) -> void:
	draw_to(at)
	for i in stroke.size(): # nothing is built beyond the land
		stroke[i] = stroke[i].clamp(map.land.position + Vector2(RIM, RIM), map.land.end - Vector2(RIM, RIM))
	reached = reach()
	propose(plan_road())


# ---------------------------------------------------------------- What is there already

# Offers what the junction or road here can become.
func touch(at: Vector2) -> void:
	if not is_visible_in_tree():
		return
	if lane_turns.visible:
		lane_turns.pick_marker(at, reach())
		return
	clear()
	var node := core.junction_at(at, reach() * 0.9) if has("lights") or can_edit_lane_turns() else -1
	var road := core.road_at(at, maxf(reach(), 2 * LANE))
	if node < 0 and road < 0:
		return
	picked = "road" if node < 0 else "junction"
	target = road if node < 0 else node
	Progress.learn("touch")
	Feel.play("tick")
	Feel.buzz(12, 0.4)
	offer()
	UI.pop(answer)
	var below := map.to_screen(at).y - (map.size.y - 170.0)
	if below > 0.0: # clear of the answer
		map.fly(map.world.scale.x, map.to_map(map.size / 2 + Vector2(0, below)), 0.3)


# Whether a change of the road is for all of its street. It stays that way, for the next street.
func whole_street() -> bool:
	return whole and picked == "road" and core.street(target).size() > 1


func switch_street() -> void:
	whole = not whole
	offer()


# Works out what the road or junction can become, and shows it.
func offer() -> void:
	choices.clear()
	for choice in road_choices(target) if picked == "road" else junction_choices(target):
		choice.plan = plan_choice(choice)
		choice.houses = choice.plan.problem == "" and not sold().is_empty()
		if choice.plan.problem != "nothing to change":
			choices.append(choice)
	# What cannot be done here comes last, and what never can be only if there is nothing else to say.
	var sense := func(c: Dictionary) -> int: return 0 if c.plan.problem == "" else 2 if c.plan.problem.contains("off the map") else 1
	if choices.any(func(c: Dictionary) -> bool: return sense.call(c) < 2):
		choices = choices.filter(func(c: Dictionary) -> bool: return sense.call(c) < 2)
	choices = choices.filter(func(c: Dictionary) -> bool: return sense.call(c) == 0) + choices.filter(func(c: Dictionary) -> bool: return sense.call(c) > 0)
	show_choices()
	show_answer()


func plan_choice(choice: Dictionary) -> Dictionary:
	if picked == "junction":
		return core.plan_junction(target, choice.control, choice.get("favoured", Vector2.ZERO), choice.get("no_left", false))
	if whole_street() and choice.has("lanes"):
		return core.plan_street(target, choice.lanes, choice.flow)
	return core.plan_lanes(target, choice.lanes, choice.flow) if choice.has("lanes") else core.plan_demolition(target)


# What a road can become. way: along the road on the map, for an arrow.
func road_choices(road: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var flow := core.road_flow(road)
	var now := core.road_lanes(road)
	if has("lanes"):
		for count: int in [1, 2, 4] if flow else [1, 2]:
			if count != now or whole_street() and Array(core.street(road)).any(func(r: int) -> bool: return core.road_lanes(r) != count):
				out.append({"lanes": count, "flow": flow, "icon": "lanes",
						"text": "%d lane%s" % [count, "" if count == 1 else "s"] if flow else "%d each way" % count})
	# Of a whole street, those that lead off the map stay as they are.
	var turns := not whole_street() or Array(core.street(road)).any(func(r: int) -> bool: return not core.road_open(r, 0) and not core.road_open(r, 1))
	if has("one-way") and turns:
		var line := core.road_line(road)
		for way: int in [-flow] if flow else [1, -1]:
			out.append({"lanes": now if flow else now * 2, "flow": way, "text": "Turn round" if flow else "One-way", "icon": "arrow", "way": (line[-1] - line[0]) * way})
		if flow:
			out.append({"lanes": maxi(floori(now / 2.0), 1), "flow": 0, "text": "Both ways", "icon": "lanes"})
	if has("demolish") and not whole_street():
		out.append({"text": "Remove", "icon": "demolish"})
	return out


# What a junction can become. The first one is what players want most often: lights, or none.
func junction_choices(node: int) -> Array[Dictionary]:
	if not has("lights"):
		return []
	var control := core.junction_control(node)
	var favoured := core.junction_favoured(node)
	var no_left := core.junction_no_left(node)
	var out: Array[Dictionary] = []
	if control != 1 or favoured:
		out.append({"control": 1, "no_left": no_left, "text": "Lights" if control != 1 else "Equal green", "icon": "lights"})
	if control != 0 or favoured:
		out.append({"control": 0, "no_left": no_left, "text": "No lights" if control == 1 else "Give way", "icon": "give_way"})
	if control == 1 and not favoured:
		out.reverse()
	if control != 2 and has("roundabout"):
		out.append({"control": 2, "text": "Roundabout", "icon": "roundabout"})
	if control != 2 and has("signs"):
		for way in core.junction_ways(node):
			if absf(way.dot(favoured)) < 0.8:
				out.append({"control": control, "favoured": way, "no_left": no_left, "icon": "arrow", "way": way,
						"text": "Longer green" if control == 1 else "Goes first"})
		out.append({"control": control, "favoured": favoured, "no_left": not no_left, "icon": "no_left", "text": "Left turns" if no_left else "No left"})
	return out


func show_choices() -> void:
	for old in options.get_children():
		options.remove_child(old)
		old.queue_free()
	if picked == "junction" and can_edit_lane_turns():
		var approaches := core.lane_approaches(target)
		if approaches:
			options.add_child(UI.tile("Lane turns", open_lane_turns.bind(approaches), "lanes"))
	if picked == "road" and (has("lanes") or has("one-way")) and core.street(target).size() > 1:
		var switch := UI.tile("Whole street\n%s" % ("on" if whole else "off"), switch_street, "lanes")
		UI.paint(switch, UI.YELLOW if whole else UI.PAPER)
		options.add_child(switch)
	for choice in choices:
		var possible: bool = choice.plan.problem == ""
		var button := UI.tile("%s\n%s" % [choice.text, (price(choice.plan) + (", houses go" if choice.houses else "")) if possible else "not here"], make.bind(choice), choice.icon)
		if not possible:
			button.modulate.a = 0.55
		if choice.has("way"): # the arrow turns, the button does not
			var arrow := TextureRect.new()
			arrow.texture = button.icon
			arrow.modulate = UI.BLUE
			arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			arrow.mouse_filter = MOUSE_FILTER_IGNORE
			arrow.size = Vector2(38, 38)
			arrow.pivot_offset = arrow.size / 2
			arrow.rotation = (choice.way as Vector2).angle()
			button.add_child(arrow)
			button.icon = null
			button.text = "\n" + button.text
			button.resized.connect(func() -> void: arrow.position = Vector2((button.size.x - 38) / 2, 5))
		options.add_child(button)


func can_edit_lane_turns() -> bool:
	return core.tools().has("turn-lanes") or (core.tools().is_empty() and core.budgets().is_empty())


func open_lane_turns(approaches: Array[Dictionary]) -> void:
	var on_left := map.to_screen(core.junction_place(target)).x > map.size.x / 2.0
	lane_turns.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT if on_left else PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 12)
	lane_turns.grow_horizontal = GROW_DIRECTION_END if on_left else GROW_DIRECTION_BEGIN
	lane_turns.open(approaches)
	show_answer()


func close_lane_turns() -> void:
	lane_turns.hide()
	show_answer()


func apply_lane_turns(approach: Dictionary, masks: PackedInt32Array) -> void:
	plan = core.plan_lane_turns(approach.road, approach.end, masks)
	var problem: String = plan.get("problem", "Cannot change these lanes")
	if problem:
		lane_turns.refuse(problem)
		plan = {}
		return
	agree()


static func price(what: Dictionary) -> String:
	return "free" if what.cost == 0 else "+" + money(-what.cost) if what.cost < 0 else money(what.cost)


func make(choice: Dictionary) -> void:
	plan = plan_choice(choice)
	if plan.problem:
		detail.text = plan.problem.left(1).to_upper() + plan.problem.substr(1)
		detail.show()
		Feel.buzz(30, 0.5)
		plan = {}
		return
	agree()


# ---------------------------------------------------------------- A new road

# Draws the stroke on, or pulls at one of its handles.
func draw_to(at: Vector2) -> void:
	if not curved:
		stroke[0 if held == 0 else -1] = at
		return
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
	if stroke.size() < 2:
		return []
	var middle := (stroke.size() - 1) / 2.0
	return [stroke[0], stroke[floori(middle)].lerp(stroke[ceili(middle)], 0.5), stroke[-1]]


func handle_at(at: Vector2) -> int:
	var best := -1
	var nearest := reach()
	var all := handles()
	for i in all.size():
		if i == 1 and not curved:
			continue
		if all[i].distance_to(at) < nearest:
			nearest = all[i].distance_to(at)
			best = i
	return best


func release(at: Vector2) -> void:
	working = false
	if Effects.length(stroke) * map.world.scale.x < REACH:
		touch(at)
		return
	even_out()
	show_answer()
	if plan:
		UI.pop(answer)


# Fast and slow parts of a stroke count the same from now on, so that its handles pull evenly. Its ends move to
# where the road begins and ends.
func even_out() -> void:
	if not curved:
		stroke = [plan.joins[0], plan.joins[-1]]
		reached = 0.01
		return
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


# A click whenever the finger finds something to join.
func feel_joins() -> void:
	var now := str(plan.joins.size())
	for end: Array in [[plan.joins[0], stroke[0]], [plan.joins[-1], stroke[-1]]]:
		now += "+" if (end[0] as Vector2).distance_to(end[1]) > 0.01 else "-"
	if now != felt and now.count("+") + int(now) > felt.count("+") + int(felt):
		Feel.play("tick")
		Feel.buzz(12, 0.4)
	felt = now


func agree() -> void:
	var where := centre()
	var spent := core.cost()
	var fewer := core.road_count()
	var before := Effects.survey(core)
	if not core.commit():
		return
	spent = core.cost() - spent
	if tool and not picked:
		Progress.learn("draw")
	Feel.play("demolish" if core.road_count() < fewer else "build")
	Feel.buzz(45, 0.8)
	if spent:
		Effects.price(map, map.to_screen(where) - Vector2(0, 40), money(-spent) if spent > 0 else "+" + money(-spent), UI.BAD if spent > 0 else UI.GOOD)
	if picked == "junction":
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
	show_history()
	clear()
	changed.emit()


# ---------------------------------------------------------------- Showing

func show_history() -> void:
	undo_button.disabled = not core.can_undo()
	redo_button.disabled = not core.can_redo()


func show_answer() -> void:
	var building := tool == "build"
	var free := not working and not picked
	advice.text = "" if working or plan or picked else "Draw a road with one finger." if building and not Progress.knows("draw") \
			else "Touch a road or a junction to change it." if not building and not Progress.knows("touch") else ""
	hint.visible = advice.text != ""
	shape_button.visible = building and free
	shape_button.text = "Curved" if curved else "Straight"
	road_type_button.visible = building and free
	road_type_button.text = "%s · %s" % [HEIGHTS[height], "%d one-way" % lanes if one_way else "%d each way" % lanes]
	if not road_type_button.visible:
		road_picker.hide()
	build_button.visible = has("build") and free and not plan
	answer.visible = not lane_turns.visible and (picked != "" or not plan.is_empty())
	ghost.visible = answer.visible and picked != "junction"
	options.visible = picked != ""
	map.marks.queue_redraw()
	shown.emit()
	if not answer.visible:
		return
	no.visible = not working
	yes.visible = no.visible and not picked and plan.problem == ""
	message.add_theme_color_override("font_color", UI.INK)
	detail.text = ""
	var line: PackedVector2Array
	# In lanes each way, so a one-way road counts half.
	var width := lanes * (0.5 if one_way else 1.0)
	var arrows := one_way
	if picked == "road":
		line = core.road_line(target)
		width = core.road_width(target) / 2 / LANE
		arrows = core.road_flow(target) != 0
		if core.road_flow(target) < 0:
			line.reverse()
		message.text = "One-way" if arrows else "Road"
		detail.text = "%d lane%s now" % [core.road_lanes(target), "" if core.road_lanes(target) == 1 else "s"] if arrows else "%d each way now" % core.road_lanes(target)
	elif picked:
		message.text = "Junction"
		detail.text = ["gives way now", "has lights now", "is a roundabout"][core.junction_control(target)]
	else:
		line = plan.line
		if plan.problem:
			message.text = "Not possible"
			detail.text = plan.problem.left(1).to_upper() + plan.problem.substr(1)
			message.add_theme_color_override("font_color", UI.BAD)
		else:
			message.text = price(plan)
			if plan.cost > 0 and core.cost() + plan.cost > budget:
				detail.text = "Over your budget"
				message.add_theme_color_override("font_color", UI.BAD)
			elif sold():
				detail.text = "%d block%s of houses must go" % [sold().size(), "" if sold().size() == 1 else "s"]
			elif plan.speed < 50:
				detail.text = "Tight bend: %d km/h" % plan.speed
			if not Array(plan.joins).any(func(p: Vector2) -> bool: return core.road_at(p, 1.0) >= 0 or core.roundabouts().any(func(r: Dictionary) -> bool: return r.centre.distance_to(p) < r.radius)): # people do build in pieces
				detail.text = (detail.text + "\nIt joins no other road yet").strip_edges()
	detail.visible = detail.text != ""
	if ghost.visible:
		ghost.visible = line[0].distance_to(line[-1]) > 0.1
		if ghost.visible:
			ghost.mesh = MapView.strip(line, width)
		var look := ghost.material as ShaderMaterial
		look.set_shader_parameter("arrows", 1.0 if arrows else 0.0)
		look.set_shader_parameter("half_width", width * LANE + 0.6)
		look.set_shader_parameter("paint", BAD if plan.get("problem", "") else GOOD)
	answer.reset_size()


# The blocks of houses that the plan needs the place of.
func sold() -> Array:
	var gone := core.bought(false)
	return core.bought(true).filter(func(block: Rect2) -> bool: return not block in gone)


# The middle of what is planned.
func centre() -> Vector2:
	if picked == "junction":
		return core.junction_place(target)
	var line: PackedVector2Array = core.road_line(target) if picked else plan.line
	return Effects.along(line, Effects.length(line) / 2)


# The smaller angle between the finished preview and the existing road's local centreline.
func join_angle(at: Vector2) -> int:
	var cosines: PackedFloat64Array = plan.join_cosines
	var index: int = plan.joins.find(at)
	if index < 0 or index >= cosines.size() or cosines[index] < 0:
		return -1
	return roundi(rad_to_deg(acos(clampf(cosines[index], 0.0, 1.0))))


func draw_marks() -> void:
	var marks := map.marks
	var zoom := map.world.scale.x
	if picked == "junction":
		marks.draw_arc(core.junction_place(target), maxf(14.0, RING / zoom), 0, TAU, 48, GOOD, 6 / zoom, true)
		if lane_turns.visible:
			lane_turns.draw_markers(marks, zoom)
	if whole_street(): # how far it goes
		for road in core.street(target):
			marks.draw_polyline(core.road_line(road), Color(GOOD, 0.45), 9 / zoom, true)
	if picked or not plan:
		return
	var color := Color(BAD if plan.problem else GOOD, 1.0)
	for block: Rect2 in sold():
		marks.draw_rect(block, Color(UI.YELLOW, 0.45))
		marks.draw_rect(block, UI.YELLOW, false, 5 / zoom)
	var obstacle := PackedVector2Array(plan.get("obstacle", [])).duplicate() # the plan keeps its own
	if obstacle.size() > 2:
		marks.draw_colored_polygon(obstacle, Color(BAD, 0.15))
		obstacle.append(obstacle[0])
		marks.draw_polyline(obstacle, color, 5 / zoom, true)
	for place: Vector2 in plan.joins: # where it joins, or ends
		marks.draw_arc(place, (RING if working else 26.0) / zoom, 0, TAU, 48, color, 5 / zoom, true)
		var angle := join_angle(place)
		if angle < 0:
			continue
		var text := "%d°" % angle
		var wide := UI.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		marks.draw_set_transform(place + Vector2(30, -30) / zoom, 0, Vector2.ONE / zoom)
		marks.draw_style_box(angle_box, Rect2(-wide / 2 - 7, -13, wide + 14, 26))
		marks.draw_string(UI.FONT, Vector2(-wide / 2, 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UI.INK)
		marks.draw_set_transform(Vector2.ZERO)
	if not working:
		var all := handles()
		if curved:
			all[1] = centre()
		else:
			all.remove_at(1)
		for place in all:
			marks.draw_circle(place, HANDLE / zoom, Color.WHITE)
			marks.draw_circle(place, HANDLE * 0.6 / zoom, color)
