extends Node3D
# The 3D street, the shop, and the first person camera.
# The counter is at z = 0. You stand at +Z and customers stand at -Z.

const Data = preload("res://scripts/data.gd")
const Kit = preload("res://scripts/kit.gd")
const Models = preload("res://scripts/models.gd")
const Baker = preload("res://scripts/baker.gd")
const City = preload("res://scripts/city.gd")

const EYE = 2.35
const START_PITCH = -0.31
const FRONT_POS = Vector3(0, 3.0, -10.5)
const SIDE_POS = Vector3(10.0, 7.5, -2.0)
const FRONT_PITCH = -0.24
# direction towards the low evening sun
const SUN_DIR = Vector3(-0.7, 0.3, 0.55)
const SKY = preload("res://shaders/sky.gdshader")

var game
var camera
var sun
var env
var sky_mat
var sky_key = ""
var fill
var front_fill
var stove_light
var probe
var road_mats = []
var far_sun
var city
var city_stage = -1
var walkers = []
var traffic2
var baked_light
var render_scale = 1.0
var fps_wait = 3.0
var lorry
var palms = []
var birds = []
var puffs = []
var butterflies = []
var shop
var shop_sig = ""
var pots = {}
var people = {}
var helper
var gear
var keeper
var cow
var elephant
var bus
var crow
var traffic
var bridge_auto
var boat
var rain_root
var drops = []
var pookalam
var hands
var ladle
var glass
var held = {}
var clock = 0.0
var swing = 0.0
var give = 0.0

# first person
var walk_pos = Vector3(0, EYE, 2.0)
var yaw = 0.0
var pitch = START_PITCH
var move = Vector2.ZERO

# outside "show off the shop" camera
var hold_front = false
var show_left = 0.0
var blend = 0.0


func _ready():
	_build_sky()
	_build_street()
	_build_clutter()
	_build_probe()
	_build_events()
	_build_camera()
	rebuild_if_needed()
	apply_quality()
	game.served_one.connect(func(): give = 1.0)
	game.stirred.connect(func(): swing = 1.0)


func showing():
	return hold_front or show_left > 0.0 or blend > 0.01


func show_shop(seconds):
	show_left = seconds


func look(delta_pixels):
	yaw = clampf(yaw - delta_pixels.x * 0.0035, -0.95, 0.95)
	pitch = clampf(pitch - delta_pixels.y * 0.0030, -0.8, 0.14)


# ---------- static scenery ----------

func _build_sky():
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = SKY
	sky_mat.set_shader_parameter("sun_dir", SUN_DIR)
	sky_mat.set_shader_parameter("cloud_tex", Kit.textures()["grime"])
	var sky = Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64

	var we = WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a9bde0")
	env.ambient_light_energy = 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# film look
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 4.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color("#dcc6ae")
	env.fog_density = 0.005
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.04
	# teal in the shadows, warm cream in the highlights
	var grade = Gradient.new()
	grade.offsets = PackedFloat32Array([0.0, 0.25, 0.55, 0.8, 1.0])
	grade.colors = PackedColorArray([Color(0.015, 0.03, 0.045), Color(0.23, 0.25, 0.27),
		Color(0.57, 0.55, 0.52), Color(0.84, 0.80, 0.75), Color(1.0, 0.96, 0.89)])
	var lut = GradientTexture1D.new()
	lut.gradient = grade
	env.adjustment_color_correction = lut
	we.environment = env
	add_child(we)

	# The sun is a far away spotlight, set low, with filtered soft shadows.
	sun = SpotLight3D.new()
	sun.spot_range = 100.0
	sun.spot_angle = 30.0
	sun.spot_attenuation = 0.0
	sun.spot_angle_attenuation = 0.15
	sun.light_color = Color("#ffbe6a")
	sun.light_energy = 2.3
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.6
	add_child(sun)
	var target = Vector3(0, 1.0, -4.0)
	sun.look_at_from_position(target + SUN_DIR.normalized() * 45.0, target, Vector3.UP)

	sun.light_cull_mask = 1
	# the distant town gets its own wide sun without shadows
	far_sun = SpotLight3D.new()
	far_sun.spot_range = 200.0
	far_sun.spot_angle = 62.0
	far_sun.spot_attenuation = 0.0
	far_sun.spot_angle_attenuation = 0.1
	far_sun.light_cull_mask = 2
	add_child(far_sun)
	var middle = Vector3(0, 0, -14.0)
	far_sun.look_at_from_position(middle + SUN_DIR.normalized() * 70.0, middle, Vector3.UP)

	fill = _lamp(Vector3(4.0, 3.0, -3.5), Color("#9db4ff"), 0.45, 12.0)
	front_fill = _lamp(Vector3(-2.0, 3.0, -6.0), Color("#ffd0a0"), 0.0, 14.0)
	stove_light = _lamp(Vector3(0, 1.7, 0.5), Color("#ff8a2a"), 0.0, 3.5)


func _lamp(pos, color, energy, reach):
	var l = OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	add_child(l)
	return l


func apply_quality():
	var high = game.high_quality
	sun.shadow_enabled = high
	env.glow_enabled = high
	probe.visible = high
	var view = get_viewport()
	view.msaa_3d = Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED
	render_scale = 1.0 if high else 0.75
	view.scaling_3d_scale = render_scale
	_apply_bake()
	view.positional_shadow_atlas_size = 4096
	view.set_positional_shadow_atlas_quadrant_subdiv(0, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1)


# In Fast mode the live sun shadows are off, so the baked ones stand in.
func _apply_bake():
	Kit.set_bake(baked_light, 0.0 if game.high_quality else 1.0)


# Lowers the 3D resolution a little when the phone struggles, and restores it.
func _keep_smooth(delta):
	fps_wait -= delta
	if fps_wait > 0.0:
		return
	fps_wait = 2.0
	var fps = Engine.get_frames_per_second()
	var high = game.high_quality
	if fps < 45:
		render_scale -= 0.05
	elif fps > 56:
		render_scale += 0.05
	render_scale = clampf(render_scale, 0.7 if high else 0.6, 1.0 if high else 0.8)
	get_viewport().scaling_3d_scale = render_scale


# Rusty drums, tar, gravel, sacks, poles and posters.
func _build_clutter():
	Kit.use("tin")
	var drums = [[Vector3(5.6, 0, -2.3), Color("#1864ab")], [Vector3(6.3, 0, -2.9), Color("#2b2b2e")], [Vector3(6.4, 0, -1.9), Color("#a61e1e")]]
	for d in drums:
		var at = d[0]
		Kit.contact(self, at + Vector3(0, 0.02, 0), 1.1, 1.1, 0.7)
		Kit.cyl(self, 0.32, 0.32, 0.9, at + Vector3(0, 0.45, 0), d[1], 16)
		for y in [0.2, 0.68]:
			Kit.ring(self, 0.31, 0.35, at + Vector3(0, y, 0), d[1].darkened(0.3))
	Kit.text(self, "ടാർ", Vector3(6.3, 0.55, -2.57), 0.24, Color("#ffd43b"))
	Kit.use("road")
	Kit.cyl(self, 0.75, 0.75, 0.012, Vector3(6.0, 0.012, -2.7), Color("#0b0b0c"), 20)
	Kit.use("ground")
	Kit.contact(self, Vector3(-8.0, 0.02, -2.0), 2.6, 2.6, 0.6)
	Kit.cyl(self, 0.05, 1.0, 0.75, Vector3(-8.0, 0.37, -2.0), Color("#8a8d91"), 11)
	Kit.use("cloth")
	for spot in [Vector3(-5.1, 0.2, -1.1), Vector3(-5.6, 0.2, -0.7), Vector3(-5.3, 0.52, -0.9)]:
		Kit.ball(self, 0.32, spot, Color("#b59a6a"), Vector3(1.25, 0.65, 0.9))
	Kit.contact(self, Vector3(-5.3, 0.02, -0.9), 1.6, 1.3, 0.6)
	Kit.use("wall")
	for x in [-8.6, 8.6]:
		Kit.cyl(self, 0.11, 0.16, 5.2, Vector3(x, 2.6, -14.2), Color("#77736c"), 8)
		Kit.box(self, Vector3(1.0, 0.08, 0.1), Vector3(x, 4.8, -14.2), Color("#55514b"))
		Kit.contact(self, Vector3(x, 0.1, -14.2), 0.9, 0.9, 0.7)
	Kit.use("plain")
	for k in [-0.4, 0.0, 0.4]:
		Kit.box(self, Vector3(17.2, 0.015, 0.015), Vector3(0, 4.62 + absf(k) * 0.4, -14.2 + k), Color("#141414"))
	Kit.use("paint")
	for x in [-7.2, 7.2]:
		Kit.box(self, Vector3(0.7, 0.9, 0.02), Vector3(x, 1.7, -14.69), Color("#e8d8a8"))
		Kit.text(self, "ഉത്സവം", Vector3(x, 1.9, -14.66), 0.17, Color("#c92a2a"))
		Kit.text(self, "നാളെ!", Vector3(x, 1.55, -14.66), 0.17, Color("#1c1c1c"))
	# gaps: under the counter, shop fronts and bridge pillars
	Kit.contact(self, Vector3(0, 0.02, 0.0), 8.2, 1.9, 0.75, 0.8)
	for i in range(5):
		Kit.contact(self, Vector3((i - 2) * 4.6, 0.11, -18.9), 4.6, 1.3, 0.7, 0.8)
	for x in [-7.2, 7.2]:
		Kit.contact(self, Vector3(x, 0.02, -15.4), 1.9, 2.4, 0.75, 0.7)
	Kit.use("paint")


func _build_probe():
	# one-time reflection of the street for the wet road and brass pots
	probe = ReflectionProbe.new()
	probe.position = Vector3(0, 2.8, -9.0)
	probe.size = Vector3(34.0, 9.0, 28.0)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.box_projection = true
	probe.intensity = 0.8
	probe.max_distance = 40.0
	add_child(probe)


func _build_street():
	# ground, road and footpaths
	Kit.use("ground")
	Kit.box(self, Vector3(60, 0.2, 33), Vector3(0, -0.12, -5.5), Color("#9c8468"))
	Kit.use("road")
	var road = Kit.box(self, Vector3(60, 0.02, 10.2), Vector3(0, -0.005, -8.5), Color("#3a3d42"))
	road_mats = [road.material_override]
	Kit.use("paint")
	for i in range(-11, 12):
		Kit.box(self, Vector3(1.2, 0.02, 0.14), Vector3(i * 2.6, 0.008, -8.5), Color("#ffd43b"))
	for z in [-3.65, -13.35]:
		Kit.box(self, Vector3(60, 0.02, 0.1), Vector3(0, 0.008, z), Color("#f8f9fa"))
	Kit.use("ground")
	Kit.box(self, Vector3(60, 0.12, 5.6), Vector3(0, 0.04, -16.4), Color("#8d8f93"))
	# tiled floor inside your shop
	Kit.use("wall")
	for ix in range(10):
		for iz in range(4):
			var tile = Color("#b9a58a") if (ix + iz) % 2 == 0 else Color("#8f5b41")
			Kit.box(self, Vector3(0.79, 0.02, 0.73), Vector3(-3.6 + ix * 0.8, -0.005, 0.8 + iz * 0.75), tile)
	var back = Kit.node(self, Vector3(0, 0, -5.0))

	# shops across the road
	var walls = [Color("#f7c59f"), Color("#a5d8ff"), Color("#ffe066"), Color("#b2f2bb"), Color("#eebefa")]
	var signs = ["ചായക്കട", "ബാർബർ ഷോപ്പ്", "പലചരക്ക് കട", "തയ്യൽ കട", "ബേക്കറി"]
	var boards = [Color("#8d2c0c"), Color("#0b4f8a"), Color("#087f5b"), Color("#862e9c"), Color("#c92a2a")]
	for i in range(5):
		var x = (i - 2) * 4.6
		Kit.use("wall")
		Kit.box(back, Vector3(4.0, 2.7, 2.0), Vector3(x, 1.35, -15.0), walls[i])
		Kit.occluder(back, Vector3(3.8, 2.6, 1.8), Vector3(x, 1.35, -15.0))
		Kit.use("tin")
		var roof = Kit.box(back, Vector3(4.4, 0.16, 2.8), Vector3(x, 2.82, -14.8), Color("#c2410c"))
		roof.rotation.x = 0.16
		Kit.use("paint")
		Kit.box(back, Vector3(3.6, 0.65, 0.08), Vector3(x, 2.2, -13.94), boards[i])
		Kit.text(back, signs[i], Vector3(x, 2.2, -13.88), 0.5, Color.WHITE)
		Kit.use("wood")
		Kit.box(back, Vector3(1.2, 1.4, 0.05), Vector3(x - 0.7, 0.7, -13.98), Color("#5c3b1e"))
		Kit.box(back, Vector3(0.9, 0.7, 0.05), Vector3(x + 0.9, 1.0, -13.98), Color("#343a40"))

	# the bridge
	Kit.use("wall")
	var concrete = Color("#9aa0a6")
	Kit.box(back, Vector3(50, 0.55, 2.2), Vector3(0, 3.35, -10.4), concrete)
	Kit.occluder(back, Vector3(49.8, 0.45, 2.0), Vector3(0, 3.35, -10.4))
	Kit.box(back, Vector3(50, 0.08, 0.1), Vector3(0, 4.08, -9.34), Color("#f1f3f5"))
	for i in range(-12, 13):
		Kit.box(back, Vector3(0.09, 0.45, 0.09), Vector3(i * 1.5, 3.84, -9.34), Color("#f1f3f5"))
	for x in [-7.2, 7.2]:
		Kit.box(back, Vector3(0.9, 3.2, 1.4), Vector3(x, 1.6, -10.4), concrete.darkened(0.15))
		Kit.occluder(back, Vector3(0.8, 3.1, 1.3), Vector3(x, 1.6, -10.4))
	Kit.text(back, "പാലം പണി പുരോഗമിക്കുന്നു", Vector3(0, 3.35, -9.28), 0.3, Color("#ffd43b"))

	for spot in [[-9.5, -1.5, 4.6, 1.0], [9.8, -1.6, 5.2, -1.0], [-12.5, -17.0, 6.0, 1.0], [12.5, -17.0, 5.5, -1.0], [-7.0, 5.0, 5.0, 1.0], [7.5, 6.0, 4.4, -1.0], [-12.0, 2.0, 5.4, -1.0], [12.0, 3.0, 4.8, 1.0]]:
		palms.append(Models.palm(self, Vector3(spot[0], 0, spot[1]), spot[2], spot[3]))

	# backwater behind your shop, seen from outside
	Kit.use("water")
	Kit.box(self, Vector3(60, 0.05, 10), Vector3(0, 0.0, 10.5), Color("#3b8ea5"))
	for i in range(14):
		Models.palm(self, Vector3(-26 + i * 4.0, 0, 16.5 + (i % 3)), 3.5 + (i % 4) * 0.5, 1.0 if i % 2 == 0 else -1.0)
	boat = Models.boat(self)

	bridge_auto = Models.auto_rickshaw(self)
	traffic = Models.auto_rickshaw(self)
	traffic2 = Models.auto_rickshaw(self)
	lorry = Models.lorry(self)
	_build_life()

	# Onam flower carpet
	Kit.use("plain")
	pookalam = Kit.node(self, Vector3(0, 0, -2.6))
	var rings = [Color("#2f9e44"), Color("#e03131"), Color("#fab005"), Color("#ffffff"), Color("#f76707")]
	for i in range(rings.size()):
		Kit.cyl(pookalam, 1.0 - i * 0.19, 1.0 - i * 0.19, 0.02, Vector3(0, 0.02 + i * 0.006, 0), rings[i], 24)
	Kit.use("paint")


func _build_events():
	cow = Models.cow(self)
	cow.visible = false
	elephant = Models.elephant(self)
	elephant.visible = false
	bus = Models.bus(self)
	bus.visible = false
	crow = Models.crow(self)
	crow.visible = false
	rain_root = Kit.node(self)
	for i in range(110):
		var pos = Vector3(randf_range(-9.0, 9.0), randf_range(0.0, 6.0), randf_range(-16.0, -1.0))
		var d = Kit.box(rain_root, Vector3(0.015, 0.3, 0.015), pos, Color(0.85, 0.92, 1.0, 0.7), true)
		drops.append(d)
	rain_root.visible = false


func _build_camera():
	camera = Camera3D.new()
	camera.near = 0.1
	camera.far = 160.0
	add_child(camera)
	camera.current = true

	# your own hands, attached to the camera
	hands = Kit.node(camera)
	var right = _hand(1.0)
	ladle = Kit.node(right)
	Kit.use("wood", true)
	var tip = Vector3(-0.14, 0.17, -0.2)
	Kit.rod(ladle, Vector3(0.02, -0.03, 0.03), tip, 0.014, 0.012, Color("#8d5524"))
	Kit.ball(ladle, 0.045, tip, Color("#6f4518"), Vector3(1.25, 0.55, 1.25))
	Kit.use("plain", true)
	glass = Kit.node(right, Vector3(-0.03, 0.1, -0.05))
	Kit.cyl(glass, 0.075, 0.055, 0.17, Vector3.ZERO, Color(0.9, 0.95, 1.0, 0.45), 12)
	Kit.cyl(glass, 0.068, 0.056, 0.13, Vector3(0, -0.015, 0), Color("#f6e3b0"), 12)
	glass.visible = false

	var left = _hand(-1.0)
	Kit.use("plain", true)
	var banana = Kit.node(left, Vector3(0.03, 0.1, -0.03))
	for i in range(5):
		Kit.ball(banana, 0.04, Vector3((i - 2) * 0.05, -absf(i - 2) * -0.018, 0), Color("#ffd43b"), Vector3(1.3, 0.9, 0.9))
	var pappadam = Kit.node(left, Vector3(0.03, 0.12, -0.03))
	var disc = Kit.cyl(pappadam, 0.13, 0.13, 0.012, Vector3.ZERO, Color("#f4c95d"), 18)
	disc.rotation.x = 1.0
	held = {"pazham": banana, "pappadam": pappadam}
	Kit.use("paint")


func _hand(side):
	var skin = Color("#a86f45")
	var hand = Kit.node(hands, Vector3(side * 0.52, -0.32, -0.85))
	var elbow = Vector3(side * 0.13, -0.2, 0.24)
	Kit.use("skin", true)
	Kit.rod(hand, elbow * 0.75, Vector3.ZERO, 0.047, 0.03, skin)
	Kit.ball(hand, 0.042, Vector3.ZERO, skin, Vector3(1.0, 0.8, 1.15))
	for i in range(3):
		var y = 0.02 - i * 0.02
		Kit.rod(hand, Vector3(-side * 0.01, y, -0.02), Vector3(-side * 0.045, y, -0.055), 0.012, 0.01, skin)
	Kit.rod(hand, Vector3(-side * 0.02, 0.02, 0.0), Vector3(-side * 0.035, 0.062, -0.025), 0.015, 0.011, skin)
	Kit.use("cloth", true)
	Kit.rod(hand, elbow * 1.35, elbow * 0.7, 0.07, 0.058, Color("#f1f3f5"))
	return hand


# ---------- the shop, rebuilt after upgrades ----------

func _grow_city():
	if city_stage == game.stage:
		return
	city_stage = game.stage
	if city != null:
		remove_child(city)
		city.queue_free()
	city = City.build(self, city_stage)
	baked_light = Baker.bake(self, SUN_DIR)
	_apply_bake()
	# more people on the footpath as the town gets busier
	while walkers.size() < 3 + city_stage * 2:
		var i = walkers.size()
		var looks = ["moustache", "saree", "old", "kid", "teacher", "freak", "gulf", "broker", "auto"]
		var shirts = ["#1971c2", "#c2255c", "#e8d8a8", "#2f9e44", "#0ca678", "#7048e8", "#f08c00", "#74c0fc", "#c49a3a"]
		var walker = Models.person(self, looks[i % looks.size()], Color(shirts[i % shirts.size()]))
		walkers.append(walker)


func _build_life():
	Kit.use("plain", true)
	# white egrets crossing the sky
	for i in range(7):
		var bird = Kit.node(self)
		Kit.ball(bird, 0.16, Vector3.ZERO, Color("#f8f9fa"), Vector3(1.8, 0.7, 0.7))
		var wings = []
		for side in [-1.0, 1.0]:
			var joint = Kit.node(bird)
			Kit.box(joint, Vector3(0.22, 0.03, 0.55), Vector3(0, 0, side * 0.3), Color("#f1f3f5"))
			wings.append(joint)
		bird.set_meta("wings", wings)
		birds.append(bird)
	for i in range(5):
		var fly = Kit.node(self)
		var wings = []
		for side in [-1.0, 1.0]:
			var joint = Kit.node(fly)
			Kit.ball(joint, 0.05, Vector3(0, 0, side * 0.045), Color(["#ffd43b", "#ff922b", "#74c0fc"][i % 3]), Vector3(1.0, 0.15, 0.8))
			wings.append(joint)
		fly.set_meta("wings", wings)
		butterflies.append(fly)
	# smoke from the tea shop across the road
	for i in range(8):
		puffs.append(Kit.ball(self, 0.28, Vector3.ZERO, Color(0.95, 0.93, 0.9, 0.25), Vector3.ONE, true))
	Kit.use("paint")


func _flap(node, angle):
	var wings = node.get_meta("wings")
	wings[0].rotation.x = angle
	wings[1].rotation.x = -angle


func _update_life():
	for i in range(birds.size()):
		var x = fposmod(clock * 2.4 + i * 1.3 + (i % 3) * 0.6, 60.0) - 30.0
		birds[i].position = Vector3(x, 6.6 + (i % 4) * 0.45 + sin(clock + i) * 0.2, -18.0 - (i % 3) * 1.4)
		_flap(birds[i], sin(clock * 7.0 + i) * 0.6)
	for i in range(butterflies.size()):
		var t = clock * 0.6 + i * 2.1
		var side = -1.0 if i % 2 == 0 else 1.0
		butterflies[i].position = Vector3(side * 5.2 + sin(t * 1.3) * 1.4, 1.3 + sin(t * 3.1) * 0.35, -1.6 + cos(t) * 1.2)
		butterflies[i].rotation.y = t * 1.3
		_flap(butterflies[i], sin(clock * 18.0 + i) * 1.0)
	for i in range(puffs.size()):
		var t = fposmod(clock * 0.14 + i / 8.0, 1.0)
		puffs[i].position = Vector3(-9.2 + t * 1.6 + sin(clock + i) * 0.15, 3.2 + t * 3.0, -20.0)
		var grow = (0.3 + t) * (1.0 - t * t)
		puffs[i].scale = Vector3(grow, grow, grow)
	for i in range(palms.size()):
		var top = palms[i].get_meta("top")
		top.rotation = Vector3(sin(clock * 1.1 + i) * 0.05, sin(clock * 0.5 + i) * 0.08, sin(clock * 1.4 + i * 2.0) * 0.06)


func _update_walkers():
	for i in range(walkers.size()):
		var way = 1.0 if i % 2 == 0 else -1.0
		var x = (fposmod(clock * (0.7 + (i % 3) * 0.2) + i * 6.7, 36.0) - 18.0) * way
		walkers[i].position = Vector3(x, 0.1 + absf(sin(clock * 6.0 + i)) * 0.05, -16.6 - (i % 3) * 0.6)
		walkers[i].rotation.y = way * PI * 0.5
		Models.animate(walkers[i], clock * (0.8 + (i % 3) * 0.1) + i, "walk")


func rebuild_if_needed():
	var lv = game.levels
	var sig = str([game.stage, game.unlocked, lv["uruli"], lv["stove"], lv["ghee"], lv["board"], lv["bench"], lv["helper"], lv["machine"]])
	if sig == shop_sig:
		return
	shop_sig = sig
	if shop != null:
		remove_child(shop)
		shop.queue_free()
	shop = Kit.node(self)
	pots = {}
	helper = null
	gear = null
	_build_shell()
	_build_counter()
	_build_extras()


func _build_shell():
	var st = game.stage
	var wood = Color("#8d6e4b") if st < 2 else Color("#6f4518")
	Kit.use("wood")
	for x in [-3.75, 3.75]:
		Kit.cyl(shop, 0.09, 0.09, 3.2, Vector3(x, 1.6, -0.35), wood, 8)
		Kit.cyl(shop, 0.09, 0.09, 3.2, Vector3(x, 1.6, 2.9), wood, 8)

	var trim = [Color("#1c7ed6"), Color("#868e96"), Color("#c2410c"), Color("#9c2a00")][st]
	# front edge of the roof, with scallops
	Kit.use("cloth" if st == 0 else "tin")
	Kit.box(shop, Vector3(7.9, 0.22, 0.12), Vector3(0, 3.05, -0.45), trim)
	for i in range(20):
		var x = -3.71 + i * 0.39
		var c = trim if i % 2 == 0 else trim.lightened(0.35)
		var flap = Kit.cyl(shop, 0.2, 0.0, 0.2, Vector3(x, 2.85, -0.45), c, 3)
		flap.scale = Vector3(1.1, 1.0, 0.15)

	if st == 0:
		var tarp = Kit.box(shop, Vector3(8.0, 0.05, 3.9), Vector3(0, 3.32, 1.35), trim)
		tarp.rotation.x = -0.06
	elif st == 1:
		Kit.box(shop, Vector3(8.2, 0.1, 4.0), Vector3(0, 3.3, 1.35), trim)
		for i in range(17):
			Kit.box(shop, Vector3(0.09, 0.06, 4.0), Vector3(-4.0 + i * 0.5, 3.38, 1.35), Color("#5c636a"))
	else:
		for side in [-1.0, 1.0]:
			var slope = Kit.box(shop, Vector3(8.6, 0.14, 2.3), Vector3(0, 3.75, 1.35 + side * 1.0), trim)
			slope.rotation.x = side * 0.42
		Kit.box(shop, Vector3(8.7, 0.16, 0.2), Vector3(0, 4.22, 1.35), trim.darkened(0.3))
		Kit.use("wall")
		var wall = Color("#fff3bf") if st == 2 else Color("#fde7c0")
		for x in [-4.9, 4.9]:
			Kit.box(shop, Vector3(2.0, 2.9, 3.2), Vector3(x, 1.45, 1.4), wall)
			Kit.box(shop, Vector3(2.4, 0.16, 3.7), Vector3(x, 2.98, 1.4), trim)
			Kit.box(shop, Vector3(1.0, 1.1, 0.08), Vector3(x, 1.4, -0.22), Color("#5c3b1e"))
		Kit.text(shop, "ഇരിക്കാം", Vector3(-4.9, 2.4, -0.27), 0.34, Color("#c92a2a"), PI)
		Kit.text(shop, "Parcel", Vector3(4.9, 2.4, -0.27), 0.34, Color("#c92a2a"), PI)
	if st == 3:
		Kit.box(shop, Vector3(4.2, 1.2, 1.8), Vector3(0, 4.85, 1.35), Color("#fde7c0"))
		var pyramid = Kit.cyl(shop, 0.0, 2.9, 1.0, Vector3(0, 5.95, 1.35), trim, 4)
		pyramid.rotation.y = PI * 0.25
		for x in [-3.6, 0.0, 3.6]:
			var y = 6.55 if x == 0.0 else 4.5
			Kit.ball(shop, 0.24, Vector3(x, y, 1.35), Color("#ffd43b"), Vector3.ONE, false, 0.7)
			Kit.cyl(shop, 0.0, 0.07, 0.4, Vector3(x, y + 0.36, 1.35), Color("#ffd43b"), 8, false, 0.7)
		for i in range(5):
			Kit.box(shop, Vector3(0.45, 0.6, 0.06), Vector3(-1.6 + i * 0.8, 4.85, 0.43), Color("#087f5b"))

	# signboard: faces the street, with a copy on your side too
	Kit.use("paint")
	var board = [Color("#8d5524"), Color("#c92a2a"), Color("#087f5b"), Color("#862e9c")][st]
	var sign_text = Data.STAGES[st]["sign"]
	Kit.box(shop, Vector3(6.6, 0.86, 0.1), Vector3(0, 3.65, -0.85), Color("#ffd43b"))
	Kit.box(shop, Vector3(6.45, 0.72, 0.13), Vector3(0, 3.65, -0.85), board)
	Kit.text(shop, sign_text, Vector3(0, 3.65, -0.93), 0.46, Color.WHITE, PI)
	Kit.text(shop, sign_text, Vector3(0, 3.65, -0.77), 0.46, Color.WHITE)

	# hanging lights, marigold and a lamp as the shop grows
	Kit.use("plain")
	if st >= 1:
		for i in range(6):
			var x = -3.0 + i * 1.2
			Kit.ball(shop, 0.04, Vector3(x, 2.72, -0.4), Color("#fff3a0"), Vector3.ONE, true)
	if st >= 2 or game.is_onam():
		for i in range(48):
			var x = -3.7 + i * 0.158
			var y = 2.84 - absf(sin(i * PI / 8.0)) * 0.16
			Kit.ball(shop, 0.055, Vector3(x, y, -0.52), Color("#ff922b") if i % 3 != 0 else Color("#ffd43b"))
	if st >= 2:
		var brass = Color("#d4a017")
		var lamp = Kit.node(shop, Vector3(-3.35, 0, -1.0))
		Kit.cyl(lamp, 0.22, 0.28, 0.1, Vector3(0, 0.05, 0), brass, 14, false, 0.6)
		Kit.cyl(lamp, 0.045, 0.045, 1.35, Vector3(0, 0.75, 0), brass, 8, false, 0.6)
		Kit.cyl(lamp, 0.2, 0.08, 0.12, Vector3(0, 1.45, 0), brass, 14, false, 0.6)
		Kit.ball(lamp, 0.07, Vector3(0, 1.62, 0), Color("#ff922b"), Vector3(0.8, 1.5, 0.8), true)


func _build_counter():
	Kit.use("wood")
	var wood = Color("#8d5524") if game.stage < 3 else Color("#7b2d12")
	Kit.box(shop, Vector3(7.0, 0.95, 0.75), Vector3(0, 0.475, 0), wood)
	Kit.box(shop, Vector3(7.15, 0.08, 0.86), Vector3(0, 0.99, 0), wood.lightened(0.3))
	for i in range(14):
		Kit.box(shop, Vector3(0.06, 0.8, 0.03), Vector3(-3.25 + i * 0.5, 0.48, -0.39), wood.darkened(0.3))
	Kit.text(shop, "ഒരു glass മധുരം ₹", Vector3(0, 0.62, -0.42), 0.28, Color("#ffec99"), PI)

	var n = game.unlocked.size()
	var spacing = minf(0.95, 5.4 / n)
	for i in range(n):
		var key = game.unlocked[i]
		var x = (i - (n - 1) * 0.5) * spacing
		_build_uruli(key, x)


func _build_uruli(key, x):
	var info = Data.PAYASAM[key]
	var r = 0.28 + game.levels["uruli"] * 0.01
	var root = Kit.node(shop, Vector3(x, 1.03, 0.02))
	var stove_lv = game.levels["stove"]
	Kit.use("wall")
	if stove_lv == 0:
		for i in range(3):
			var a = TAU * i / 3.0 + 0.5
			Kit.ball(root, 0.09, Vector3(cos(a) * r * 0.75, 0.05, sin(a) * r * 0.75), Color("#6c6f75"))
		Kit.use("wood")
		for turn in [0.6, -0.6]:
			var log_mesh = Kit.cyl(root, 0.035, 0.035, r * 2.2, Vector3(0, 0.035, 0), Color("#5c3b1e"), 6)
			log_mesh.rotation = Vector3(0, turn, PI * 0.5)
	else:
		var body = [Color("#c92a2a"), Color("#c92a2a"), Color("#343a40"), Color("#495057"), Color("#ced4da")][stove_lv]
		Kit.cyl(root, r * 0.85, r * 0.95, 0.13, Vector3(0, 0.065, 0), body, 16, false, 0.4)
		Kit.ball(root, 0.035, Vector3(0, 0.07, r * 0.96), Color("#212529"))

	Kit.use("plain")
	var brass = Color("#c99b2e")
	Kit.cyl(root, r, r * 0.68, 0.24, Vector3(0, 0.27, 0), brass, 20, false, 0.45)
	Kit.ring(root, r * 0.92, r * 1.1, Vector3(0, 0.39, 0), brass.lightened(0.2), 0.45)
	for side in [-1.0, 1.0]:
		var handle = Kit.ring(root, 0.05, 0.075, Vector3(side * (r + 0.09), 0.36, 0), brass, 0.45)
		handle.rotation.x = 0.0
	var liquid = Kit.cyl(root, r * 0.9, r * 0.9, 0.02, Vector3(0, 0.397, 0), info["color"], 20)

	var bits = Kit.node(root, Vector3(0, 0.415, 0))
	for i in range(7):
		var a = i * 2.4
		var d = r * 0.6 * ((i % 3) + 1) / 3.0
		var c = Color("#f0d9a8") if i % 2 == 0 else Color("#5a2d14")
		Kit.ball(bits, 0.022 + 0.004 * game.levels["ghee"], Vector3(cos(a) * d, 0, sin(a) * d), c, Vector3(1.3, 0.7, 1.0))

	var flames = Kit.node(root, Vector3(0, 0.08, 0))
	for i in range(6):
		var a = TAU * i / 6.0
		Kit.cyl(flames, 0.0, 0.045, 0.16, Vector3(cos(a) * r * 0.8, 0.02, sin(a) * r * 0.8), Color("#ff6b00") if i % 2 == 0 else Color("#ffd43b"), 6, true)

	var steam = []
	for i in range(4):
		steam.append(Kit.ball(root, 0.07, Vector3.ZERO, Color(1, 1, 1, 0.28), Vector3.ONE, true))

	Kit.use("wood", true)
	var stirrer = Kit.node(root, Vector3(0, 0.4, 0))
	var rod = Kit.cyl(stirrer, 0.018, 0.018, 0.55, Vector3(r * 0.45, 0.2, 0), Color("#8d5524"), 6)
	rod.rotation.z = -0.5
	Kit.use("paint")

	Kit.box(shop, Vector3(0.62, 0.14, 0.03), Vector3(x, 0.88, 0.44), Color("#fff9db"))
	Kit.text(shop, info["ml"], Vector3(x, 0.88, 0.46), 0.13, Color("#5c3b1e"))

	pots[key] = {"x": x, "r": r, "liquid": liquid, "bits": bits, "flames": flames, "steam": steam, "stirrer": stirrer}


func _build_extras():
	var lv = game.levels
	Kit.use("wood")
	if lv["board"] >= 1:
		var sb = Kit.node(shop, Vector3(-3.0, 0, -2.3))
		sb.rotation.y = 0.35
		Kit.box(sb, Vector3(1.35, 0.75, 0.08), Vector3(0, 0.65, 0), Color("#1f4a3c"))
		Kit.text(sb, "ചൂടുള്ള പായസം!", Vector3(0, 0.72, 0.05), 0.16, Color("#ffec99"))
		Kit.text(sb, "ചൂടുള്ള പായസം!", Vector3(0, 0.72, -0.05), 0.16, Color("#ffec99"), PI)
		for x in [-0.55, 0.55]:
			Kit.cyl(sb, 0.03, 0.03, 0.3, Vector3(x, 0.15, 0), Color("#5c3b1e"), 6)
	for i in range(lv["bench"]):
		var bench = Kit.node(shop, Vector3([4.3, -4.5, 5.0][i], 0, [-1.6, -1.9, -2.6][i]))
		bench.rotation.y = 0.5 if i == 1 else -0.5
		Kit.box(bench, Vector3(1.5, 0.09, 0.4), Vector3(0, 0.48, 0), Color("#a86b32"))
		for x in [-0.62, 0.62]:
			Kit.box(bench, Vector3(0.09, 0.45, 0.35), Vector3(x, 0.23, 0), Color("#6f4518"))
	# ghee tins and cashew jars at the ends of the counter
	Kit.use("metal")
	for i in range(mini(lv["ghee"], 4)):
		var x = (3.05 + int(i / 2.0) * 0.27) * (1.0 if i % 2 == 0 else -1.0)
		Kit.cyl(shop, 0.11, 0.11, 0.26, Vector3(x, 1.16, -0.1), Color("#ffe066"), 12)
		Kit.cyl(shop, 0.08, 0.08, 0.05, Vector3(x, 1.32, -0.1), Color("#c92a2a"), 10)
	if lv["machine"] > 0:
		var rig = Kit.node(shop, Vector3(-3.4, 1.03, 0.2))
		Kit.box(rig, Vector3(0.3, 0.42, 0.3), Vector3(0, 0.21, 0), Color("#4c6ef5"))
		Kit.use("metal", true)
		gear = Kit.node(rig, Vector3(0, 0.55, 0))
		Kit.cyl(gear, 0.16, 0.16, 0.05, Vector3.ZERO, Color("#adb5bd"), 8, false, 0.5)
		for i in range(4):
			var tooth = Kit.box(gear, Vector3(0.42, 0.04, 0.06), Vector3.ZERO, Color("#868e96"))
			tooth.rotation.y = i * PI / 4.0
	if lv["helper"] > 0:
		helper = Models.person(shop, "kid", Color("#4dabf7"))
		helper.scale = Vector3(0.95, 0.95, 0.95)
		helper.position = Vector3(3.3, 0, 0.85)
		helper.rotation.y = PI * 0.85
	keeper = Models.person(shop, "auto", Color("#f8f9fa"))
	keeper.position = Vector3(0, 0, 0.9)
	keeper.rotation.y = PI
	keeper.visible = false
	Kit.use("paint")


# ---------- every frame ----------

func _process(delta):
	clock += delta
	rebuild_if_needed()
	_grow_city()
	_keep_smooth(delta)
	_update_walkers()
	_update_life()
	show_left = maxf(0.0, show_left - delta)
	var target = 1.0 if (hold_front or show_left > 0.0) else 0.0
	blend = move_toward(blend, target, delta / 1.3)
	_update_camera(delta)
	_update_hands(delta)
	_update_pots()
	_update_customers(delta)
	_update_events(delta)
	_update_ambient(delta)


func _update_camera(delta):
	if blend <= 0.01 and move.length() > 0.05:
		var forward = Vector3(-sin(yaw), 0, -cos(yaw))
		var right = Vector3(cos(yaw), 0, -sin(yaw))
		walk_pos += (forward * -move.y + right * move.x) * delta * 2.4
		walk_pos.x = clampf(walk_pos.x, -3.0, 3.0)
		walk_pos.z = clampf(walk_pos.z, 1.15, 2.7)
	var bob = 0.0
	if move.length() > 0.05 and blend <= 0.01:
		bob = sin(clock * 9.0) * 0.025
	var t = smoothstep(0.0, 1.0, blend)
	var from = walk_pos + Vector3(0, bob, 0)
	var a = from.lerp(SIDE_POS, t)
	var b = SIDE_POS.lerp(FRONT_POS, t)
	camera.position = a.lerp(b, t)
	camera.rotation = Vector3(lerpf(pitch, FRONT_PITCH, t), lerpf(yaw, PI, t), 0)

	# keep a sensible view on both wide phones and squarer tablets
	var view = get_viewport().get_visible_rect().size
	if view.x / view.y < 1.75:
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		camera.fov = 96.0
	else:
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
		camera.fov = 65.0
	hands.visible = blend < 0.02
	keeper.visible = blend > 0.6


func _update_hands(delta):
	swing = maxf(0.0, swing - delta * 2.5)
	give = maxf(0.0, give - delta * 2.2)
	ladle.visible = give <= 0.0
	glass.visible = give > 0.0
	var right = ladle.get_parent()
	var reach = sin(give * PI)
	right.position = Vector3(0.52 - reach * 0.26 + sin(clock * 18.0) * swing * 0.07,
		-0.32 + reach * 0.1 + sin(clock * 2.0) * 0.008,
		-0.85 - reach * 0.3 + cos(clock * 18.0) * swing * 0.07)
	for key in held:
		held[key].visible = game.holding == key


func _update_pots():
	for key in pots:
		var v = pots[key]
		var state = game.pots[key]
		var cooking = state["batch"] > 0
		var level = clampf(float(state["stock"]) / game.capacity(), 0.0, 1.0)
		var shown = state["stock"] > 0 or cooking
		v["liquid"].visible = shown
		v["bits"].visible = shown
		var s = 1.0 if cooking else 0.45 + 0.55 * level
		v["liquid"].scale = Vector3(s, 1.0, s)
		v["bits"].scale = Vector3(s, 1.0, s)
		v["flames"].visible = cooking
		var flick = 1.0 + sin(clock * 17.0 + v["x"] * 5.0) * 0.25
		v["flames"].scale = Vector3(1.0, flick, 1.0)
		v["stirrer"].visible = cooking
		v["stirrer"].rotation.y = clock * 3.5
		var steam = v["steam"]
		for i in range(steam.size()):
			var puff = steam[i]
			puff.visible = cooking
			var t = fmod(clock * 0.6 + i * 0.25, 1.0)
			puff.position = Vector3(sin(clock * 2.0 + i * 1.7) * 0.07, 0.45 + t * 0.55, cos(i * 2.0) * 0.08)
			var grow = (0.4 + t) * (1.0 - t * t)
			puff.scale = Vector3(grow, grow, grow)


func slot_x(slot):
	return (slot - 2.5) * 1.15


func _update_customers(delta):
	var alive = {}
	var type = game.event.get("type", "")
	for c in game.customers:
		var id = c["id"]
		alive[id] = true
		if not people.has(id):
			var info = Data.PEOPLE[c["kind"]]
			people[id] = Models.person(self, info["look"], info["shirt"])
		var p = people[id]
		var x = slot_x(c["slot"]) + c["walk"] * 1.2
		var z = -1.15 - c["walk"] * 4.5
		var y = 0.0
		var facing = atan2(walk_pos.x - x, walk_pos.z - z)
		var action = "idle"
		if c["state"] == "leave":
			# happy customers drink first, then walk off
			var gone = maxf(0.0, c["leave"] - (1.1 if c["happy"] else 0.3))
			x -= gone * 1.3
			z -= gone * 2.6
			facing = lerp_angle(facing, -PI * 0.75, clampf(gone * 3.0, 0.0, 1.0))
			if gone > 0.0:
				action = "walk"
				y = absf(sin(gone * 11.0)) * 0.08
			else:
				action = "drink" if c["happy"] else "angry"
		elif c["walk"] > 0.0:
			action = "walk"
			y = absf(sin(clock * 8.0)) * 0.06
		var mood = c["patience"] / c["max"]
		if c["state"] == "wait" and mood < 0.3 and type != "elephant":
			x += sin(clock * 30.0 + id) * 0.025
		if action == "idle" and mood < 0.28 and type != "elephant":
			action = "angry"
		elif action == "idle" and fposmod(clock + id * 2.3, 6.0) < 1.2:
			action = "wave"
		Models.animate(p, clock + id, action)
		if c["happy"]:
			Models.set_mood(p, 1.0)
		else:
			Models.set_mood(p, 1.0 if mood > 0.55 else (0.0 if mood > 0.28 else -1.0))
		if type == "elephant" and c["state"] == "wait" and c["walk"] <= 0.0:
			# turn to stare at the elephant
			facing = atan2(elephant.position.x - x, elephant.position.z - z)
		p.position = Vector3(x, y, z)
		p.rotation.y = lerp_angle(p.rotation.y, facing, minf(1.0, delta * 9.0))
	for id in people.keys():
		if not alive.has(id):
			people[id].queue_free()
			people.erase(id)
	if helper != null:
		Models.animate(helper, clock, "wave" if fposmod(clock, 5.0) < 1.5 else "idle")
		helper.position.y = absf(sin(clock * 3.0)) * 0.04 if type != "powercut" else -0.25
	if keeper != null and keeper.visible:
		Models.animate(keeper, clock, "wave")
	if gear != null and type != "powercut":
		gear.rotation.y += delta * 4.0


func _update_events(_delta):
	var e = game.event
	var type = e.get("type", "")
	var outside = blend > 0.05

	cow.visible = type == "cow" and not outside
	if cow.visible:
		var t = clampf((10.0 - e["time"]) / 1.2, 0.0, 1.0)
		cow.position = Vector3(lerpf(-7.0, -2.2, t), absf(sin(clock * 8.0)) * 0.05 * (1.0 - t), -2.1)

	elephant.visible = type == "elephant" and not outside
	if type == "elephant":
		var t = 1.0 - e["time"] / 13.0
		elephant.position = Vector3(lerpf(-11.0, 11.0, t), absf(sin(clock * 4.0)) * 0.06, -5.8)

	bus.visible = type == "bus" and not outside
	if type == "bus":
		var t = 9.0 - e["time"]
		var x = 0.0
		if t < 2.0:
			x = lerpf(14.0, 0.0, smoothstep(0.0, 2.0, t))
		elif t > 6.5:
			x = lerpf(0.0, -15.0, smoothstep(6.5, 9.0, t))
		bus.position = Vector3(x, 0, -5.4)

	crow.visible = type == "crow" and not outside
	if type == "crow":
		crow.position = Vector3(e["x"], 1.72 + absf(sin(clock * 7.0)) * 0.1, 0.1)
		crow.rotation.y = sin(clock * 3.0) * 0.6
		var wings = crow.get_meta("wings")
		wings[0].rotation.x = sin(clock * 16.0) * 0.7
		wings[1].rotation.x = -sin(clock * 16.0) * 0.7


func _update_ambient(delta):
	bridge_auto.position = Vector3(fmod(clock * 2.6, 34.0) - 17.0, 3.62, -15.4)
	var type = game.event.get("type", "")
	traffic.visible = type != "bus" and type != "elephant" and blend < 0.05
	traffic.position = Vector3(17.0 - fmod(clock * 3.4, 34.0), 0, -6.2)
	traffic.rotation.y = PI
	traffic.position.y = absf(sin(clock * 14.0)) * 0.015
	traffic2.visible = blend < 0.05
	traffic2.position = Vector3(fmod(clock * 2.7 + 9.0, 40.0) - 20.0, absf(sin(clock * 13.0)) * 0.015, -10.2)
	lorry.visible = blend < 0.05
	lorry.position = Vector3(fmod(clock * 1.9 + 31.0, 52.0) - 26.0, absf(sin(clock * 10.0)) * 0.012, -12.1)
	boat.position = Vector3(fmod(clock * 0.9, 36.0) - 18.0, 0.02, 8.5)
	pookalam.visible = game.is_onam()

	var rainy = type == "rain"
	rain_root.visible = rainy
	if rainy:
		for d in drops:
			d.position.y -= delta * 9.0
			if d.position.y < 0.0:
				d.position.y += 6.0

	_update_light(delta, type, rainy)


func _update_light(delta, type, rainy):
	# golden all day, deeper orange towards closing time
	var p = clampf(game.day_time / Data.DAY_LENGTH, 0.0, 1.0)
	var dusk = smoothstep(0.55, 1.0, p)
	var color = Color("#ffd6a0").lerp(Color("#ffa65c"), dusk)
	var strength = 1.9
	var ambient = 0.7
	var wet = 0.85
	if rainy:
		color = Color("#a9bdd6")
		strength = 0.8
		wet = 1.0
	if type == "powercut":
		strength = 0.3
		ambient = 0.3
	var k = minf(1.0, delta * 3.0)
	sun.light_color = sun.light_color.lerp(color, k)
	sun.light_energy = lerpf(sun.light_energy, strength, k)
	far_sun.light_color = sun.light_color
	far_sun.light_energy = sun.light_energy * 0.85
	env.ambient_light_energy = lerpf(env.ambient_light_energy, ambient, k)
	for m in road_mats:
		m.set_shader_parameter("wet", wet)
	front_fill.light_energy = blend * 1.3
	var cooking = game.cooking_count() > 0 and blend < 0.05
	stove_light.light_energy = 0.8 + sin(clock * 13.0) * 0.15 if cooking else 0.0

	# the sky is costly to refresh, so only when its look really changes
	var key = "%d|%s" % [int(dusk * 4.0), rainy]
	if key != sky_key:
		sky_key = key
		var top = Color("#40609e").lerp(Color("#33366e"), dusk)
		var horizon = Color("#ffd9ae").lerp(Color("#ff9a70"), dusk)
		if rainy:
			top = Color("#4c5866")
			horizon = Color("#9aa3ad")
		sky_mat.set_shader_parameter("top_color", top)
		sky_mat.set_shader_parameter("horizon_color", horizon)
