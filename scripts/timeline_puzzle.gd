extends VBoxContainer

signal solved

const UI := preload("res://scripts/archive_ui.gd")
const EVENTS: Array[String] = ["遵义毕业典礼", "师生开始分批返杭", "地方欢送与竺可桢致谢", "设留守处与校产留赠"]
const DATES: Array[String] = ["5 月 6 日", "5 月 7 日起", "5 月 11 日起、5 月 15 日", "6 月 1 日起"]

var _order: Array[int]
var _slots: Array[Button] = []
var _note_button: Button
var _check_button: Button
var _feedback: Label
var _selected := -1
var _notes_open := false
var _solved := false


func setup(order: Array[int], completed: bool) -> void:
	_order = order
	_solved = completed
	add_theme_constant_override("separation", 17)
	var lane := HBoxContainer.new()
	lane.add_theme_constant_override("separation", 12)
	add_child(lane)
	for index in EVENTS.size():
		var slot := Button.new()
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.custom_minimum_size.y = 143
		slot.pressed.connect(_choose.bind(index))
		slot.set_drag_forwarding(_drag.bind(index), _can_drop.bind(index), _drop.bind(index))
		lane.add_child(slot)
		_slots.append(slot)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	add_child(actions)
	_note_button = _action(actions, "翻看日期摘记", _toggle_notes)
	_check_button = _action(actions, "校对时间线", _check)
	_feedback = Label.new()
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.custom_minimum_size.y = 32
	_feedback.add_theme_color_override("font_color", UI.GOLD)
	_feedback.add_theme_font_size_override("font_size", 18)
	add_child(_feedback)
	_refresh()
	if _solved:
		_feedback.text = "时间线已归档。你可以开始标记两种去向。"


func _action(parent: Container, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(160, 46)
	button.pressed.connect(action)
	UI.button_skin(button)
	parent.add_child(button)
	return button


func _refresh() -> void:
	for index in _slots.size():
		var event_index := _order[index]
		var date := "\n" + DATES[event_index] if _notes_open or _solved else ""
		_slots[index].text = "%02d\n\n%s%s" % [index + 1, EVENTS[event_index], date]
		UI.button_skin(_slots[index], true, index == _selected or _solved)
		_slots[index].mouse_default_cursor_shape = Control.CURSOR_ARROW if _solved else Control.CURSOR_DRAG
	_note_button.text = "合上日期摘记" if _notes_open else "翻看日期摘记"
	_note_button.visible = not _solved
	_check_button.visible = not _solved


func _choose(index: int) -> void:
	if _solved:
		return
	if _selected >= 0 and _selected != index:
		_swap(_selected, index)
	else:
		_selected = index if _selected < 0 else -1
		_refresh()


func _drag(_position: Vector2, index: int) -> Variant:
	if _solved:
		return null
	var preview := Button.new()
	preview.text = EVENTS[_order[index]]
	preview.size = Vector2(215, 74)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.button_skin(preview, true)
	_slots[index].set_drag_preview(preview)
	return index


func _can_drop(_position: Vector2, data: Variant, target: int) -> bool:
	return not _solved and data is int and data >= 0 and data < _order.size() and data != target


func _drop(_position: Vector2, source: int, target: int) -> void:
	_swap(source, target)


func _swap(first: int, second: int) -> void:
	ChapterAudio.play("flip")
	var previous := _order[first]
	_order[first] = _order[second]
	_order[second] = previous
	_selected = -1
	_feedback.text = ""
	_refresh()
	for index in [first, second]:
		_slots[index].modulate = Color("#d2ad69")
		create_tween().tween_property(_slots[index], "modulate", Color.WHITE, 0.26)


func _toggle_notes() -> void:
	ChapterAudio.play("paper",-3)
	_notes_open = not _notes_open
	_refresh()


func _check() -> void:
	for index in range(1, _order.size()):
		if _order[index - 1] > _order[index]:
			ChapterAudio.result(false)
			_feedback.text = "先发生的是「%s」。可以翻开日期摘记再核对。" % EVENTS[_order[index]]
			return
	_solved = true
	_selected = -1
	_refresh()
	_feedback.text = "时间线已归档。你可以开始标记两种去向。"
	solved.emit()
