extends PanelContainer
# The cards of a level: the goal with a budget to choose, and the result of the rush-hour test.

signal chosen(difficulty: int) # a budget
signal closed

const UI := preload("res://ui.gd")
const Tools := preload("res://tools.gd")
const DIFFICULTIES: Array[String] = ["Easy", "Normal", "Hard"]
const GOOD := Color(0.45, 0.95, 0.6)
const BAD := Color(1.0, 0.55, 0.5)

var optional := false # whether the player may leave the card without an answer
var title := UI.label("", 34)
var lines := VBoxContainer.new()
var buttons := HBoxContainer.new()


func _init() -> void:
	add_theme_stylebox_override("panel", UI.box(Color(0.07, 0.09, 0.11, 0.95), 24))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	buttons.add_theme_constant_override("separation", 12)
	for part: Control in [title, lines, buttons]:
		column.add_child(part)
	add_child(column)


func clear(heading: String, may_leave := true) -> void:
	optional = may_leave
	title.text = heading
	for box: Control in [lines, buttons]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()


func say(text: String, color := Color.WHITE) -> void:
	var line := UI.label(text, 24)
	line.modulate = color
	lines.add_child(line)


func open() -> void:
	show()
	reset_size()
	set_anchors_and_offsets_preset(PRESET_CENTER)


func introduce(target: float, budgets: PackedFloat64Array) -> void:
	clear("The crossroads", false)
	say("Every morning this old town jams. Change the roads so that congestion")
	say("stays at %d%% or less in the rush-hour test." % target)
	say("Undo is free, and you can take the test as often as you like.")
	say("Choose your budget:")
	for i in budgets.size():
		buttons.add_child(UI.button("%s\n%s" % [DIFFICULTIES[i], Tools.money(budgets[i])], chosen.emit.bind(i)))
	open()


func refuse(problem: String) -> void:
	clear("The test cannot start yet")
	say(problem.left(1).to_upper() + problem.substr(1) + ".")
	buttons.add_child(UI.button("OK", closed.emit))
	open()


# before: the congestion in the last test, or a negative number.
func report(result: Dictionary, target: float, cost: float, budget: float, difficulty: int, before: float) -> void:
	clear("You solved it!" if result.won else "Not solved yet")
	rule(result.on_target, "Congestion %d%% at its worst, goal %d%% or less" % [ceili(result.congestion), target])
	if result.gridlocked:
		rule(false, "Cars blocked each other and nobody could move")
	rule(result.everyone_arrived, "%d of %d cars arrived" % [result.arrived, result.trips])
	rule(result.delays_fair, "Slowest route, %s to %s: %d s lost for each car, limit %d s" % [
		result.from, result.to, ceili(result.delay), result.delay_limit])
	say("Road works: %s of %s" % [Tools.money(cost), Tools.money(budget)])
	if before >= 0.0:
		say("Your last test: %d%%" % ceili(before))
	buttons.add_child(UI.button("Change the roads", closed.emit))
	if result.won and difficulty + 1 < DIFFICULTIES.size():
		buttons.add_child(UI.button("Try it on %s" % DIFFICULTIES[difficulty + 1], chosen.emit.bind(difficulty + 1)))
	open()


func rule(met: bool, text: String) -> void:
	say(("OK:  " if met else "Missed:  ") + text, GOOD if met else BAD)
