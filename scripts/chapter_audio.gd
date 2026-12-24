extends Node

# The imported voice clips are short, mono PCM16 bleeps at 24 kHz.
const RATE := 24000
var VOICES := {
	"library": load("res://assets/audio/alan.wav"),
	"lab": load("res://assets/audio/zhou.wav"),
	"farewell": load("res://assets/audio/chen.wav"),
	"visitor": load("res://assets/audio/visitor.wav"),
}
const PACE := {"library": 0.105, "lab": 0.098, "farewell": 0.143, "visitor": 0.128}
var FX := {
	"click": load("res://assets/audio/click.wav"),
	"tick": load("res://assets/audio/tick.wav"),
	"paper": load("res://assets/audio/paper.wav"),
	"flip": load("res://assets/audio/flip.wav"),
	"step_a": load("res://assets/audio/step_a.wav"),
	"step_b": load("res://assets/audio/step_b.wav"),
	"stamp": load("res://assets/audio/stamp.wav"),
	"bell": load("res://assets/audio/bell.wav"),
	"spark": load("res://assets/audio/spark.wav"),
}

var enabled := true
var voice := AudioStreamPlayer.new()
var players: Array[AudioStreamPlayer] = []
var last_played := {}
var syllables := {}
var next_player := 0
var generation := 0


func _ready() -> void:
	get_tree().auto_accept_quit = false
	add_child(voice)
	voice.volume_db = -4.0
	for i in 8:
		var player := AudioStreamPlayer.new()
		add_child(player)
		players.append(player)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		shutdown()


var closing := false


func shutdown() -> void:
	if closing:
		return
	closing = true
	enabled = false
	generation += 1
	hush()
	for player in players:
		player.stop()
	# Let the mixer release its active streams before the tree is destroyed.
	await get_tree().create_timer(0.12,true,false,true).timeout
	get_tree().quit()


func toggle(button: Button) -> void:
	if closing:
		return
	enabled = not enabled
	button.text = "音效：开" if enabled else "音效：关"
	generation += 1
	if enabled:
		play("spark",-5)
	else:
		hush()
		for player in players:
			player.stop()


func play(key: String, db := 0.0, pitch := 1.0) -> void:
	if not enabled:
		return
	var now := Time.get_ticks_msec()
	if now - int(last_played.get(key,-1000)) < 55:
		return
	last_played[key] = now
	var player := players[next_player]
	next_player = (next_player + 1) % players.size()
	player.stream = FX[key]
	player.volume_db = db
	player.pitch_scale = pitch
	player.play()


func click() -> void:
	play("click",-6.0,randf_range(0.94,1.07))


func result(ok: bool, award := false) -> void:
	if not enabled:
		return
	if not ok:
		play("click",0.0,0.68)
		play("tick",-1.0,0.52)
	elif award:
		var current := generation
		play("stamp")
		await get_tree().create_timer(0.14).timeout
		if generation == current:
			play("bell",-2)
			await get_tree().create_timer(0.15).timeout
			if generation == current:
				play("spark",-4)
	else:
		play("spark",-4,0.88)


func hush() -> void:
	voice.stop()


func say(who: String, line: String) -> void:
	hush()
	if not enabled or line.is_empty():
		return
	voice.stream = phrase(who,line)
	voice.play()


# Render a single line as one PCM buffer. Pauses stay precise even on slow frames.
func phrase(who: String, line: String) -> AudioStreamWAV:
	var out := PackedByteArray()
	out.resize(roundi(RATE*0.075)*2)
	var phrase_text := ""
	for ch in line + "。":
		if ch in "‘’“”「」 ":
			continue
		if ch not in "，。、？！；：…,.?!\n":
			phrase_text += ch
			continue
		if phrase_text.is_empty():
			continue
		var stride := 1 if phrase_text.length() <= 4 else 2
		var count := ceili(float(phrase_text.length())/stride)
		for i in count:
			var step := (phrase_text.unicode_at(i*stride) + i*3) % 6 - 2
			if i == count-1:
				step = 6 if ch in "？?" else (3 if ch in "！!" else (-4 if ch in "。." else 1))
			elif i == count-2 and ch in "？?":
				step = 2
			elif i == 0:
				step = 1
			var unit := _unit(who,step)
			var pos := out.size()
			out.append_array(unit)
			var gap := float(PACE[who]) + (0.024 if i%3 == 1 else 0.0)
			out.resize(maxi(out.size()+480,pos+roundi(RATE*gap)*2))
		out.resize(out.size()+roundi(RATE*(0.15 if ch in "。！？?!" else 0.08))*2)
		phrase_text = ""
	var stream := AudioStreamWAV.new()
	stream.mix_rate = RATE
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.data = out
	return stream


func _unit(who: String, step: int) -> PackedByteArray:
	var key := who + str(step)
	if not syllables.has(key):
		var sample: AudioStreamWAV = VOICES[who]
		if sample.format != AudioStreamWAV.FORMAT_16_BITS or sample.stereo or sample.mix_rate != RATE:
			push_error("Voice samples require uncompressed 24 kHz mono PCM16.")
			return PackedByteArray()
		var src := sample.data
		var speed := pow(2.0,step/12.0)
		var frames := floori((src.size()/2-1)/speed)
		var pcm := PackedByteArray()
		pcm.resize(frames*2)
		for i in frames:
			var at := i*speed
			var a := floori(at)
			var v := lerpf(src.decode_s16(a*2),src.decode_s16(a*2+2),at-a)
			pcm.encode_s16(i*2,roundi(v))
		syllables[key] = pcm
	return syllables[key]
