extends Control
# The app: the map with real traffic, and the controls around it.

const UI := preload("res://ui.gd")
const MapView := preload("res://map_view.gd")
const Tools := preload("res://tools.gd")
const PhoneTest := preload("res://phone_test.gd")
const STEP := 0.2 # seconds, as in the core
const SPEEDS: Array[int] = [1, 2, 4, 8]
const MAPS: Dictionary[String, String] = {"crossing": "One crossing", "town": "Small town", "city": "Busy city"}
const HEAD_START := 1500 # steps: five minutes, so that a map does not open empty

var map := MapView.new()
var panel := Control.new() # everything over the map, clear of the camera hole
var status := UI.label("", 24)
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
	var info := UI.panel()
	info.mouse_filter = MOUSE_FILTER_IGNORE
	info.add_child(status)
	info.position = Vector2(12, 12)
	panel.add_child(info)
	tools = Tools.new(map)
	panel.add_child(tools)
	tools.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	tools.changed.connect(show_change)
	var top := HBoxContainer.new()
	for button: Button in [tools.undo_button, tools.redo_button, menu_button]:
		top.add_child(button)
	corner(top, PRESET_TOP_RIGHT)
	bar.add_child(pause_button)
	bar.add_child(speed_button)
	corner(bar, PRESET_BOTTOM_RIGHT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	for key in MAPS:
		column.add_child(UI.button(MAPS[key], open.bind(key)))
	column.add_child(UI.button("Test this phone (about 1 minute)", start_test))
	column.add_child(UI.button("Close", toggle_menu))
	menu.add_child(column)
	menu.hide()
	panel.add_child(menu)
	menu.set_anchors_and_offsets_preset(PRESET_CENTER)
	menu.grow_horizontal = GROW_DIRECTION_BOTH
	menu.grow_vertical = GROW_DIRECTION_BOTH
	map.shields = [top, bar, menu, tools.bar, tools.answer]
	# Turning the phone the other way round moves the camera hole without changing the window size.
	var timer := Timer.new()
	timer.timeout.connect(clear_camera_hole)
	add_child(timer)
	timer.start(1.0)
	clear_camera_hole()
	open("town")


func corner(control: Control, preset: LayoutPreset) -> void:
	panel.add_child(control)
	control.set_anchors_and_offsets_preset(preset, PRESET_MODE_MINSIZE, 12)
	control.grow_horizontal = GROW_DIRECTION_BEGIN
	control.grow_vertical = GROW_DIRECTION_BEGIN if preset == PRESET_BOTTOM_RIGHT else GROW_DIRECTION_END


func open(key: String) -> void:
	menu.hide()
	var problem := map.open(FileAccess.get_file_as_string("res://scenarios/%s.txt" % key))
	if problem:
		status.text = problem
		set_process(false)
		return
	tools.start_over()
	map.core.run(HEAD_START)
	clock = 0.0
	map.show_step()
	set_paused(false)
	set_process(true)
	show_status()


# The roads are different now.
func show_change() -> void:
	clock = 0.0
	show_status()


func _process(delta: float) -> void:
	if paused:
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
		status.text += "    %d %s cut off" % [core.routes_cut_off(), "route is" if core.routes_cut_off() == 1 else "routes are"]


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
	open("town")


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
		elif tools.tool:
			tools.choose("")
		else:
			get_tree().quit()
