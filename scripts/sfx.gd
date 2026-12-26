extends Node
# Small sound effects generated at start-up, so no audio files are needed.

const RATE = 22050

var enabled = true
var players = {}


func _ready():
	_add("coin", [[988.0, 0.07], [1319.0, 0.14]], 0.35)
	_add("buy", [[523.0, 0.08], [659.0, 0.08], [784.0, 0.08], [1047.0, 0.2]], 0.35)
	_add("ready", [[784.0, 0.09], [1175.0, 0.18]], 0.25)
	_add("cook", [[220.0, 0.08], [330.0, 0.1]], 0.3)
	_add("stir", [[420.0, 0.04]], 0.18)
	_add("no", [[196.0, 0.12], [147.0, 0.18]], 0.3)
	_add("crow", [[620.0, 0.1], [470.0, 0.12], [620.0, 0.1], [430.0, 0.16]], 0.3)
	_add("moo", [[150.0, 0.18], [125.0, 0.22], [105.0, 0.3]], 0.45)
	_add("trumpet", [[300.0, 0.1], [420.0, 0.12], [560.0, 0.3], [480.0, 0.2]], 0.3)
	_add("drum", [[110.0, 0.09], [110.0, 0.09], [165.0, 0.07], [110.0, 0.09], [165.0, 0.07], [165.0, 0.07], [98.0, 0.2]], 0.55)


func _add(key, notes, volume):
	var data = PackedByteArray()
	for note in notes:
		var freq = note[0]
		var count = int(note[1] * RATE)
		var start = data.size()
		data.resize(start + count * 2)
		for i in range(count):
			var fade = 1.0 - float(i) / count
			var v = sin(TAU * freq * i / RATE) + 0.3 * sin(TAU * freq * 2.0 * i / RATE)
			data.encode_s16(start + i * 2, int(v * fade * volume * 24000.0))
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	var p = AudioStreamPlayer.new()
	p.stream = wav
	add_child(p)
	players[key] = p


func play(key):
	if enabled and players.has(key):
		players[key].play()
