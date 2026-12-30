extends RefCounted
# The rush-hour test of some roads, run unseen on another thread. The live traffic cannot tell what a change does,
# because an old jam takes long to clear.

var result := {} # as core.test_result(), or empty if the test cannot start
var stopped := false
var task := -1


# level: the text of its map. roads: as core.save() gives them.
func _init(level: String, roads: String) -> void:
	task = WorkerThreadPool.add_task(run.bind(level, roads), true) # at high priority, because stop() waits for it


func run(level: String, roads: String) -> void:
	var core := TrafficCore.new()
	core.load(level)
	core.restore(roads)
	if core.start_test(INF):
		return
	while not core.test_over():
		if stopped:
			return
		core.run(300)
	result = core.test_result()


# The result. Waits for it if need be.
func finish() -> Dictionary:
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
	return result


func stop() -> void:
	stopped = true
	finish()
