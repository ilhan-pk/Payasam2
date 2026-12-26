extends Node
# Sound effects and background loops from assets/sounds. Any file can be
# replaced with a real recording of the same name (see tools/make_assets.py).

const ONCE = ["coin", "buy", "ready", "cook", "stir", "pour", "no", "crow", "moo", "trumpet", "drum", "horn"]
const LOOPS = {"street": -8.0, "boil": -10.0, "rain": -6.0}

var enabled = true
var players = {}
var wanted = {}


func _ready():
	for key in ONCE:
		var p = _player(key)
		p.max_polyphony = 3
	for key in LOOPS:
		var p = _player(key)
		p.volume_db = LOOPS[key]
		var wav = p.stream
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = int(wav.get_length() * wav.mix_rate)


func _player(key):
	var p = AudioStreamPlayer.new()
	p.stream = load("res://assets/sounds/%s.wav" % key)
	add_child(p)
	players[key] = p
	return p


func play(key):
	if enabled and players.has(key):
		var p = players[key]
		# a little variety, so repeats do not sound mechanical
		p.pitch_scale = randf_range(0.95, 1.05)
		p.play()


func loop(key, on):
	var should = on and enabled
	if should != wanted.get(key, false):
		wanted[key] = should
		if should:
			players[key].play()
		else:
			players[key].stop()
