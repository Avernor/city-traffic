extends SceneTree
# Headless tests of the app: godot --headless --path app --script res://test.gd

const Main := preload("res://main.gd")
const Level := preload("res://level.gd")
const Levels := preload("res://levels.gd")
const Progress := preload("res://progress.gd")
const PhoneTest := preload("res://phone_test.gd")
const Ads := preload("res://ads.gd")
const LIGHTS: Array[Color] = [Color(0.30, 0.86, 0.52), Color(1.0, 0.76, 0.25), Color(0.95, 0.30, 0.30)]

var failures := 0


class TestAds extends Node:
	signal shown(slot: StringName)
	signal finished(slot: StringName, earned: bool)
	var accepts := true
	var requests: Array[StringName] = []

	func has_ad(_slot: StringName) -> bool:
		return true

	func show_ad(slot: StringName) -> bool:
		requests.append(slot)
		return accepts


func check(name: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", name])
	failures += int(not ok)


func _initialize() -> void:
	Progress.path = "user://test_progress.cfg"
	DirAccess.remove_absolute(Progress.path)
	same_result()
	for key: String in ["junction", "town", "city", "river"]:
		smooth(key)
	levels()
	lights()
	mistakes()
	numbers()
	await touch()
	await editing()
	await play()
	await lane_turns()
	await ad_placements()
	print("failures: %d" % failures)
	quit(1 if failures else 0)


func scenario(key: String) -> String:
	return FileAccess.get_file_as_string("res://scenarios/%s.txt" % key)


func opened(key: String) -> TrafficCore:
	var core := TrafficCore.new()
	var problem := core.load(scenario(key))
	check("%s loads %s" % [key, problem], problem.is_empty())
	return core


func same_result() -> void:
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PhoneTest.EXPECTED))
	for key: String in expected.results:
		var core := opened(key)
		core.run(int(expected.steps))
		check("%s: same result as the command-line core" % key, core.checksum() == expected.results[key])


func levels() -> void:
	var files := Array(DirAccess.get_files_at("res://scenarios")).filter(func(f: String) -> bool: return f.ends_with(".txt")).map(func(f: String) -> String: return f.get_basename())
	var seen := {}
	for level in Levels.ALL:
		var core := TrafficCore.new()
		check("level %s opens" % level.key, files.has(level.key) and core.load(scenario(level.key)) == "" and core.budgets().size() == 3 and core.target() > 0.0)
		check("and can be told apart", level.title != "" and level.story != "" and not seen.has(level.key) and not seen.has(level.title))
		seen[level.key] = true
		seen[level.title] = true
	check("a new player can choose between a few levels", Progress.next() == Levels.ALL[0].key and Progress.is_open(Levels.ALL[2].key) and not Progress.is_open(Levels.ALL[3].key))
	Progress.won(Levels.ALL[1].key, 2, 5e5)
	Progress.won(Levels.ALL[1].key, 1, 9e5)
	check("the best result counts", Progress.stars(Levels.ALL[1].key) == 2 and Progress.best(Levels.ALL[1].key) == 5e5 and Progress.total() == 2)
	check("a win opens another level", Progress.is_open(Levels.ALL[3].key) and Progress.next() == Levels.ALL[0].key)
	Progress.keep_roads("river", "some\nroads")
	Progress.file = null # as after a new start of the app
	check("progress is kept", Progress.stars(Levels.ALL[1].key) == 2 and Progress.roads("river") == "some\nroads")
	check("a level with roads of the player stays open", Progress.is_open("river") and not Progress.is_open("locks"))
	Progress.file = ConfigFile.new()
	Progress.file.save(Progress.path)


# Follows every car from step to step, as drawn.
func smooth(key: String) -> void:
	var core := opened(key)
	core.run(3000)
	var before := core.vehicles(1.0)
	var worst := {"change": 0.0, "sideways": 0.0, "turned": 0.0}
	var followed := 0
	var last := {} # slot to the metres moved forward in the step before
	var gaps := 0
	for s in 1500:
		core.run(1)
		var after := core.vehicles(1.0)
		var start := core.vehicles(0.0)
		for i in range(0, mini(before.size(), after.size()), 12):
			# The paint number belongs to the trip: another one is another car.
			if before[i + 8] != after[i + 8] or before[i + 11] == 0.0 or after[i + 11] == 0.0:
				last.erase(i)
				continue
			followed += 1
			var ahead := Vector2(before[i], before[i + 4]).normalized()
			var moved := Vector2(after[i + 3] - before[i + 3], after[i + 7] - before[i + 7])
			var forward := moved.dot(ahead)
			worst.change = maxf(worst.change, absf(forward - last.get(i, forward)))
			last[i] = forward
			worst.sideways = maxf(worst.sideways, absf(moved.cross(ahead)))
			worst.turned = maxf(worst.turned, absf(ahead.angle_to(Vector2(after[i], after[i + 4]))))
			gaps += int(Vector2(start[i + 3] - before[i + 3], start[i + 7] - before[i + 7]).length() > 0.01)
		before = after
	print("     %s: %d movements, at most %.2f m more or less than in the step before, %.2f m sideways, %.0f degrees" % [key, followed, worst.change, worst.sideways, rad_to_deg(worst.turned)])
	check("%s: cars were followed" % key, followed > 10000)
	# The hardest braking, 8 m/s², changes a step by 0.32 m.
	check("%s: no car jumps" % key, worst.change < 0.45 and worst.sideways < 1.0 and worst.turned < deg_to_rad(30))
	check("%s: each step is drawn from where the last one ended" % key, gaps == 0)


func lights() -> void:
	var core := opened("town")
	var turns := core.bar_turns()
	var wrong := 0
	var seen := {}
	for s in 600:
		core.run(1)
		var bars := core.bars()
		for i in turns.size():
			if turns[i] >= 0:
				var light := core.light(turns[i])
				seen[light] = true
				wrong += int(not Color(bars[i * 12 + 8], bars[i * 12 + 9], bars[i * 12 + 10]).is_equal_approx(LIGHTS[light]))
	check("every light is drawn as the core has it", wrong == 0 and seen.size() == 3)
	# Signals: a lane has a bar for each way it leads.
	check("every way at the crossing has its light", opened("crossing").bar_turns().size() == 4 * 3)
	check("every way at the town's signal too", Array(turns).filter(func(t: int) -> bool: return t >= 0).size() == 2 * 3 + 2 * 4)
	check("side roads get a give-way line", turns.has(-1))


func mistakes() -> void:
	var core := TrafficCore.new()
	check("a broken map is explained", core.load("nonsense") != "")
	check("a map with an impossible road too", core.load("traffic-scenario 1\nnode a 0 0\nnode b 5 0\nroad a b lanes 1 speed 50") != "")
	check("and leaves nothing running", core.vehicles(1.0).is_empty() and core.checksum() == "" and core.road_count() == 0)


func numbers() -> void:
	var values := PackedFloat64Array(range(100, 0, -1))
	check("percentiles", PhoneTest.percentile(values, 0.95) == 95.0 and PhoneTest.percentile(values, 1.0) == 100.0)
	check("verdicts", PhoneTest.verdict(5.1, 5.0) == "over" and PhoneTest.verdict(5.0, 5.0) == "within" and PhoneTest.verdict(-1.0, 5.0) == "unknown,")


func finger(at: Vector2, pressed: bool, index := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = pressed
	event.index = index
	root.push_input(event, true)


func drag(at: Vector2, index := 0) -> void:
	var event := InputEventScreenDrag.new()
	event.position = at
	event.index = index
	root.push_input(event, true)


func tap(button: Button) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new() # what the engine makes of a touch
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		root.push_input(event, true)


func touch() -> void:
	root.size = Vector2i(1280, 600)
	var app := Main.new()
	root.add_child(app)
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	await process_frame
	app.open("town")
	await process_frame
	var map := app.map
	var world: Node2D = map.world
	check("the town opens close by and with traffic", world.scale.x >= map.OPENING and map.core.driving() > 20)
	var junctions: Array = map.core.junctions()
	check("on a junction", junctions.any(func(j: Dictionary) -> bool: return (world.position + j.centre * world.scale).distance_to(map.size / 2) < 1.0))
	map.look(true)
	var on_screen := Rect2(world.position + map.bounds.position * world.scale, map.bounds.size * world.scale)
	check("the whole town fits on the screen", Rect2(Vector2.ZERO, map.size).encloses(on_screen))
	map.place(2.0, map.size / 2 - map.bounds.get_center() * 2.0) # with room to move
	on_screen = Rect2(world.position + map.bounds.position * world.scale, map.bounds.size * world.scale)
	finger(Vector2(600, 300), true)
	drag(Vector2(650, 330))
	finger(Vector2(650, 330), false)
	check("one finger moves the map", world.position.is_equal_approx(on_screen.position + Vector2(50, 30) - map.bounds.position * world.scale))
	var zoom := world.scale.x
	var held := (Vector2(500, 300) - world.position) / world.scale
	finger(Vector2(400, 300), true)
	finger(Vector2(600, 300), true, 1)
	drag(Vector2(800, 300), 1)
	drag(Vector2(300, 300))
	finger(Vector2(300, 300), false)
	finger(Vector2(800, 300), false, 1)
	check("two fingers zoom", is_equal_approx(world.scale.x, zoom * 2.5))
	check("around the place between them", ((Vector2(550, 300) - world.position) / world.scale).distance_to(held) < 0.1)
	finger(Vector2(600, 300), true)
	drag(Vector2(90000, 300))
	finger(Vector2(90000, 300), false)
	var middle := (map.size / 2 - world.position) / world.scale
	check("the map cannot be lost", map.bounds.grow(1).has_point(middle))
	var place := world.position
	finger(app.pause_button.get_global_rect().get_center(), true)
	drag(Vector2(600, 300))
	finger(Vector2(600, 300), false)
	check("a touch on a button does not move the map", world.position == place)

	tap(app.pause_button)
	var time := map.core.time()
	app._process(0.1)
	app._process(0.1)
	check("pause stops the traffic", map.core.time() == time)
	tap(app.pause_button)
	for expected: int in [1, 2, 4, 8]:
		time = map.core.time()
		for i in 20:
			app._process(0.1)
		check("speed %d" % expected, absf(map.core.time() - time - 2.0 * expected) < 0.21)
		tap(app.speed_button)
	check("after the last speed comes the first", app.speed == 1)
	tap(app.menu_button)
	await process_frame
	tap(app.menu.find_children("*", "Button", true, false)[0])
	for i in 3:
		await process_frame
	check("the menu leads to the list of levels", app.list.visible and app.list.cards.size() == Levels.ALL.size() + Levels.FREE.size() and app.paused)
	var card: Button = app.list.cards[Levels.ALL[0].key]
	check("which shows the open and the closed ones", not card.disabled and app.list.cards[Levels.ALL[-1].key].disabled)
	app.list.cards.city.pressed.emit()
	await create_timer(1.6).timeout
	check("another map opens", map.core.road_count() > 100 and not app.menu.visible)

	app.start_test()
	for i in 60: # where the test changes maps
		await process_frame
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	for i in 3:
		await process_frame
	check("leaving the phone test early opens the level", app.test == null and map.core.road_count() == 4 and app.level.visible and absf(map.core.time() - 600.0) < 2.0)
	app.queue_free()
	await process_frame


# Draws or taps with one finger, in places on the map.
# The button for a change of what was touched.
func option(tools: Control, text: String) -> Button:
	for button in tools.options.get_children():
		if button.text.contains(text):
			return button
	return null


func stroke(map: Control, from: Vector2, to: Vector2) -> void:
	var a: Vector2 = map.world.position + from * map.world.scale
	var b: Vector2 = map.world.position + to * map.world.scale
	finger(a, true)
	if from != to:
		drag(a.lerp(b, 0.5))
		drag(b)
	finger(b, false)


func pick_road_type(tools: Control, index: int) -> void:
	tap(tools.road_type_button)
	await process_frame
	tap(tools.road_types[index])


func editing() -> void:
	root.size = Vector2i(1280, 600)
	var app := Main.new()
	root.add_child(app)
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	await process_frame
	app.open("town")
	await process_frame
	var map := app.map
	var core: TrafficCore = map.core
	var tools := app.tools
	app.set_paused(true)
	map.place(1.5, Vector2(500, 260)) # the main crossing of the town is at the origin
	var place: Vector2 = map.world.position
	var roads := core.road_count()
	check("nothing to undo at first", tools.undo_button.disabled and tools.redo_button.disabled and not tools.answer.visible)

	tap(tools.build_button)
	var diagonal_start := map.to_screen(Vector2(-200, 6))
	var diagonal_end := map.to_screen(Vector2(4, 240))
	finger(diagonal_start, true)
	drag(map.to_screen(Vector2(-160, 90)))
	drag(diagonal_end)
	finger(diagonal_end, false)
	check("a stroke shows a road and its price", tools.plan.problem == "" and tools.plan.cost > 300e3 and tools.message.text.begins_with("$") and tools.yes.visible)
	check("its ends snap to the roads", tools.plan.line[0].is_equal_approx(Vector2(-200, 0)) and tools.plan.line[-1].is_equal_approx(Vector2(0, 250)))
	check("straight mode ignores a crooked stroke", tools.plan.line.size() == 2 and tools.handle_at(tools.handles()[1]) < 0)
	check("the map stays where it is", map.world.position == place)
	check("nothing is built yet", core.road_count() == roads and core.cost() == 0.0)
	await process_frame
	tap(tools.no)
	check("cancel forgets it", not tools.plan and core.road_count() == roads)
	stroke(map, Vector2(-330, 0), Vector2(-330, 95))
	check("an angle is shown only at the existing road", tools.join_angle(tools.plan.joins[0]) == 90 and tools.join_angle(tools.plan.joins[-1]) == -1)
	tools.clear()
	stroke(map, Vector2(-200, 6), Vector2(4, 240))
	var price: float = tools.plan.cost
	await process_frame
	await pick_road_type(tools, 1)
	check("two lanes cost more", is_equal_approx(roundf(tools.plan.cost / price * 10), 16) and tools.plan.problem == "")
	await process_frame
	await pick_road_type(tools, 0)
	await process_frame
	tap(tools.yes)
	check("the road is built, joined and paid for", core.road_count() == roads + 2 and core.cost() == price and not tools.plan)
	check("the total is shown", app.status.text.contains(tools.money(price)))
	var time := core.time()
	app.set_paused(false)
	for i in 20:
		app._process(0.1)
	check("the traffic goes on", core.time() > time and core.driving() > 20)
	app.set_paused(true)

	stroke(map, Vector2(-200, -100), Vector2(-150, -100))
	finger(Vector2(700, 300), true) # clear of the answer
	finger(Vector2(900, 300), true, 1)
	drag(Vector2(1000, 300), 1)
	finger(Vector2(700, 300), false)
	finger(Vector2(1000, 300), false, 1)
	check("two fingers still zoom, and leave the plan alone", map.world.scale.x > 1.6 and tools.plan)
	map.place(1.5, Vector2(500, 260))
	finger(Vector2(700, 200), true)
	drag(Vector2(800, 200))
	check("a stroke can start anywhere", not tools.plan.is_empty())
	finger(Vector2(700, 400), true, 1)
	check("a second finger ends a stroke", not tools.plan)
	finger(Vector2(800, 200), false)
	finger(Vector2(700, 400), false, 1)
	stroke(map, Vector2(-200, 40), Vector2(-200, 45))
	check("a tap builds nothing", not tools.plan)
	stroke(map, Vector2(60, 8), Vector2(200, 8))
	stroke(map, Vector2(0, 0), Vector2(250, 0))
	check("an impossible road says why", tools.plan.problem != "" and tools.message.text == "Not possible" and not tools.yes.visible)

	await curves(app)
	await directions(app)
	tap(tools.build_button)
	stroke(map, Vector2(-200, -100), Vector2(-150, -100))
	await process_frame
	tap(tools.no)
	await process_frame
	tap(tools.build_button)
	check("the cross drops the plan, Done puts the pencil down", not tools.plan and not map.drawing)
	stroke(map, Vector2(125, 5), Vector2(125, 5))
	await process_frame
	check("a touch offers what a road can become, with prices", tools.picked == "road" and option(tools, "1 each way").text.contains("$") and option(tools, "One-way") and option(tools, "Remove").text.contains("$25k"))
	check("instead of the other buttons, and away from the road", not app.bar.is_visible_in_tree() and not tools.answer.get_global_rect().has_point(map.to_screen(Vector2(125, 0))))
	tap(option(tools, "Remove"))
	check("one more, and it is done", core.road_count() == roads + 1 and core.cost() == price + 25e3 and not tools.picked and app.bar.is_visible_in_tree())
	stroke(map, Vector2(-400, 0), Vector2(-400, 0))
	await process_frame
	check("a road off the map has to stay, so that is not offered", tools.picked == "road" and not option(tools, "Remove"))
	stroke(map, Vector2(-150, -120), Vector2(-150, -120))
	check("a touch beside the roads picks nothing", not tools.picked)
	stroke(map, Vector2(0, 120), Vector2(0, 120))
	await process_frame
	tap(option(tools, "2 each way"))
	check("a road gets wider", core.road_lanes(core.road_at(Vector2(0, 120), 5.0)) == 2)
	var spent := core.cost()
	stroke(map, Vector2(3, -217), Vector2(3, -217))
	await process_frame
	check("a junction has other options", tools.picked == "junction" and not option(tools, "each way"))
	tap(option(tools, "Lights"))
	check("lights", core.cost() == spent + 50e3)
	stroke(map, Vector2(3, -217), Vector2(3, -217))
	await process_frame
	tap(option(tools, "No lights"))
	check("and off again", core.cost() == spent)

	var total := core.cost()
	for i in 5:
		check("undo is possible", not tools.undo_button.disabled and tools.undo_button.is_visible_in_tree())
		tap(tools.undo_button)
		await process_frame
	check("undo gives everything back", core.road_count() == roads and core.cost() == 0.0 and tools.undo_button.disabled)
	for i in 5:
		tap(tools.redo_button)
		await process_frame
	check("redo makes it again", core.cost() == total and tools.redo_button.disabled)
	var spot := tools.undo_button.get_global_rect().get_center()
	for i in 2:
		check("Undo stays under the finger", tools.undo_button.get_global_rect().has_point(spot))
		tools.undo_button.pressed.emit()
		await process_frame
	for i in 2:
		tap(tools.redo_button)
		await process_frame
	check("no route is cut off", core.routes_cut_off() == 0 and not app.status.text.contains("Cut off"))
	map.place(1.0, Vector2(900, 150)) # clear of the buttons
	for at: Vector2 in [Vector2(-40, 210), Vector2(0, 60), Vector2(100, 250)]:
		stroke(map, at, at)
		await process_frame
		tap(option(tools, "Remove"))
	map.place(1.5, Vector2(500, 260))
	check("a route that is cut off is reported", core.routes_cut_off() > 0 and app.status.text.contains("Cut off"))
	stroke(map, Vector2(-200, 40), Vector2(-200, 40))
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check("back lets go of a road", not tools.picked)
	tap(tools.build_button)
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check("back puts the pencil down", tools.tool == "" and not map.drawing)
	tap(tools.build_button)
	finger(Vector2(300, 200), true)
	drag(Vector2(400, 200))
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	drag(Vector2(500, 260))
	finger(Vector2(500, 260), false)
	check("also in the middle of a stroke", not tools.plan and tools.tool == "")
	stroke(map, Vector2.ZERO, Vector2(50, 20))
	check("then one finger moves the map again", map.world.position != place)
	var left := core.road_count()
	app.open("river")
	app.open("town")
	check("the roads are still there another time", core.cost() == map.core.cost() and core.road_count() == left and not tools.undo_button.disabled)
	app.start_afresh()
	check("or the map starts over", core.cost() == 0.0 and core.road_count() == roads and tools.undo_button.disabled)

	# The largest map. The budgets of 50 and 100 ms are for the phone, so this leaves some room.
	app.open("city")
	var ms := PhoneTest.edit(map)
	for i in 4: # other programs can only add time
		core.undo()
		ms = ms.min(PhoneTest.edit(map))
	print("     city: %.1f ms to plan, %.1f ms to change" % [ms.x, ms.y])
	check("editing is quick", ms.x > 0 and ms.x < 25 and ms.y < 80)
	app.queue_free()
	await process_frame


# One-way roads: an old one, turned round and opened again, and a new one.
func directions(app: Main) -> void:
	var tools := app.tools
	var core: TrafficCore = app.map.core
	var wide := core.road_lanes(core.road_at(Vector2(125, 0), 5.0))
	tools.choose("")
	stroke(app.map, Vector2(125, 5), Vector2(125, 5))
	await process_frame
	var east: float = tools.choices.filter(func(c: Dictionary) -> bool: return c.text == "One-way")[0].way.x
	tap(option(tools, "One-way"))
	var road := core.road_at(Vector2(125, 0), 5.0)
	var line := core.road_line(road)
	check("the road is one-way, with all its lanes, as the arrow said", (line[-1].x - line[0].x) * core.road_flow(road) * east > 0.0 and core.road_lanes(road) == 2 * wide)
	stroke(app.map, Vector2(125, 5), Vector2(125, 5))
	await process_frame
	var before := core.road_flow(road)
	tap(option(tools, "Turn round"))
	check("then it can be turned round", core.road_flow(core.road_at(Vector2(125, 0), 5.0)) == -before)
	stroke(app.map, Vector2(125, 5), Vector2(125, 5))
	await process_frame
	tap(option(tools, "Both ways"))
	check("or opened again", core.road_flow(core.road_at(Vector2(125, 0), 5.0)) == 0 and core.road_lanes(core.road_at(Vector2(125, 0), 5.0)) == wide)
	for i in 2:
		await process_frame
		tap(tools.undo_button)
	await process_frame
	tap(tools.undo_button)
	check("undo opens it, too", core.road_flow(core.road_at(Vector2(125, 0), 5.0)) == 0)
	tap(tools.build_button)
	await process_frame
	await pick_road_type(tools, 2)
	stroke(app.map, Vector2(-200, 6), Vector2(4, 240))
	var from: Vector2 = tools.plan.line[0]
	await process_frame
	check("the chosen narrow one-way road follows the stroke", tools.one_way and tools.lanes == 1 and tools.plan.line[0].is_equal_approx(from))
	tap(tools.road_type_button)
	await process_frame
	tap(tools.reverse_button)
	check("or the other way", tools.one_way and tools.plan.line[-1].is_equal_approx(from))
	await process_frame
	await pick_road_type(tools, 0)
	check("or both ways", not tools.one_way and tools.plan.line[-1].is_equal_approx(from))
	tools.choose("")


# A bent stroke, and pulling at its dots. Leaves the roads as they were.
func curves(app: Main) -> void:
	var map := app.map
	var tools := app.tools
	var core: TrafficCore = map.core
	var count := core.road_count()
	var spent := core.cost()
	await process_frame
	tap(tools.shape_button)
	check("the curve mode is chosen explicitly", tools.curved)
	map.place(1.6, map.size / 2 - Vector2(-100, 140) * 1.6)
	var corner := func(t: float) -> Vector2: return map.to_screen(Vector2(-330, 0).lerp(Vector2(-330, 200), t).lerp(Vector2(-330, 200).lerp(Vector2(-120, 200), t), t))
	finger(corner.call(0.0), true)
	for i in 21:
		drag(corner.call(i / 20.0))
	check("while the finger is down only the price is shown", tools.answer.visible and not tools.yes.visible and not tools.no.visible)
	finger(corner.call(1.0), false)
	check("a bent stroke is a curve", tools.plan.problem == "" and tools.plan.line.size() > 10 and tools.yes.visible)
	var cost: float = tools.plan.cost
	var dots := tools.handles()
	check("with a dot at each end and one between", dots.size() == 3 and dots[0].is_equal_approx(tools.plan.joins[0]) and dots[2].is_equal_approx(tools.plan.joins[-1]))
	stroke(map, dots[2], dots[2] + Vector2(-60, 60))
	check("pulling the end moves only that end", tools.plan.joins[0].distance_to(dots[0]) < 0.01 and tools.plan.joins[-1].distance_to(dots[2] + Vector2(-60, 60)) < 1.0 and tools.plan.cost != cost)
	dots = tools.handles()
	cost = tools.plan.cost
	stroke(map, dots[1], dots[1] + Vector2(-25, 25))
	check("pulling the middle bends the road more", tools.plan.joins[0].distance_to(dots[0]) < 0.01 and tools.plan.joins[-1].distance_to(dots[2]) < 0.01 and tools.plan.cost > cost)
	finger(map.to_screen(tools.handles()[2]), true)
	drag(map.to_screen(tools.handles()[2]) + Vector2(40, 0))
	finger(Vector2(900, 200), true, 1)
	check("a second finger while pulling keeps the plan", tools.plan and not tools.working and tools.yes.visible)
	finger(Vector2(900, 200), false, 1)
	finger(Vector2(600, 400), false)
	var ends := [tools.plan.joins[0], tools.plan.joins[-1]]
	tools.choose_road_type(2, false)
	check("the width leaves the ends alone", tools.plan.joins[0] == ends[0] and tools.plan.joins[-1] == ends[1])
	tools.choose_road_type(1, false)
	var trees: int = map.scenery.trees.multimesh.instance_count
	var before := map.Effects.survey(core)
	tools.agree()
	var after := map.Effects.survey(core)
	check("the curve is built", core.road_count() == count + 2 and core.cost() > spent)
	check("only the new road is shown as new", map.Effects.missing(after, before).size() == 1 and map.Effects.missing(before, after).is_empty())
	check("trees make way", map.scenery.trees.multimesh.instance_count <= trees and not core.on_roads(map.scenery.places, 0.0).is_empty())
	tools.step_back(true)
	finger(Vector2(700, 200), true)
	drag(Vector2(800, 250))
	tools.step_back(false)
	drag(Vector2(850, 250))
	finger(Vector2(850, 250), false)
	check("redo in the middle of a stroke ends it", not tools.plan and core.road_count() == count + 2)
	tools.step_back(true)
	check("and come back", map.scenery.trees.multimesh.instance_count == trees and core.road_count() == count and core.cost() == spent)
	tools.change_shape()
	map.place(1.5, Vector2(500, 260))
	await process_frame


# Lane turns are configured at an approach and saved along with the roads.
func lane_turns() -> void:
	var app := Main.new()
	root.add_child(app)
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	Progress.keep_roads("town", "")
	app.open("town")
	await process_frame
	var map := app.map
	var core := map.core
	var tools := app.tools
	var pane := tools.lane_turns
	map.place(1.7, map.size * Vector2(0.81, 0.68))
	stroke(map, Vector2.ZERO, Vector2.ZERO)
	await process_frame
	tap(option(tools, "Lane turns"))
	await process_frame
	check("the lane turn editor shows the approaches", pane.visible and pane.approaches.size() == 4 and Rect2(Vector2.ZERO, root.size).encloses(pane.get_global_rect()))
	check("the lane panel stays clear of the junction markers", pane.approaches.all(func(a: Dictionary) -> bool: return not pane.get_global_rect().has_point(map.global_position + map.to_screen(a.marker))))
	var approach := pane.approaches[0]
	var node := core.junction_at(Vector2.ZERO, 1.0)
	check("the west approach starts with automatic turns", approach.automatic and approach.masks.size() == 2 and int(approach.masks[0]) == 6)
	check("an unchanged approach has nothing to apply", pane.apply_button.disabled)
	var other: Vector2 = pane.approaches[1].marker
	stroke(map, other, other)
	check("the mark on the map picks an approach", pane.selected == 1)
	var west: Vector2 = approach.marker
	stroke(map, west, west)
	await process_frame
	tap(pane.movement_buttons[2]) # keep straight, remove the kerb lane's right turn
	check("the kerb lane is set to straight only", pane.masks[0] == 2 and not pane.apply_button.disabled)
	stroke(map, west, west)
	tap(pane.approach_row.get_child(0) as Button)
	check("reselecting the same approach keeps its draft", pane.masks[0] == 2 and not pane.apply_button.disabled)
	tap(pane.apply_button)
	await process_frame
	check("applying turns changes a lane and saves the edit", not pane.visible and core.lane_approaches(node)[0].masks[0] == 2 and Progress.roads("town").begins_with("roads-3"))
	tap(tools.undo_button)
	await process_frame
	check("undo restores automatic lane turns", core.lane_approaches(node)[0].automatic and core.lane_approaches(node)[0].masks[0] == 6)
	tap(tools.redo_button)
	app.open("town")
	await process_frame
	check("redo and reload keep the lane turn", not core.lane_approaches(node)[0].automatic and core.lane_approaches(node)[0].masks[0] == 2)
	map.place(1.7, map.size / 2.0)
	stroke(map, Vector2.ZERO, Vector2.ZERO)
	await process_frame
	tap(option(tools, "Lane turns"))
	await process_frame
	tap(pane.automatic)
	check("Automatic returns control to the simulation", core.lane_approaches(node)[0].automatic)
	app.open("junction")
	check("existing campaign levels keep their current tools", not tools.can_edit_lane_turns())
	app.queue_free()
	await process_frame


func ad_placements() -> void:
	var app := Main.new()
	root.add_child(app)
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	check("ordinary exports have no ad provider", not app.ads.can_reward())
	var provider := TestAds.new()
	app.ads.use_provider(provider)
	app.open("junction")
	app.choose_budget(0)
	app.press_test()
	check("the rush-hour run has no ad", provider.requests.is_empty() and not app.level.visible)
	app.press_test()
	check("a completed first loss offers an optional rewarded ad", app.level.ad_hint_button != null and not app.next_hint.is_empty())
	app.request_early_hint()
	check("rewarded playback leaves the result in place", app.ads.is_showing() and app.level.visible)
	app.level.closed.emit()
	app.level.jam.emit()
	check("the loss result stays open while a rewarded ad is pending", app.level.visible and not app.frozen)
	provider.finished.emit(Ads.REWARDED, false)
	check("closing before earning a reward returns to the same result", app.level.visible and not is_instance_valid(app.hint))
	app.back_to_work()
	app.press_test()
	app.press_test()
	check("the second loss still gives a free hint", app.level.ad_hint_button == null and app.level.buttons.get_children().any(func(button: Button) -> bool: return button.text == "Give me a hint"))
	app.open("junction")
	app.choose_budget(0)
	app.press_test()
	app.press_test()
	app.request_early_hint()
	provider.finished.emit(Ads.REWARDED, true)
	var hint := app.hint
	check("a completed rewarded ad opens the early hint", not app.level.visible and is_instance_valid(hint))
	provider.finished.emit(Ads.REWARDED, true)
	check("a duplicate callback cannot give a second hint", app.hint == hint)
	app.open("village")
	app.lost = 1
	app.next_hint = {"text": "A hint"}
	check("the opening tutorial has no early ad offer", not app.early_hint_result())
	app.open("junction")
	app.ads.first_wins = Ads.WINS_BETWEEN_ADS - 1
	check("the first three unique wins do not qualify for an interstitial", not app.ads.can_interstitial())
	app.ads.first_wins += 1
	provider.accepts = false
	check("a failed show leaves the next placement eligible", not app.ads.show_interstitial() and app.ads.can_interstitial())
	provider.accepts = true
	var won := {"won": true, "congestion": 10.0, "on_target": true, "gridlocked": false, "everyone_arrived": true, "delays_fair": true}
	app.level.report(won, 20.0, 0.0, app.budgets, app.difficulty, -1.0, 1, true)
	await process_frame
	var following := Levels.after(app.key)
	var next := app.level.buttons.get_child(-1) as Button
	tap(next)
	tap(next)
	check("Next level on a replay can use eligibility left by a failed show", Progress.stars("junction") > 0 and app.ads.is_showing() and app.key == "junction" and provider.requests.count(Ads.INTERSTITIAL) == 2)
	app.level.closed.emit()
	app.level.compare.emit()
	check("the win result stays open while an interstitial is pending", app.level.visible and not app.frozen)
	provider.shown.emit(Ads.INTERSTITIAL)
	provider.finished.emit(Ads.INTERSTITIAL, false)
	provider.finished.emit(Ads.INTERSTITIAL, false)
	await create_timer(1.0).timeout
	check("the next level opens after the ad closes", app.key == following and app.next_level_after_ad.is_empty())
	app.ads.first_wins = Ads.WINS_BETWEEN_ADS
	check("the cooldown prevents another interstitial", not app.ads.can_interstitial())
	app.queue_free()
	await process_frame


# The first level by touch, from the first card to a win.
func play() -> void:
	var app := Main.new()
	root.add_child(app)
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 3:
		await process_frame
	var map := app.map
	var core: TrafficCore = map.core
	var tools := app.tools
	var level := app.level
	var answers := func() -> Array[Node]: return level.buttons.get_children()
	var screen := Rect2(Vector2.ZERO, app.size)
	check("the app opens with the level's goal and budgets", level.visible and answers.call().size() == 3 and screen.encloses(level.get_global_rect()))
	check("over a jam", core.congestion_now() > 60)
	check("which must be answered first", not tools.visible and not app.bar.visible and not app.top.visible and not app.info.visible)
	tap(answers.call()[2])
	await process_frame
	check("Hard is chosen", not level.visible and tools.visible and app.status.text.begins_with("$600k left\nof $600k, Hard"))
	check("the tools are at the bottom", absf(tools.bar.get_global_rect().end.y - app.bar.get_global_rect().end.y) < 1.0)
	check("nothing on the screen overlaps", not tools.bar.get_global_rect().intersects(app.bar.get_global_rect()) and screen.encloses(app.bar.get_global_rect()))

	tap(app.test_button)
	check("the test starts on empty roads, without tools", core.time() < 1.0 and app.test_steps == 0 and not tools.visible)
	check("and the roads cannot change", core.plan_demolition(0).is_empty())
	for i in 15:
		app._process(0.0167)
	check("it runs fast", core.time() > 3.0 and app.status.text.contains("minute 0 of 25"))
	await process_frame
	tap(app.test_button)
	await process_frame
	check("skipping ends it: the start loses", level.visible and level.title.text == "Not solved yet" and app.last_result > 80)
	check("the result fits on the screen", screen.encloses(level.get_global_rect()))
	tap(answers.call().filter(func(b: Button) -> bool: return b.text == "Show me the jam")[0])
	await process_frame
	var at_worst: float = core.time()
	app._process(0.0167)
	check("the worst minute stands still", not level.visible and app.frozen and absf(core.congestion_now() - app.worst.congestion) < 0.01 and core.time() == at_worst and is_instance_valid(app.hint))
	tap(app.test_button)
	await process_frame
	check("back to work, with the jam", not level.visible and tools.visible and app.test_steps < 0 and core.time() >= 600.0 and app.test_button.text == "Rush-hour test")

	map.place(1.2, Vector2(600, 300))
	app.set_paused(true)
	tap(tools.build_button)
	await process_frame
	tap(tools.road_type_button)
	await process_frame
	check("the picker fits and respects the level's available tools", screen.encloses(tools.road_picker.get_global_rect()) and tools.road_types[0].visible and not tools.road_types[2].visible and not tools.road_heights[1].visible)
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	check("Back closes only the picker", not tools.road_picker.visible and tools.tool == "build")
	stroke(map, Vector2(-60, 0), Vector2(0, -60))
	check("houses are in the way", tools.detail.text == "A building is in the way")
	var build := func(from: Vector2, to: Vector2) -> void:
		stroke(map, from, to)
		await process_frame
		tap(tools.yes)
		await process_frame
	await build.call(Vector2(-190, 0), Vector2(0, -190))
	await build.call(Vector2(200, 0), Vector2(0, 200))
	check("two roads are built and paid for", core.road_count() == 10 and app.status.text.begins_with("$48k left"))
	stroke(map, Vector2(-250, 0), Vector2(0, 250))
	check("a price over the budget is marked", tools.detail.text == "Over your budget" and tools.yes.visible)
	tap(tools.yes)
	await process_frame
	check("a third is over the budget", app.status.text.contains("k over"))
	tap(app.test_button)
	await process_frame
	check("so the test is refused", level.visible and level.title.text.contains("cannot start") and app.test_steps < 0 and core.time() >= 600.0)
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	tap(tools.undo_button)
	await process_frame
	stroke(map, Vector2.ZERO, Vector2.ZERO)
	await process_frame
	check("lights can go for free", option(tools, "No lights").text.contains("free"))
	tap(option(tools, "No lights"))
	await process_frame
	tap(app.test_button)
	check("nor by undo", core.can_undo() and not core.undo() and core.road_count() == 10)
	var frames := 0
	while not level.visible and frames < 700:
		app._process(0.0167)
		frames += 1
	await process_frame
	print("     the test took %d frames to watch, congestion %.1f" % [frames, app.last_result])
	check("the win", level.title.text == "You solved it!" and frames < 610)
	check("a win leads to the next level", answers.call().size() == 3)
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	check("the roads stay after the test", core.road_count() == 10 and not level.visible)

	app.start_afresh()
	await process_frame
	tap(answers.call()[0])
	await process_frame
	check("a new start on Easy", core.cost() == 0.0 and app.status.text.begins_with("$1.25M left"))
	core.plan_road([Vector2(-190, 0), Vector2(0, -190)], 1, 5)
	core.commit()
	core.plan_road([Vector2(200, 0), Vector2(0, 200)], 1, 5)
	core.commit()
	core.plan_junction(core.junction_at(Vector2.ZERO, 5), 0, Vector2.ZERO, false)
	core.commit()
	tap(app.test_button)
	await process_frame
	tap(app.test_button)
	await process_frame
	# Printed by rushHourTest for the same roads. An intended change in how traffic behaves changes it.
	check("with the verdict of the core's own test", absf(app.last_result - 28.356202218345462) < 1e-9)
	var stars := level.lines.get_child(0) as Level.Stars
	check("with a star for each budget it stays within", stars and stars.earned == 3 and core.cost() <= app.budgets[2] and Progress.stars("junction") == 3)
	app.choose_budget(1)
	await process_frame
	check("with the same roads", not level.visible and app.difficulty == 1 and core.road_count() == 10 and app.status.text.contains("of $800k, Normal"))
	for at: Vector2 in [Vector2(0, -100), Vector2(-100, 0), Vector2(100, 0)]:
		core.plan_demolition(core.road_at(at, 5))
		core.commit()
	core.plan_demolition(core.road_at(Vector2(100, 100), 5))
	core.commit()
	tap(app.test_button)
	await process_frame
	check("cut-off cars refuse the test too", level.visible and app.test_steps < 0)
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	app.open("junction")
	app.choose_budget(1)
	app.toggle_menu()
	await process_frame
	app.press_test() # the menu covers the button on narrow screens only
	check("the test closes the menu", app.test_steps == 0 and not app.menu.visible)
	app.open("town")
	check("another map ends the test and brings the buttons back", app.test_steps < 0 and app.pause_button.visible and app.speed_button.visible and app.test_button.text == "Rush-hour test")
	check("free play has no goal", app.budgets.is_empty() and not level.visible and not app.test_button.visible and not app.gauge.visible)
	app.queue_free()
	await process_frame
