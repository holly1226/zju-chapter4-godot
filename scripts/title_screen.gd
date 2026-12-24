extends Control

signal chosen(action: String)

const UI := preload("res://scripts/archive_ui.gd")
const ART := preload("res://assets/narrative/F01.png")
var view := Vector2.ZERO
var flakes: Array[Vector4] = []
var gusts: Array[Vector3] = []
var menu := VBoxContainer.new()
var shade := GradientTexture2D.new()
var elapsed := 0.0
var wind := 0.0


func _ready() -> void:
	clip_contents = true
	shade.gradient = Gradient.new()
	shade.gradient.offsets = PackedFloat32Array([0, 0.32, 0.55, 0.75, 1])
	shade.gradient.colors = PackedColorArray([Color("#21182a00"),Color("#21182a00"),Color("#25192d72"),Color("#211827cc"),Color("#211827ae")])
	shade.width = 512
	shade.height = 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 1940
	for i in 135:
		flakes.append(Vector4(rng.randf(),rng.randf(),rng.randf_range(0.35,1.0),rng.randf()*TAU))
	menu.add_theme_constant_override("separation", 17)
	menu.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(menu)
	_caption("第 四 章     ◆     1940 — 1946", 18, Color("#ffcf87"))
	_caption("从黔北到杭州", 58, Color("#fff1d1"))
	_caption("找出陪浙大师生走过西迁的物件，\n为它写一张展品题签。", 19, Color("#fff0db"))
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 6
	spacer.mouse_filter = MOUSE_FILTER_IGNORE
	menu.add_child(spacer)
	var start := _option(menu,"开始章节", "start")
	start.custom_minimum_size.y = 58
	start.add_theme_font_size_override("font_size",23)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	menu.add_child(row)
	_option(row,"史料来源","sources")
	_option(row,"动画：开" if UI.motion_enabled else "动画：关","toggle_motion")
	UI.audio_toggle(row,true)
	_option(row,"退出章节","quit")
	resized.connect(_layout)
	_layout()
	if UI.motion_enabled:
		var intro := create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		for item in menu.get_children():
			item.modulate.a = 0
			intro.tween_property(item,"modulate:a",1.0,0.52).set_delay(item.get_index()*0.085)
	set_process(UI.motion_enabled)


func _layout() -> void:
	menu.size = Vector2(394,0)
	var ratio := minf(size.x / 1280.0,size.y / 720.0)
	menu.scale = Vector2.ONE * ratio
	menu.position = Vector2(size.x * 0.762,size.y * 0.53) - menu.size * ratio * 0.5
	queue_redraw()


func _caption(value: String, points: int, color: Color) -> void:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color",color)
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_shadow_color",Color("#221422cc"))
	label.add_theme_constant_override("shadow_offset_y",3)
	label.add_theme_constant_override("shadow_outline_size",4)
	menu.add_child(label)


func _option(parent: Container, caption: String, action: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	UI.button_skin(button, action == "start")
	button.pressed.connect(func(): chosen.emit(action))
	parent.add_child(button)
	return button


func _gui_input(event: InputEvent) -> void:
	if UI.motion_enabled and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		ChapterAudio.play("spark",-10,randf_range(0.9,1.16))
		if gusts.size() >= 5:
			gusts.pop_front()
		gusts.append(Vector3(event.position.x,event.position.y,0))


func _process(delta: float) -> void:
	elapsed += delta
	var target := (get_local_mouse_position() / size * 2.0 - Vector2.ONE).clamp(-Vector2.ONE,Vector2.ONE)
	view = view.lerp(target,1.0-exp(-delta*4.0))
	wind = lerpf(wind,target.x*36.0,1.0-exp(-delta*2.0))
	for i in range(gusts.size()-1,-1,-1):
		gusts[i].z += delta
		if gusts[i].z >= 1.25:
			gusts.remove_at(i)
	for i in flakes.size():
		var f := flakes[i]
		f.x = wrapf(f.x + delta*(wind + 19*sin(elapsed+f.w))*f.z/size.x, -0.025,1.025)
		f.y = wrapf(f.y + delta*0.078*f.z,-0.025,1.025)
		flakes[i] = f
	queue_redraw()


func _draw() -> void:
	var zoom := 1.04 + 0.05*exp(-elapsed*1.7) if UI.motion_enabled else 1.0
	var extent := ART.get_size()*maxf(size.x/ART.get_width(),size.y/ART.get_height())*zoom
	var origin := (size-extent)*Vector2(0.24,0.5) - view*size*0.009
	draw_texture_rect(ART,Rect2(origin,extent),false)
	draw_texture_rect(shade,Rect2(Vector2.ZERO,size),false)
	for f in flakes:
		var point := Vector2(f.x,f.y)*size - view*15*f.z
		for gust in gusts:
			var offset := point - Vector2(gust.x,gust.y)
			var strength := sin(gust.z*PI/1.25)*exp(-offset.length_squared()/28000.0)
			point += (offset.normalized()*95 + Vector2(24,-38))*strength
		var alpha := 0.25 + f.z*0.5
		if menu.get_global_rect().has_point(point):
			alpha *= 0.22
		draw_circle(point,2.3*f.z,Color(1,0.98,0.93,alpha),true,-1,true)
