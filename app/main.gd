extends Control
# The app: the map with real traffic, and the controls around it.

const UI := preload("res://ui.gd")
const MapView := preload("res://map_view.gd")
const Tools := preload("res://tools.gd")
const Level := preload("res://level.gd")
const Dial := preload("res://dial.gd")
const Effects := preload("res://effects.gd")
const Feel := preload("res://feel.gd")
const Title := preload("res://title.gd")
const Clouds := preload("res://clouds.gd")
const PhoneTest := preload("res://phone_test.gd")
const Levels := preload("res://levels.gd")
const Progress := preload("res://progress.gd")
const LevelSelect := preload("res://level_select.gd")
const Hint := preload("res://hint.gd")
const Compare := preload("res://compare.gd")
const Rehearsal := preload("res://rehearsal.gd")
const Coach := preload("res://coach.gd")
const Ads := preload("res://ads.gd")
const STEP := 0.2 # seconds, as in the core
const SPEEDS: Array[int] = [1, 2, 4, 8]
const HEAD_START := 1500 # steps: five minutes, so that a map does not open empty
const JAM_START := 3000 # ten minutes for a level, so that its jam is there
const LEVEL_OPENING := 3.0 # zoom that shows the junction, its houses and the queues
const TEST_PACE := 20 # steps in a sixtieth of a second, once it is at full speed: the rush-hour test takes 8 to 12 s to watch
const LAPSE := 3600 # steps: twelve minutes that fly by after a change. A jam needs that long to dissolve, and at normal speed nobody would see it
const LAPSE_PACE := 12 # steps in a sixtieth of a second, at most
const HINT_AFTER := 2 # lost tests
const CLOSE := 0.75 # of the goal: from here on, drums
const DAWN := Color(1.0, 0.80, 0.70) # the light in which the rush hour begins
const TEST_CHECK := 300 # steps: the core's own test looks once a minute whether it can end

var map := MapView.new()
var panel := Control.new() # everything over the map, clear of the camera hole
var info := UI.panel(10)
var gauge := Dial.new() # congestion, in a level
var purse := ProgressBar.new() # money left
var status := UI.label("", 22)
var share := UI.label("", 26) # the congestion again, where the dial has no room
var planning := false # Build is open, which shows the colours of the traffic
var colours := false # they were on before
var level := Level.new()
var ads := Ads.new()
var first_clear := false
var next_level_after_ad := ""
var early_hint_pending := false
var key := "" # of the map that is open
var list := LevelSelect.new()
var coach: Coach
var jams_button := UI.tile("Jams", toggle_jams, "jam")
var budgets := PackedFloat64Array() # empty in free play
var difficulty := 1
var test_button := UI.button("Rush-hour test", press_test, "test", UI.YELLOW)
var test_steps := -1 # of the rush-hour test that is being shown, or -1
var lapse := 0 # steps still to fly by
var untouched: Rehearsal # of the level as it was
var rehearsed_before: Rehearsal # of the roads before the last change
var rehearsed: Rehearsal # of the roads as they are
var following := false # the camera, during the test, until the player takes it
var watched: Vector2 # where it goes
var jams_before := false # whether the colours were on before the test
var worst := {} # congestion, steps, and the place of the slowest road at that moment of the test
var report := {} # what the core said about the last test
var frozen := false # the worst moment of a lost test is on the screen
var next_drum := 0.0 # seconds
var lost := 0 # tests on this map since the last win
var hint: Hint
var compare: Compare
var next_hint := {} # for the card after the test
var hinted := "" # the last hint that was given
var last_result := -1.0 # congestion in the last test on this map
var top := HBoxContainer.new()
var bar := HBoxContainer.new()
var menu := UI.panel()
var menu_button := UI.tile("Menu", toggle_menu, "menu")
var pause_button := UI.tile("Pause", toggle_pause, "pause")
var speed_button := UI.tile("1×", next_speed, "fast")
var sound_button := UI.button("", switch_sound.bind("sound"))
var music_button := UI.button("", switch_sound.bind("music"))
var tools: Tools
var test: PhoneTest
var paused := false
var was_paused := false # before the list of levels opened
var speed := 1
var next_horn := 5.0 # seconds
var clock := 0.0 # steps shown since the last one the core ran, 0 to 1


func _ready() -> void:
	add_child(Feel.new())
	ads.rewarded_finished.connect(finish_early_hint)
	ads.interstitial_finished.connect(finish_level_ad)
	add_child(ads)
	Engine.max_fps = 60 # saves battery
	for control: Control in [map, panel]:
		add_child(control)
		control.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	info.mouse_filter = MOUSE_FILTER_IGNORE
	var texts := VBoxContainer.new()
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	purse.show_percentage = false
	purse.custom_minimum_size = Vector2(150, 14)
	purse.mouse_filter = MOUSE_FILTER_IGNORE
	for part: String in ["background", "fill"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(8)
		style.bg_color = Color("e6dfcd") if part == "background" else UI.GOOD
		purse.add_theme_stylebox_override(part, style)
	texts.add_child(status)
	texts.add_child(purse)
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	row.add_child(gauge)
	row.add_child(share)
	row.add_child(texts)
	info.add_child(row)
	info.position = Vector2(12, 12)
	panel.add_child(info)
	tools = Tools.new(map)
	panel.add_child(tools)
	tools.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	tools.changed.connect(show_change)
	tools.shown.connect(make_room)
	for button: Button in [jams_button, tools.undo_button, tools.redo_button, menu_button]:
		top.add_child(button)
	corner(top, PRESET_TOP_RIGHT)
	for group: HBoxContainer in [top, bar]:
		group.add_theme_constant_override("separation", 8)
	top.alignment = BoxContainer.ALIGNMENT_END
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.add_child(test_button)
	bar.add_child(pause_button)
	bar.add_child(speed_button)
	corner(bar, PRESET_BOTTOM_RIGHT)
	var column := GridContainer.new()
	column.columns = 2
	column.add_theme_constant_override("h_separation", 12)
	column.add_theme_constant_override("v_separation", 12)
	column.add_child(UI.button("All levels", show_list, "", UI.YELLOW))
	column.add_child(UI.button("Start this level afresh", start_afresh))
	show_sound()
	column.add_child(sound_button)
	column.add_child(music_button)
	column.add_child(UI.button("Test this phone (about 1 minute)", start_test))
	column.add_child(UI.button("Close", toggle_menu))
	for button: Control in column.get_children():
		button.size_flags_horizontal = SIZE_EXPAND_FILL
	menu.add_child(column)
	menu.hide()
	level.hide()
	level.chosen.connect(choose_budget)
	level.closed.connect(back_to_work)
	level.jam.connect(show_jam)
	level.compare.connect(show_difference)
	level.hint.connect(show_hint)
	level.early_hint.connect(request_early_hint)
	level.next.connect(go_on)
	panel.add_child(level)
	panel.add_child(menu)
	list.hide()
	list.picked.connect(func(which: String) -> void: Clouds.over(self, open.bind(which), map.scenery.noise))
	list.closed.connect(close_list)
	add_child(list)
	list.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for card: Control in [menu, level]:
		card.set_anchors_and_offsets_preset(PRESET_CENTER)
		card.grow_horizontal = GROW_DIRECTION_BOTH
		card.grow_vertical = GROW_DIRECTION_BOTH
	map.shields = [list, top, bar, menu, level, tools.bar, tools.answer, tools.road_picker, tools.lane_turns]
	# Turning the phone the other way round moves the camera hole without changing the window size.
	var timer := Timer.new()
	timer.timeout.connect(clear_camera_hole)
	add_child(timer)
	timer.start(1.0)
	clear_camera_hole()
	if get_tree().current_scene == self:
		show_title()
	else: # in a test
		open("junction")


func show_title() -> void:
	open("junction")
	panel.hide()
	map.bubbles.hide()
	var title := Title.new(map)
	add_child(title)
	title.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	title.started.connect(Clouds.over.bind(self, leave_title.bind(title), map.scenery.noise))


func leave_title(title: Control) -> void:
	title.queue_free()
	panel.show()
	map.bubbles.show()
	if Progress.total() == 0: # nothing to choose yet
		open(Levels.ALL[0].key)
	else:
		show_list()


func corner(control: Control, preset: LayoutPreset) -> void:
	panel.add_child(control)
	control.set_anchors_and_offsets_preset(preset, PRESET_MODE_MINSIZE, 12)
	control.grow_horizontal = GROW_DIRECTION_BEGIN
	control.grow_vertical = GROW_DIRECTION_BEGIN if preset == PRESET_BOTTOM_RIGHT else GROW_DIRECTION_END


func show_list() -> void:
	menu.hide()
	list.open(key if Levels.find(key) and Progress.stars(key) == 0 else Progress.next())
	was_paused = paused
	set_paused(true)
	show_status() # and so the sound of the traffic


# After a win: to the next level, or to all of them after the last one.
func go_on() -> void:
	if ads.is_showing():
		return
	var following := Levels.after(key)
	var eligible := first_clear and not following.is_empty()
	first_clear = false
	if eligible:
		next_level_after_ad = following
		if ads.show_interstitial():
			return
		next_level_after_ad = ""
	advance_level(following)


func finish_level_ad() -> void:
	var following := next_level_after_ad
	next_level_after_ad = ""
	if following:
		advance_level(following)


func advance_level(following: String) -> void:
	if following:
		Clouds.over(self, open.bind(following), map.scenery.noise)
	else:
		back_to_work()
		show_list()


func close_list() -> void:
	list.hide()
	set_paused(was_paused)
	if map.locked: # the camera may have been elsewhere, behind the title
		map.look()


func toggle_jams() -> void:
	map.show_loads = not map.show_loads
	UI.paint(jams_button, UI.YELLOW if map.show_loads else UI.PAPER)


func start_afresh() -> void:
	Progress.keep_roads(key, "")
	open(key)


func open(which: String) -> void:
	key = which
	first_clear = false
	early_hint_pending = false
	next_level_after_ad = ""
	menu.hide()
	level.hide()
	list.hide()
	if coach:
		coach.leave()
		coach = null
	if map.show_loads:
		toggle_jams()
	colours = false
	gauge.end_history()
	test_steps = -1
	last_result = -1.0
	lost = 0
	end_hint()
	end_difference()
	frozen = false
	hinted = ""
	map.scenery.choose(Levels.find(key).get("place", key), key)
	map.light = map.scenery.look_of.light
	Feel.music(map.scenery.look_of.tune)
	map.opening = MapView.OPENING
	map.locked = false
	drop_rehearsals()
	var problem := map.open(level_text())
	if problem:
		status.text = problem
		set_process(false)
		return
	budgets = map.core.budgets()
	tools.budget = INF
	tools.start_over()
	var before := Progress.roads(key)
	var restored := before != "" and map.core.restore(before)
	if restored:
		map.show_roads()
		map.changed_at = -INF # not a change to be glad about
		tools.show_history()
	set_process(true)
	start_traffic()
	map.locked = not budgets.is_empty()
	if budgets:
		show_controls(false)
		level.introduce(Levels.find(key), map.core.target(), budgets, Progress.stars(key), Progress.best(key), restored and map.core.can_undo())
		map.look_beside(panel.position.x + level.position.x + level.size.x)
		untouched = Rehearsal.new(level_text(), "")
		rehearsed = Rehearsal.new(level_text(), map.core.save()) if restored else untouched


func level_text() -> String:
	return FileAccess.get_file_as_string("res://scenarios/%s.txt" % key)


func drop_rehearsals() -> void:
	for each: Rehearsal in [untouched, rehearsed_before, rehearsed]:
		if each:
			each.stop()
	untouched = null
	rehearsed_before = null
	rehearsed = null


func _exit_tree() -> void:
	drop_rehearsals()


# From empty roads.
func start_traffic() -> void:
	lapse = 0
	pause_button.show()
	speed_button.show()
	test_button.text = "Rush-hour test"
	for i in 30: # in parts, because that is how the drawing learns who has been waiting for long
		@warning_ignore("integer_division")
		map.core.run((JAM_START if budgets else HEAD_START) / 30)
	clock = 0.0
	map.core.relieved() # that was before the player looked
	map.show_step()
	set_paused(false)
	show_controls(true)
	show_status()


# Hidden while a card asks for an answer, and during the rush-hour test.
func show_controls(on: bool) -> void:
	for control: Control in [info, top, bar, tools]:
		control.visible = on
	test_button.visible = not budgets.is_empty()
	if on:
		make_room()


# While a road is drawn or changed, the map gets the place of everything that is of no use just then.
func make_room() -> void:
	if not tools.is_visible_in_tree():
		return
	var building := tools.tool != ""
	var choosing := tools.answer.visible or tools.lane_turns.visible or tools.working
	if building != planning:
		planning = building
		if building:
			colours = map.show_loads
		map.show_loads = building or colours
	jams_button.visible = not building and not choosing
	menu_button.visible = jams_button.visible
	# Both or neither, so that neither moves under a finger that taps twice.
	tools.undo_button.visible = not choosing and not (tools.undo_button.disabled and tools.redo_button.disabled)
	tools.redo_button.visible = tools.undo_button.visible
	bar.visible = not choosing
	pause_button.visible = not building
	speed_button.visible = not building
	test_button.text = "Test" if building else "Rush-hour test"
	show_status()


# ---------------------------------------------------------------- The level

func choose_budget(which: int) -> void:
	map.locked = false
	difficulty = which
	tools.budget = budgets[which]
	var close_by := minf(LEVEL_OPENING, map.whole_map() * 2.2)
	if map.world.scale.x < close_by * 0.9: # down from the view over the whole place
		map.fly(close_by, map.busiest(map.size / close_by * 0.7), 1.4)
	back_to_work()
	var lesson: Array = Levels.find(key).get("lesson", [])
	if lesson and Progress.stars(key) == 0 and not map.core.can_undo() and not is_instance_valid(coach):
		coach = Coach.new(self, PackedVector2Array(lesson))
		panel.add_child(coach)
		coach.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


# Closes a card, and ends the test it was about.
func back_to_work() -> void:
	level.hide()
	end_difference()
	if frozen:
		frozen = false
		end_hint()
	map.light = map.scenery.look_of.light
	gauge.end_history()
	if test_steps >= 0:
		test_steps = -1
		map.show_loads = jams_before
		map.core.end_test()
		start_traffic()
	show_controls(true)
	show_status()


func press_test() -> void:
	if ads.is_showing():
		return
	if compare:
		end_difference()
		level.open()
		return
	if frozen:
		back_to_work()
		return
	if test_steps >= 0: # skip the rest
		while not level.visible:
			run_test()
		return
	end_hint()
	menu.hide()
	tools.choose("")
	var may_earn_hint := ads.provider != null and key != Levels.ALL[0].key
	next_hint = Hint.next(map.core, key, worst.get("place", Vector2.INF)) if lost >= HINT_AFTER - 1 or may_earn_hint else {}
	watched = map.to_map(map.size / 2)
	watch_jam()
	var problem := map.core.start_test(budgets[difficulty])
	show_controls(false)
	if problem:
		level.refuse(cut_off_routes().replace("\n", " ") if map.core.routes_cut_off() else problem)
		return
	test_steps = 0
	lapse = 0
	worst = {}
	following = true
	jams_before = map.show_loads
	map.show_loads = true
	map.stop()
	set_paused(false)
	info.show()
	bar.show()
	pause_button.hide()
	speed_button.hide()
	test_button.text = "Skip"
	gauge.start_history()


func watch_jam() -> void:
	watched = map.busiest(map.size / test_zoom() * 0.7, watched)


# All of it on a small map. On a large one so close that the cars can be seen.
func test_zoom() -> float:
	return clampf(map.filling() * 1.1, 1.3, LEVEL_OPENING)


func run_test() -> void:
	# It starts slowly, and stops at every full minute to look.
	@warning_ignore("integer_division")
	var steps := mini(mini(2 + test_steps / 60, TEST_PACE), TEST_CHECK - test_steps % TEST_CHECK)
	map.core.run(steps)
	test_steps += steps
	if test_steps % TEST_CHECK == 0:
		watch_jam()
		var alarm := map.core.target() + 5.0 # a test that is won may touch the goal
		var fine: bool = worst.get("congestion", 0.0) <= alarm
		remember_worst()
		if fine and worst.get("congestion", 0.0) > alarm and not level.visible: # here it goes wrong
			for i in 3:
				map.effects.ring(worst.place, i * 0.25, UI.BAD, 45.0)
	map.light = DAWN.lerp(map.scenery.look_of.light, minf(map.core.time() / 900.0, 1.0))
	if test_steps % TEST_CHECK == 0 and gauge.history.size() < 25:
		gauge.add(map.core.congestion_now())
	if test_steps % TEST_CHECK == 0 and map.core.test_over():
		var result := map.core.test_result()
		report = result
		if too_slow() and result.has("wait_at"): # that is what to look at then
			worst = {"congestion": worst.congestion, "steps": result.wait_steps, "place": result.wait_at}
		show_controls(false)
		var cost := map.core.cost()
		var earned := stars(cost) if result.won else 0
		lost = 0 if result.won else lost + 1
		var news := ""
		first_clear = earned > 0 and Progress.stars(key) == 0
		if first_clear:
			ads.first_wins += 1
		if earned:
			next_hint = {}
			var record := Progress.best(key)
			news = first_win() if first_clear else "New record! %s less than before." % Tools.money(record - cost) if cost < record else ""
			Progress.won(key, earned, cost)
		var free_hint := lost >= HINT_AFTER and not next_hint.is_empty()
		level.report(result, map.core.target(), cost, budgets, difficulty, last_result, earned, Levels.after(key) != "", news, free_hint, untouched.finish().get("congestion", 0.0), early_hint_result() and ads.can_reward())
		last_result = result.congestion
		if result.won:
			Effects.confetti(self)
			if news: # more of it
				create_tween().set_loops(3).tween_callback(Effects.confetti.bind(self)).set_delay(0.7)


# What there is to celebrate besides the level itself.
func first_win() -> String:
	var unsolved := func(level: String) -> bool: return level != key and Progress.stars(level) == 0
	if not Levels.ALL.any(func(level: Dictionary) -> bool: return unsolved.call(level.key)):
		return "That was the last jam. The whole country drives home on time!"
	var chapter := Levels.chapter(key)
	return "" if chapter.levels.any(unsolved) else "Chapter complete: %s!" % chapter.name


# One for each budget the roads stay within.
func stars(cost: float) -> int:
	return Array(budgets).filter(func(b: float) -> bool: return cost <= b).size()


func remember_worst() -> void:
	var now := map.core.congestion_now()
	if now <= worst.get("congestion", 0.0):
		return
	var loads := map.core.road_loads()
	var slowest := 0
	for i in loads.size():
		if loads[i] > loads[slowest]:
			slowest = i
	var line := map.core.road_line(slowest)
	# Its queue stands at a junction, not where the road leaves the map.
	var place := line[-1] if map.core.road_open(slowest, 0) else line[0] if map.core.road_open(slowest, 1) else Effects.along(line, Effects.length(line) / 2)
	worst = {"congestion": now, "steps": test_steps, "place": place}


# Whether the test was lost only because one route takes too long.
func too_slow() -> bool:
	return report.on_target and not report.delays_fair


# After a lost test: its worst moment, standing still, in the colours of the traffic.
func show_jam() -> void:
	level.hide()
	frozen = true
	following = false
	test_steps = worst.steps
	map.core.end_test()
	map.core.start_test(INF)
	for i in 30: # in parts, because that is how the drawing learns who has been waiting for long
		@warning_ignore("integer_division")
		map.core.run(test_steps * (i + 1) / 30 - test_steps * i / 30)
	map.light = map.scenery.look_of.light
	map.show_loads = true
	map.show_step()
	map.show_cars(1.0)
	info.show()
	bar.show()
	test_button.text = "Change the roads"
	show_status()
	var what := {"text": "The worst minute. It is stuck here.", "places": PackedVector2Array([worst.place])}
	if too_slow():
		what.text = "This is where cars from %s to %s wait longest." % [Level.place(report.from, report.from_at), Level.place(report.to, report.to_at)]
		what.way = report.way
	hint = Hint.new(map, what)
	show_marks()


# After a win: the town as it was beside the town as it is.
func show_difference() -> void:
	level.hide()
	frozen = true
	following = false
	map.core.end_test()
	map.light = map.scenery.look_of.light
	compare = Compare.new(map, Levels.find(key).get("place", key), key, untouched.finish().congestion, report.congestion)
	add_child(compare)
	move_child(compare, panel.get_index())
	compare.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	compare.start(level_text())
	map.shields.append(compare.grip)
	info.hide()
	bar.show()
	test_button.text = "Back"


func end_difference() -> void:
	if not compare:
		return
	map.shields.erase(compare.grip)
	compare.queue_free()
	compare = null
	frozen = false
	bar.hide()


func early_hint_result() -> bool:
	return key != Levels.ALL[0].key and lost == 1 and not next_hint.is_empty()


func request_early_hint() -> void:
	if ads.is_showing() or not level.visible or not early_hint_result() or not is_instance_valid(level.ad_hint_button):
		return
	if level.ad_hint_button.disabled:
		return
	level.ad_hint_button.disabled = true
	early_hint_pending = true
	if not ads.show_rewarded():
		early_hint_pending = false
		level.ad_hint_button.text = "Ad unavailable"


func finish_early_hint(earned: bool) -> void:
	var show_earned_hint := early_hint_pending and earned and level.visible and early_hint_result()
	early_hint_pending = false
	if show_earned_hint:
		show_hint()


# The next change of a design that wins.
func show_hint() -> void:
	back_to_work()
	end_hint()
	# The first time only where a road would help. The whole drawing for whoever comes back and asks again.
	hint = Hint.new(map, next_hint if next_hint.text == hinted else Hint.first(next_hint))
	hinted = next_hint.text
	show_marks()


func show_marks() -> void:
	panel.add_child(hint)
	panel.move_child(hint, 0)
	hint.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var middle := (hint.places[0] + hint.places[-1]) / 2.0
	var room := map.size * 0.45 / (hint.places[0] - hint.places[-1]).abs().max(Vector2.ONE)
	map.fly(clampf(LEVEL_OPENING, map.farthest, maxf(map.farthest, minf(room.x, room.y))), middle, 1.0)


func end_hint() -> void:
	if is_instance_valid(hint):
		hint.queue_free()
	hint = null


# Faster and faster while the congestion gets close to the goal.
func drum(delta: float) -> void:
	var near := map.core.congestion_now() / map.core.target()
	next_drum -= delta
	if near > CLOSE and next_drum < 0.0:
		next_drum = remap(clampf(near, CLOSE, 1.2), CLOSE, 1.2, 0.55, 0.24)
		Feel.play("drum", remap(clampf(near, CLOSE, 1.2), CLOSE, 1.2, -14.0, -3.0))
		if near > 1.0:
			UI.pop(gauge)


# The roads are different now.
func show_change() -> void:
	Progress.keep_roads(key, map.core.save())
	clock = 0.0
	end_hint()
	if budgets:
		var old := rehearsed_before if lapse == 0 else rehearsed
		if lapse == 0: # otherwise nobody has heard about the last ones yet
			rehearsed_before = rehearsed
		if old and old != rehearsed_before and old != untouched:
			old.stop()
		lapse = LAPSE
		rehearsed = Rehearsal.new(level_text(), map.core.save())
	show_status()


# Not while the player plans a road or reads a card.
func time_flies() -> bool:
	return lapse > 0 and not paused and not tools.working and not tools.plan and not tools.picked and not level.visible


# Slow at first and at the end, so that the eye can follow.
func fly_by() -> void:
	@warning_ignore("integer_division")
	var steps := mini(clampi(1 + mini(LAPSE - lapse, lapse) / 40, 1, LAPSE_PACE), lapse)
	map.core.run(steps)
	lapse -= steps


# What the change did, once its twelve minutes are over. The rush-hour test has been run by then, but where it is close
# the game does not give it away.
func tell_change() -> void:
	var at := gauge.get_global_rect().get_center() + Vector2(190, 175)
	if map.core.routes_cut_off(): # and so there is less traffic, but the test would be refused
		Effects.price(self, at, cut_off_routes(), UI.BAD, 1.5)
		return
	if map.core.cost() > budgets[difficulty]:
		Effects.price(self, at, "Over your budget", UI.BAD, 1.5)
		return
	var result := rehearsed.finish()
	if not result:
		return
	var over: float = result.congestion - map.core.target()
	if result.won and over < -1.5:
		Effects.price(self, at, "Looks good.\nTry the test!", UI.GOOD, 1.8)
		UI.pop(test_button)
		return
	if result.on_target and not result.delays_fair:
		Effects.price(self, at, "Almost! %s to %s\nstill takes too long" % [Level.place(result.from, result.from_at), Level.place(result.to, result.to_at)], UI.INK, 2.4)
		return
	if over < 5.0:
		Effects.price(self, at, "Very close.\nThe test will tell.", UI.INK, 2.0)
		return
	var gain: float = rehearsed_before.finish().get("congestion", result.congestion) - result.congestion
	if gain >= 3.0:
		Effects.price(self, at, "%d%% less congestion,\nbut not enough yet" % roundi(gain), UI.GOOD, 2.0)
		Feel.play("relief")
	elif gain <= -3.0:
		Effects.price(self, at, "Worse than before", UI.BAD, 2.0)
	else:
		Effects.price(self, at, "Hardly any difference", UI.INK, 2.0)


func _process(delta: float) -> void:
	if paused:
		return
	if test_steps >= 0:
		if not level.visible and not frozen:
			for i in clampi(roundi(delta * 60.0), 1, 3):
				if not level.visible:
					run_test()
			following = following and map.fingers.is_empty()
			if following:
				map.follow(watched, test_zoom(), delta)
			map.show_step()
			map.show_cars(1.0)
			show_status()
			drum(delta)
		return
	if time_flies():
		for i in clampi(roundi(delta * 60.0), 1, 3):
			fly_by()
		map.show_step()
		map.show_cars(1.0)
		show_status()
		if lapse == 0:
			tell_change()
		return
	map.keep_up(delta)
	clock += minf(delta, 0.1) * speed / STEP
	var stepped := clock >= 1.0
	while clock >= 1.0:
		map.core.run(1)
		clock -= 1.0
	if stepped:
		map.show_step()
		show_status()
		next_horn -= STEP
		if next_horn < 0.0: # the more drivers have had enough, the more often
			var angry := map.core.fed_up().size()
			next_horn = randf_range(3.0, 9.0) * (1.0 if angry > 12 else 2.0)
			if angry > 3:
				Feel.play("horn", -14.0, randf_range(0.85, 1.2))
	map.show_cars(clock)


func show_status() -> void:
	var core := map.core
	Feel.mood(0.35 + core.congestion_now() / 90.0, test_steps >= 0, 0.0 if paused else core.driving() / 150.0)
	gauge.visible = not budgets.is_empty() and not busy()
	purse.visible = not budgets.is_empty() and test_steps < 0
	share.visible = not budgets.is_empty() and busy()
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
	var pair := map.core.cut_off_pair()
	return "Cut off: from %s\nto %s" % [Level.place(pair.from, pair.from_at), Level.place(pair.to, pair.to_at)]


# Whether the player is drawing or choosing something. Not while the traffic shows what a new road does.
func busy() -> bool:
	return tools.is_visible_in_tree() and (tools.tool != "" or tools.answer.visible or tools.lane_turns.visible) and not time_flies()


func show_level_status() -> void:
	var core := map.core
	gauge.goal = core.target()
	gauge.value = core.congestion_now()
	share.text = "%d%%" % ceili(gauge.value)
	share.add_theme_color_override("font_color", UI.GOOD if gauge.value <= gauge.goal else UI.BAD)
	if test_steps >= 0:
		var minute := int(core.time() / 60.0)
		status.text = "Rush-hour test\nminute %d of 25" % minute if minute < 25 else "Waiting for the\nlast cars to arrive"
		return
	var left: float = budgets[difficulty] - core.cost()
	if busy():
		status.text = "%s left" % Tools.money(left) if left >= 0.0 else "%s over" % Tools.money(-left)
	else:
		status.text = "%s left\nof %s, %s" % [Tools.money(left), Tools.money(budgets[difficulty]), Level.DIFFICULTIES[difficulty]] if left >= 0.0 \
				else "%s over\nthe budget of %s" % [Tools.money(-left), Tools.money(budgets[difficulty])]
	purse.create_tween().tween_property(purse, "value", 100.0 * maxf(left, 0.0) / budgets[difficulty], 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if core.routes_cut_off():
		status.text += "\n" + cut_off_routes()
	if busy():
		return
	if time_flies():
		@warning_ignore("integer_division")
		status.text += "\nTime flies: %d min later" % ((LAPSE - lapse) / 300)
	if core.waiting():
		status.text += "\n%d %s waiting outside the map" % [core.waiting(), "car is" if core.waiting() == 1 else "cars are"]
	if core.gridlocked():
		status.text += "\nGRIDLOCK: cars block each other"


func set_paused(on: bool) -> void:
	paused = on
	map.still = on
	pause_button.text = "Play" if on else "Pause"
	pause_button.icon = load("res://icons/%s.svg" % ("play" if on else "pause"))
	OS.low_processor_usage_mode = on # draws only when something changes


func toggle_pause() -> void:
	set_paused(not paused)
	show_status() # and so the sound of the traffic


func next_speed() -> void:
	speed = SPEEDS[(SPEEDS.find(speed) + 1) % SPEEDS.size()]
	speed_button.text = "%d×" % speed


func toggle_menu() -> void:
	menu.visible = not menu.visible
	UI.pop(menu)


func switch_sound(what: String) -> void:
	Feel.switch(what)
	show_sound()


func show_sound() -> void:
	sound_button.text = "Sound and vibration: %s" % ("on" if Feel.on else "off")
	music_button.text = "Music: %s" % ("on" if Feel.music_on else "off")


func start_test() -> void:
	drop_rehearsals()
	tools.choose("")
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
		if ads.is_showing():
			return
		if test:
			end_test()
		elif list.visible:
			close_list()
		elif menu.visible:
			toggle_menu()
		elif test_steps >= 0 or level.visible and level.optional:
			back_to_work()
		elif tools.road_picker.visible:
			tools.road_picker.hide()
		elif tools.lane_turns.visible:
			tools.close_lane_turns()
		elif (tools.picked or tools.plan) and not tools.working:
			tools.clear()
		elif tools.tool:
			tools.choose("")
		elif panel.visible:
			show_list()
		else: # the title
			get_tree().quit()
