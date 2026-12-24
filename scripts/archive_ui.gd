extends RefCounted

const INK := Color("#251d29")
const PAPER := Color("#ffebc5")
const GOLD := Color("#e4b473")
const MUTED := Color("#d2bfae")
const GREEN := Color("#363349")
const LINE := Color("#986747")

static var motion_enabled := true


static func frame(fill: Color, edge: Color, padding := 14, radius := 4) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0.03, 0.06, 0.08, 0.25)
	style.shadow_size = 5
	style.border_width_bottom = 3
	style.shadow_offset = Vector2(0, 3)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style


static func paper_card(fill: Color = PAPER, edge: Color = GOLD, padding := 14) -> StyleBoxFlat:
	var style := frame(fill, edge, padding, 2)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 2
	style.border_width_bottom = 3
	style.shadow_color = Color("#101a1dcc")
	style.shadow_size = 7
	style.shadow_offset = Vector2(1, 4)
	return style


static func button_skin(button: Button, paper := false, selected := false) -> void:
	var fill := (Color("#f4cd8d") if selected else PAPER) if paper else Color("#493544")
	var ink := INK if paper else PAPER
	var edge := GOLD if selected else (Color("#ad905e") if paper else LINE)
	button.set_meta("trim", Color("#98452d") if paper else GOLD)
	button.queue_redraw()
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size", 17)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, ink)
	button.add_theme_color_override("font_disabled_color", MUTED)
	button.add_theme_stylebox_override("normal", paper_card(fill, edge, 9))
	button.add_theme_stylebox_override("hover", paper_card(fill.lightened(0.08), GOLD, 9))
	button.add_theme_stylebox_override("pressed", paper_card(fill.darkened(0.08), GOLD, 9))
	var focus := frame(Color.TRANSPARENT, Color("#bf623e") if paper else GOLD, 8, 0)
	focus.set_border_width_all(1)
	focus.shadow_size = 0
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("disabled", frame(INK, LINE.darkened(0.35), 8))
	# Bind once: puzzle refreshes repeatedly apply this skin.
	if not button.has_meta("motion_bound"):
		button.set_meta("motion_bound", true)
		if not button.has_meta("sound_toggle"):
			button.button_down.connect(ChapterAudio.click)
		button.draw.connect(_trim.bind(button))
		button.mouse_entered.connect(_button_feedback.bind(button, 1.009))
		button.mouse_exited.connect(_button_feedback.bind(button, 1.0))
		button.focus_entered.connect(_button_feedback.bind(button, 1.009))
		button.focus_exited.connect(_button_feedback.bind(button, 1.0))
		button.button_down.connect(_button_feedback.bind(button, 0.985))
		button.button_up.connect(_button_feedback.bind(button, 1.009))


static func audio_toggle(parent: Container, expand := false) -> void:
	var button := Button.new()
	button.text = "音效：开" if ChapterAudio.enabled else "音效：关"
	button.custom_minimum_size = Vector2(88,37)
	if expand:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.set_meta("sound_toggle",true)
	button_skin(button)
	button.pressed.connect(ChapterAudio.toggle.bind(button))
	parent.add_child(button)


static func _trim(button: Button) -> void:
	if button.disabled or button.size.x < 65:
		return
	var ink: Color = button.get_meta("trim")
	ink.a = 0.95 if button.is_hovered() else 0.68
	for corner in [Vector2(5,5), button.size - Vector2(5,5)]:
		var d := 1.0 if corner.x == 5 else -1.0
		button.draw_polyline(PackedVector2Array([corner + Vector2(0,9)*d, corner, corner + Vector2(14,0)*d]),ink,1.0,true)
		button.draw_rect(Rect2(corner + Vector2(4,4)*d - Vector2.ONE,Vector2(2,2)),ink)


static func _button_feedback(button: Button, factor: float) -> void:
	if not is_instance_valid(button) or not button.is_inside_tree():
		return
	if button.has_meta("motion_tween"):
		var old: Tween = button.get_meta("motion_tween")
		if old and old.is_valid():
			old.kill()
	button.pivot_offset = button.size * 0.5
	if not motion_enabled or button.disabled:
		button.scale = Vector2.ONE
		return
	var tween := button.create_tween()
	button.set_meta("motion_tween", tween)
	tween.tween_property(button, "scale", Vector2.ONE * factor, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func reveal(control: Control, duration := 0.20) -> void:
	if control.has_meta("reveal_tween"):
		var old: Tween = control.get_meta("reveal_tween")
		if old and old.is_valid():
			old.kill()
	control.modulate.a = 1.0
	if not motion_enabled:
		return
	control.modulate.a = 0.0
	var tween := control.create_tween()
	control.set_meta("reveal_tween", tween)
	tween.tween_property(control, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


static func illustration(parent: Control, texture: Texture2D) -> TextureRect:
	var background := TextureRect.new()
	background.texture = texture
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.clip_contents = true
	return background
