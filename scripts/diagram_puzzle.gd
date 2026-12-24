extends Control

signal solved

const UI := preload("res://scripts/archive_ui.gd")
const TILE := 97.0
const GRID := Vector2(4, 2) * TILE
const PORTS: Array[Vector2] = [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
const CELLS: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(2, 0), Vector2(2, 1), Vector2(3, 1)]
const CONNECTIONS: Array[Vector2i] = [Vector2i(3, 1), Vector2i(3, 0), Vector2i(2, 1), Vector2i(3, 2), Vector2i(0, 1), Vector2i(3, 1)]
const DIRECTIONS: Array[String] = ["上", "右", "下", "左"]

var _turns: Array[int]
var _buttons: Array[Button] = []
var _connected := 0
var _pulse := 0.0


func setup(turns: Array[int]) -> void:
	_turns = turns
	custom_minimum_size = Vector2(520, 300)
	for index in CELLS.size():
		var tile := Button.new()
		tile.flat = true
		tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tile.size = Vector2.ONE * TILE
		tile.pressed.connect(_turn.bind(index))
		add_child(tile)
		_buttons.append(tile)
	resized.connect(_layout)
	_layout()
	_refresh()


func _origin() -> Vector2:
	return (size - GRID) * 0.5


func _layout() -> void:
	for index in _buttons.size():
		_buttons[index].position = _origin() + CELLS[index] * TILE
	queue_redraw()


func _ports(index: int) -> Vector2i:
	return (CONNECTIONS[index] + Vector2i.ONE * _turns[index]) % Vector2i(4, 4)


func _refresh() -> void:
	_connected = 0
	for index in CELLS.size():
		var ports := _ports(index)
		var expected := CONNECTIONS[index]
		if index == _connected and (ports == expected or ports == Vector2i(expected.y, expected.x)):
			_connected += 1
		_buttons[index].accessibility_name = "图块 %d，连线朝%s和%s，按下旋转" % [index + 1, DIRECTIONS[ports.x], DIRECTIONS[ports.y]]
	if _connected == CELLS.size():
		for tile in _buttons:
			tile.disabled = true
	queue_redraw()


func _turn(index: int) -> void:
	ChapterAudio.play("tick",1,0.75)
	_turns[index] = (_turns[index] + 1) % 4
	_refresh()
	if _connected == CELLS.size():
		if UI.motion_enabled:
			create_tween().tween_method(_animate, 0.0, 1.0, 0.7)
		solved.emit()


func _animate(progress: float) -> void:
	_pulse = progress
	queue_redraw()


func _draw() -> void:
	if _turns.is_empty():
		return
	var origin := _origin()
	draw_style_box(UI.frame(Color("#203940"), Color("#698280"), 0), Rect2(Vector2.ZERO, size))
	for x in range(18, int(size.x), 26):
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color("#7eaaad24"), 1)
	for y in range(18, int(size.y), 26):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color("#7eaaad24"), 1)
	var wire := PackedVector2Array([origin + Vector2(-30, TILE * 1.5)])
	for index in CELLS.size():
		var tile := origin + CELLS[index] * TILE
		var center := tile + Vector2.ONE * TILE * 0.5
		var joined := index < _connected
		var ports := _ports(index)
		var line_color := UI.GOLD if joined else Color("#a3c9c0")
		draw_rect(Rect2(tile + Vector2.ONE * 3, Vector2.ONE * (TILE - 6)), Color("#334b4b") if joined else Color("#263f45"))
		draw_rect(Rect2(tile + Vector2.ONE * 3, Vector2.ONE * (TILE - 6)), Color("#66877c"), false, 1)
		var ends := PackedVector2Array([center + PORTS[ports.x] * TILE * 0.5, center, center + PORTS[ports.y] * TILE * 0.5])
		draw_polyline(ends, Color("#182625"), 12, true)
		draw_polyline(ends, line_color, 6, true)
		draw_circle(center, 7, line_color, false, 2, true)
		wire.append(center + PORTS[CONNECTIONS[index].x] * TILE * 0.5)
		wire.append(center)
		wire.append(center + PORTS[CONNECTIONS[index].y] * TILE * 0.5)
	var finish := origin + Vector2(GRID.x + 30, TILE * 1.5)
	wire.append(finish)
	draw_line(wire[0], wire[1], UI.GOLD, 6, true)
	draw_line(wire[-2], finish, UI.GOLD if _connected == CELLS.size() else Color("#a3c9c0"), 6, true)
	draw_circle(wire[0], 10, UI.GOLD, false, 3, true)
	draw_circle(finish, 10, UI.GOLD if _connected == CELLS.size() else Color("#a3c9c0"), false, 3, true)
	if _pulse > 0.0 and _pulse < 1.0:
		var position_on_wire := _pulse * (wire.size() - 1)
		var segment := int(position_on_wire)
		draw_circle(wire[segment].lerp(wire[segment + 1], fposmod(position_on_wire, 1)), 9, Color("#fff4ca"), true, -1, true)
