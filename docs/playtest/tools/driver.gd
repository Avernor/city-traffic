extends SceneTree
# Plays the real app by touch. Reads commands from $PLAY/cmd, writes $PLAY/out and pictures. The game stands still between commands.
var dir := OS.get_environment("PLAY")
var t := 0.0
func _initialize() -> void:
	change_scene_to_file("res://main.tscn"); loop()
func frames(n: int) -> void:
	for i in n: await process_frame
func wait(s: float) -> void:
	RenderingServer.render_loop_enabled = false
	await frames(ceili(s * 60.0)); t += s
func touch(at: Vector2, on: bool, i := 0) -> void:
	var e := InputEventScreenTouch.new(); e.position = at; e.pressed = on; e.index = i; Input.parse_input_event(e)
func move(from: Vector2, at: Vector2, i := 0) -> void:
	var e := InputEventScreenDrag.new(); e.position = at; e.relative = at - from; e.index = i; Input.parse_input_event(e)
func tap(at: Vector2) -> void:
	touch(at, true); await wait(0.07); touch(at, false); await wait(0.25)
func drag(p: Array) -> void:
	touch(p[0], true); await wait(0.05)
	for k in p.size() - 1:
		for j in 12:
			move(p[k].lerp(p[k+1], j/12.0), p[k].lerp(p[k+1], (j+1)/12.0)); await wait(0.03)
	await wait(0.1); touch(p[-1], false); await wait(0.3)
func texts(n: Node, out: Array) -> void:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree(): return
	if (n is Label or n is Button) and n.text.strip_edges():
		var c: Vector2 = n.get_global_rect().get_center()
		out.append("%s[%d,%d]%s %s" % ["B" if n is Button else "L", c.x, c.y, " off" if n is Button and n.disabled else "", n.text.strip_edges().replace("\n", " / ")])
	for c in n.get_children(true): texts(c, out)
func button(n: Node, name: String) -> Button:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree(): return null
	if n is Button and n.text.strip_edges().to_lower().begins_with(name.to_lower()): return n
	var kids := n.get_children(true); kids.reverse()
	for c in kids:
		var b := button(c, name)
		if b: return b
	return null
func pts(a: PackedStringArray, m: bool) -> Array:
	var out := []
	for i in range(0, a.size() - 1, 2):
		var p := Vector2(float(a[i]), float(a[i+1])); out.append(current_scene.map.to_screen(p) if m else p)
	return out
func say(s: String) -> void:
	var f := FileAccess.open(dir + "/out", FileAccess.READ_WRITE); f.seek_end(); f.store_line(s); f.close()
func loop() -> void:
	await frames(3); await wait(1.0)
	while true:
		while not FileAccess.file_exists(dir + "/cmd"): OS.delay_msec(15)
		var lines := FileAccess.get_file_as_string(dir + "/cmd").split("\n", false); DirAccess.remove_absolute(dir + "/cmd")
		for line in lines:
			var a := line.split(" ", false); var c := a[0]; a.remove_at(0); var rest := " ".join(a); var app = current_scene
			match c:
				"tap": await tap(pts(a, false)[0])
				"mtap": await tap(pts(a, true)[0])
				"drag": await drag(pts(a, false))
				"mdrag": await drag(pts(a, true))
				"pinch": # x y factor
					var m := Vector2(float(a[0]), float(a[1])); var r := 80.0; var f := float(a[2])
					var u := Vector2(r, 0); touch(m-u, true, 0); touch(m+u, true, 1); await wait(0.05)
					for j in 15:
						var v := u * lerpf(1.0, f, (j+1)/15.0); move(m, m-v, 0); move(m, m+v, 1); await wait(0.02)
					touch(m-u*f, false, 0); touch(m+u*f, false, 1); await wait(0.2)
				"press":
					var b: Button = app.tools.yes if rest == "@yes" else button(root, rest)
					if b and not b.is_visible_in_tree(): b = null
					if b == null: say("NO BUTTON " + rest)
					elif b.disabled: say("DISABLED " + rest)
					else: await tap(b.get_global_rect().get_center())
				"wait": await wait(float(rest))
				"test": # watch the rush-hour test to its end
					var t0 := t
					while app.test_steps >= 0 and not app.level.visible and t - t0 < 60: await wait(0.1)
					say("test shown for %.1f s" % (t - t0)); await wait(3.0)
				"settle":
					var t0 := t
					while app.lapse > 0 and t - t0 < 30: await wait(0.05)
					say("fly-by %.1f s, live %.0f goal %.0f" % [t - t0, app.map.core.congestion_now() if app.budgets else 0, app.map.core.target()]); await wait(0.3)
				"way": # the first or second one-way choice
					var w = []
					for b in app.tools.options.get_children(): if b.text.strip_edges().begins_with("One-way"): w.append(b)
					if w.size() < 2 or not w[0].is_visible_in_tree(): say("NO OPTION way")
					else: await tap(w[int(rest) - 1].get_global_rect().get_center())
				"option": # nth choice, or the first whose text starts so
					var o = app.tools.options; var b: Button = null
					for k in o.get_child_count():
						if str(k) == rest or o.get_child(k).text.strip_edges().to_lower().begins_with(rest.to_lower()): b = o.get_child(k); break
					if b == null or not b.is_visible_in_tree(): say("NO OPTION " + rest)
					else: await tap(b.get_global_rect().get_center())
				"tool": if app.tools.tool != rest: await tap(app.tools.build_button.get_global_rect().get_center())
				"notool": if app.tools.tool: await tap(app.tools.build_button.get_global_rect().get_center())
				"see": # x y zoom
					app.map.fly(maxf(float(a[2]), app.map.farthest), Vector2(float(a[0]), float(a[1])), 0.4); await wait(0.6)
				"plan":
					var o := []
					for b in app.tools.options.get_children(): o.append(b.text.strip_edges())
					say("plan: %s %s %s %s [%s]" % [app.tools.message.text if app.tools.answer.visible else "-", app.tools.detail.text, "Build it" if app.tools.yes.is_visible_in_tree() else "", " ; ".join(o).replace("\n"," ") if app.tools.options.is_visible_in_tree() else "", app.tools.picked])
				"float": # what the game said after a change
					var o := []; texts(root, o)
					say(" ".join(o.filter(func(x): return "Ready" in x or "Looks" in x or "close" in x or "robably" in x or "orse" in x or "less cong" in x or "Old jams" in x or "cut off" in x or "Over your" in x)))
				"result":
					var o := []; texts(app.level, o); say("RESULT " + " | ".join(o.map(func(x): return x.split("] ")[1])))
				"goto": app.open(rest); await wait(1.0) # shortcut, not a touch
				"shot":
					RenderingServer.render_loop_enabled = true; await frames(3)
					root.get_texture().get_image().save_png(dir + "/" + rest + ".png")
				"text":
					var out := []; texts(root, out); say("\n".join(out))
				"eval":
					var e := Expression.new(); e.parse(rest, ["app"]); say(str(e.execute([app])))
				"quit": quit(); return
		say("--- t=%.1f" % t)
