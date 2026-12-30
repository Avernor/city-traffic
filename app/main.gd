extends Control
# Menu of the phone trials (docs/tasks/TASK-003-phone-trials.md).

const UI := preload("res://ui.gd")
const SpeedTrial := preload("res://speed_trial.gd")
const DrawTrial := preload("res://draw_trial.gd")

var menu: Control
var trial: Control


func _ready() -> void:
	menu = CenterContainer.new()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 24)
	menu.add_child(column)
	column.add_child(UI.label("Traffic trials", 44))
	column.add_child(UI.button("1. Speed test (about 1 minute)", open.bind(SpeedTrial)))
	column.add_child(UI.button("2. Join two roads (10 tries)", open.bind(DrawTrial, true)))
	column.add_child(UI.button("3. Draw freely", open.bind(DrawTrial, false)))
	add_child(menu)
	fit(menu)
	# Turning the phone the other way round moves the camera hole without changing the window size.
	var timer := Timer.new()
	timer.timeout.connect(func() -> void:
		if not trial is SpeedTrial: # it must not measure this
			fit(trial if trial else menu))
	add_child(timer)
	timer.start(1.0)


func open(script: GDScript, argument: Variant = null) -> void:
	menu.hide()
	trial = script.new() if argument == null else script.new(argument)
	trial.closed.connect(close)
	add_child(trial)
	fit(trial)


func close() -> void:
	trial.queue_free()
	trial = null
	menu.show()
	fit(menu)


# Fills the screen, clear of the camera hole.
func fit(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scale_factor := get_viewport_rect().size / Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var window := Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	var clear := safe.intersection(window) if safe.has_area() else window
	control.offset_left = (clear.position.x - window.position.x) * scale_factor.x
	control.offset_right = (clear.end.x - window.end.x) * scale_factor.x


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if trial:
			close()
		else:
			get_tree().quit()
