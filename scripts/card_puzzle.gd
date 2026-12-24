extends VBoxContainer

signal place_requested(card_index: int, target_index: int)

const UI := preload("res://scripts/archive_ui.gd")
const PAPER := UI.PAPER
const INK := UI.INK
const GREEN := UI.GREEN
const GOLD := UI.GOLD
const MUTED := UI.MUTED

var _cards: Array[String]
var _targets: Array[String]
var _clues: Array[String]
var _placements: Array[int]
var _card_buttons: Array[Button] = []
var _target_buttons: Array[Button] = []
var _selected := -1
var _feedback: Label


func setup(cards: Array[String], targets: Array[String], placements: Array[int], order: Array[int], target_heading: String, clues: Array[String]) -> void:
	_cards = cards
	_targets = targets
	_placements = placements
	_clues = clues
	add_theme_constant_override("separation", 12)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 30)
	add_child(columns)
	var deck := _column(columns, "待放卡片")
	var board := _column(columns, target_heading)
	_card_buttons.resize(cards.size())
	for card_index in order:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		deck.add_child(row)
		var button := _button(row, 76, Control.CURSOR_DRAG)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_select.bind(card_index))
		button.set_drag_forwarding(_drag_card.bind(card_index), Callable(), Callable())
		_card_buttons[card_index] = button
		if not _clues.is_empty():
			var flip := _button(row, 76, Control.CURSOR_POINTING_HAND)
			flip.alignment = HORIZONTAL_ALIGNMENT_CENTER
			flip.custom_minimum_size.x = 63
			flip.text = "翻卡"
			flip.accessibility_name = "翻看「%s」" % _cards[card_index]
			UI.button_skin(flip)
			flip.pressed.connect(_read_clue.bind(card_index))
	for target_index in targets.size():
		var button := _button(board, 76 if targets.size() == 3 else 118, Control.CURSOR_POINTING_HAND)
		button.pressed.connect(_place_selected.bind(target_index))
		button.set_drag_forwarding(Callable(), _can_receive, _drop_card.bind(target_index))
		_target_buttons.append(button)

	_feedback = Label.new()
	_feedback.custom_minimum_size.y = 30
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.add_theme_font_size_override("font_size", 18)
	add_child(_feedback)
	refresh("")


func _column(parent: HBoxContainer, heading: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	parent.add_child(column)
	var label := Label.new()
	label.text = heading
	label.add_theme_color_override("font_color", MUTED)
	label.add_theme_font_size_override("font_size", 17)
	column.add_child(label)
	return column


func _button(parent: Container, height: float, cursor: Control.CursorShape) -> Button:
	var button := Button.new()
	button.custom_minimum_size.y = height
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.mouse_default_cursor_shape = cursor
	button.add_theme_font_size_override("font_size", 18)
	parent.add_child(button)
	return button


func _style(fill: Color, border: Color) -> StyleBoxFlat:
	return UI.frame(fill, border, 17, 4)


func _style_button(button: Button, fill: Color, border: Color, font: Color) -> void:
	var cursor := button.mouse_default_cursor_shape
	UI.button_skin(button)
	button.mouse_default_cursor_shape = cursor
	button.add_theme_color_override("font_color", font)
	button.add_theme_color_override("font_hover_color", font)
	button.add_theme_color_override("font_pressed_color", font)
	button.add_theme_color_override("font_focus_color", font)
	button.add_theme_color_override("font_disabled_color", MUTED)
	button.add_theme_stylebox_override("normal", _style(fill, border))
	button.add_theme_stylebox_override("hover", _style(fill.lightened(0.08), GOLD))
	button.add_theme_stylebox_override("pressed", _style(fill.lightened(0.13), GOLD))
	button.add_theme_stylebox_override("disabled", _style(GREEN, Color("#38564b")))
	# Keep the shared high-contrast focus outline.


func refresh(message: String, error := false) -> void:
	for card_index in _cards.size():
		var button := _card_buttons[card_index]
		button.disabled = _placements[card_index] >= 0
		button.text = _cards[card_index] + ("  ✓ 已放置" if button.disabled else "")
		var selected := card_index == _selected and not button.disabled
		_style_button(button, Color("#ffe9b4") if selected else PAPER, GOLD if selected else Color("#c6b396"), INK)

	for target_index in _targets.size():
		var occupants := PackedStringArray()
		for card_index in _cards.size():
			if _placements[card_index] == target_index:
				occupants.append(_cards[card_index])
		var button := _target_buttons[target_index]
		var detail := " · ".join(occupants) if not occupants.is_empty() else "放置卡片"
		button.text = _targets[target_index] + "\n" + detail
		_style_button(button, GREEN, Color("#9ab59d") if not occupants.is_empty() else Color("#67847a"), PAPER)

	_feedback.text = message
	if is_inside_tree():
		UI.reveal(_feedback)
	_feedback.add_theme_color_override("font_color", Color("#ffb0a0") if error else GOLD)


func _select(card_index: int) -> void:
	_selected = card_index
	refresh("已选中「%s」，点击它的放置位置。" % _cards[card_index])


func _read_clue(card_index: int) -> void:
	ChapterAudio.play("flip")
	refresh(_clues[card_index])


func _place_selected(target_index: int) -> void:
	if _selected < 0:
		refresh("请先选择一张待放卡片。")
		return
	_submit(_selected, target_index)


func _drag_card(_at_position: Vector2, card_index: int) -> Variant:
	if _placements[card_index] >= 0:
		return null
	var preview := Button.new()
	preview.text = _cards[card_index]
	preview.size = Vector2(285, 60)
	preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_button(preview, PAPER, GOLD, INK)
	_card_buttons[card_index].set_drag_preview(preview)
	return card_index


func _can_receive(_at_position: Vector2, data: Variant) -> bool:
	return data is int and data >= 0 and data < _cards.size() and _placements[data] < 0


func _drop_card(_at_position: Vector2, data: Variant, target_index: int) -> void:
	_submit(data, target_index)


func _submit(card_index: int, target_index: int) -> void:
	_selected = -1
	place_requested.emit(card_index, target_index)


func highlight_placement(target_index: int) -> void:
	var target := _target_buttons[target_index]
	if not UI.motion_enabled:
		target.modulate = Color.WHITE
		return
	target.modulate = Color("#ffdb8a")
	create_tween().tween_property(target, "modulate", Color.WHITE, 0.42)
