extends ColorRect
# Hides the change from one place to another behind clouds.

const Scenery := preload("res://scenery.gd")
const SECONDS := 0.42


# Clouds close over `on`, then `change` is called, then they open.
static func over(on: Control, change: Callable, noise: Texture2D) -> void:
	if on.has_node("Clouds"): # it has begun already
		return
	var clouds := new()
	clouds.name = "Clouds"
	clouds.material = Scenery.material(preload("res://clouds.gdshader"))
	var look := clouds.material as ShaderMaterial
	look.set_shader_parameter("noise", noise)
	look.set_shader_parameter("room", on.size)
	clouds.z_index = 4 # also over the list of levels
	on.add_child(clouds)
	clouds.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var close := func(t: float) -> void: look.set_shader_parameter("closed", t)
	var tween := clouds.create_tween()
	tween.tween_method(close, 0.0, 1.0, SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_interval(0.05) # so that the closed clouds are on the screen while the change takes its time
	tween.tween_callback(change)
	tween.tween_interval(0.08)
	tween.tween_method(close, 1.0, 0.0, SECONDS * 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(clouds.queue_free)
