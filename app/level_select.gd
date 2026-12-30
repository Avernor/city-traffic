extends Control
# The list of levels: solved ones with their stars, a few open ones, and the rest under lock.

signal picked(key: String)
signal closed

const UI := preload("res://ui.gd")
const Levels := preload("res://levels.gd")
const Progress := preload("res://progress.gd")
const CARD := Vector2(226, 138)
const SHADE := Color(0.10, 0.22, 0.32, 0.55)

var list := VBoxContainer.new()
var scroll := ScrollContainer.new()
var total := UI.label("", 30)
var cards: Dictionary[String, Button] = {}


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = SHADE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	column.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 12)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	var heading := UI.label("Choose a level", 38, Color.WHITE)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	total.add_theme_color_override("font_color", Color.WHITE)
	top.add_child(heading)
	top.add_child(star(34, true))
	top.add_child(total)
	top.add_child(UI.button("Back", closed.emit))
	column.add_child(top)
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	column.add_child(scroll)


static func star(size: float, lit: bool) -> TextureRect:
	var s := TextureRect.new()
	s.texture = preload("res://icons/star.svg")
	s.modulate = UI.YELLOW if lit else Color(UI.INK, 0.16)
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	s.custom_minimum_size = Vector2(size, size)
	s.mouse_filter = MOUSE_FILTER_IGNORE
	return s


# Brings the list up to date and shows it at `key`.
func open(key: String) -> void:
	for old in list.get_children():
		list.remove_child(old)
		old.queue_free()
	cards.clear()
	total.text = "%d of %d" % [Progress.total(), Levels.ALL.size() * 3]
	var row: HFlowContainer
	var number := 0
	for level in Levels.ALL + Levels.FREE:
		if level.has("chapter"):
			list.add_child(UI.label(level.chapter, 27, Color.WHITE))
			row = HFlowContainer.new()
			row.add_theme_constant_override("h_separation", 10)
			row.add_theme_constant_override("v_separation", 10)
			list.add_child(row)
		number += 1
		cards[level.key] = card(level, number if number <= Levels.ALL.size() else 0)
		row.add_child(cards[level.key])
	show()
	await get_tree().process_frame
	if cards.has(key) and visible:
		scroll.scroll_vertical = int(cards[key].global_position.y - list.global_position.y - scroll.size.y / 2 + CARD.y / 2)


func card(level: Dictionary, number: int) -> Button:
	var is_open := Progress.is_open(level.key)
	var fresh := is_open and number > 0 and Progress.stars(level.key) == 0
	var button := UI.button("", picked.emit.bind(level.key), "", UI.YELLOW if level.key == Progress.next() and fresh else UI.PAPER)
	button.custom_minimum_size = CARD
	button.disabled = not is_open
	button.mouse_filter = MOUSE_FILTER_PASS # a finger that starts here can still scroll
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	button.add_child(box)
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	for text: Array in [["%d" % number if number else "", 22, UI.SOFT], [level.title, 22, UI.INK]]:
		if text[0]:
			var label := UI.label(text[0], text[1], text[2])
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(label)
	if number:
		var row := HBoxContainer.new()
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		if is_open:
			for i in 3:
				row.add_child(star(30, i < Progress.stars(level.key)))
		else:
			var lock := star(30, false)
			lock.texture = preload("res://icons/lock.svg")
			row.add_child(lock)
		box.add_child(row)
	if not is_open:
		box.modulate.a = 0.55
	return button
