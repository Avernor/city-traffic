extends SceneTree
# Headless tests of the app: godot --headless --path app --script res://test.gd

const Main := preload("res://main.gd")
const PhoneTest := preload("res://phone_test.gd")
const LIGHTS: Array[Color] = [Color(0.30, 0.86, 0.52), Color(1.0, 0.76, 0.25), Color(0.95, 0.30, 0.30)]

var failures := 0


func check(name: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", name])
	failures += int(not ok)


func _initialize() -> void:
	same_result()
	for key in Main.MAPS:
		smooth(key)
	lights()
	mistakes()
	numbers()
	await touch()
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
	check("a result is expected for every map", expected.results.keys() == Main.MAPS.keys())
	for key: String in expected.results:
		var core := opened(key)
		core.run(int(expected.steps))
		check("%s: same result as the command-line core" % key, core.checksum() == expected.results[key])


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
	var map := app.map
	var world: Node2D = map.world
	check("the town opens close by and with traffic", world.scale.x >= map.OPENING and map.core.driving() > 20)
	var junctions: Array = map.core.junctions()
	check("on a junction", junctions.any(func(j: Dictionary) -> bool: return (world.position + j.centre * world.scale).distance_to(map.size / 2) < 1.0))
	map.look(true)
	var on_screen := Rect2(world.position + map.bounds.position * world.scale, map.bounds.size * world.scale)
	check("the whole town fits on the screen", Rect2(Vector2.ZERO, map.size).encloses(on_screen))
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
	tap(app.menu.find_children("*", "Button", true, false)[2])
	check("another map opens", map.core.road_count() > 100 and not app.menu.visible)

	app.start_test()
	for i in 60: # where the test changes maps
		await process_frame
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	for i in 3:
		await process_frame
	check("leaving the phone test early opens the town", app.test == null and map.core.road_count() < 20 and absf(map.core.time() - 300.0) < 2.0)
	app.queue_free()
	await process_frame
