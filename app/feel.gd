extends Node
# Sound, music and vibration. One of these is in the scene; everything else calls the static functions.
# The music has three layers that always run together. How busy the roads are decides which are heard.

const SETTINGS := "user://settings.cfg"
const SOUNDS: Dictionary[String, AudioStream] = {
	"click": preload("res://sounds/click.wav"), "tick": preload("res://sounds/tick.wav"),
	"build": preload("res://sounds/build.wav"), "demolish": preload("res://sounds/demolish.wav"),
	"undo": preload("res://sounds/undo.wav"), "horn": preload("res://sounds/horn.wav"),
	"win": preload("res://sounds/win.wav"), "lose": preload("res://sounds/lose.wav"),
	"drum": preload("res://sounds/drum.wav"),
	"relief": preload("res://sounds/relief.wav"),
	"star": preload("res://sounds/star.wav"),
	"bird1": preload("res://sounds/bird1.wav"), "bird2": preload("res://sounds/bird2.wav")}
const LAYERS: Array[String] = ["calm", "busy", "rush"]
const SILENT := -60.0

static var on := true
static var music_on := true
static var me: Node

var player := AudioStreamPlayer.new()
var band := AudioStreamPlayer.new()
var hum := AudioStreamPlayer.new()
var tune := ""
var loud := PackedFloat32Array([0, 0, 0]) # of the layers, 0 to 1
var wanted := PackedFloat32Array([1, 0, 0])
var traffic := 0.0 # how much is heard, 0 to 1
var traffic_wanted := 0.0
var next_bird := 4.0


func _init() -> void:
	me = self
	var file := ConfigFile.new()
	if file.load(SETTINGS) == OK:
		on = file.get_value("sound", "on", true)
		music_on = file.get_value("sound", "music", true)
	var many := AudioStreamPolyphonic.new()
	many.polyphony = 8
	player.stream = many
	hum.stream = looped(load("res://sounds/hum.ogg"))
	hum.volume_db = SILENT
	band.volume_db = -9.0
	for part: AudioStreamPlayer in [player, band, hum]:
		add_child(part)


func _ready() -> void:
	player.play()
	hum.play()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and me == self:
		me = null
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_RESUMED:
		band.stream_paused = what == NOTIFICATION_APPLICATION_PAUSED
		hum.stream_paused = band.stream_paused


static func looped(stream: AudioStreamOggVorbis) -> AudioStreamOggVorbis:
	stream.loop = true
	return stream


func _process(delta: float) -> void:
	traffic = move_toward(traffic, traffic_wanted if on else 0.0, delta * 0.5)
	hum.volume_db = maxf(linear_to_db(traffic) - 16.0, SILENT)
	if band.playing:
		var together := band.stream as AudioStreamSynchronized
		for i in LAYERS.size():
			loud[i] = move_toward(loud[i], wanted[i] if music_on else 0.0, delta * 0.4)
			together.set_sync_stream_volume(i, maxf(linear_to_db(loud[i]), SILENT))
	next_bird -= delta
	if next_bird < 0.0:
		next_bird = randf_range(5.0, 16.0)
		if traffic_wanted > 0.0 and traffic_wanted < 0.6:
			play("bird%d" % randi_range(1, 2), -20.0, randf_range(0.9, 1.15))


static func play(sound: String, louder := 0.0, pitch := 1.0) -> void:
	if on and me and me.player.playing:
		(me.player.get_stream_playback() as AudioStreamPlaybackPolyphonic).play_stream(SOUNDS[sound], 0, louder, pitch)


static func buzz(ms: int, strength := 0.5) -> void:
	if on:
		Input.vibrate_handheld(ms, strength)


# Plays a tune: "morning" or "harbour".
static func music(name: String) -> void:
	if not me or me.tune == name:
		return
	me.tune = name
	var together := AudioStreamSynchronized.new()
	together.stream_count = LAYERS.size()
	for i in LAYERS.size():
		together.set_sync_stream(i, looped(load("res://sounds/%s_%s.ogg" % [name, LAYERS[i]])))
		together.set_sync_stream_volume(i, SILENT)
	me.loud.fill(0.0)
	me.band.stream = together
	me.band.play()


# What can be heard. busy: 0 to 1, how much is going on for the drums and the tune; rush: the rush-hour test runs;
# cars: 0 to 1, the noise of traffic.
static func mood(busy: float, rush := false, cars := 0.0) -> void:
	if me:
		me.wanted = PackedFloat32Array([1.0, clampf(busy, 0.0, 1.0), 1.0 if rush else 0.0])
		me.traffic_wanted = clampf(cars, 0.0, 1.0)


static func switch(what: String) -> void:
	if what == "sound":
		on = not on
	else:
		music_on = not music_on
	var file := ConfigFile.new()
	file.set_value("sound", "on", on)
	file.set_value("sound", "music", music_on)
	file.save(SETTINGS)
