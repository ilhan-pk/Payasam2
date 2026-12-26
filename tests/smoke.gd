extends SceneTree
# Runs through every stage, upgrade, customer and event without a screen.
# godot --headless -s res://tests/smoke.gd

const Data = preload("res://scripts/data.gd")
const EVENTS = ["bus", "crow", "rain", "wedding", "elephant", "cow", "powercut"]

var main
var frame = 0


func _initialize():
	main = load("res://main.tscn").instantiate()
	main.test_mode = true
	root.add_child(main)


func _play(game, seconds):
	main.world.show_left = 0.0
	main.world.hold_front = false
	main.world.blend = 0.0
	game.paused = false
	var t = 0.0
	while t < seconds:
		game._process(0.25)
		t += 0.25


func _process(_delta):
	frame += 1
	if frame < 3:
		return false
	var game = main.game
	var kinds = Data.PEOPLE.size()
	if frame == 3:
		main._start_playing()
		_play(game, 3.0)
		for c in game.customers:
			game.serve(c)
	elif frame == 6:
		main.overlay.tap(Vector2(640, 500))
		game.money = 10000000
		for i in range(3):
			game.expand_shop()
		for key in Data.ORDER:
			game.unlock_variety(key)
		for key in Data.UPGRADES:
			for i in range(Data.UPGRADES[key]["costs"].size()):
				game.buy_upgrade(key)
		main._open_drawer("upgrades")
	elif frame == 9:
		main._toggle_quality()
		main._toggle_quality()
		main._open_drawer("grow")
	elif frame == 12:
		main._close_drawer()
		game.day_time = 0.0
	elif frame >= 15 and frame < 15 + kinds:
		game.customers = []
		game.spawn_customer(6, frame - 15)
		game.pick_topping("pazham")
		_play(game, 2.0)
	elif frame >= 40 and frame < 40 + EVENTS.size() * 3:
		var i = (frame - 40) / 3
		if (frame - 40) % 3 == 0:
			game.day_time = 0.0
			game.start_event(EVENTS[i])
			_play(game, 2.0)
		elif (frame - 40) % 3 == 2:
			main.overlay.tap(Vector2(200, 400))
			game.shoo()
			game.deliver_wedding()
			_play(game, 50.0)
	elif frame == 70:
		game.day_time = 999.0
		_play(game, 2.0)
	elif frame == 74:
		main._next_day()
		game.day = 5
		main.world.shop_sig = ""
		_play(game, 40.0)
	elif frame == 80:
		print("served=%d day=%d customers=%d" % [game.served, game.day, game.customers.size()])
		print("SMOKE OK")
		return true
	return false
