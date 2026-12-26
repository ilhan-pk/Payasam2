extends SceneTree
# Saves screenshots into shots/. Needs a display and a Vulkan driver.
# godot --rendering-driver vulkan -s res://tests/shots.gd

var main
var t = 0.0
var step = 0


func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	main = load("res://main.tscn").instantiate()
	main.test_mode = true
	root.add_child(main)


func _shot(file_name):
	root.get_texture().get_image().save_png("res://shots/%s.png" % file_name)


func _process(delta):
	t += minf(delta, 0.1)
	if step == 0 and t > 2.0:
		_shot("1_shop_front")
		main._start_playing()
		for i in range(4):
			main.game.spawn_customer(6)
		step = 1
		t = 0.0
	elif step == 1 and t > 3.0:
		_shot("2_first_person")
		main.game.money = 100000
		for i in range(3):
			main.game.expand_shop()
		step = 2
		t = 0.0
	elif step == 2 and t > 2.0:
		_shot("3_big_shop")
		print("SHOTS OK")
		return true
	return false
