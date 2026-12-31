extends Node
# Android playtest bridge. The Poing add-on is staged only for the AdMob test export.

signal shown(slot: StringName)
signal finished(slot: StringName, earned: bool)

const API := "res://addons/admob/gdscript/src/api/"
const REWARDED := &"rewarded"
const INTERSTITIAL := &"interstitial"
const UNIT_IDS := {
	REWARDED: "ca-app-pub-3940256099942544/5224354917",
	INTERSTITIAL: "ca-app-pub-3940256099942544/1033173712",
}
const RETRY_SECONDS := 30.0

var ready_ads: Dictionary[StringName, RefCounted] = {}
var current: RefCounted
var attempt := 0
var earned := false


static func available() -> bool:
	return ResourceLoader.exists(API + "MobileAds.gd") and Engine.has_singleton("PoingGodotAdMob") and Engine.has_singleton("PoingGodotAdMobRewardedAd") and Engine.has_singleton("PoingGodotAdMobInterstitialAd")


func _ready() -> void:
	var listener: RefCounted = load(API + "listeners/OnInitializationCompleteListener.gd").new()
	listener.on_initialization_complete = func(_status: Variant) -> void:
		load_ad(REWARDED)
		load_ad(INTERSTITIAL)
	load(API + "MobileAds.gd").initialize(listener)


func load_ad(slot: StringName) -> void:
	var type_name := "RewardedAd" if slot == REWARDED else "InterstitialAd"
	var loader: RefCounted = load(API + type_name + "Loader.gd").new()
	var callback: RefCounted = load(API + "listeners/" + type_name + "LoadCallback.gd").new()
	callback.on_ad_loaded = func(ad: RefCounted) -> void:
		ready_ads[slot] = ad
	callback.on_ad_failed_to_load = func(_error: Variant) -> void:
		if is_inside_tree():
			get_tree().create_timer(RETRY_SECONDS).timeout.connect(load_ad.bind(slot))
	loader.load(UNIT_IDS[slot], load(API + "core/AdRequest.gd").new(), callback)


func has_ad(slot: StringName) -> bool:
	return ready_ads.has(slot) and not is_instance_valid(current)


func show_ad(slot: StringName) -> bool:
	if not has_ad(slot):
		return false
	current = ready_ads[slot]
	ready_ads.erase(slot)
	attempt += 1
	var id := attempt
	earned = false
	var callback: RefCounted = load(API + "listeners/FullScreenContentCallback.gd").new()
	callback.on_ad_showed_full_screen_content = func() -> void:
		if id == attempt and is_instance_valid(current):
			shown.emit(slot)
	callback.on_ad_failed_to_show_full_screen_content = func(_error: Variant) -> void:
		finish(slot, id, false)
	callback.on_ad_dismissed_full_screen_content = func() -> void:
		finish(slot, id, earned)
	current.full_screen_content_callback = callback
	if slot == REWARDED:
		var reward_listener: RefCounted = load(API + "listeners/OnUserEarnedRewardListener.gd").new()
		reward_listener.on_user_earned_reward = func(_reward: Variant) -> void:
			if id == attempt and is_instance_valid(current):
				earned = true
		current.show(reward_listener)
	else:
		current.show()
	return true


func finish(slot: StringName, id: int, reward_earned: bool) -> void:
	if id != attempt or not is_instance_valid(current):
		return
	current.destroy()
	current = null
	finished.emit(slot, reward_earned)
	load_ad(slot)


func _exit_tree() -> void:
	if is_instance_valid(current):
		current.destroy()
	for ad in ready_ads.values():
		ad.destroy()
