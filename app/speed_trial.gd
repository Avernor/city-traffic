extends Control
# Trial A: step time in C++ and GDScript, then frame time and memory with moving shapes.

signal closed

const UI := preload("res://ui.gd")
const ScriptKernel := preload("res://kernel.gd")
const COUNTS: Array[int] = [500, 1000, 1500]
# Position sum after 12,000 steps with 1,000 vehicles on x86. The phone must match it exactly.
const PC_SUM := 41358.977425611905
const WARM_UP := 1.0
const SECONDS := 8.0

var kernel := TrialKernel.new()
var shapes := MultiMeshInstance2D.new()
var status := UI.label("", 24)
var report := UI.label("", 19)
var buttons := HBoxContainer.new()
var frames := PackedFloat64Array()
var clock := 0.0 # in simulation steps
var last_frame := 0
var recording := false
var lines: Array[String] = []


func _ready() -> void:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(11, 5)
	shapes.multimesh = MultiMesh.new()
	shapes.multimesh.transform_format = MultiMesh.TRANSFORM_2D
	shapes.multimesh.use_colors = true
	shapes.multimesh.mesh = mesh
	add_child(shapes)
	add_child(status)
	report.position = Vector2(16, 8)
	add_child(report)
	buttons.add_child(UI.button("Copy results", copy))
	buttons.add_child(UI.button("Back", closed.emit))
	buttons.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	buttons.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	buttons.grow_vertical = Control.GROW_DIRECTION_BEGIN
	buttons.hide()
	add_child(buttons)
	set_process(false)
	DisplayServer.screen_set_keep_on(true)
	run()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not buttons.visible:
		lines.append("INTERRUPTED here: the app lost focus. Please run the test again.")


func _exit_tree() -> void:
	Engine.max_fps = 0
	DisplayServer.screen_set_keep_on(false)


func run() -> void:
	lines = ["%s, Android %s, screen %.0f Hz, app %s" % [OS.get_model_name(), OS.get_version(),
		DisplayServer.screen_get_refresh_rate(), ProjectSettings.get_setting("application/config/version")]]
	for n in COUNTS:
		status.text = "Measuring the simulation step with %d vehicles..." % n
		# Two frames, so the text is on screen before the loop blocks it.
		await get_tree().process_frame
		await get_tree().process_frame
		lines.append(step_line(n))
	lines.append(rush_hour_line())
	for n in COUNTS:
		await measure_frames(n, 60) # as the game will run
	for n in COUNTS:
		await measure_frames(n, 0) # as fast as the screen allows, to see the headroom
	set_process(false)
	shapes.hide()
	status.hide()
	report.text = "\n".join(lines)
	print(report.text)
	buttons.show()


func step_line(n: int) -> String:
	kernel.reset(n)
	var native := kernel.run(3000) / 3000.0
	var script := ScriptKernel.new()
	script.reset(n)
	var slow := script.run(300) / 300.0
	return "%d vehicles: step %.4f ms in C++ (%s 0.4), %.3f ms in GDScript" % [n, native, verdict(native, 0.4), slow]


func rush_hour_line() -> String:
	kernel.reset(1000)
	var seconds := kernel.run(12000) / 1000.0
	return "Rush hour, 12,000 steps in C++: %.2f s (%s 5). Same result as the PC: %s" % [
		seconds, verdict(seconds, 5.0), "yes" if kernel.sum() == PC_SUM else "NO, %s" % var_to_str(kernel.sum())]


func measure_frames(n: int, cap: int) -> void:
	Engine.max_fps = cap
	kernel.reset(n)
	shapes.multimesh.instance_count = 0
	shapes.multimesh.instance_count = n
	frames.clear()
	clock = 0.0
	recording = false
	status.text = "Moving %d vehicles%s. Please do not touch the phone." % [n, ", 60 frames a second" if cap else ""]
	set_process(true)
	await get_tree().create_timer(WARM_UP).timeout
	recording = true
	await get_tree().create_timer(SECONDS).timeout
	recording = false
	var p95 := percentile(frames, 0.95)
	var p99 := percentile(frames, 0.99)
	lines.append("%d moving%s: frame 95%% %.1f ms (%s 16.7), 99%% %.1f ms (%s 33), worst %.1f, average %.0f fps\n        app memory, graphics possibly not included: %.0f MB (%s 300)" % [
		n, " at 60 fps" if cap else " at full speed", p95, verdict(snappedf(p95, 0.1), 16.7), p99, verdict(snappedf(p99, 0.1), 33.0), percentile(frames, 1.0),
		frames.size() / SECONDS, kernel.memory_mb(), verdict(kernel.memory_mb(), 300.0)])


func _process(delta: float) -> void:
	# delta is smoothed by the engine, so real frame time comes from the clock.
	var now := Time.get_ticks_usec()
	if recording:
		frames.append((now - last_frame) / 1000.0)
	last_frame = now
	clock += minf(delta, 0.2) / ScriptKernel.DT
	while clock >= 1.0:
		kernel.run(1)
		clock -= 1.0
	var metre := Vector2(size.x / 450.0, (size.y - 60.0) / 75.0)
	shapes.multimesh.buffer = kernel.shapes(clock, metre, Vector2(0, 50))


static func percentile(values: PackedFloat64Array, share: float) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[maxi(0, ceili(sorted.size() * share) - 1)] if sorted.size() else NAN


static func verdict(value: float, limit: float) -> String:
	return "unknown," if value < 0.0 else "over" if value > limit else "within"


func copy() -> void:
	DisplayServer.clipboard_set(report.text)
	(buttons.get_child(0) as Button).text = "Copied"
