extends SceneTree
# Headless tests of what is only there to look at and to help: godot --headless --path app --script res://test_look.gd

const Main := preload("res://main.gd")
const Title := preload("res://title.gd")
const Clouds := preload("res://clouds.gd")
const Coach := preload("res://coach.gd")
const Life := preload("res://life.gd")
const Progress := preload("res://progress.gd")
const MapView := preload("res://map_view.gd")
const Scenery := preload("res://scenery.gd")
const Levels := preload("res://levels.gd")
const Landmarks := preload("res://landmarks.gd")
const Hint := preload("res://hint.gd")
const Level := preload("res://level.gd")
const Feel := preload("res://feel.gd")
const LAKE := "water -300 60 -40 60 -40 300 -300 300\n"

var failures := 0


func check(name: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", name])
	failures += int(not ok)


func _initialize() -> void:
	root.size = Vector2i(1280, 600)
	Progress.path = "user://test_look_progress.cfg"
	DirAccess.remove_absolute(Progress.path)
	boats()
	await kinds_of_road()
	await title()
	await coach()
	tunes()
	landmarks()
	await lapse()
	await houses()
	await edges()
	await records()
	await levels()
	await hints()
	celebration()
	print("failures: %d" % failures)
	quit(mini(failures, 1))


func new_app() -> Main:
	var app := Main.new()
	root.add_child(app)
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	return app


func tunes() -> void:
	var missing := []
	for place: Dictionary in Scenery.PLACES.values():
		for layer in Feel.LAYERS:
			var file := "res://sounds/%s_%s.ogg" % [place.get("tune", "morning"), layer]
			if not ResourceLoader.exists(file):
				missing.append(file)
	check("every place has its music", missing.is_empty())


# Every landmark is there, stays on its block, and has no trees on its roof.
func landmarks() -> void:
	var wrong := []
	for key: String in Landmarks.ALL:
		var core := TrafficCore.new()
		var problem := core.load(FileAccess.get_file_as_string("res://scenarios/%s.txt" % key))
		var blocks: Array[Rect2] = []
		blocks.assign(core.blocks())
		var town := Scenery.new()
		town.choose(Levels.find(key).get("place", ""), key)
		var sites := Landmarks.sites(key, blocks)
		if problem or sites.is_empty():
			wrong.append(key)
		for site in sites:
			var first := [town.points.size(), town.ground_marks.size(), 0, town.places.size()]
			var landmark := Landmarks.new(town)
			landmark.build(key, site)
			var all := landmark.outline(first)
			if all.size() < 20 or not Array(all).all(func(p: Vector2) -> bool: return site.grow(0.1).has_point(p)):
				wrong.append("%s does not fit" % key)
			if Array(town.places.slice(first[3])).any(landmark.on_roof.bind(first[0])):
				wrong.append("%s has trees on its roof" % key)
			if site.get_center().distance_to(Landmarks.ALL[key][1]) > 160.0 and Landmarks.ALL[key][0] != "mountains":
				wrong.append("%s is far away" % key)
		for part: Node in [town.ground, town.fields, town.water, town.islands, town.yards, town.houses, town.tree_shadows, town.trees, town.haze]:
			part.free()
	print("     ", wrong)
	check("every landmark fits its block", wrong.is_empty())


func boats() -> void:
	var sea := Life.new(false)
	var lake := PackedVector2Array([Vector2(0, 0), Vector2(300, 0), Vector2(300, 100), Vector2(100, 100), Vector2(100, 300), Vector2(0, 300)])
	sea.settle(Rect2(0, 0, 300, 300), [lake])
	var start: Array = sea.boats.map(func(b: Dictionary) -> Vector2: return b.at)
	var afloat := true
	for i in 6000: # ten minutes
		sea.live(0.1)
		afloat = afloat and sea.boats.all(func(b: Dictionary) -> bool: return Geometry2D.is_point_in_polygon(b.at, lake))
	check("boats sail and stay on the water", sea.boats.size() > 0 and afloat and start != sea.boats.map(func(b: Dictionary) -> Vector2: return b.at))
	sea.settle(Rect2(0, 0, 300, 300), [])
	check("without water there are none", sea.boats.is_empty())
	sea.free()


func kinds_of_road() -> void:
	var app: Main = await new_app()
	var map := app.map
	var core := map.core
	check("plain roads need no bridges or tunnels", not map.deck_cars.visible and not map.tunnel_cars.visible)
	map.scenery.choose("coast")
	check("a map with water opens", map.open(FileAccess.get_file_as_string("res://scenarios/crossing.txt") + LAKE) == "")
	var trees := map.scenery.places
	check("no tree stands in the water", trees.size() > 100 and not Array(trees).any(func(p: Vector2) -> bool: return Rect2(-300, 60, 260, 240).has_point(p)))
	check("boats are on it", map.boats.boats.size() > 0)
	var plans := [[[Vector2(-100, -60), Vector2(-70, 40)], 1, 0, 1], [[Vector2(0, -110), Vector2(100, 0)], 1, 0, -1], [[Vector2(120, 0), Vector2(200, -120)], 3, 1, 0]]
	for p: Array in plans:
		var plan := core.plan_road(PackedVector2Array(p[0]), p[1], 5, p[2], p[3])
		check("a road can be planned" + plan.problem, plan.problem == "" and core.commit())
	core.plan_junction(core.junction_at(Vector2.ZERO, 5), 2, Vector2.ZERO, false)
	check("and a roundabout", core.commit())
	map.show_roads()
	check("the bridge and the tunnel are drawn on their own", map.deck_cars.visible and map.tunnel_cars.visible
			and map.decks.mesh.get_surface_count() == 1 and map.tunnels.mesh.get_surface_count() == 1)
	check("the roundabout has an island", map.scenery.islands.mesh.get_surface_count() == 1)
	var values := PackedFloat32Array()
	values.resize(core.road_count())
	map.wash(values)
	check("every height gets its wash", map.loads.mesh.get_surface_count() == 1 and map.deck_loads.mesh.get_surface_count() == 1)
	var ring := {"centre": Vector2(10, 0), "radius": 20.0}
	var piece := MapView.bent([Vector2(30, 0), Vector2(10, 20)], [{"centre": Vector2(900, 0), "radius": 20.0}, ring])
	check("the wash follows the ring", Array(piece).all(func(p: Vector2) -> bool: return absf(p.distance_to(ring.centre) - 20.0) < 0.01))
	var long := MapView.bent([Vector2(30, 0), Vector2(10, 20), Vector2(-10, 0), Vector2(10, -20)], [ring])
	check("also when it is most of the ring", Array(long).any(func(p: Vector2) -> bool: return p.distance_to(Vector2(-10, 0)) < 0.1) and MapView.Strips.length(long) > 90.0)
	app.queue_free()
	await process_frame


func title() -> void:
	var app: Main = await new_app()
	app.show_title()
	await process_frame
	var screen: Title = app.get_children().filter(func(c: Node) -> bool: return c is Title)[0]
	check("the title hides the controls", not app.panel.visible)
	screen.start.pressed.emit()
	screen.start.pressed.emit() # an impatient second tap
	check("clouds cover the way into the game", app.get_children().filter(func(c: Node) -> bool: return c is Clouds).size() == 1)
	await create_timer(1.6).timeout
	check("then the title and the clouds are gone", app.panel.visible and not is_instance_valid(screen)
			and not app.get_children().any(func(c: Node) -> bool: return c is Clouds))
	app.queue_free()
	await process_frame


func coach() -> void:
	var app: Main = await new_app()
	var line := PackedVector2Array([Vector2(-200, 0), Vector2(-150, -110), Vector2(0, -190)])
	var guide := Coach.new(app, line)
	app.panel.add_child(guide)
	guide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	guide._process(0.1)
	check("the guide waits for the budget", guide.step == "" and not guide.bubble.visible)
	app.choose_budget(0)
	guide._process(0.1)
	check("first it points at the tool", guide.step == "tool" and guide.target() == app.tools.build_button)
	app.tools.choose("build")
	guide._process(0.1)
	check("then at the way", guide.step == "draw" and guide.target() == null)
	await create_timer(0.9).timeout # the camera flies there
	var free := Rect2(0, 0, app.map.size.x - guide.bubble.size.x - 12, app.map.size.y)
	check("which is on the screen, beside the words", Array(line).all(func(p: Vector2) -> bool: return free.has_point(app.map.to_screen(p))))
	app.tools.press(line[0])
	app.tools.aim(line[1])
	app.tools.aim(line[2])
	app.tools.release(line[2])
	guide._process(0.1)
	check("then at the button that builds it", guide.step == "agree" and guide.target() == app.tools.yes and guide.target().is_visible_in_tree())
	app.tools.agree()
	guide._process(0.1)
	check("then at the test", guide.step == "test")
	app.tools.step_back(true)
	guide._process(0.1)
	check("after undo it starts again", guide.step == "draw" or guide.step == "tool")
	app.press_test()
	guide._process(0.1)
	check("it explains the test", guide.step == "watch")
	var left := [false]
	guide.finished.connect(func() -> void: left[0] = true)
	app.press_test()
	guide._process(0.1)
	check("and leaves with the result", left[0] and not app.map.shields.has(guide.bubble))
	app.queue_free()
	await process_frame


# Lets time fly to its end, and returns what the game says about it.
func outcome(app: Main) -> String:
	app.tools.changed.emit()
	for i in 480: # eight seconds
		if app.lapse:
			app._process(0.0167)
	return (app.get_child(-1) as Label).text if app.lapse == 0 else "still flying"


# After a change, time flies until its effect can be seen.
func lapse() -> void:
	var app: Main = await new_app()
	app.set_process(false)
	app.open("village")
	app.choose_budget(0)
	var core: TrafficCore = app.map.core
	app.tools.changed.emit()
	var start: float = core.time()
	app.tools.working = true
	app._process(0.0167)
	app.tools.working = false
	app.tools.plan = {"problem": "none"}
	app._process(0.0167)
	app.tools.plan = {}
	app.level.show()
	app._process(0.0167)
	app.level.hide()
	check("time does not fly under a drawing finger, a plan or a card", core.time() - start < 1.0 and app.lapse == Main.LAPSE)
	start = core.time()
	app.tools.choose("build")
	app.show_status()
	check("the dial shows what a new road does, pencil in hand or not", app.gauge.visible)
	app.tools.choose("")
	check("nothing changed: no praise and no blame", outcome(app) == "Hardly any difference")
	check("twelve minutes fly by", absf(core.time() - start - 720.0) < 1.0)
	core.plan_road(PackedVector2Array(Levels.find("village").lesson as Array), 1, 12.0)
	core.commit()
	check("a good road is praised", outcome(app).begins_with("Looks good"))
	app.budgets[0] = 1.0
	check("not when it is too expensive", outcome(app) == "Over your budget")
	app.open("estate")
	app.choose_budget(0)
	core.plan_demolition(2)
	core.commit()
	check("nor a road that is missing", outcome(app).contains("Cut off"))
	app.tools.changed.emit()
	app.press_test()
	app.level.hide()
	core.undo()
	app.press_test()
	check("the test ends it", app.lapse == 0)
	app.queue_free()
	await process_frame


# A cheaper win than before is a record, a dearer one is not.
func records() -> void:
	var app: Main = await new_app()
	app.set_process(false)
	Progress.open().erase_section("village") # an earlier test won here and left its roads
	app.open("village")
	app.choose_budget(0)
	Progress.won("village", 1, 200e3)
	var core: TrafficCore = app.map.core
	core.plan_lanes(core.road_at(Vector2(36, 0), 9.0), 2, 0)
	core.commit()
	for told: bool in [true, false]:
		app.press_test()
		app.press_test()
		check("a cheaper win is a new record, once", app.report.won and told == app.level.lines.get_children().any(func(l: Node) -> bool: return l is Label and l.text.begins_with("New record! $30k")))
		app.back_to_work()
	app.press_test()
	app.press_test()
	app.show_difference()
	app.compare._process(0.0167)
	check("before and after run side by side", app.compare.old.core.congestion_now() > core.congestion_now() + 20.0 and is_equal_approx(app.compare.old.core.time(), core.time()) and app.compare.old.world.position == app.map.world.position)
	app.press_test()
	check("and lead back to the result", app.compare == null and app.level.visible and not app.frozen)
	app.level.closed.emit()
	check("and to work", app.test_steps < 0 and app.tools.visible and app.bar.visible and core.can_undo() and app.map.shields.all(is_instance_valid))
	app.press_test()
	app.press_test()
	app.show_difference()
	app.open("morning")
	check("another level ends it", app.compare == null and not app.frozen)
	app.queue_free()
	await process_frame


# Nothing is seen or built beyond the land.
func edges() -> void:
	var app: Main = await new_app()
	app.set_process(false)
	app.open("toofar")
	app.choose_budget(1)
	var map: MapView = app.map
	for zoom: float in [1.6, 4.0]:
		for way: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			map.place(zoom, way * 1e5)
			check("a map that is thrown stops at its edge", map.land.grow(MapView.CLOUDS + 1.0).encloses(Rect2(map.to_map(Vector2.ZERO), map.size / zoom)))
	await slow_route(app)
	app.tools.choose("build")
	app.tools.press(map.land.position - Vector2(90, -100))
	check("nor starts there", map.land.has_point(app.tools.stroke[0]))
	app.tools.press(map.land.end - Vector2(200, 60))
	app.tools.aim(map.land.end + Vector2(900, -60))
	check("no road leads into the white", map.land.has_point(app.tools.plan.line[-1]))
	app.tools.release(map.land.end + Vector2(900, -60))
	check("pause makes room while building", not app.pause_button.visible)
	check("the congestion stays in view, and shows in the roads", app.share.visible and app.share.text.contains("%") and map.show_loads)
	await process_frame
	check("a drawn road leaves the map to see", covered(app) < 0.13)
	app.tools.clear()
	await process_frame
	check("so does the pencil", covered(app) < 0.13)
	app.tools.press(map.land.get_center())
	await process_frame
	check("and a finger that draws", covered(app) < 0.05)
	check("which the hidden buttons do not stop", not map.shields.any(MapView.covers.bind(app.menu_button.get_global_rect().get_center())))
	app.tools.clear()
	app.tools.choose("")
	check("and comes back", app.pause_button.visible and not app.share.visible and not map.show_loads)
	app.queue_free()
	await process_frame


# Houses for sale come down for a road, and come back with undo.
func houses() -> void:
	var app: Main = await new_app()
	app.set_process(false)
	app.open("causeway")
	app.choose_budget(1)
	var core: TrafficCore = app.map.core
	var mesh: Mesh = app.map.scenery.houses.mesh
	var size: int = mesh.surface_get_array_len(0)
	app.tools.choose("build")
	app.tools.stroke = PackedVector2Array([Vector2(-330, -13), Vector2(-240, -13)])
	app.tools.reached = 1.0
	app.tools.propose(app.tools.plan_road())
	check("the price names the houses", app.tools.sold().size() == 1 and app.tools.detail.text.begins_with("1 block of houses must go") and app.tools.plan.cost > 100e3)
	check("and that it leads nowhere", app.tools.detail.text.ends_with("joins no other road yet"))
	app.tools.stroke = PackedVector2Array([Vector2(-330, 0), Vector2(-330, -60)])
	app.tools.propose(app.tools.plan_road())
	check("but not when it does", app.tools.plan.problem == "" and not app.tools.detail.text.contains("joins no"))
	app.tools.stroke = PackedVector2Array([Vector2(-330, -13), Vector2(-240, -13)])
	app.tools.propose(app.tools.plan_road())
	app.tools.agree()
	check("then they are gone", app.map.scenery.houses.mesh.surface_get_array_len(0) < size and core.cost() > 100e3)
	app.tools.step_back(true)
	check("and undo brings them back", app.map.scenery.houses.mesh.surface_get_array_len(0) == size and core.cost() == 0.0)
	app.open("causeway")
	app.choose_budget(1)
	var pieces: int = core.street(0).size()
	app.tools.touch(core.road_line(0)[0].lerp(core.road_line(0)[-1], 0.5))
	var alone: float = app.tools.choices[0].plan.cost
	app.tools.switch_street()
	check("a whole street can be widened", pieces > 1 and app.tools.choices[0].plan.cost > alone)
	app.tools.make(app.tools.choices[0])
	app.tools.touch(core.road_line(0)[0].lerp(core.road_line(0)[-1], 0.5))
	check("the switch stays for the next street", app.tools.whole_street())
	app.tools.clear()
	check("by one tap, and undone by one", core.road_lanes(0) == 2 and core.undo() and core.cost() == 0.0)
	core.plan_lanes(0, 2, 0)
	core.commit()
	app.tools.touch(core.road_line(0)[0].lerp(core.road_line(0)[-1], 0.5))
	check("the rest can follow a piece that is wide already", app.tools.choices.any(func(c: Dictionary) -> bool: return c.text == "2 each way"))
	app.tools.clear()
	core.undo()
	app.open("priority")
	app.choose_budget(1)
	app.tools.whole = true
	app.tools.touch(core.road_line(0)[0].lerp(core.road_line(0)[-1], 0.5))
	check("no choice of a direction that cannot change", app.tools.picked == "road" and not app.tools.choices.any(func(c: Dictionary) -> bool: return c.text == "One-way"))
	app.tools.clear()
	app.open("toofar")
	app.choose_budget(1)
	core.plan_junction(core.junction_at(Vector2(200, -160), 15.0), 2, Vector2.ZERO, false)
	check("a roundabout names them too", app.tools.sold().size() == 1)
	app.open("priority")
	app.choose_budget(1)
	Hint.next(core, "priority")
	var at: Vector2 = Hint.steps[0].way[0]
	core.plan_junction(core.junction_at(at, 15.0), 0, Vector2.ZERO, true)
	core.commit()
	app.tools.touch(at)
	check("another control keeps the sign against left turns", app.tools.picked == "junction" and app.tools.choices.filter(func(c: Dictionary) -> bool: return c.control != 2 and c.text != "Left turns").all(func(c: Dictionary) -> bool: return c.no_left))
	app.open("downtown")
	app.choose_budget(1)
	for road in core.road_count():
		if core.street(road).size() > 4 and not core.road_open(road, 0) and not core.road_open(road, 1):
			app.tools.touch(core.road_line(road)[0].lerp(core.road_line(road)[-1], 0.5))
			break
	check("a switch that was on does not follow into another level", not app.tools.whole)
	app.tools.switch_street()
	app.tools.make(app.tools.choices.filter(func(c: Dictionary) -> bool: return c.text == "One-way")[0])
	check("a whole street becomes one-way in one step", range(core.road_count()).filter(func(r: int) -> bool: return core.road_flow(r) != 0 and core.road_ring(r) == false).size() > 2)
	app.queue_free()
	await process_frame


func town(key: String) -> TrafficCore:
	var core := TrafficCore.new()
	core.load(FileAccess.get_file_as_string("res://scenarios/%s.txt" % key))
	return core


func follow(core: TrafficCore, key: String) -> bool:
	for i in 60:
		if Hint.next(core, key).is_empty():
			return true
		core.commit()
	return false


func wins(core: TrafficCore) -> bool:
	if core.start_test(core.budgets()[0]):
		return false
	while not core.test_over():
		core.run(300)
	return core.test_result().won


# After two lost tests, a hint for every level. Whoever follows them all has nothing left to do.
func hints() -> void:
	var wrong := []
	for level in Levels.ALL:
		var core := town(level.key)
		var land := Rect2(core.road_line(0)[0], Vector2.ZERO)
		for i in core.road_count():
			for p in core.road_line(i):
				land = land.expand(p)
		var said := []
		for i in 60:
			var found := Hint.next(core, level.key)
			if found.is_empty():
				break
			if not Array(found.places).all(land.grow(60).has_point) or not core.commit():
				wrong.append("%s: %s" % [level.key, found])
				break
			said.append(found.text)
		if said.is_empty() or said.size() == 60:
			wrong.append("%s: %d hints" % [level.key, said.size()])
		if level.key in ["harvest", "canal", "wrongway"] and not wins(core): # they name places where roads meet
			wrong.append(level.key + ": the hints do not win")
	check("a place without a name is called by its side of the map", Level.place("n2", Vector2(230, -300)) == "the north east" \
			and Level.place("mill", Vector2(9, 9)) == "mill")
	print("     ", wrong)
	check("every level has hints that can be followed to their end", wrong.is_empty())
	var core := town("priority")
	check("a hint tells all there is to do at a junction", Hint.next(core, "priority").text == "Traffic lights would help here. Forbid left turns here.")
	core.plan_junction(core.junction_at(Hint.steps[0].way[0], 15.0), 1, Vector2.ZERO, false)
	core.commit()
	check("and only what is left to do", Hint.next(core, "priority").text == "Forbid left turns here.")
	core = town("ribbon")
	var hint := Hint.next(core, "ribbon")
	var line := core.road_line(core.road_at(hint.places[0], 1.0))
	check("a hint for a road is at its middle", absf(hint.places[0].distance_to(line[0]) - hint.places[0].distance_to(line[-1])) < 1.0)
	# A player who builds the new road first, one who builds it the wrong way, and one with an idea of their own.
	Hint.plan_new(core, Hint.steps[1].words, Hint.steps[1].stroke)
	core.commit()
	check("hints see that a new road cut others in pieces", follow(core, "ribbon") and wins(core))
	core = town("harvest")
	core.plan_demolition(core.road_at(Vector2(-100, 0), 5.0))
	core.commit()
	check("hints come to an end when a road that they need is gone", follow(core, "harvest"))
	core = town("alleys") # where nothing can be built
	follow(core, "alleys")
	core.plan_demolition(0)
	core.commit()
	check("and ask for the road again", Hint.next(core, "alleys").text == "The town needs the road that was here.")
	core = town("weave")
	core.plan_junction(core.junction_at(Vector2(130, 0), 15.0), 2, Vector2.ZERO, false)
	core.commit()
	check("but not for one that was never there", not Hint.next(core, "weave").get("text", "").contains("that was here"))
	core = town("harvest")
	for i in 20:
		if Hint.next(core, "harvest", Vector2(-318, 0)).is_empty() or not core.commit():
			break
	check("nor does a hint come before the new road that it needs", wins(core))
	# One-way streets that point the wrong way: the hint says that this is the mistake.
	core = town("downtown")
	Hint.next(core, "downtown")
	for road in core.road_count():
		if Hint.goal.road_flow(road):
			core.plan_lanes(road, core.road_lanes(road) * 2, -Hint.goal.road_flow(road))
			core.commit()
	check("a hint names a street that points the wrong way", Hint.next(core, "downtown").text.begins_with("The other way round: let everybody drive "))
	core = town("downtown")
	var streets := 0
	for i in 40:
		var step := Hint.next(core, "downtown", Vector2(150, -80))
		if step.is_empty() or not core.commit():
			break
		streets += int(step.text.contains("Whole street"))
	check("hints from the worst jam outwards, by whole streets, win too", streets > 0 and wins(core))
	core = town("nightshift")
	Hint.next(core, "nightshift")
	var back: PackedVector2Array = Hint.steps[0].stroke.duplicate()
	back.reverse()
	Hint.plan_new(core, Hint.steps[0].words, back)
	core.commit()
	check("hints see that a one-way road leads the wrong way", follow(core, "nightshift") and wins(core))
	core = town("canal")
	core.plan_junction(core.junction_at(Vector2(0, 70), 15.0), 2, Vector2.ZERO, false)
	core.commit()
	check("hints see a roundabout that is in the way", follow(core, "canal") and wins(core))

	var app: Main = await new_app()
	app.open("hospital")
	app.choose_budget(0)
	var offered := []
	for i in 2:
		app.press_test()
		app.press_test()
		offered.append(app.level.buttons.get_children().any(func(b: Button) -> bool: return b.text.contains("hint")))
		if i == 0:
			app.back_to_work()
			await process_frame
	check("the hint is offered after the second lost test", offered == [false, true])
	app.show_hint()
	await process_frame
	check("it is shown on the map", is_instance_valid(app.hint) and not app.level.visible)
	app.tools.changed.emit()
	await process_frame
	check("until the player changes something", not is_instance_valid(app.hint))
	app.queue_free()
	await process_frame


# The end of a chapter, and of the game.
func celebration() -> void:
	Progress.path = "user://test_look_wins.cfg"
	DirAccess.remove_absolute(Progress.path)
	var app := Main.new()
	app.key = "village"
	var chapter: Array = Levels.chapter("village").levels
	check("a chapter knows its levels", chapter.size() > 2 and chapter[0] == "village" and Levels.chapter(Levels.ALL[-1].key).levels[-1] == Levels.ALL[-1].key)
	check("one level is no chapter", app.first_win() == "")
	for key: String in chapter.slice(1):
		Progress.won(key, 1, 1.0)
	check("the last level of a chapter is", app.first_win().begins_with("Chapter complete"))
	for level in Levels.ALL.slice(1):
		Progress.won(level.key, 1, 1.0)
	check("and the very last one ends the game", app.first_win().contains("last jam"))
	app.free()
	DirAccess.remove_absolute(Progress.path)


func levels() -> void:
	var app: Main = await new_app()
	var place := app.map.world.position
	var zoom := app.map.world.scale.x
	var event := InputEventScreenTouch.new()
	event.position = Vector2(900, 300)
	event.pressed = true
	root.push_input(event, true)
	var move := InputEventScreenDrag.new()
	move.position = Vector2(930, 300)
	root.push_input(move, true)
	check("the map keeps its place beside the first card", app.map.world.position == place)
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	await process_frame
	var stop := app.list.road.get_child(0)
	check("back leads to the list, which is drawn in full", app.list.visible and stop.way.size == stop.size and stop.size.x > 100)
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check("and back again to the level", not app.list.visible and not app.paused)
	app.map.fly(5.0, Vector2.ZERO, 0.0)
	app.set_paused(true)
	app.show_list()
	app.close_list()
	check("a pause outlasts the list", app.paused)
	check("the map is beside its card again", is_equal_approx(app.map.world.scale.x, zoom))
	app.map.look()
	check("also in a window of another size", is_equal_approx(app.map.world.scale.x, zoom))
	app.set_paused(false)
	var hidden := []
	for key: String in ["airport", "toofar", "slip", "ferry"]:
		app.open(key)
		app.choose_budget(0)
		app.map.flight.custom_step(9.0)
		var seen := Rect2(app.map.to_map(Vector2.ZERO), app.map.size / app.map.world.scale.x)
		if not Array(app.map.core.fed_up()).any(seen.has_point):
			hidden.append(key)
	print("     ", hidden)
	check("the first look at a level shows its jam", hidden.is_empty())
	app.open("village")
	app.map.weather.fall("snow")
	app.set_paused(true)
	check("paused snow is not drawn", not app.map.weather.visible)
	app.set_paused(false)
	check("and falls again after it", app.map.weather.visible)
	app.choose_budget(1)
	app.map.changed_at = app.map.wind
	app.press_test()
	app.press_test()
	app.back_to_work()
	check("nobody is glad about a lost test", app.map.relief.is_empty())
	app.key = Levels.ALL[-1].key
	app.go_on()
	check("after the last level come all levels", app.list.visible and app.test_steps < 0)
	app.queue_free()
	await process_frame


# The share of the screen that buttons and words take.
func covered(app: Main) -> float:
	var area := 0.0
	var parts: Array[Node] = [app.info, app.tools.answer, app.tools.hint]
	for row: BoxContainer in [app.top, app.bar, app.tools.bar]:
		parts.append_array(row.get_children())
	for part: Control in parts:
		if part.is_visible_in_tree():
			area += part.get_global_rect().get_area()
	return area / app.panel.get_global_rect().get_area()


# Lost only because one route takes too long: the way of its cars is shown, and where they stand.
func slow_route(app: Main) -> void:
	for key: String in ["games", "capital", "riverside", "airport", "harvest", "citadel"]: # one of them does, whatever their balance
		app.open(key)
		app.choose_budget(0)
		for i in 4:
			app.press_test()
			app.press_test()
			if app.too_slow() or app.report.won:
				break
			app.back_to_work()
			if Hint.next(app.map.core, key).is_empty() or not app.map.core.commit():
				break
		if app.too_slow():
			break
	check("a level half solved can lose on a slow route", app.too_slow())
	app.show_jam()
	var way: PackedVector2Array = app.hint.way
	check("the way of those cars is shown", way.size() > 1 and way[0].distance_to(app.report.from_at) < 60.0 and way[-1].distance_to(app.report.to_at) < 60.0)
	check("and the place on it where they wait", app.hint.places.size() == 1 and way.has(app.hint.places[0]))
	app.back_to_work()
