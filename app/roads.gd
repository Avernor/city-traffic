extends RefCounted
# Straight roads between points, for the drawing trial only. The real editing rules belong in the core.

var points: Array[Vector2] = []
var roads: Array[Vector2i] = []
var history: Array[Array] = []


# The place a finger at `at` refers to: a road end first, then the nearest place on a road, else the finger itself.
# `kind` is "end", "road" or "free".
func snap(at: Vector2, radius: float) -> Dictionary:
	var best := {"position": at, "kind": "free", "index": -1}
	var distance := radius
	for i in points.size():
		if points[i].distance_to(at) <= distance:
			distance = points[i].distance_to(at)
			best = {"position": points[i], "kind": "end", "index": i}
	if best.kind == "end":
		return best
	for i in roads.size():
		var near := Geometry2D.get_closest_point_to_segment(at, points[roads[i].x], points[roads[i].y])
		if near.distance_to(at) <= distance:
			distance = near.distance_to(at)
			best = {"position": near, "kind": "road", "index": i}
	return best


# Adds a road between two snapped places. Returns false, and changes nothing, when that is not possible.
func add(from: Vector2, to: Vector2, shortest: float) -> bool:
	if from.distance_to(to) < shortest:
		return false
	var before := [points.duplicate(), roads.duplicate()]
	var a := _point_at(from)
	var b := _point_at(to)
	if roads.has(Vector2i(a, b)) or roads.has(Vector2i(b, a)):
		points = before[0]
		roads = before[1]
		return false
	roads.append(Vector2i(a, b))
	history.append(before)
	return true


func undo() -> void:
	if history:
		var before: Array = history.pop_back()
		points = before[0]
		roads = before[1]


func connected(a: int, b: int) -> bool:
	var reached := {a: true}
	var grew := true
	while grew:
		grew = false
		for road in roads:
			if reached.has(road.x) != reached.has(road.y):
				reached[road.x] = true
				reached[road.y] = true
				grew = true
	return reached.has(b)


# The index of the point at a place, splitting the road there if the place is part-way along one.
func _point_at(place: Vector2) -> int:
	var found := snap(place, 0.01)
	if found.kind == "end":
		return found.index
	points.append(found.position)
	var new := points.size() - 1
	if found.kind == "road":
		var old := roads[found.index]
		roads[found.index] = Vector2i(old.x, new)
		roads.append(Vector2i(new, old.y))
	return new
