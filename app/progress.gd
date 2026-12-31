extends RefCounted
# What the player has reached, and the roads of every level, kept on the phone.

const Levels := preload("res://levels.gd")

static var path := "user://progress.cfg"
static var file: ConfigFile


static func open() -> ConfigFile:
	if not file:
		file = ConfigFile.new()
		file.load(path) # without a file nothing has been reached yet
	return file


static func stars(key: String) -> int:
	return clampi(int(open().get_value(key, "stars", 0)), 0, 3)


# What the player has done before and need not be told again.
static func knows(what: String) -> bool:
	return bool(open().get_value("player", what, false))


static func learn(what: String) -> void:
	if not knows(what):
		open().set_value("player", what, true)
		save()


# The cost of the cheapest win, or a negative number.
static func best(key: String) -> float:
	return float(open().get_value(key, "cost", -1.0))


static func won(key: String, with_stars: int, cost: float) -> void:
	open().set_value(key, "stars", maxi(stars(key), with_stars))
	open().set_value(key, "cost", cost if best(key) < 0.0 else minf(best(key), cost))
	save()


# The design a player left, as text for the core.
static func roads(key: String) -> String:
	return str(open().get_value(key, "roads", ""))


static func keep_roads(key: String, design: String) -> void:
	open().set_value(key, "roads", design)
	save()


# Never leaves half a file behind, also when the phone stops the app here.
static func save() -> void:
	if file.save(path + ".new") == OK:
		DirAccess.rename_absolute(path + ".new", path)


static func total() -> int:
	return Levels.ALL.reduce(func(sum: int, level: Dictionary) -> int: return sum + stars(level.key), 0)


# A few unsolved levels are always open, so that nobody gets stuck on one.
static func is_open(key: String) -> bool:
	var ahead := Levels.AHEAD
	for level in Levels.ALL:
		if level.key == key:
			return ahead > 0 or stars(key) > 0 or roads(key) != "" # an update may have moved it further back
		if stars(level.key) == 0:
			ahead -= 1
	return true # free play


# The first unsolved level, or the last one.
static func next() -> String:
	for level in Levels.ALL:
		if stars(level.key) == 0:
			return level.key
	return Levels.ALL[-1].key
