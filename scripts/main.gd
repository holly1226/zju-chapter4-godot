extends Control

const Investigations := preload("res://scripts/chapter_investigations.gd")
const InvestigationRoom := preload("res://scripts/investigation_room.gd")
const CardPuzzle := preload("res://scripts/card_puzzle.gd")
const UI := preload("res://scripts/archive_ui.gd")
const JourneyMap := preload("res://scripts/journey_map.gd")
const DiagramPuzzle := preload("res://scripts/diagram_puzzle.gd")
const TimelinePuzzle := preload("res://scripts/timeline_puzzle.gd")
const ExhibitStage := preload("res://scripts/exhibit_stage.gd")
const BG := UI.INK
const PANEL := UI.GREEN
const PAPER := UI.PAPER
const MUTED := UI.MUTED
const ACCENT := UI.GOLD

const SOURCE_ARCHIVE := "https://acv.zju.edu.cn/site/ztby_dsj_view.html?content=&currow=20&pagesize=10&searchday=&searchmonth=&searchyear="
const SOURCE_LIBRARY := "https://www.zju.edu.cn/2017/0622/c33231a1515572/pagem.htm"
const SOURCE_MACHINE := "https://www.zju.edu.cn/22962/"

const EVIDENCE_CARDS: Array[String] = ["压气机实验台", "黔北实验教学", "回杭后继续使用"]
const EVIDENCE_TARGETS: Array[String] = ["是什么？", "做了什么？", "后来在哪里？"]
const EVIDENCE_ORDER: Array[int] = [1, 2, 0]
const DESTINATION_CARDS: Array[String] = ["遵义师生", "压气机实验台", "新建校舍、湄潭附中新校舍和农场"]
const DESTINATION_TARGETS: Array[String] = ["回杭", "留当地使用"]
const DESTINATION_ORDER: Array[int] = [2, 0, 1]
const DESTINATION_SOLUTION: Array[int] = [0, 0, 1]
const DESTINATION_HINTS: Array[String] = [
	"档案馆第 27 条记载，遵义师生从 5 月 7 日起分批返杭。",
	"浙大校报记载，这台压气机回迁杭州后继续使用。",
	"档案馆第 30 条记载，这些校产送给当地有关单位使用。",
]
const MIGRATION_PINS := [
	{"id": "hangzhou", "name": "杭州", "point": Vector2(0.79, 0.49)},
	{"id": "zunyi", "name": "遵义", "point": Vector2(0.22, 0.56)},
	{"id": "meitan", "name": "湄潭", "point": Vector2(0.40, 0.71)},
]
const INVESTIGATION_PINS := [
	{"id": "library", "name": "湄潭文庙图书馆", "point": Vector2(0.26, 0.43)},
	{"id": "lab", "name": "洗马滩实验室", "point": Vector2(0.60, 0.48)},
	{"id": "farewell", "name": "遵义送别处", "point": Vector2(0.77, 0.78)},
]
const EXHIBIT_TITLES: Array[String] = ["一台压气机的旅程", "没有停下的实验课"]
const EXHIBIT_NARRATION: Array[String] = [
	"一台仪器走回杭州，课堂里的方法也随人延续。",
	"回去的与留下的，都是这段黔北办学历史的后续。",
]
const MAP_ART := "res://assets/chapter_map.jpg"
const EXHIBIT_ART := "res://assets/hangzhou_exhibit.jpg"

const Errand := preload("res://scripts/errand.gd")
var errands := {"library":{}, "lab":{}, "farewell":{}}
var task_place := ""
var album_return := "hub"
var page := "title"
var source_return := "title"
var intro_step := 0
var visit_focus := ""
var visited_places := {}
var inspected_hotspots := {}
var loan_mark_read := false
var library_book_found := false
var diagram_turns: Array[int] = [1, 3, 1, 2, 1, 1]
var timeline_order: Array[int] = [2, 0, 3, 1]
var timeline_done := false
var card_slots: Array[int] = [-1, -1, -1]
var map_slots: Array[int] = [-1, -1, -1]
var title_choice := 0
var exhibit_mounted := false
var quiz_step := 0
var notice := ""
var root_box: VBoxContainer
var map_art: Texture2D
var exhibit_art: Texture2D
var _changing_page := false


func _ready() -> void:
	resized.connect(queue_redraw)
	map_art = load(MAP_ART)
	exhibit_art = load(EXHIBIT_ART)
	_render()


var _sheet: Control


func _render() -> void:
	ChapterAudio.hush()
	var previous := _sheet if UI.motion_enabled else null
	for child in get_children():
		if child == previous:
			continue
		remove_child(child)
		child.queue_free()
	if page == "title":
		var title := preload("res://scripts/title_screen.gd").new()
		title.chosen.connect(_act)
		_sheet = title
		add_child(title)
		title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		_sheet = MarginContainer.new()
		add_child(_sheet)
		_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_chapter_page(_sheet)
	if previous:
		previous.process_mode = Node.PROCESS_MODE_DISABLED
		previous.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		move_child(previous, -1)
		var fade := previous.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel()
		fade.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		fade.tween_property(previous, "modulate:a", 0.0, 0.27)
		fade.tween_property(previous, "position:x", -14.0, 0.27)
		fade.chain().tween_callback(previous.queue_free)
		UI.reveal(_sheet, 0.24)
	else:
		UI.reveal(_sheet, 0.32)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	var brass := Color("#bd835774")
	draw_rect(Rect2(Vector2(13,12),size - Vector2(26,24)),brass,false,1)
	for x in [17.0,size.x-17]:
		for y in [16.0,size.y-16]:
			draw_rect(Rect2(x-3,y-3,6,6),UI.GOLD,false,1)



func _header() -> void:
	if page != "title":
		var nav := HBoxContainer.new()
		nav.add_theme_constant_override("separation", 8)
		root_box.add_child(nav)
		var chapter := _label(nav, "第四章 · 黔北办学", ACCENT, 19)
		chapter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chapter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if intro_step >= 3 and page != "intro":
			_nav_button(nav, "主线地图", "hub")
		_nav_button(nav, "动画：开" if UI.motion_enabled else "动画：关", "toggle_motion")
		UI.audio_toggle(nav)
		_nav_button(nav, "史料来源", "sources")
		_nav_button(nav, "重新开始", "reset")
		_nav_button(nav, "退出章节", "quit")


func _nav_button(parent: HBoxContainer, label: String, action: String) -> void:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(95, 37)
	UI.button_skin(button)
	button.pressed.connect(_act.bind(action))
	parent.add_child(button)


func _text(value: String, color: Color = PAPER, size: int = 20) -> void:
	_label(root_box, value, color, size)


func _label(parent: Container, value: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _choice(label: String, action: String, enabled: bool = true) -> void:
	_action_button(root_box, label, action).disabled = not enabled


func _action_button(parent: Container, label: String, action: String) -> Button:
	return _interaction_button(parent, label, _act.bind(action))


func _interaction_button(parent: Container, label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(0, 46)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.button_skin(button)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _section(title: String, body: String, tag: String) -> void:
	_text(title, ACCENT, 24)
	_text("【" + tag + "】" + body, PAPER, 19)


# Keep narrative art separate from runtime text and interactive room backgrounds.
func _narrative_art(asset: String, height: float = 280.0) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.frame(UI.INK, UI.GOLD, 3, 0))
	panel.custom_minimum_size.y = height
	root_box.add_child(panel)
	var picture := TextureRect.new()
	picture.texture = load("res://assets/narrative/" + asset + ".png")
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(picture)


func _chapter_page(margin: MarginContainer) -> void:

	margin.add_theme_constant_override("margin_left", 45)
	margin.add_theme_constant_override("margin_right", 45)
	margin.add_theme_constant_override("margin_top", 25)
	margin.add_theme_constant_override("margin_bottom", 25)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	root_box = VBoxContainer.new()
	root_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_box.add_theme_constant_override("separation", 14)
	scroll.add_child(root_box)
	_header()
	match page:
		"intro": _intro_page()
		"hub": _hub_page()
		"errand": _errand_page()
		"album": _album_page()
		"library", "lab", "farewell": _investigation_page(page)
		"diagram": _diagram_page()
		"timeline": _timeline_page()
		"card", "map": _puzzle_page(page == "map")
		"ending": _ending_page()
		"sources": _sources_page()
	if notice != "":
		_text("提示：" + notice, ACCENT, 18)


func _intro_page() -> void:
	match intro_step:
		0:
			_migration_map()
		1:
			_narrative_art("F02")
			_section("1944 · 来访者", "10 月 22 日，李约瑟与桃乐赛到浙大参观。档案馆大事记记载了李约瑟的评价。", "史实 · 档案馆第 25 条")
			_dialogue("visitor","李约瑟","这些实验设备怎样继续用于教学？")
			_text("上句是演绎对白，并非史料原话。", MUTED, 16)
			_choice("先看实验设备", "intro_machine")
			_choice("先看师生的课堂", "intro_people")
		2:
			if visit_focus == "machine":
				_section("1944 · 实验设备", "镜头停在实验台的仪器上。战时实验教学怎样维持，是你之后要查的线索。", "演绎镜头")
			else:
				_section("1944 · 实验课", "镜头停在实验台边的师生身上。学校怎样在黔北继续上课，是你之后要查的线索。", "演绎镜头")
			_choice("继续 · 1946 年委托", "intro_commission")
		3:
			_narrative_art("Alan")
			_section("1946 · 空白题签", "师生即将陆续返杭。虚构的展陈助理受托写一张黔北办学成果题签。", "演绎")
			_dialogue("library","阿岚","题名、年代、用途、去向和来源，至少要说清楚。")
			_choice("接过题签，打开地图", "hub")


func _dialogue(who: String, speaker: String, line: String) -> void:
	_text("%s：‘%s’" % [speaker,line],PAPER)
	ChapterAudio.say(who,line)


func _migration_map() -> void:
	_section("1940 · 迁黔决定", "1 月 9 日，教育部部长陈立夫同意浙大迁移贵州。", "史实 · 档案馆第 23 条")
	var instructions := _label(root_box, "在地图上点亮遵义和湄潭，找到学校后来办学的地方。", MUTED, 17)
	var map := JourneyMap.new()
	map.setup(map_art, MIGRATION_PINS, visited_places, "hangzhou")
	root_box.add_child(map)
	_text("地图为地理示意。", MUTED, 15)
	var next := _action_button(root_box, "继续 · 1944 年参观", "intro_next")
	next.disabled = not (visited_places.has("zunyi") and visited_places.has("meitan"))
	map.location_selected.connect(func(id: String) -> void:
		ChapterAudio.play("bell",-6,1.12 if id == "meitan" else 0.94)
		visited_places[id] = true
		map.refresh(visited_places)
		next.disabled = not (visited_places.has("zunyi") and visited_places.has("meitan"))
		if not next.disabled:
			instructions.text = "已找到两处办学地点。"
	)


func _hub_page() -> void:
	_text("1946 · 黔北调查", ACCENT, 29)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	root_box.add_child(columns)
	var finished := {}
	for pin: Dictionary in INVESTIGATION_PINS:
		var id: String = pin["id"]
		if _room_done(id):
			finished[id] = true
	var map := JourneyMap.new()
	map.setup(map_art, INVESTIGATION_PINS, finished)
	columns.add_child(map)
	map.location_selected.connect(_act)
	var journal := _side_panel(columns, 310)
	_label(journal, "展品题签", ACCENT, 25)
	journal.add_child(HSeparator.new())
	_action_button(journal, "委托与集章册   %d / 3" % _seal_count(), "album")
	var lab_progress := _room_progress("lab")
	var dates := _room_progress("farewell")
	_label(journal, "压气机证据  %d / %d" % [lab_progress.x, lab_progress.y], PAPER, 17)
	_label(journal, "送别处日期  %d / %d" % [dates.x, dates.y], PAPER, 17)
	if library_book_found:
		_label(journal, "已收录 · 图书馆讲义线索", ACCENT, 16)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	journal.add_child(spacer)
	if not _room_done("lab"):
		_label(journal, "先去实验室，调查压气机、实验台和史料架。", MUTED, 17)
		UI.button_skin(_action_button(journal, "前往洗马滩实验室", "lab"), true)
	elif not _card_done():
		UI.button_skin(_action_button(journal, "拼接展品证据卡", "card"), true)
	elif not _room_done("farewell"):
		_label(journal, "题签草稿已写好。去送别处找齐四张日期卡。", MUTED, 17)
		UI.button_skin(_action_button(journal, "前往遵义送别处", "farewell"), true)
	elif not timeline_done:
		UI.button_skin(_action_button(journal, "复原送别时间线", "timeline"), true)
	elif not _map_done():
		UI.button_skin(_action_button(journal, "标记两种去向", "map"), true)
	else:
		UI.button_skin(_action_button(journal, "前往杭州展台", "ending"), true)
	_text("点击地图地点调查。", MUTED, 16)


func _side_panel(parent: Container, width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	panel.add_theme_stylebox_override("panel", UI.frame(PANEL, UI.LINE, 19))
	parent.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)
	return content


func _investigation_page(location: String) -> void:
	var room_data: Dictionary = Investigations.ROOMS[location]
	_text(room_data["title"], ACCENT, 26)
	_text("移动鼠标引导角色，停在物件上即可调查。也可用方向键或 WASD 移动，按 E 调查。", MUTED, 16)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	root_box.add_child(columns)
	var room := InvestigationRoom.new()
	room.setup(location, room_data["hotspots"], inspected_hotspots)
	columns.add_child(room)
	if location == "library" and library_book_found:
		room.show_catalog_book()

	var details := _side_panel(columns, 302)
	var progress := _label(details, _room_progress_text(location), ACCENT, 16)
	details.add_child(HSeparator.new())
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 12)
	details.add_child(heading)
	var portrait := TextureRect.new()
	var face := AtlasTexture.new()
	face.atlas = InvestigationRoom.ATLAS
	var src: Rect2 = InvestigationRoom.PORTRAITS[location]
	var center := src.position.x + src.size.x * (0.36 if location == "library" else 0.5)
	face.region = Rect2(center - 154, 0, 308, 308)
	portrait.texture = face
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.custom_minimum_size = Vector2(64,64)
	portrait.hide()
	heading.add_child(portrait)
	var title := _label(heading, "调查记录", PAPER, 23)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var source := _label(details, "", MUTED, 15)
	source.hide()
	var body := _label(details, room_data["prompt"], PAPER, 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var interactions := VBoxContainer.new()
	interactions.add_theme_constant_override("separation", 7)
	details.add_child(interactions)
	var next: Button
	if location == "lab":
		next = _action_button(details, "拼接展品证据卡", "card")
	elif location == "farewell":
		if not timeline_done:
			next = _action_button(details, "复原送别时间线", "timeline")
		elif _card_done():
			next = _action_button(details, "标记两种去向", "map")
	if next:
		UI.button_skin(next, true)
		next.visible = _room_done(location)

	room.inspected.connect(func(index: int) -> void:
		var hotspot: Dictionary = room_data["hotspots"][index]
		var id: String = hotspot["id"]
		var needs_diagram := id == "lab_machine" and not inspected_hotspots.has("lab_machine")
		if not needs_diagram:
			inspected_hotspots[id] = true
		room.refresh()
		progress.text = _room_progress_text(location)
		title.text = hotspot["name"]
		portrait.visible = Investigations.GUIDE_TOPICS.has(id)
		if portrait.visible:
			ChapterAudio.say(location,hotspot["body"])
		else:
			ChapterAudio.hush()
			ChapterAudio.play("flip",-3)
		UI.reveal(heading, 0.16)
		source.text = hotspot["tag"]
		source.show()
		body.text = hotspot["body"]
		UI.reveal(body)
		for child in interactions.get_children():
			interactions.remove_child(child)
			child.queue_free()
		if needs_diagram:
			source.text = "演绎 · 实验台示意图"
			body.text = "示意图被拆成了几块。转动图块接通线路，再把器材记录收进题签。"
			UI.button_skin(_action_button(interactions, "复原压气机示意图", "diagram"), true)
		else:
			_room_interactions(id, interactions, body, source, room)
		if next:
			next.visible = _room_done(location)
	)
	_choice("返回主线地图", "hub")


func _room_interactions(id: String, actions: VBoxContainer, body: Label, source: Label, room: InvestigationRoom) -> void:
	if Investigations.GUIDE_TOPICS.has(id):
		var place := id.trim_suffix("_guide")
		UI.button_skin(_action_button(actions, "查看纪念章" if errands[place].get("done",false) else "接受委托 · " + Errand.NAMES[place].split(" · ")[1], "task_" + place),true)
		for topic: Array in Investigations.GUIDE_TOPICS[id]:
			_interaction_button(actions, topic[0], _reveal_record.bind(body, topic[1], place))
	match id:
		"library_desk":
			_loan_card(actions, body)
		"library_shelf":
			_catalog_shelf(actions, body, source, room)
		"farewell_thanks":
			for notice_card: Array in Investigations.FAREWELL_NOTICES:
				_interaction_button(actions, notice_card[0], func() -> void:
					ChapterAudio.play("paper",-3)
					source.text = notice_card[1]
					_reveal_record(body, notice_card[2])
				)


func _loan_card(actions: VBoxContainer, body: Label) -> void:
	const FRONT := "卡片正面写着‘每天有人借书’。"
	const BACK := "借阅记号 %s。找一本书脊上有同样记号的讲义。\n\n游戏重构道具。" % Investigations.LOAN_MARK
	body.text = FRONT
	var flip := Button.new()
	flip.custom_minimum_size.y = 46
	flip.text = "翻到借阅卡背面"
	UI.button_skin(flip, true)
	actions.add_child(flip)
	flip.pressed.connect(func() -> void:
		ChapterAudio.play("flip")
		var to_back := flip.text == "翻到借阅卡背面"
		if to_back:
			loan_mark_read = true
		flip.text = "翻回借阅卡正面" if to_back else "翻到借阅卡背面"
		_reveal_record(body, BACK if to_back else FRONT)
	)


func _catalog_shelf(actions: VBoxContainer, body: Label, source: Label, room: InvestigationRoom) -> void:
	if library_book_found:
		body.text = "找到的工学讲义已经放在借阅桌上。"
		return
	if not loan_mark_read:
		body.text = "书脊上各有一个记号。去借阅桌翻看卡片，就知道该找哪一本。"
		return
	body.text = "选一本书脊记号与借阅卡一致的讲义。"
	var shelf := HBoxContainer.new()
	shelf.add_theme_constant_override("separation", 7)
	actions.add_child(shelf)
	for book: Dictionary in Investigations.CATALOG:
		var spine := _interaction_button(shelf, "%s\n%s" % [book["mark"], book["name"]], func() -> void:
			if book["mark"] != Investigations.LOAN_MARK:
				ChapterAudio.result(false)
				_reveal_record(body, "这本书的记号是 %s，和借阅卡对不上。" % book["mark"])
				return
			ChapterAudio.result(true,true)
			library_book_found = true
			room.show_catalog_book()
			source.text = "演绎道具 · 工学讲义"
			_reveal_record(body, "找到了工学讲义，已放到借阅桌上。图书馆的学习线索也记进了调查簿。")
			shelf.hide()
		)
		spine.custom_minimum_size.y = 85
		spine.add_theme_stylebox_override("normal", UI.frame(book["color"].darkened(0.62), book["color"]))


func _reveal_record(label: Label, value: String, who := "") -> void:
	if who != "":
		ChapterAudio.say(who,value)
	label.text = value
	UI.reveal(label)


func _diagram_page() -> void:
	_text("复原压气机示意图", ACCENT, 29)
	_text("点一下图块旋转 90°，把左边的起点连到右边的终点。接通的部分会亮起来。", MUTED, 17)
	var diagram := DiagramPuzzle.new()
	diagram.setup(diagram_turns)
	root_box.add_child(diagram)
	_text("演绎 · 游戏绘制的示意图", MUTED, 15)
	var reward := _label(root_box, "", PAPER, 19)
	var back := _action_button(root_box, "返回实验室", "lab")
	var reveal := func() -> void:
		reward.text = "已收录 C01 · 这台压气机实验台于 1934 年购入，随后经历了西迁。"
		back.text = "带着器材记录返回实验室"
		UI.button_skin(back, true)
	if inspected_hotspots.has("lab_machine"):
		reveal.call()
	diagram.solved.connect(func() -> void:
		ChapterAudio.result(true,true)
		inspected_hotspots["lab_machine"] = true
		reveal.call()
	)


func _timeline_page() -> void:
	# Illustrative sequence only; puzzle order and completion logic remain independent.
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 8)
	root_box.add_child(strip)
	for asset: String in ["F03", "F04", "F05", "F06"]:
		var picture := TextureRect.new()
		picture.texture = load("res://assets/narrative/" + asset + ".png")
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.custom_minimum_size.y = 120
		picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.add_child(picture)
	_text("复原送别时间线", ACCENT, 29)
	_text("把四张事件卡按发生顺序从左往右排。拖动或先后点击两张卡都能交换位置。", MUTED, 17)
	var board := TimelinePuzzle.new()
	board.setup(timeline_order, timeline_done)
	root_box.add_child(board)
	var next := _action_button(root_box, "标记两种去向" if _card_done() else "返回主线地图", "map" if _card_done() else "hub")
	UI.button_skin(next, true)
	next.visible = timeline_done
	board.solved.connect(func() -> void:
		ChapterAudio.result(true,true)
		timeline_done = true
		next.show()
	)
	_choice("返回送别处", "farewell")


func _room_progress(location: String) -> Vector2i:
	var progress := Vector2i.ZERO
	for hotspot: Dictionary in Investigations.ROOMS[location]["hotspots"]:
		if not hotspot.get("optional", false):
			progress.y += 1
			if inspected_hotspots.has(hotspot["id"]):
				progress.x += 1
	return progress


func _room_progress_text(location: String) -> String:
	var progress := _room_progress(location)
	return "%s  %d / %d" % [Investigations.ROOMS[location]["goal"], progress.x, progress.y]


func _room_done(location: String) -> bool:
	var progress := _room_progress(location)
	return progress.x == progress.y


func _puzzle_page(is_destination: bool) -> void:
	_text("两种去向" if is_destination else "拼接展品证据卡", ACCENT, 26)
	_text("将卡片拖到对应位置，也可以先点卡片，再点放置位置。", MUTED, 16)
	var placements := map_slots if is_destination else card_slots
	var clues: Array[String] = []
	if not is_destination:
		var lab_hotspots: Array = Investigations.ROOMS["lab"]["hotspots"]
		for index in EVIDENCE_CARDS.size():
			clues.append("%s  %s" % [lab_hotspots[index]["tag"], lab_hotspots[index]["body"]])
	var board := CardPuzzle.new()
	board.setup(
		DESTINATION_CARDS if is_destination else EVIDENCE_CARDS,
		DESTINATION_TARGETS if is_destination else EVIDENCE_TARGETS,
		placements, DESTINATION_ORDER if is_destination else EVIDENCE_ORDER,
		"返杭与留赠" if is_destination else "展品题签", clues
	)
	root_box.add_child(board)
	var next: Button
	if is_destination:
		next = _action_button(root_box, "前往杭州展台", "ending")
	elif timeline_done:
		next = _action_button(root_box, "标记两种去向", "map")
	elif _room_done("farewell"):
		next = _action_button(root_box, "复原送别时间线", "timeline")
	else:
		next = _action_button(root_box, "前往遵义送别处", "farewell")
	UI.button_skin(next, true)
	var completion := "两种去向已区分。" if is_destination else "题签已写明物件、用途和后来去向。"
	next.visible = not placements.has(-1)
	if next.visible:
		board.refresh(completion)
	board.place_requested.connect(func(card_index: int, target_index: int) -> void:
		var expected := DESTINATION_SOLUTION[card_index] if is_destination else card_index
		if target_index != expected:
			ChapterAudio.result(false)
			var hint := DESTINATION_HINTS[card_index] if is_destination else "这张卡对应「%s」。" % EVIDENCE_TARGETS[expected]
			board.refresh(hint, true)
			return
		placements[card_index] = target_index
		next.visible = not placements.has(-1)
		ChapterAudio.result(true,next.visible)
		board.refresh(completion if next.visible else "卡片已归位。")
		board.highlight_placement(target_index)
	)
	_choice("返回主线地图", "hub")


func _ending_page() -> void:
	_text("杭州展台", ACCENT, 29)
	if not exhibit_mounted:
		_text("选好题名，再把左侧题签放上展台。可以拖放，也可以点击题签再点击题签槽。", MUTED, 17)
		var choices := HBoxContainer.new()
		choices.add_theme_constant_override("separation", 12)
		root_box.add_child(choices)
		for index in EXHIBIT_TITLES.size():
			UI.button_skin(_action_button(choices, EXHIBIT_TITLES[index], "title_%d" % index), index == title_choice)
	if quiz_step == 3:
		_narrative_art("F08", 300.0)
	var stage := ExhibitStage.new()
	var description := "这台%s于 1934 年购入，经历西迁，在黔北用于工学实验教学，%s。1946 年 5 月 7 日起，遵义师生分批返杭。" % [EVIDENCE_CARDS[card_slots[0]], EVIDENCE_CARDS[card_slots[2]]]
	stage.setup(exhibit_art, EXHIBIT_TITLES[title_choice], description, exhibit_mounted)
	root_box.add_child(stage)
	stage.visible = quiz_step != 3
	if not exhibit_mounted:
		stage.mounted.connect(func() -> void:
			ChapterAudio.result(true,true)
			exhibit_mounted = true
			_render.call_deferred()
		)
		return
	if quiz_step == 3:
		_text(EXHIBIT_NARRATION[title_choice], PAPER, 20)
		_text("章节完成", ACCENT, 25)
		var exits := HBoxContainer.new()
		exits.add_theme_constant_override("separation", 12)
		root_box.add_child(exits)
		_action_button(exits, "纪念册  %d / 3" % _seal_count(), "album")
		_action_button(exits, "查看史料来源", "sources")
		_action_button(exits, "重新游玩", "reset")
		return
	var questions: Array[String] = ["毕业典礼是哪天，多少人？", "师生何时开始返杭？", "李约瑟的游戏内问句与竺可桢致谢，哪一项是有据史实？"]
	_text("回顾 %d/3 · %s" % [quiz_step + 1, questions[quiz_step]], ACCENT)
	var answers := HBoxContainer.new()
	answers.add_theme_constant_override("separation", 12)
	root_box.add_child(answers)
	match quiz_step:
		0:
			_action_button(answers, "1946 年 5 月 6 日；291 人", "quiz_correct")
			_action_button(answers, "1946 年 5 月 7 日；291 人", "quiz_wrong")
		1:
			_action_button(answers, "5 月 7 日起，分批返杭", "quiz_correct")
			_action_button(answers, "5 月 7 日，全校同日抵杭", "quiz_wrong")
		2:
			_action_button(answers, "竺可桢 5 月 15 日致谢事件有据；问句为演绎", "quiz_correct")
			_action_button(answers, "两者都是逐字史料", "quiz_wrong")


func _sources_page() -> void:
	_section("史实 / 整理 / 演绎", "具体日期和校产事项以档案馆条目为准；压气机事实据校报整理；人物问句、玩家身份、题签均为演绎。", "核验页")
	_text("S1 · 浙江大学档案馆大事记，第 23、25–30 条\n" + SOURCE_ARCHIVE, PAPER, 17)
	_text("S2 · 浙江大学西迁时的图书馆，‘遵湄时期的图书馆’段\n" + SOURCE_LIBRARY, PAPER, 17)
	_text("S3 · 浙江大学校报《第四版》，压气机相关段落\n" + SOURCE_MACHINE, PAPER, 17)
	_choice("返回上一页", "return_from_sources")


func _card_done() -> bool:
	return card_slots == [0, 1, 2]


func _map_done() -> bool:
	return map_slots == DESTINATION_SOLUTION


func _act(action: String) -> void:
	if _changing_page:
		return
	if action == "toggle_motion":
		UI.motion_enabled = not UI.motion_enabled
		_render()
		return
	# Lock before awaiting so double clicks cannot skip dialogue or quiz questions.
	_changing_page = true
	if action not in ["quit","reset","quiz_correct","quiz_wrong"]:
		ChapterAudio.play("paper",-7.0)
	notice = ""
	match action:
		"quit":
			ChapterAudio.shutdown()
			return
		"reset":
			get_tree().reload_current_scene()
			return
		"album":
			album_return = page
			page = "album"
		"task_library", "task_lab", "task_farewell":
			task_place = action.trim_prefix("task_")
			page = "errand"
		"start":
			page = "intro"
		"intro_next":
			intro_step = 1
		"intro_machine", "intro_people":
			visit_focus = "machine" if action == "intro_machine" else "people"
			intro_step = 2
		"intro_commission":
			intro_step = 3
		"sources":
			if page != "sources":
				source_return = page
				page = "sources"
		"return_from_sources":
			page = source_return
		"quiz_correct":
			quiz_step += 1
			ChapterAudio.result(true,quiz_step == 3)
		"quiz_wrong":
			ChapterAudio.result(false)
			notice = "再看一次来源卡；答错不会清除进度。"
		"title_0":
			title_choice = 0
		"title_1":
			title_choice = 1
		_:
			page = action
	_render()
	if UI.motion_enabled:
		await get_tree().create_timer(0.23).timeout
	_changing_page = false



func _seal_count() -> int:
	var total := 0
	for data: Dictionary in errands.values():
		if data.get("done",false):
			total += 1
	return total


func _errand_page() -> void:
	var game := Errand.new()
	root_box.add_child(game)
	game.setup(task_place,errands[task_place])
	_text("演绎小游戏 · 点击左侧人物求助。可随时离开，本次章节内保留已完成的步骤。",MUTED,16)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	root_box.add_child(row)
	_action_button(row,"返回调查现场",task_place)
	var album := _action_button(row,"打开集章册","album")
	game.completed.connect(func(): UI.button_skin(album,true))


func _album_page() -> void:
	var count := _seal_count()
	_text("黔北纪念册     %d / 3" % count,ACCENT,28)
	if count == 3:
		_narrative_art("F07",230.0)
		_text("三枚印记 · 一路同行",PAPER,24)
		_text("书页留着阿岚的记号，仪表旁有周宁的笔迹。翻到最后一页，陈叔画了两支箭头，一支指向杭州，一支留在黔北。",MUTED,17)
	else:
		_text("到调查现场找三位朋友接取委托。集齐三枚纪念章，解锁同行纪念页。",MUTED,18)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",16)
	root_box.add_child(row)
	for place: String in errands:
		var data: Dictionary = errands[place]
		var done: bool = data.get("done",false)
		var card := _side_panel(row,260)
		card.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label(card,Errand.NAMES[place],PAPER,20)
		_label(card,"◆  " + Errand.SEALS[place] if done else "进度  %d / %d" % [data.get("count",0),5 if place == "farewell" else 3],ACCENT,21)
		if data.is_empty():
			_action_button(card,"前往现场",place)
		else:
			_action_button(card,"查看印章" if done else "继续委托","task_" + place)
	_choice("返回主线地图" if album_return == "errand" else "返回上一页",album_return if album_return != "errand" else "hub")

