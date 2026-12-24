extends Control

signal inspected(index: int)

const ROOM_SIZE := Vector2(770, 404)
const WALK_AREA := Rect2(33, 315, 704, 68)
const WALK_SPEED := 560.0
const HOVER_TIME := 0.48
const UI := preload("res://scripts/archive_ui.gd")
const GOLD := UI.GOLD
const INK := UI.INK
const PAPER := UI.PAPER
const WOOD := Color("#865945")
const BACKDROPS := {
	"library": "res://assets/library.jpg",
	"lab": "res://assets/lab.jpg",
	"farewell": "res://assets/farewell.jpg",
}

var _location := ""
var _glow: Array[float] = []
var _backdrop: Texture2D
var _hotspots: Array = []
var _visited: Dictionary
var _buttons: Array[Button] = []
var _labels: Array[Label] = []
var _player := Vector2(385, 335)
var _destination := _player
var _pending := -1
var _hovered := -1
var _pointer_point := Vector2.ZERO
var _pointer_driving := false
var _hover_elapsed := 0.0
var _hover_read := false
var _last_read := -1
var _desk_has_book := false
var _scale := 1.0
var _origin := Vector2.ZERO
const ATLAS := preload("res://assets/scholars.png")
const PORTRAITS := {"library": Rect2(128,0,445,724), "lab": Rect2(650,0,320,724), "farewell": Rect2(1190,0,328,724)}
var _foot_distance := 0.0
var _right_foot := false
var _stride := 0.0
var _left := false
var _walking := false
var _walk_velocity := Vector2.ZERO


func setup(location: String, hotspots: Array, visited: Dictionary) -> void:
	_location = location
	_backdrop = load(BACKDROPS[location])
	_hotspots = hotspots
	_glow.resize(hotspots.size())
	_glow.fill(0.0)
	_visited = visited
	custom_minimum_size = Vector2(470, 404)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for index in _hotspots.size():
		var button := Button.new()
		button.flat = true
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(_approach.bind(index))
		add_child(button)
		_buttons.append(button)

		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		label.offset_top = -27
		label.add_theme_color_override("font_color", PAPER)
		button.add_child(label)
		_labels.append(label)
	refresh()
	resized.connect(_layout)
	_layout()


func _ready() -> void:
	get_window().focus_exited.connect(_stop_following)
	get_window().mouse_exited.connect(_stop_following)


func show_catalog_book() -> void:
	_desk_has_book = true
	queue_redraw()


func refresh() -> void:
	for index in _hotspots.size():
		var hotspot: Dictionary = _hotspots[index]
		var checked := _visited.has(hotspot["id"])
		_labels[index].text = ("✓ " if checked else "") + hotspot["name"]
		_buttons[index].accessibility_name = hotspot["name"] + ("，已调查" if checked else "")
	queue_redraw()


func _layout() -> void:
	_scale = maxf(0.01, minf(size.x / ROOM_SIZE.x, size.y / ROOM_SIZE.y))
	_origin = (size - ROOM_SIZE * _scale) * 0.5
	for index in _buttons.size():
		var frame := _hotspot_rect(index)
		_buttons[index].position = _origin + frame.position * _scale
		_buttons[index].size = frame.size * _scale
		_labels[index].add_theme_font_size_override("font_size", roundi(17 * _scale))
		_labels[index].offset_top = -29 * _scale
	queue_redraw()


func _approach_point(index: int) -> Vector2:
	return Vector2(ROOM_SIZE.x * (index + 0.5) / _hotspots.size(), WALK_AREA.position.y + 5)


func _hotspot_rect(index: int) -> Rect2:
	return Rect2(_approach_point(index).x - 58, 118, 116, 145)


func _approach(index: int) -> void:
	_pending = index
	_destination = _approach_point(index)


func _stop_following() -> void:
	_pointer_driving = false
	_hovered = -1
	_hover_elapsed = 0.0
	_hover_read = false
	if _pending == -1:
		_destination = _player
	_walk_velocity = Vector2.ZERO
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not event is InputEventMouseMotion:
		return
	var local := make_canvas_position_local(event.position)
	_pointer_point = (local - _origin) / _scale
	if not Rect2(Vector2.ZERO, ROOM_SIZE).has_point(_pointer_point):
		if _pointer_driving:
			_stop_following()
		return
	_pointer_driving = true
	var hovered := -1
	for index in _hotspots.size():
		if _hotspot_rect(index).has_point(_pointer_point):
			hovered = index
			break
	if hovered != _hovered:
		_hovered = hovered
		_hover_elapsed = 0.0
		_hover_read = false
		queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		var index := _nearby_hotspot()
		if index >= 0:
			_pending = -1
			_destination = _player
			_inspect(index)
			get_viewport().set_input_as_handled()


func _nearby_hotspot() -> int:
	for index in _hotspots.size():
		if _player.distance_to(_approach_point(index)) < 45:
			return index
	return -1


func _inspect(index: int) -> void:
	_last_read = index
	if _hovered == index:
		_hover_read = true
	queue_redraw()
	inspected.emit(index)


func _process(delta: float) -> void:
	var nearby := _nearby_hotspot()
	for i in _glow.size():
		var target := 1.0 if i == _hovered or i == _pending or i == nearby else 0.0
		if _glow[i] != target:
			_glow[i] = move_toward(_glow[i], target, delta * 6.0) if UI.motion_enabled else target
			queue_redraw()
	var direction := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))
		- float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
		- float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	)
	var previous := _player
	var desired_velocity := Vector2.ZERO
	if direction != Vector2.ZERO:
		_pending = -1
		if _pointer_driving:
			_stop_following()
		desired_velocity = direction.normalized() * WALK_SPEED * 0.64
		_destination = _player
	elif _pending >= 0:
		var before := _player
		_advance(delta)
		desired_velocity = (_player - before) / maxf(delta, 0.001)
		if _player.distance_to(_destination) < 1.0:
			_player = _destination
			var index := _pending
			_pending = -1
			_inspect(index)
	elif _pointer_driving:
		_follow_pointer(delta)
	else:
		_walk_velocity = _walk_velocity.move_toward(Vector2.ZERO, WALK_SPEED * 2.8 * delta)
	if direction != Vector2.ZERO:
		_walk_velocity = _walk_velocity.move_toward(desired_velocity, WALK_SPEED * 4.0 * delta)
		_player = (_player + _walk_velocity * delta).clamp(WALK_AREA.position, WALK_AREA.end)
	_walking = previous != _player
	if _walking:
		if absf(previous.x - _player.x) > 0.01:
			_left = _player.x < previous.x
		var traveled := previous.distance_to(_player)
		_stride += traveled * 0.065
		_foot_distance += traveled
		if _foot_distance >= 96.0:
			_foot_distance = fmod(_foot_distance,96.0)
			_right_foot = not _right_foot
			ChapterAudio.play("step_a" if _right_foot else "step_b",-6,randf_range(0.94,1.07))
		queue_redraw()


func _advance(delta: float) -> void:
	var distance := _player.distance_to(_destination)
	var speed := minf(WALK_SPEED, maxf(55.0, distance * 11.0))
	_player = _player.move_toward(_destination, speed * delta)


func _follow_pointer(delta: float) -> void:
	if _hovered >= 0:
		_destination = _approach_point(_hovered)
	else:
		_destination = _pointer_point.clamp(WALK_AREA.position, WALK_AREA.end)
	_advance(delta)
	if _hovered >= 0 and not _hover_read and _player.distance_squared_to(_destination) <= 16.0:
		_hover_elapsed += delta
		queue_redraw()
		if _hover_elapsed >= HOVER_TIME:
			_inspect(_hovered)


func _draw() -> void:
	draw_set_transform(_origin, 0, Vector2.ONE * _scale)
	_draw_background()
	var nearby := _nearby_hotspot()
	for index in _hotspots.size():
		var hotspot: Dictionary = _hotspots[index]
		var center := _approach_point(index).x
		var checked := _visited.has(hotspot["id"])
		var glow := _glow[index]
		var frame := _hotspot_rect(index)
		if glow > 0.0:
			draw_rect(frame, Color(GOLD, glow * 0.13))
			var box := frame.grow(4.0 * (1.0 - glow))
			for d in [Vector2.ONE, -Vector2.ONE, Vector2(1,-1), Vector2(-1,1)]:
				var corner: Vector2 = box.get_center() - box.size * d * 0.5
				draw_polyline(PackedVector2Array([corner + Vector2(0,16*d.y),corner,corner + Vector2(16*d.x,0)]),Color(GOLD,glow),2.0,true)
		_draw_object(hotspot["art"], Vector2(center, 220))
		draw_rect(Rect2(center - 58, 234, 116, 29), INK)
		draw_line(Vector2(center - 58, 263), Vector2(center + 58, 263), Color("#a5c4ab") if checked else GOLD, 2)
		if index == _hovered and _hover_elapsed > 0.0 and not _hover_read:
			var fraction := clampf(_hover_elapsed / HOVER_TIME, 0.0, 1.0)
			draw_rect(Rect2(frame.position.x, frame.end.y - 4, frame.size.x * fraction, 4), Color("#fff2bd"))
		elif index == _last_read:
			draw_circle(Vector2(center + 47, 244), 3, GOLD, true, -1, true)
	if _pointer_driving and _hovered == -1 and _player.distance_to(_destination) > 12:
		draw_arc(_destination, 11, 0, TAU, 20, Color("#f4ead79c"), 1.2, true)
	_draw_person(_player, true)
	if nearby >= 0 and _pending == -1 and not _pointer_driving:
		var prompt := _player + Vector2(25, -32)
		draw_circle(prompt, 12, INK, true, -1, true)
		draw_string(get_theme_default_font(), prompt + Vector2(-5, 6), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GOLD)


func _draw_background() -> void:
	var bounds := Rect2(Vector2.ZERO, ROOM_SIZE)
	draw_texture_rect(_backdrop, bounds, false)
	draw_rect(bounds, Color("#1b2d2b28"))
	draw_rect(bounds, Color("#a89671"), false, 2)


func _draw_object(art: String, at: Vector2) -> void:
	match art:
		"books", "files":
			draw_rect(Rect2(at + Vector2(-42, -91), Vector2(84, 91)), WOOD)
			for row in [Vector2(-36, -83), Vector2(-36, -43)]:
				draw_rect(Rect2(at + row, Vector2(72, 34)), INK)
				for j in range(7):
					var spine := Color("#bf9a61") if (j + int(row.y)) % 3 == 0 else Color("#7e9d8d")
					var shift := Vector2(4 + j * 9, 4 + j % 3 * 4)
					draw_rect(Rect2(at + row + shift, Vector2(7, 34 - shift.y)), spine)
		"desk", "bench", "machine":
			var worktop := WOOD if art == "desk" else Color("#6b7570")
			draw_rect(Rect2(at + Vector2(-49, -31), Vector2(98, 12)), worktop)
			for offset in [-40, 33]:
				draw_rect(Rect2(at + Vector2(offset, -20), Vector2(7, 20)), worktop.darkened(0.18))
			if art == "machine":
				draw_rect(Rect2(at + Vector2(-38, -63), Vector2(77, 32)), Color("#9eab9d"))
				for offset in [-21, 22]:
					draw_circle(at + Vector2(offset, -61), 19, INK, true, -1, true)
					draw_circle(at + Vector2(offset, -61), 12, Color("#789087"), true, -1, true)
					draw_circle(at + Vector2(offset, -61), 4, GOLD, true, -1, true)
			else:
				draw_rect(Rect2(at + Vector2(-32, -45), Vector2(65, 14)), PAPER)
				draw_line(at + Vector2(-20, -38), at + Vector2(25, -38), WOOD, 2)
				if art == "desk" and _desk_has_book:
					draw_rect(Rect2(at + Vector2(-12, -53), Vector2(35, 20)), Color("#496a58"))
					draw_rect(Rect2(at + Vector2(-8, -50), Vector2(27, 14)), GOLD, false, 1)
				if art == "bench":
					draw_line(at + Vector2(27, -47), at + Vector2(27, -77), Color("#9eab9d"), 5)
					draw_circle(at + Vector2(27, -78), 12, GOLD, true, -1, true)
		"guide":
			_draw_person(at, false)
		"crate":
			draw_rect(Rect2(at + Vector2(-45, -54), Vector2(90, 54)), WOOD)
			draw_rect(Rect2(at + Vector2(-40, -49), Vector2(80, 44)), Color("#bd9871"), false, 3)
			draw_line(at + Vector2(-38, -47), at + Vector2(38, -7), Color("#bd9871"), 6)
			draw_rect(Rect2(at + Vector2(-17, -35), Vector2(36, 21)), PAPER)
		_:
			var sheet := Color("#dca174") if art == "thanks" else PAPER
			draw_rect(Rect2(at + Vector2(-6, -83), Vector2(12, 83)), WOOD)
			draw_rect(Rect2(at + Vector2(-42, -84), Vector2(84, 63)), WOOD.darkened(0.18))
			draw_rect(Rect2(at + Vector2(-35, -77), Vector2(70, 49)), sheet)
			for y in [-65, -55, -45]:
				draw_line(at + Vector2(-24, y), at + Vector2(24, y), WOOD, 2)


# Three-head-tall game sprites; colours and silhouettes follow the narrative art.
func _draw_person(at: Vector2, player: bool) -> void:
	var src: Rect2 = Rect2(1720,0,320,724) if player else PORTRAITS[_location]
	var moving := player and _walking and UI.motion_enabled
	var height := 95.0 if player else 119.0
	var width := height * src.size.x / src.size.y
	var anchor := 0.36 if not player and _location == "library" else 0.5
	var lift := absf(sin(_stride)) * 4.0 if moving else 0.0
	var sway := sin(_stride) * 0.045 if moving else 0.0
	var facing := -1.0 if (player and _left) or (not player and _player.x < at.x) else 1.0
	draw_set_transform(_origin + at * _scale, 0, Vector2(1,0.24) * _scale)
	draw_circle(Vector2.ZERO, 23, Color("#27131c88"), true, -1, true)
	draw_set_transform(_origin + (at - Vector2(0,lift)) * _scale, sway, Vector2(facing,1) * _scale)
	draw_texture_rect_region(ATLAS, Rect2(-width * anchor,-height,width,height),src)
	draw_set_transform(_origin, 0, Vector2.ONE * _scale)
