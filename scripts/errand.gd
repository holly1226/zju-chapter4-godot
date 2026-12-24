extends VBoxContainer

signal completed

const UI := preload("res://scripts/archive_ui.gd")
const NAMES := {"library":"阿岚 · 整理借阅卡", "lab":"周宁 · 校准仪表", "farewell":"陈叔 · 分拣行李"}
const SEALS := {"library":"书香", "lab":"求是", "farewell":"山长"}
const PROMPTS := {
	"library":"“卡片散了。翻开两张相同的借阅卡，把三对都找回来吧。”",
	"lab":"“等指针进入金色区间再按下记录。帮我校准三次，好吗？”",
	"farewell":"“请按记录分清去向。选错了也没关系，再看看随附的线索。”"
}
const ITEMS := [
	["压气机",0,"回迁后，它还在杭州用于教学。"],
	["湄潭农场",1,"交接记录里，农场由当地单位接用。"],
	["湄潭附中新校舍",1,"校舍留给当地单位使用。"],
	["分批启程的师生",0,"5 月 7 日起，他们分批返回杭州。"],
	["遵义新建校舍",1,"当地单位接收了这处校舍。"]
]
var location: String
var state: Dictionary
var board := VBoxContainer.new()
var feedback := Label.new()
var counter := Label.new()
var cards: Array[Button] = []
var opened := -1
var locked := false
var meter: Control
var phase := 0.0
var manual := false
var item: Label



func setup(place: String, data: Dictionary) -> void:
	location = place
	state = data
	if state.is_empty():
		var order := [0,1,2,0,1,2] if place == "library" else [0,1,2,3,4]
		order.shuffle()
		state.merge({"order":order,"matched":[],"count":0,"done":false})
	add_theme_constant_override("separation",14)
	var row := HBoxContainer.new()
	add_child(row)
	var title := _label(row,NAMES[place],28)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(counter)
	counter.add_theme_font_size_override("font_size",21)
	counter.add_theme_color_override("font_color",UI.GOLD)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation",24)
	add_child(columns)
	var picture := TextureRect.new()
	picture.texture = load("res://assets/%s.jpg" % place)
	picture.custom_minimum_size = Vector2(400,385)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.size_flags_horizontal = SIZE_EXPAND_FILL
	columns.add_child(picture)
	var room := preload("res://scripts/investigation_room.gd")
	var sprite := AtlasTexture.new()
	sprite.atlas = room.ATLAS
	sprite.region = room.PORTRAITS[place]
	var guide := TextureButton.new()
	guide.texture_normal = sprite
	guide.ignore_texture_size = true
	guide.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	guide.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	guide.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	guide.tooltip_text = "点击委托人获取提示"
	guide.accessibility_name = "向委托人求助"
	picture.add_child(guide)
	guide.set_anchor_and_offset(SIDE_LEFT,0.27,0)
	guide.set_anchor_and_offset(SIDE_TOP,0.10,0)
	guide.set_anchor_and_offset(SIDE_RIGHT,0.73,0)
	guide.set_anchor_and_offset(SIDE_BOTTOM,0.98,0)
	guide.pressed.connect(_hint)
	guide.mouse_entered.connect(func(): guide.modulate = Color(1.15,1.12,1.04))
	guide.mouse_exited.connect(func(): guide.modulate = Color.WHITE)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",UI.frame(UI.GREEN,UI.LINE,22))
	panel.custom_minimum_size.x = 540
	columns.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",16)
	panel.add_child(content)
	var prompt := _label(content,PROMPTS[place],19)
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board.size_flags_vertical = SIZE_EXPAND_FILL
	board.alignment = BoxContainer.ALIGNMENT_CENTER
	board.add_theme_constant_override("separation",12)
	content.add_child(board)
	content.add_child(feedback)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.add_theme_font_size_override("font_size",17)
	feedback.add_theme_color_override("font_color",UI.GOLD)
	_update_count()
	set_process(false)
	if state.done:
		_reward()
		return
	ChapterAudio.say(place,PROMPTS[place])
	match place:
		"library": _library()
		"lab": _lab()
		"farewell": _farewell()


func _label(parent: Control, value: String, points: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",UI.PAPER)
	parent.add_child(label)
	return label


func _button(parent: Control, value: String, callback: Callable, light := false) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size.y = 48
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	UI.button_skin(b,light)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


func _update_count() -> void:
	counter.text = "委托进度    %d / %d" % [state.count, ITEMS.size() if location == "farewell" else 3]


func _score() -> void:
	ChapterAudio.hush()
	state.count += 1
	_update_count()
	if state.count == (ITEMS.size() if location == "farewell" else 3):
		state.done = true
		_reward()
		ChapterAudio.result(true,true)
		completed.emit()
	else:
		ChapterAudio.result(true)


func _reward() -> void:
	set_process(false)
	for child in board.get_children():
		child.hide()
	var seal := PanelContainer.new()
	seal.add_theme_stylebox_override("panel",UI.frame(Color("#963d31"),UI.GOLD,14,2))
	seal.size_flags_horizontal = SIZE_SHRINK_CENTER
	board.add_child(seal)
	_label(seal,SEALS[location],42)
	UI.reveal(seal,0.38)
	feedback.text = "纪念章已收入集章册。回主线地图可以查看。"


func _library() -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	board.add_child(grid)
	for i in 6:
		var b := _button(grid,"◇   %02d" % (i+1),_flip.bind(i))
		b.custom_minimum_size.y = 86
		cards.append(b)
		if i in state.matched:
			_face(i,true)
	feedback.text = "记住卡面的位置，配对成功的卡会保持翻开。"


func _face(i: int, visible_face: bool) -> void:
	var b := cards[i]
	b.text = ["工学讲义","农学笔记","文史读本"][state.order[i]] if visible_face else "◇   %02d" % (i+1)
	UI.button_skin(b,visible_face)
	UI.reveal(b,0.12)


func _flip(i: int) -> void:
	if locked or i == opened or i in state.matched:
		return
	ChapterAudio.play("flip",-4)
	_face(i,true)
	if opened == -1:
		opened = i
		return
	var first := opened
	opened = -1
	if state.order[first] == state.order[i]:
		state.matched.append_array([first,i])
		feedback.text = "这一对已归档。"
		_score()
	else:
		locked = true
		ChapterAudio.result(false)
		feedback.text = "两张书名不同。记住它们的位置，再试一次。"
		await get_tree().create_timer(0.95).timeout
		_face(first,false)
		_face(i,false)
		locked = false


func _lab() -> void:
	meter = Control.new()
	meter.custom_minimum_size.y = 78
	board.add_child(meter)
	meter.draw.connect(_dial)
	_button(board,"记录读数",_record,true)
	var controls := HBoxContainer.new()
	board.add_child(controls)
	_button(controls,"向左微调",_step.bind(-0.05))
	_button(controls,"向右微调",_step.bind(0.05))
	manual = not UI.motion_enabled
	feedback.text = "可以随时用左右微调暂停指针，再手动对准。"
	set_process(not manual)


func _process(delta: float) -> void:
	phase = fposmod(phase + delta*0.5,2.0)
	meter.queue_redraw()


func _step(amount: float) -> void:
	manual = true
	set_process(false)
	phase = clampf(_reading()+amount,0,1)
	meter.queue_redraw()
	feedback.text = "手动校准中，指针对准金色区间后记录。"


func _reading() -> float:
	return 1.0-absf(phase-1.0)


func _target() -> float:
	return [0.35,0.75,0.5][mini(state.count,2)]


func _dial() -> void:
	var w := meter.size.x-20
	meter.draw_rect(Rect2(10,15,w,44),UI.INK)
	meter.draw_rect(Rect2(10+w*(_target()-0.09),15,w*0.18,44),UI.GOLD)
	for i in 21:
		var x := 10+w*i/20.0
		meter.draw_line(Vector2(x,15),Vector2(x,31 if i%5==0 else 23),UI.PAPER,1.5)
	var needle := 10+w*_reading()
	meter.draw_line(Vector2(needle,6),Vector2(needle,67),Color("#ee6444"),5)
	meter.draw_circle(Vector2(needle,67),6,UI.PAPER)


func _record() -> void:
	if state.done:
		return
	if absf(_reading()-_target()) <= 0.09:
		feedback.text = "读数稳定。下一处金色区间已标出。"
		_score()
		meter.queue_redraw()
	else:
		ChapterAudio.result(false)
		feedback.text = "读数偏低，再向右一点。" if _reading() < _target() else "读数偏高，再向左一点。"


func _farewell() -> void:
	item = _label(board,"",28)
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	board.add_child(row)
	_button(row,"随队返杭",_sort.bind(0),true)
	_button(row,"留在当地",_sort.bind(1))
	feedback.text = "请为每条记录选出去向。"
	_next_item()


func _next_item() -> void:
	item.text = ITEMS[state.order[state.count]][0]
	UI.reveal(item)


func _sort(destination: int) -> void:
	if state.done:
		return
	var entry: Array = ITEMS[state.order[state.count]]
	feedback.text = entry[2]
	if destination == entry[1]:
		_score()
		if not state.done:
			_next_item()
	else:
		ChapterAudio.result(false)
		feedback.text = "再想想。" + entry[2]


func _hint() -> void:
	if state.done or locked:
		return
	match location:
		"library":
			var i := opened
			if i == -1:
				for n in 6:
					if n not in state.matched:
						i = n
						break
			var j: int = state.order.find(state.order[i])
			if j == i:
				j = state.order.rfind(state.order[i])
			locked = true
			feedback.text = "阿岚帮你翻开了一对，记住它们的位置。"
			ChapterAudio.say(location,"我帮你翻开一对，记住它们的位置。")
			_face(i,true)
			_face(j,true)
			await get_tree().create_timer(1.45).timeout
			if opened != i:
				_face(i,false)
			_face(j,false)
			locked = false
		"lab":
			ChapterAudio.say(location,"我帮你停住了指针。微调对准后再记录。")
			_step(0)
			feedback.text = "周宁帮你停住了指针。微调到第 %d 个小格，再记录。" % roundi(_target()*20)
		"farewell":
			ChapterAudio.say(location,ITEMS[state.order[state.count]][2])
			feedback.text = "陈叔提醒你：" + ITEMS[state.order[state.count]][2]

