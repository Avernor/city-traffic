extends SceneTree
# Headless tests of the phone trials: godot --headless --path app --script res://test.gd

const Roads := preload("res://roads.gd")
const ScriptKernel := preload("res://kernel.gd")
const DrawTrial := preload("res://draw_trial.gd")
const SpeedTrial := preload("res://speed_trial.gd")

var failures := 0


func check(name: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", name])
	failures += int(not ok)


func _initialize() -> void:
	kernels()
	numbers()
	road_rules()
	Engine.time_scale = 10.0 # shortens the pauses between tries
	await touch()
	print("failures: %d" % failures)
	quit(1 if failures else 0)


func kernels() -> void:
	var native := TrialKernel.new()
	var script := ScriptKernel.new()
	native.reset(1000)
	script.reset(1000)
	native.run(600)
	script.run(600)
	check("C++ and GDScript agree exactly", native.sum() == script.sum())
	var buffer := native.shapes(1.0, Vector2.ONE, Vector2.ZERO)
	check("one shape per vehicle, at the vehicle", buffer.size() == 12000 and is_equal_approx(buffer[3], script.x[0]))
	native.reset(1000)
	native.run(12000)
	check("result matches the recorded PC result (%s)" % var_to_str(native.sum()), native.sum() == SpeedTrial.PC_SUM)
	check("memory is measured", native.memory_mb() > 1.0)


func numbers() -> void:
	var values := PackedFloat64Array(range(100, 0, -1))
	check("percentiles", SpeedTrial.percentile(values, 0.95) == 95.0 and SpeedTrial.percentile(values, 1.0) == 100.0)
	check("verdicts", SpeedTrial.verdict(5.1, 5.0) == "over" and SpeedTrial.verdict(5.0, 5.0) == "within" and SpeedTrial.verdict(-1.0, 5.0) == "unknown,")


func road_rules() -> void:
	var r := Roads.new()
	check("a short road is refused", not r.add(Vector2.ZERO, Vector2(5, 0), 30) and r.points.is_empty())
	r.add(Vector2.ZERO, Vector2(100, 0), 30)
	check("snaps to an end before the road beside it", r.snap(Vector2(90, 5), 20).kind == "end")
	check("snaps onto a road", r.snap(Vector2(50, 5), 20).position == Vector2(50, 0))
	check("does not snap from afar", r.snap(Vector2(50, 25), 20).kind == "free")
	check("a repeated road is refused", not r.add(Vector2(100, 0), Vector2.ZERO, 30) and r.history.size() == 1)
	r.add(Vector2(50, 0), Vector2(50, 80), 30)
	check("joining part-way splits the road", r.roads.size() == 3 and r.points.size() == 4 and r.connected(0, 3))
	r.undo()
	check("undo restores the network", r.roads == [Vector2i(0, 1)] and r.points.size() == 2)
	r.undo()
	r.undo()
	check("undo past the start is harmless", r.roads.is_empty())


func finger(trial: Control, at: Vector2, pressed: bool, index := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = pressed
	event.index = index
	trial._input(event)


func drag(trial: Control, at: Vector2, index := 0) -> void:
	var event := InputEventScreenDrag.new()
	event.position = at
	event.index = index
	trial._input(event)


func stroke(trial: Control, from: Vector2, to: Vector2) -> void:
	finger(trial, from, true)
	drag(trial, to)
	finger(trial, to, false)


func touch() -> void:
	var free := DrawTrial.new(false)
	free.size = Vector2(1280, 600)
	root.add_child(free)
	await process_frame
	stroke(free, Vector2(300, 300), Vector2(500, 300))
	stroke(free, Vector2(520, 320), Vector2(700, 450))
	check("two strokes make two joined roads", free.roads.roads.size() == 2 and free.roads.points.size() == 3)
	finger(free, Vector2(300, 400), true)
	finger(free, Vector2(500, 400), true, 1)
	drag(free, Vector2(700, 400), 1)
	finger(free, Vector2(700, 400), false, 1)
	finger(free, Vector2(300, 400), false)
	check("pinching zooms and draws nothing", is_equal_approx(free.zoom, 2.0) and free.roads.roads.size() == 2)
	check("the place between the fingers stays there", free.to_world(Vector2(500, 400)).is_equal_approx(Vector2(400, 400)))
	finger(free, Vector2(300, 100), true)
	drag(free, Vector2(500, 100))
	free._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	finger(free, Vector2(500, 100), false)
	check("leaving the app drops the stroke", free.roads.roads.size() == 2 and free.fingers.is_empty())
	finger(free, Vector2(300, 100), true)
	drag(free, Vector2(500, 100))
	var canceled := InputEventScreenTouch.new()
	canceled.position = Vector2(500, 100)
	canceled.canceled = true
	free._input(canceled)
	check("a touch the system cancels draws nothing", free.roads.roads.size() == 2)
	free.undo()
	check("undo removes the last stroke", free.roads.roads.size() == 1)
	free.queue_free()

	var tries := DrawTrial.new(true)
	tries.size = Vector2(1280, 600)
	root.add_child(tries)
	await process_frame
	await process_frame
	for i in 10:
		var a: Vector2 = tries.roads.points[0]
		var b: Vector2 = tries.roads.points[2]
		finger(tries, a, true)
		finger(tries, a, false) # a tap must not count
		var miss := Vector2(0, 60) if i < 2 else Vector2.ZERO
		stroke(tries, a + Vector2(10, 10), b + miss + Vector2(-10, 10))
		await create_timer(1.1).timeout
	check("ten tries, two misses counted", tries.results.size() == 10 and tries.results.count(true) == 8)
	tries.queue_free()
	await process_frame
