extends Control
# Points at a place on the map where a change would help, after a player has lost a few tests. What it knows comes from
# the cheapest stored design that wins (core/scenarios/solutions), which build.mjs copies to scenarios/hints.

const UI := preload("res://ui.gd")
const Effects := preload("res://effects.gd")
const MapView := preload("res://map_view.gd")
const WAYS := {"north": Vector2.UP, "south": Vector2.DOWN, "east": Vector2.RIGHT, "west": Vector2.LEFT}

static var known := "" # the level of these two
static var goal: TrafficCore # its town with the whole design built
static var start: TrafficCore
static var steps: Array[Dictionary] = [] # the lines of the design, each with the way of its road, or its junction

var map: MapView
var places := PackedVector2Array() # on the map
var way: PackedVector2Array # of a new road
var age := 0.0
var seen: Transform2D # where the map was
var bubble := UI.panel(12)


# The first change of the design that the player has not made and could make now: {"text", "places"}, or nothing.
# With several, the one nearest to a place, such as the worst jam.
static func next(core: TrafficCore, level: String, near := Vector2.INF) -> Dictionary:
	if level != known:
		build_goal(level)
	var best := {}
	var nearest := INF
	for step in steps:
		var found := change(core, step)
		if found and not near.is_finite():
			return found
		if found and near.distance_to((found.places[0] + found.places[-1]) / 2.0) < nearest:
			nearest = near.distance_to((found.places[0] + found.places[-1]) / 2.0)
			best = step
		if found and step.words[0] == "build": # later lines mean the roads as it cuts them
			break
	return change(core, best) if best else missing(core) # again, because the core keeps the last plan


static func change(core: TrafficCore, step: Dictionary) -> Dictionary:
	var kind: String = step.words[0]
	return junction(core, step.way[0]) if kind == "junction" else new_road(core, step) if kind == "build" \
			else no_road(core, step.way) if kind == "demolish" else lanes(core, step.way, 4.0)


# A road that the design leaves alone, but the player took away.
static func missing(core: TrafficCore) -> Dictionary:
	for road in goal.road_count():
		var way := goal.road_line(road)
		var long := Effects.length(way)
		if [0.3, 0.5, 0.7].any(func(t: float) -> bool: return road_along(core, way, long * t, 8.0) >= 0) or road_along(start, way, long / 2.0, 1.0) < 0 or goal.road_ring(road) or long < 40.0:
			continue
		var flow := goal.road_flow(road)
		if flow < 0:
			way.reverse()
		var hint := {"text": "The town needs a road here.", "places": PackedVector2Array([way[0], way[-1]]), "way": way}
		if (core.tools() and not "build" in core.tools()) or core.plan_road(way, goal.road_lanes(road), 12.0, absi(flow), 0).get("problem", "?") != "":
			hint.text = "The town needs the road that was here."
		return hint
	return {}


# Lines as in core/tools/design.hpp. A line may name a place where roads meet, so only building the design in its own
# order tells which road it means.
static func build_goal(level: String) -> void:
	known = level
	steps.clear()
	start = TrafficCore.new()
	start.load(FileAccess.get_file_as_string("res://scenarios/%s.txt" % level))
	goal = TrafficCore.new()
	goal.load(FileAccess.get_file_as_string("res://scenarios/%s.txt" % level))
	for text in FileAccess.get_file_as_string("res://scenarios/hints/%s.txt" % level).split("\n"):
		var w := text.strip_edges().split(" ", false)
		if w.size() < 3 or w[0] == "#":
			continue
		var at := Vector2(w[1].to_float(), w[2].to_float())
		var way := PackedVector2Array()
		var stroke := PackedVector2Array() # of a new road, which gets a smoother line
		if w[0] == "build":
			for i in range(3 if w[3].is_valid_float() else 4, w.size() - 1, 2):
				stroke.append(Vector2(w[i].to_float(), w[i + 1].to_float()))
			way = plan_new(goal, w, stroke).line
		elif w[0] == "junction":
			var node := goal.junction_at(at, 50.0)
			way = [goal.junction_place(node)]
			var k := w.find("longer")
			goal.plan_junction(node, {"lights": 1, "roundabout": 2}.get(w[3], 0),
					Vector2(w[k + 1].to_float(), w[k + 2].to_float()) if k > 0 else Vector2.ZERO, "no-left" in w)
		else:
			var road := goal.road_at(at, 15.0)
			way = goal.road_line(road)
			if w[0] == "demolish":
				goal.plan_demolition(road)
			else:
				goal.plan_lanes(road, w[4].to_int(), 0 if w[3] == "two-way" else 1 if (way[-1] - way[0]).dot(WAYS[w[5]]) >= 0.0 else -1)
		steps.append({"words": w, "way": way, "stroke": stroke})
		goal.commit()


# The same hint without the drawing: where, but not how.
static func first(hint: Dictionary) -> Dictionary:
	return hint if not hint.has("way") or hint.text.begins_with("The town") else {"text": "A new road between these two places would help.", "places": hint.places}


static func plan_new(core: TrafficCore, w: PackedStringArray, stroke: PackedVector2Array) -> Dictionary:
	return core.plan_road(stroke, w[2].to_int(), 12.0, 1 if w[1] == "one-way" else 0, {"bridge": 1, "tunnel": -1}.get(w[3], 0))


static func new_road(core: TrafficCore, step: Dictionary) -> Dictionary:
	var w: PackedStringArray = step.words
	var way: PackedVector2Array = step.way
	var long := Effects.length(way)
	if [0.2, 0.35, 0.5, 0.65, 0.8].all(func(t: float) -> bool: return core.road_at(Effects.along(way, long * t), 15.0) >= 0):
		return lanes(core, way, 15.0)
	if plan_new(core, w, step.stroke).get("problem", "?") != "":
		return {}
	var kind := w[3] if w[3] in ["bridge", "tunnel"] else "road"
	var wide := "%s lane%s" % [w[2], "" if w[2] == "1" else "s"]
	return {"text": "A new one-way %s with %s, leading %s, would help here." % [kind, wide, compass(way[-1] - way[0])] if w[1] == "one-way"
			else "A new %s with %s each way would help here." % [kind, wide], "places": PackedVector2Array([way[0], way[-1]]), "way": way}


static func no_road(core: TrafficCore, way: PackedVector2Array) -> Dictionary:
	var middle := Effects.length(way) / 2.0
	var road := road_along(core, way, middle, 4.0)
	if road < 0 or road_along(goal, way, middle, 4.0) >= 0 or core.plan_demolition(road).get("problem", "?") != "":
		return {}
	return {"text": "The town may be better off without this road.", "places": middle_of(core, road)}


# The first piece along the way that is not as in the goal. New roads may have cut the road in pieces.
static func lanes(core: TrafficCore, way: PackedVector2Array, reach: float) -> Dictionary:
	var long := Effects.length(way)
	var ends := minf(12.0, long / 3.0) # where other roads join, almost in line with this one
	for along in range(int(ends), int(long - ends) + 1, 6):
		var road := road_along(core, way, along, reach)
		var other := road_along(goal, way, along, reach)
		if road < 0 or other < 0:
			continue
		var at := Effects.along(way, along)
		var leads := heading(goal, other, at) * (goal.road_flow(other) if goal.road_flow(other) else 1)
		var flow := 0 if goal.road_flow(other) == 0 else 1 if leads.dot(heading(core, road, at)) > 0.0 else -1
		var has := core.road_lanes(road)
		var wanted := goal.road_lanes(other)
		if core.road_flow(road) == flow and has == wanted:
			continue
		var text := "This road could be wider." if wanted > has else "This road needs fewer lanes."
		if core.road_flow(road) != flow:
			text = "Let everybody drive %s here." % compass(leads) if flow else "Open this road to both directions."
			if wanted != (has * 2 if core.road_flow(road) == 0 else maxi(floori(has / 2.0), 1) if flow == 0 else has): # what it gets anyway
				text += " Give it %d lane%s." % [wanted, "" if wanted == 1 else "s"]
		var against := "The other way round: l" if flow and core.road_flow(road) == -flow else "L"
		text = text.replace("Let ", against + "et ")
		if street_too(core, road, wanted, flow, leads):
			return {"text": (against + "et everybody drive %s on this street." % compass(leads) if flow else "This street could be wider.") + " \"Whole street\" does it in one go.", "places": middle_of(core, road)}
		if core.plan_lanes(road, wanted, flow).get("problem", "?") == "":
			return {"text": text, "places": middle_of(core, road)}
	return {}


# Whether the design does the same with all of the street. If so, that is planned.
static func street_too(core: TrafficCore, road: int, wanted: int, flow: int, leads: Vector2) -> bool:
	var pieces := core.street(road)
	if core.road_flow(road) != 0 or pieces.size() < 2 or wanted != core.road_lanes(road) * 2:
		return false
	var changed := 0
	for piece in pieces:
		if flow and (core.road_open(piece, 0) or core.road_open(piece, 1)): # it stays as it is
			continue
		var line := core.road_line(piece)
		var at := Effects.along(line, Effects.length(line) / 2.0)
		var other := goal.road_at(at, 4.0)
		if other < 0 or goal.road_lanes(other) != (core.road_lanes(piece) * 2 if flow else wanted) or (goal.road_flow(other) != 0) != (flow != 0):
			return false
		if flow and (heading(goal, other, at) * goal.road_flow(other)).dot(leads) < 0.5:
			return false
		changed += 1
	return changed > 1 and core.plan_street(road, wanted, flow).get("problem", "?") == ""


# The road that follows the way at this distance along it, not one that crosses it, or -1.
static func road_along(core: TrafficCore, way: PackedVector2Array, along: float, reach: float) -> int:
	var at := Effects.along(way, along)
	var road := core.road_at(at, reach)
	var ahead := (Effects.along(way, along + 3.0) - Effects.along(way, along - 3.0)).normalized()
	return road if road >= 0 and absf(heading(core, road, at).dot(ahead)) > 0.7 else -1


static func heading(core: TrafficCore, road: int, at: Vector2) -> Vector2:
	var line := core.road_line(road)
	var nearest := INF
	var found := Vector2.ZERO
	for i in range(1, line.size()):
		var away := Geometry2D.get_closest_point_to_segment(at, line[i - 1], line[i]).distance_to(at)
		if away < nearest:
			nearest = away
			found = line[i - 1].direction_to(line[i])
	return found


static func middle_of(core: TrafficCore, road: int) -> PackedVector2Array:
	var line := core.road_line(road)
	return [Effects.along(line, Effects.length(line) / 2.0)]


static func compass(way: Vector2) -> String:
	return WAYS.keys().reduce(func(a: String, b: String) -> String: return a if way.dot(WAYS[a]) >= way.dot(WAYS[b]) else b)


static func junction(core: TrafficCore, at: Vector2) -> Dictionary:
	var node := junction_near(core, at)
	var other := junction_near(goal, at)
	if node < 0 or other < 0:
		return {}
	var control := goal.junction_control(other)
	var was := core.junction_control(node)
	var favoured := goal.junction_favoured(other)
	var had := core.junction_favoured(node)
	var same_way := had.is_zero_approx() if favoured.is_zero_approx() else absf(had.normalized().dot(favoured.normalized())) > 0.8
	var no_left := goal.junction_no_left(other)
	if (was == control and same_way and core.junction_no_left(node) == no_left) \
			or core.plan_junction(node, control, favoured, no_left).get("problem", "?") != "":
		return {}
	var parts := PackedStringArray()
	if was != control:
		parts.append(["Take the lights away." if was == 1 else "Take the roundabout away.", "Traffic lights would help here.", "There is room for a roundabout here."][control])
	if not same_way:
		parts.append("Treat all roads the same here." if favoured.is_zero_approx() else "Give one road a longer green." if control == 1 else "Let one road go first.")
	if no_left != core.junction_no_left(node):
		parts.append("Forbid left turns here." if no_left else "Allow left turns here.")
	return {"text": " ".join(parts), "places": PackedVector2Array([core.junction_place(node)])}


static func junction_near(core: TrafficCore, at: Vector2) -> int:
	var node := core.junction_at(at, 15.0)
	if node < 0: # the ring of a roundabout is further out
		node = core.junction_at(at, 50.0)
		if node >= 0 and core.junction_control(node) != 2:
			node = -1
	return node


func _init(on: MapView, what: Dictionary) -> void:
	map = on
	places = what.places
	way = what.get("way", way)
	mouse_filter = MOUSE_FILTER_IGNORE
	bubble.mouse_filter = MOUSE_FILTER_IGNORE
	bubble.add_child(UI.label(what.text, 24))
	add_child(bubble)


func _process(delta: float) -> void:
	if map.still and seen == map.world.transform: # nothing moves in a paused game
		return
	seen = map.world.transform
	age += delta
	var top := screen(places[0])
	for p in places:
		top = Vector2(minf(top.x, screen(p).x), minf(top.y, screen(p).y))
	var low := Vector2(12, 160)
	bubble.position = (top + Vector2(30, -120)).clamp(low, (size - bubble.size - Vector2(12, 118)).max(low))
	queue_redraw()


func screen(at: Vector2) -> Vector2:
	return map.to_screen(at) + map.global_position - global_position


func _draw() -> void:
	if way:
		var line := PackedVector2Array()
		for p in way:
			line.append(screen(p))
		draw_polyline(line, Color(UI.YELLOW, 0.75), 7.0, true)
	for p in places:
		for k in 2:
			var beat := fmod(age / 1.3 + k * 0.5, 1.0)
			draw_arc(screen(p), 18.0 + beat * 40.0, 0.0, TAU, 40, Color(UI.YELLOW, 1.0 - beat), 7.0, true)
		draw_circle(screen(p), 13.0, UI.INK, true, -1.0, true)
		draw_circle(screen(p), 9.0, UI.YELLOW, true, -1.0, true)
