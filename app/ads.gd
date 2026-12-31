extends Node
# The game's placement rules. The provider owns loading and the native full-screen view.

signal rewarded_finished(earned: bool)
signal interstitial_finished

const AdMobTest := preload("res://admob_test.gd")
const REWARDED := &"rewarded"
const INTERSTITIAL := &"interstitial"
const WINS_BETWEEN_ADS := 4
const COOLDOWN_MS := 180_000

var provider: Node
var showing := &""
var first_wins := 0
var last_interstitial_ms := -COOLDOWN_MS
var interstitial_shown := false
var was_muted := false


func _ready() -> void:
	if OS.has_feature("admob_test") and OS.has_feature("android") and AdMobTest.available():
		use_provider(AdMobTest.new())


func use_provider(value: Node) -> void:
	assert(provider == null)
	provider = value
	provider.connect("shown", ad_shown)
	provider.connect("finished", ad_finished)
	add_child(provider)


func is_showing() -> bool:
	return showing != &""


func can_reward() -> bool:
	return is_ready(REWARDED)


func can_interstitial() -> bool:
	return first_wins >= WINS_BETWEEN_ADS and Time.get_ticks_msec() - last_interstitial_ms >= COOLDOWN_MS and is_ready(INTERSTITIAL)


func is_ready(slot: StringName) -> bool:
	return is_instance_valid(provider) and not is_showing() and bool(provider.call("has_ad", slot))


func show_rewarded() -> bool:
	return can_reward() and show_ad(REWARDED)


func show_interstitial() -> bool:
	return can_interstitial() and show_ad(INTERSTITIAL)


func show_ad(slot: StringName) -> bool:
	showing = slot
	interstitial_shown = false
	was_muted = AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, true)
	if provider.call("show_ad", slot):
		return true
	AudioServer.set_bus_mute(0, was_muted)
	showing = &""
	return false


func ad_shown(slot: StringName) -> void:
	if showing == INTERSTITIAL and slot == INTERSTITIAL and not interstitial_shown:
		interstitial_shown = true
		first_wins = 0
		last_interstitial_ms = Time.get_ticks_msec()


func ad_finished(slot: StringName, earned: bool) -> void:
	if showing != slot:
		return
	showing = &""
	AudioServer.set_bus_mute(0, was_muted)
	if slot == REWARDED:
		rewarded_finished.emit(earned)
	elif slot == INTERSTITIAL:
		interstitial_finished.emit()


func _exit_tree() -> void:
	if is_showing():
		AudioServer.set_bus_mute(0, was_muted)
