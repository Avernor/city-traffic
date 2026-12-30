extends PanelContainer
# The cards of a level: the goal with a budget to choose, and the result of the rush-hour test.

signal chosen(difficulty: int) # a budget
signal closed

const UI := preload("res://ui.gd")
const Tools := preload("res://tools.gd")
const Feel := preload("res://feel.gd")
const PAINTS: Array[Color] = [Color("1f9d61"), Color("2f7de1"), Color("dc4b3e")]
const DIFFICULTIES: Array[String] = ["Easy", "Normal", "Hard"]

var optional := false # whether the player may leave the card without an answer
var title := UI.label("", 42)
var lines := VBoxContainer.new()
var buttons := HBoxContainer.new()


func _init() -> void:
	add_theme_stylebox_override("panel", UI.box(UI.PAPER, 28))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	buttons.add_theme_constant_override("separation", 12)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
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


func say(text: String, color := UI.INK) -> void:
	lines.add_child(UI.label(text, 24, color))


func open() -> void:
	show()
	reset_size()
	set_anchors_and_offsets_preset(PRESET_CENTER)
	UI.pop(self)
	# One line after the other.
	for i in lines.get_child_count():
		var line := lines.get_child(i) as Control
		line.modulate.a = 0.0
		line.create_tween().tween_property(line, "modulate:a", 1.0, 0.2).set_delay(0.12 + 0.1 * i)


# stars: reached before. going_on: the player's roads from last time are there.
func introduce(what: Dictionary, target: float, budgets: PackedFloat64Array, stars: int, going_on: bool) -> void:
	clear(what.get("title", ""), false)
	var story := UI.label(what.get("story", ""), 24)
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.custom_minimum_size.x = 660
	lines.add_child(story)
	say("Goal: congestion at %d%% or less in the rush-hour test." % target)
	if going_on:
		say("Your roads from last time are still there.", UI.GOOD)
	say("Best so far: %d of 3 stars. Spend less for more." % stars if stars else "The less you spend, the more stars you get. Choose your budget:")
	for i in budgets.size():
		var button := UI.button("%s\n%s" % [DIFFICULTIES[i], Tools.money(budgets[i])], chosen.emit.bind(i), "", PAINTS[i])
		button.custom_minimum_size = Vector2(190, 96)
		buttons.add_child(button)
	open()


func refuse(problem: String) -> void:
	clear("The test cannot start yet")
	say(problem.left(1).to_upper() + problem.substr(1) + ".")
	buttons.add_child(UI.button("OK", closed.emit, "", UI.YELLOW))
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
	buttons.add_child(UI.button("Change the roads", closed.emit, "build", UI.PAPER if result.won else UI.YELLOW))
	if result.won and difficulty + 1 < DIFFICULTIES.size():
		buttons.add_child(UI.button("Try it on %s" % DIFFICULTIES[difficulty + 1], chosen.emit.bind(difficulty + 1), "", PAINTS[difficulty + 1]))
	Feel.play("win" if result.won else "lose")
	Feel.buzz(120 if result.won else 40, 0.7)
	open()


func rule(met: bool, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var sign := TextureRect.new()
	sign.texture = load("res://icons/%s.svg" % ("yes" if met else "no"))
	sign.modulate = UI.GOOD if met else UI.BAD
	sign.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sign.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sign.custom_minimum_size = Vector2(30, 30)
	row.add_child(sign)
	row.add_child(UI.label(text, 24, UI.INK if met else UI.BAD))
	lines.add_child(row)
