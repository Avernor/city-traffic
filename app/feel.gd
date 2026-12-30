extends Node
# Sound and vibration. One of these is in the scene; everything else calls the static functions.

const SETTINGS := "user://settings.cfg"
const SOUNDS: Dictionary[String, AudioStream] = {
	"click": preload("res://sounds/click.wav"), "tick": preload("res://sounds/tick.wav"),
	"build": preload("res://sounds/build.wav"), "demolish": preload("res://sounds/demolish.wav"),
	"undo": preload("res://sounds/undo.wav"), "horn": preload("res://sounds/horn.wav"),
	"win": preload("res://sounds/win.wav"), "lose": preload("res://sounds/lose.wav")}

static var on := true
static var player: AudioStreamPlayer


func _ready() -> void:
	player = AudioStreamPlayer.new()
	var many := AudioStreamPolyphonic.new()
	many.polyphony = 8
	player.stream = many
	add_child(player)
	player.play()
	var file := ConfigFile.new()
	if file.load(SETTINGS) == OK:
		on = file.get_value("sound", "on", true)


func _exit_tree() -> void:
	player = null


static func play(sound: String, louder := 0.0, pitch := 1.0) -> void:
	if on and player and player.playing:
		(player.get_stream_playback() as AudioStreamPlaybackPolyphonic).play_stream(SOUNDS[sound], 0, louder, pitch)


static func buzz(ms: int, strength := 0.5) -> void:
	if on:
		Input.vibrate_handheld(ms, strength)


static func switch() -> void:
	on = not on
	var file := ConfigFile.new()
	file.set_value("sound", "on", on)
	file.save(SETTINGS)
