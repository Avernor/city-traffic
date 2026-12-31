extends PanelContainer
# The cards of a level: the goal with a budget to choose, and the result of the rush-hour test.

signal chosen(difficulty: int) # a budget
signal closed
signal next # level
signal hint
signal early_hint
signal compare # the town before and after
signal jam # to see where it was worst

const UI := preload("res://ui.gd")
const Tools := preload("res://tools.gd")
const Feel := preload("res://feel.gd")
const Levels := preload("res://levels.gd")
const PAINTS: Array[Color] = [Color("1f9d61"), Color("2f7de1"), Color("dc4b3e")]
const DIFFICULTIES: Array[String] = ["Easy", "Normal", "Hard"]

var optional := false # whether the player may leave the card without an answer
var title := UI.label("", 42)
var lines := VBoxContainer.new()
var buttons := HBoxContainer.new()
var ad_hint_button: Button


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
	ad_hint_button = null
	for box: Control in [lines, buttons]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()


func say(text: String, color := UI.INK) -> void:
	lines.add_child(UI.label(text, 24, color))


# aside: at the left, so that the map can be seen.
func open(aside := false) -> void:
	show()
	reset_size()
	set_anchors_and_offsets_preset(PRESET_CENTER_LEFT if aside else PRESET_CENTER, PRESET_MODE_MINSIZE, 24)
	UI.pop(self)
	# One line after the other.
	for i in lines.get_child_count():
		var line := lines.get_child(i) as Control
		line.modulate.a = 0.0
		line.create_tween().tween_property(line, "modulate:a", 1.0, 0.2).set_delay(0.12 + 0.1 * i)


# stars, record: reached before. going_on: the player's roads from last time are there.
func introduce(what: Dictionary, target: float, budgets: PackedFloat64Array, stars: int, record: float, going_on: bool) -> void:
	clear(what.get("title", ""), false)
	for text: String in [what.get("story", ""), "New: " + Levels.TOOLS[what.new] if what.has("new") else ""]:
		var line := UI.label(text, 24, UI.GOOD if text.begins_with("New: ") else UI.INK)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x = 500
		line.visible = text != ""
		lines.add_child(line)
	say("Goal: %d%% congestion or less at rush hour." % target)
	if going_on:
		say("Your roads from last time are still there.", UI.GOOD)
	if stars:
		say("Your record: %s and %d of 3 stars. Can you do it for less?" % [Tools.money(record), stars])
	else:
		say("The less you spend, the more stars you get.")
	for i in budgets.size():
		var button := UI.button("%s\n%s" % [DIFFICULTIES[i], Tools.money(budgets[i])], chosen.emit.bind(i), "", PAINTS[i])
		button.custom_minimum_size = Vector2(158, 96)
		buttons.add_child(button)
	open(true)


func refuse(problem: String) -> void:
	clear("The test cannot start yet")
	say(problem.left(1).to_upper() + problem.substr(1) + ".")
	buttons.add_child(UI.button("OK", closed.emit, "", UI.YELLOW))
	open()


# before: the congestion in the last test, or a negative number. budgets: one star for each that the roads stay within.
func report(result: Dictionary, target: float, cost: float, budgets: PackedFloat64Array, difficulty: int, before: float, stars: int, has_next: bool, news := "", can_hint := false, untouched := 0.0, can_reward_hint := false) -> void:
	var over: float = result.congestion - target
	clear("You solved it!" if result.won else "So close!" if result.on_target or over < 8.0 and result.delays_fair and result.everyone_arrived else "Not solved yet")
	if result.won:
		var row := Stars.new(stars)
		row.landed.connect(func(i: int) -> void:
			Feel.play("star", 0.0, [1.0, 1.122, 1.335][i])
			Feel.buzz(35, 0.7))
		lines.add_child(row)
	if news:
		say(news, UI.GOOD)
	rule(result.on_target, "Congestion %d%% at its worst, goal %d%% or less" % [ceili(result.congestion), target])
	if result.gridlocked:
		rule(false, "Cars blocked each other and nobody could move")
	if result.on_target: # one thing at a time
		if not result.everyone_arrived:
			rule(false, "Only %d of %d cars arrived" % [result.arrived, result.trips])
		if not result.delays_fair:
			rule(false, "From %s to %s takes too long: %d s of waiting, limit %d s" % [
				place(result.from, result.from_at), place(result.to, result.to_at), ceili(result.delay), result.delay_limit])
	if result.won and untouched > result.congestion:
		say("The jam: from %d%% down to %d%%" % [ceili(untouched), ceili(result.congestion)], UI.GOOD)
	if result.won and stars < budgets.size():
		say("Road works: %s. Save %s for the next star." % [Tools.money(cost), Tools.money(cost - budgets[stars])])
	else:
		say("Road works: %s of %s" % [Tools.money(cost), Tools.money(budgets[difficulty])])
	if before >= 0.0 and not result.won:
		var better: float = before - result.congestion
		if better >= 1.0:
			say("Better than your last test: it was %d%%" % ceili(before), UI.GOOD)
		else:
			say("Your last test: %d%%" % ceili(before))
	if can_hint:
		buttons.add_child(UI.button("Give me a hint", hint.emit, "", UI.YELLOW))
	elif can_reward_hint:
		ad_hint_button = UI.button("Watch ad for hint", early_hint.emit)
		buttons.add_child(ad_hint_button)
	if not result.won:
		buttons.add_child(UI.button("Show me the jam", jam.emit, "jam", UI.YELLOW))
	if result.won and untouched > result.congestion:
		buttons.add_child(UI.button("Before and after", compare.emit, "jam"))
	buttons.add_child(UI.button("Change the roads", closed.emit, "build"))
	if result.won:
		buttons.add_child(UI.button("Next level" if has_next else "All levels", next.emit, "play", UI.YELLOW))
	Feel.play("win" if result.won else "lose")
	Feel.buzz(120 if result.won else 40, 0.7)
	open()


# Three stars. Those that were earned fly in one after the other.
class Stars:
	extends Control
	signal landed(which: int)
	const FIRST := 0.5 # seconds
	const APART := 0.45
	const FALL := 0.35
	var earned := 0
	var age := 0.0

	func _init(count: int) -> void:
		earned = count
		custom_minimum_size = Vector2(330, 104)
		size_flags_horizontal = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var before := age
		age += delta
		for i in earned:
			var time := FIRST + APART * i + FALL
			if before < time and age >= time:
				landed.emit(i)
		queue_redraw()
		if age > FIRST + APART * 3 + 1.0:
			set_process(false)

	static func shape(at: Vector2, r: float, turn: float) -> PackedVector2Array:
		var out := PackedVector2Array()
		for k in 10:
			out.append(at + Vector2.from_angle(turn - PI / 2 + k * TAU / 10.0) * r * (1.0 if k % 2 == 0 else 0.52))
		return out

	func star(at: Vector2, r: float, turn: float, color: Color, rim: Color) -> void:
		var points := shape(at, r, turn)
		draw_colored_polygon(points, color)
		points.append_array([points[0], points[1]])
		draw_polyline(points, rim, r * 0.2, true)
		draw_polyline(points, color, r * 0.08, true)

	func _draw() -> void:
		for i in 3:
			var at := Vector2(55 + i * 110, 56 - 8 * (i % 2))
			var r := 46.0 if i == 1 else 40.0
			star(at, r, 0.0, Color("e9e1cd"), Color("d8cfb8"))
			var t := (age - FIRST - APART * i) / FALL
			if i >= earned or t <= 0.0:
				continue
			var near := minf(t, 1.0)
			var after := maxf(t - 1.0, 0.0)
			if after > 0.0 and after < 1.4: # sparks
				for k in 9:
					var way := Vector2.from_angle(k * TAU / 9.0 + i)
					draw_line(at + way * r * (0.9 + after * 0.6), at + way * r * (1.05 + after * 0.75), Color(1.0, 0.77, 0.2, 1.0 - after / 1.4), 5, true)
			var swell := 1.0 + 2.4 * pow(1.0 - near, 2) + 0.16 * sin(minf(after * 2.0, 1.0) * PI)
			star(at, r * swell, (1.0 - near) * -2.2, Color(Color("ffc531"), near), Color(Color("d99a17"), near))


# Some places only have a code, such as e2. All maps lie around the point 0, 0.
static func place(called: String, at: Vector2) -> String:
	if RegEx.create_from_string("^([a-z]|[a-z]*[0-9]+|[nesw]{2})$").search(called) == null: # a name
		return called
	return "the " + ["east", "south east", "south", "south west", "west", "north west", "north", "north east"][posmod(roundi(at.angle() / (PI / 4.0)), 8)]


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
