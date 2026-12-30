extends Control
# The app: the map with real traffic, and the controls around it.

const UI := preload("res://ui.gd")
const MapView := preload("res://map_view.gd")
const Tools := preload("res://tools.gd")
const Level := preload("res://level.gd")
const PhoneTest := preload("res://phone_test.gd")
const STEP := 0.2 # seconds, as in the core
const SPEEDS: Array[int] = [1, 2, 4, 8]
const MAPS: Dictionary[String, String] = {
	"junction": "Play: the crossroads", "crossing": "Free play: one crossing", "town": "Free play: small town", "city": "Free play: busy city"}
const HEAD_START := 1500 # steps: five minutes, so that a map does not open empty
const JAM_START := 3000 # ten minutes for a level, so that its jam is there
const LEVEL_OPENING := 3.0 # zoom that shows the junction, its houses and the queues
const TEST_PACE := 20 # steps in a sixtieth of a second: the rush-hour test takes 6 to 10 s to watch
const TEST_CHECK := 300 # steps: the core's own test looks once a minute whether it can end

var map := MapView.new()
var panel := Control.new() # everything over the map, clear of the camera hole
var info := UI.panel()
var gauge := UI.label("", 34) # congestion, in a level
var status := UI.label("", 24)
var level := Level.new()
var budgets := PackedFloat64Array() # empty in free play
var difficulty := 1
var test_button := UI.button("Rush-hour test", press_test)
var test_steps := -1 # of the rush-hour test that is being shown, or -1
var last_result := -1.0 # congestion in the last test on this map
var top := HBoxContainer.new()
var bar := HBoxContainer.new()
var menu := UI.panel()
var menu_button := UI.button("Menu", toggle_menu)
var pause_button := UI.button("Pause", toggle_pause)
var speed_button := UI.button("1×", next_speed)
var tools: Tools
var test: PhoneTest
var paused := false
var speed := 1
var clock := 0.0 # steps shown since the last one the core ran, 0 to 1


func _ready() -> void:
	Engine.max_fps = 60 # saves battery
	for control: Control in [map, panel]:
		add_child(control)
		control.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	info.mouse_filter = MOUSE_FILTER_IGNORE
	var texts := VBoxContainer.new()
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.add_child(gauge)
	texts.add_child(status)
	info.add_child(texts)
	info.position = Vector2(12, 12)
	panel.add_child(info)
	tools = Tools.new(map)
	panel.add_child(tools)
	tools.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	tools.changed.connect(show_change)
	for button: Button in [tools.undo_button, tools.redo_button, menu_button]:
		top.add_child(button)
	corner(top, PRESET_TOP_RIGHT)
	test_button.modulate = Color(0.65, 0.95, 1.0)
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.add_child(test_button)
	bar.add_child(pause_button)
	bar.add_child(speed_button)
	corner(bar, PRESET_BOTTOM_RIGHT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	for key in MAPS:
		column.add_child(UI.button(MAPS[key], open.bind(key)))
	column.add_child(UI.button("Test this phone (about 1 minute)", start_test))
	column.add_child(UI.button("Close", toggle_menu))
	menu.add_child(column)
	menu.hide()
	level.hide()
	level.chosen.connect(choose_budget)
	level.closed.connect(back_to_work)
	panel.add_child(level)
	panel.add_child(menu)
	for card: Control in [menu, level]:
		card.set_anchors_and_offsets_preset(PRESET_CENTER)
		card.grow_horizontal = GROW_DIRECTION_BOTH
		card.grow_vertical = GROW_DIRECTION_BOTH
	map.shields = [top, bar, menu, level, tools.bar, tools.answer]
	# Turning the phone the other way round moves the camera hole without changing the window size.
	var timer := Timer.new()
	timer.timeout.connect(clear_camera_hole)
	add_child(timer)
	timer.start(1.0)
	clear_camera_hole()
	open("junction")


func corner(control: Control, preset: LayoutPreset) -> void:
	panel.add_child(control)
	control.set_anchors_and_offsets_preset(preset, PRESET_MODE_MINSIZE, 12)
	control.grow_horizontal = GROW_DIRECTION_BEGIN
	control.grow_vertical = GROW_DIRECTION_BEGIN if preset == PRESET_BOTTOM_RIGHT else GROW_DIRECTION_END


func open(key: String) -> void:
	menu.hide()
	level.hide()
	test_steps = -1
	last_result = -1.0
	map.opening = LEVEL_OPENING if key == "junction" else MapView.OPENING
	var problem := map.open(FileAccess.get_file_as_string("res://scenarios/%s.txt" % key))
	if problem:
		status.text = problem
		set_process(false)
		return
	budgets = map.core.budgets()
	tools.budget = INF
	tools.start_over()
	set_process(true)
	start_traffic()
	if budgets:
		show_controls(false)
		level.introduce(map.core.target(), budgets)


# From empty roads.
func start_traffic() -> void:
	pause_button.show()
	speed_button.show()
	test_button.text = "Rush-hour test"
	map.core.run(JAM_START if budgets else HEAD_START)
	clock = 0.0
	map.show_step()
	set_paused(false)
	show_controls(true)
	show_status()


# Hidden while a card asks for an answer, and during the rush-hour test.
func show_controls(on: bool) -> void:
	for control: Control in [info, top, bar, tools]:
		control.visible = on
	test_button.visible = not budgets.is_empty()


# ---------------------------------------------------------------- The level

func choose_budget(which: int) -> void:
	difficulty = which
	tools.budget = budgets[which]
	back_to_work()


# Closes a card, and ends the test it was about.
func back_to_work() -> void:
	level.hide()
	if test_steps >= 0:
		test_steps = -1
		map.core.end_test()
		start_traffic()
	show_controls(true)
	show_status()


func press_test() -> void:
	if test_steps >= 0: # skip the rest
		while not level.visible:
			run_test()
		return
	menu.hide()
	tools.choose("")
	var problem := map.core.start_test(budgets[difficulty])
	show_controls(false)
	if problem:
		level.refuse(problem)
		return
	test_steps = 0
	set_paused(false)
	info.show()
	bar.show()
	pause_button.hide()
	speed_button.hide()
	test_button.text = "Skip"


func run_test() -> void:
	map.core.run(TEST_PACE)
	test_steps += TEST_PACE
	if test_steps % TEST_CHECK == 0 and map.core.test_over():
		var result := map.core.test_result()
		show_controls(false)
		level.report(result, map.core.target(), map.core.cost(), budgets[difficulty], difficulty, last_result)
		last_result = result.congestion


# The roads are different now.
func show_change() -> void:
	clock = 0.0
	show_status()


func _process(delta: float) -> void:
	if paused:
		return
	if test_steps >= 0:
		if not level.visible:
			for i in clampi(roundi(delta * 60.0), 1, 3):
				if not level.visible:
					run_test()
			map.show_step()
			map.show_cars(1.0)
			show_status()
		return
	clock += minf(delta, 0.1) * speed / STEP
	var stepped := clock >= 1.0
	while clock >= 1.0:
		map.core.run(1)
		clock -= 1.0
	if stepped:
		map.show_step()
		show_status()
	map.show_cars(clock)


func show_status() -> void:
	var core := map.core
	gauge.visible = not budgets.is_empty()
	if budgets:
		show_level_status()
		return
	var seconds := int(core.time())
	@warning_ignore("integer_division")
	status.text = "%d:%02d    %d cars driving    %d arrived" % [seconds / 60, seconds % 60, core.driving(), core.arrived()]
	if core.waiting():
		status.text += "    %d waiting to get in" % core.waiting()
	if core.stranded():
		status.text += "    %d lost their way" % core.stranded()
	if core.gridlocked():
		status.text += "    GRIDLOCK"
	status.text += "\nRoad works: %s" % Tools.money(core.cost())
	if core.routes_cut_off():
		status.text += "    " + cut_off_routes()


func cut_off_routes() -> String:
	var count := map.core.routes_cut_off()
	return "%d %s cut off" % [count, "route is" if count == 1 else "routes are"]


func show_level_status() -> void:
	var core := map.core
	var now := roundi(core.congestion_now())
	gauge.text = "Congestion %d%%   Goal %d%%" % [now, core.target()]
	gauge.modulate = Level.GOOD if now <= core.target() else Level.BAD
	if test_steps >= 0:
		var minute := int(core.time() / 60.0)
		status.text = "Rush-hour test: minute %d of 25" % minute if minute < 25 else "Waiting for the last cars to arrive"
		return
	var left: float = budgets[difficulty] - core.cost()
	status.text = "%s left of %s (%s)" % [Tools.money(left), Tools.money(budgets[difficulty]), Level.DIFFICULTIES[difficulty]] if left >= 0.0 \
			else "%s over the budget of %s" % [Tools.money(-left), Tools.money(budgets[difficulty])]
	if core.waiting():
		status.text += "\n%d cars waiting outside the map" % core.waiting()
	if core.routes_cut_off():
		status.text += "\n" + cut_off_routes()
	if core.gridlocked():
		status.text += "\nGRIDLOCK: cars block each other"


func set_paused(on: bool) -> void:
	paused = on
	pause_button.text = "Play" if on else "Pause"
	OS.low_processor_usage_mode = on # draws only when something changes


func toggle_pause() -> void:
	set_paused(not paused)


func next_speed() -> void:
	speed = SPEEDS[(SPEEDS.find(speed) + 1) % SPEEDS.size()]
	speed_button.text = "%d×" % speed


func toggle_menu() -> void:
	menu.visible = not menu.visible


func start_test() -> void:
	menu.hide()
	set_process(false)
	set_paused(false)
	panel.hide()
	test = PhoneTest.new(map)
	test.closed.connect(end_test)
	add_child(test)
	test.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	test.run()


func end_test() -> void:
	if test.is_queued_for_deletion():
		return
	test.queue_free()
	await test.tree_exited # it may still be working on its own map
	test = null
	panel.show()
	open("junction")


func clear_camera_hole() -> void:
	if test: # it must not measure this
		return
	var window := Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var clear := safe.intersection(window) if safe.has_area() else window
	var scale_factor := get_viewport_rect().size.x / window.size.x
	panel.offset_left = (clear.position.x - window.position.x) * scale_factor
	panel.offset_right = (clear.end.x - window.end.x) * scale_factor


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if test:
			end_test()
		elif menu.visible:
			toggle_menu()
		elif test_steps >= 0 or level.visible and level.optional:
			back_to_work()
		elif tools.tool:
			tools.choose("")
		else:
			get_tree().quit()
