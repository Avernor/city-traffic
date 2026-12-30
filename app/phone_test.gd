extends Control
# Measures this phone: same result as the PC, step time, rush-hour time, frame time, memory and road editing.

signal closed

const UI := preload("res://ui.gd")
const MapView := preload("res://map_view.gd")
const EXPECTED := "res://scenarios/expected.json" # written by build.mjs with the core of the same commit
const COUNTS: Array[int] = [1000, 1500]
const TIMED_STEPS := 500
const WARM_UP := 1.0
const SECONDS := 10.0

var map: MapView
var box := UI.panel()
var report := UI.label("", 20)
var buttons := HBoxContainer.new()
var lines: Array[String] = []
var frames := PackedFloat64Array()
var last_frame := 0
var clock := 0.0
var done := false


func _init(shown: MapView) -> void:
	map = shown


func _ready() -> void:
	var column := VBoxContainer.new()
	column.add_child(report)
	buttons.add_child(UI.button("Copy results", copy))
	buttons.add_child(UI.button("Back", closed.emit))
	buttons.hide()
	column.add_child(buttons)
	box.add_child(column)
	add_child(box)
	box.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	box.grow_horizontal = GROW_DIRECTION_BOTH
	box.offset_top = 12
	set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not done:
		lines.append("INTERRUPTED here: the app lost focus. Please run the test again.")


func run() -> void:
	lines = ["%s, Android %s, screen %.0f Hz, app %s" % [OS.get_model_name(), OS.get_version(),
		DisplayServer.screen_get_refresh_rate(), ProjectSettings.get_setting("application/config/version")]]
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(EXPECTED))
	for key: String in expected.results:
		await compare(key, int(expected.steps), expected.results[key])
	open("city")
	for n in COUNTS:
		await measure(n)
	set_process(false)
	var ms := edit(map)
	lines.append("Decoration left out to keep up: %s" % ["none", "some", "most"][map.detail])
	lines.append("Changing roads in the city: preview %.1f ms (%s 50), change %.1f ms (%s 100)" % [
		ms.x, verdict(ms.x, 50.0), ms.y, verdict(ms.y, 100.0)])
	done = true
	report.text = "\n".join(lines)
	print(report.text)
	buttons.show()


func open(key: String) -> void:
	map.open(FileAccess.get_file_as_string("res://scenarios/%s.txt" % key))
	map.look(true) # so that every car is drawn


# The whole rush-hour test: as many steps as it will have, in pieces so that the app keeps responding.
func compare(key: String, steps: int, wanted: String) -> void:
	report.text = "Comparing with the PC: %s" % key
	open(key)
	var ms := 0.0
	var vehicles := 0.0
	for i in 60:
		await get_tree().process_frame
		@warning_ignore("integer_division")
		ms += map.core.run(steps / 60)
		vehicles += map.core.driving() / 60.0
	lines.append("%s, %d steps with %.0f cars on average: %.2f s (%s 5). Same result as the PC: %s" % [
		key, steps, vehicles, ms / 1000.0, verdict(ms / 1000.0, 5.0),
		"yes" if map.core.checksum() == wanted else "NO, %s instead of %s" % [map.core.checksum(), wanted]])


func measure(n: int) -> void:
	report.text = "Filling the city with %d cars" % n
	var start := map.core.time()
	while map.core.driving() < n + 40: # some leave during the measurement
		if map.core.time() - start > 7200.0:
			lines.append("%d cars: NOT MEASURED, the city never held that many" % n)
			return
		await get_tree().process_frame
		map.core.run(50)
	clock = 0.0
	map.show_step()
	report.text = "Showing %d cars. Please do not touch the phone." % n
	set_process(true)
	await get_tree().create_timer(WARM_UP).timeout
	frames.clear()
	await get_tree().create_timer(SECONDS).timeout
	set_process(false)
	var shown := frames.duplicate()
	var driving := map.core.driving()
	var step := 0.0
	for i in TIMED_STEPS:
		step += map.core.run(1) / TIMED_STEPS
	var p95 := percentile(shown, 0.95)
	var p99 := percentile(shown, 0.99)
	var memory := map.core.memory_mb()
	lines.append("%d cars: step %.3f ms (%s 0.4). Frame 95%% %.1f ms (%s 25), 99%% %.1f ms (%s 33), worst %.1f, %.0f fps\n        app memory, graphics possibly not included: %.0f MB (%s 300)" % [
		driving, step, verdict(step, 0.4), p95, verdict(snappedf(p95, 0.1), 25.0), p99, verdict(snappedf(p99, 0.1), 33.0),
		percentile(shown, 1.0), shown.size() / SECONDS, memory, verdict(memory, 300.0)])


# Milliseconds to plan a road through the city, and to build and show it. Negative if that failed.
static func edit(city: MapView) -> Vector2:
	var start := Time.get_ticks_usec()
	city.core.plan_road([Vector2(75, 210), Vector2(605, 210)], 1, 5)
	var planned := Time.get_ticks_usec()
	if not city.core.commit():
		return Vector2(-1, -1)
	city.show_roads()
	return Vector2(planned - start, Time.get_ticks_usec() - planned) / 1000.0


# The same work for each frame as in the game.
func _process(delta: float) -> void:
	# delta is smoothed by the engine, so real frame time comes from the clock.
	var now := Time.get_ticks_usec()
	frames.append((now - last_frame) / 1000.0)
	last_frame = now
	clock += minf(delta, 0.1) / 0.2
	while clock >= 1.0:
		map.core.run(1)
		map.show_step()
		clock -= 1.0
	map.show_cars(clock)


static func percentile(values: PackedFloat64Array, share: float) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[maxi(0, ceili(sorted.size() * share) - 1)] if sorted.size() else NAN


static func verdict(value: float, limit: float) -> String:
	return "unknown," if value < 0.0 else "over" if value > limit else "within"


func copy() -> void:
	DisplayServer.clipboard_set(report.text)
	(buttons.get_child(0) as Button).text = "Copied"
