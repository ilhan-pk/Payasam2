extends RefCounted
# Characters, animals and vehicles. People face +Z, animals and vehicles face +X.

const Kit = preload("res://scripts/kit.gd")

const INK = Color("#171210")
const GOLD = Color("#e0a82e")


static func person(parent, look, shirt):
	var p = Kit.node(parent)
	Kit.shadow(p, 0.42)
	Kit.use("cloth", true)
	var skin = Color("#f1c7a3") if look == "tourist" else Color("#a86f45")
	var wide = 1.0
	if look == "gym":
		wide = 1.35
	elif look == "maveli":
		wide = 1.4

	# legs, each swinging from the hip or knee
	var legs = []
	if look in ["freak", "tourist", "vlogger", "gym", "kid"]:
		for side in [-1.0, 1.0]:
			var hip = Kit.node(p, Vector3(side * 0.13, 0.82, 0))
			Kit.cyl(hip, 0.11, 0.09, 0.76, Vector3(0, -0.38, 0), Color("#364fc7"), 8)
			Kit.ball(hip, 0.09, Vector3(0, -0.76, 0.05), INK, Vector3(1.0, 0.6, 1.6))
			legs.append(hip)
	else:
		var cloth = shirt.darkened(0.2) if look in ["saree", "teacher"] else Color("#f8f4e3")
		Kit.cyl(p, 0.22 * wide, 0.29 * wide, 0.66, Vector3(0, 0.51, 0), cloth, 12)
		Kit.cyl(p, 0.292 * wide, 0.295 * wide, 0.06, Vector3(0, 0.21, 0), GOLD, 12)
		for side in [-1.0, 1.0]:
			var knee = Kit.node(p, Vector3(side * 0.11, 0.45, 0))
			Kit.cyl(knee, 0.06, 0.05, 0.38, Vector3(0, -0.2, 0), skin, 8)
			Kit.ball(knee, 0.08, Vector3(0, -0.4, 0.05), Color("#3b2416"), Vector3(1.0, 0.55, 1.6))
			legs.append(knee)
	p.set_meta("legs", legs)

	# body and arms
	Kit.cyl(p, 0.23 * wide, 0.24 * wide, 0.62, Vector3(0, 1.12, 0), shirt, 12)
	Kit.ball(p, 0.23 * wide, Vector3(0, 1.42, 0), shirt, Vector3(1.0, 0.45, 1.0))
	var arms = []
	for side in [-1.0, 1.0]:
		var shoulder = Kit.node(p, Vector3(side * (0.25 * wide + 0.03), 1.37, 0))
		Kit.use("cloth", true)
		Kit.rod(shoulder, Vector3.ZERO, Vector3(side * 0.05, -0.2, 0), 0.09, 0.08, shirt)
		Kit.use("skin", true)
		Kit.rod(shoulder, Vector3(side * 0.05, -0.18, 0), Vector3(side * 0.09, -0.52, 0), 0.062, 0.048, skin)
		Kit.ball(shoulder, 0.07, Vector3(side * 0.09, -0.55, 0), skin)
		shoulder.rotation.z = side * 0.08
		arms.append(shoulder)
	p.set_meta("arms", arms)
	Kit.use("plain", true)
	var cup = Kit.cyl(arms[0], 0.065, 0.05, 0.15, Vector3(-0.09, -0.62, 0), Color("#fff0c2"), 10)
	cup.visible = false
	cup.set_meta("keep", true)
	p.set_meta("cup", cup)
	Kit.use("skin", true)

	# head and face
	var head = Kit.node(p, Vector3(0, 1.72, 0))
	p.set_meta("head", head)
	Kit.ball(head, 0.27, Vector3.ZERO, skin)
	Kit.use("plain", true)
	for side in [-1.0, 1.0]:
		Kit.ball(head, 0.07, Vector3(side * 0.1, 0.04, 0.23), Color.WHITE)
		Kit.ball(head, 0.033, Vector3(side * 0.1, 0.04, 0.296), INK)
		Kit.ball(head, 0.055, Vector3(side * 0.27, 0.0, 0), skin, Vector3(0.6, 1.0, 1.0))
	Kit.ball(head, 0.04, Vector3(0, -0.03, 0.27), skin.darkened(0.12))
	var mouth = []
	for i in range(3):
		var bit = Kit.box(head, Vector3(0.055, 0.025, 0.02), Vector3((i - 1) * 0.05, -0.12, 0.245), Color("#5a1a10"))
		bit.set_meta("keep", true)
		mouth.append(bit)
	p.set_meta("mouth", mouth)

	# hair
	var hair = Color("#e9ecef") if look == "old" else INK
	if look == "freak":
		for i in range(5):
			Kit.cyl(head, 0.0, 0.08, 0.24, Vector3((i - 2) * 0.09, 0.3, 0), Color("#e8590c"), 6)
	elif not look in ["tourist", "maveli"]:
		Kit.ball(head, 0.28, Vector3(0, 0.07, -0.05), hair, Vector3(1.04, 0.92, 1.0))

	if look in ["moustache", "auto", "neta", "maveli", "gulf"]:
		var wing = 0.13 if look == "maveli" else 0.09
		for side in [-1.0, 1.0]:
			var m = Kit.box(head, Vector3(wing, 0.04, 0.03), Vector3(side * wing * 0.5, -0.075, 0.265), hair)
			m.rotation.z = side * (0.35 if look == "maveli" else -0.15)
	if look in ["old", "teacher"]:
		for side in [-1.0, 1.0]:
			var g = Kit.ring(head, 0.07, 0.085, Vector3(side * 0.1, 0.04, 0.3), Color("#343a40"))
			g.rotation.x = PI * 0.5
	if look in ["freak", "gulf"]:
		for side in [-1.0, 1.0]:
			Kit.box(head, Vector3(0.15, 0.09, 0.03), Vector3(side * 0.1, 0.04, 0.32), Color("#111111"))

	match look:
		"saree", "teacher":
			Kit.ball(head, 0.13, Vector3(0, -0.02, -0.29), hair)
			Kit.ball(head, 0.06, Vector3(0.12, 0.02, -0.3), Color.WHITE)
			var pallu = Kit.box(p, Vector3(0.1, 0.75, 0.04), Vector3(0, 1.14, 0.24), GOLD)
			pallu.rotation.z = -0.6
		"old":
			Kit.cyl(p, 0.025, 0.025, 1.0, Vector3(0.48, 0.5, 0.08), Color("#5c3b1e"), 6)
		"auto":
			Kit.box(p, Vector3(0.2, 0.04, 0.03), Vector3(-0.1, 1.3, 0.235), Color("#e03131"))
		"tourist":
			Kit.cyl(head, 0.4, 0.4, 0.035, Vector3(0, 0.19, 0), Color("#d9b26f"), 16)
			Kit.cyl(head, 0.2, 0.25, 0.18, Vector3(0, 0.29, 0), Color("#d9b26f"), 14)
			Kit.box(p, Vector3(0.18, 0.13, 0.1), Vector3(0, 1.1, 0.26), Color("#212529"))
		"vlogger":
			var stick = Kit.cyl(p, 0.015, 0.015, 0.7, Vector3(0.5, 1.2, 0.2), Color("#212529"), 6)
			stick.rotation.z = -0.35
			Kit.box(p, Vector3(0.14, 0.26, 0.03), Vector3(0.63, 1.58, 0.2), Color("#111111"))
		"gulf":
			var chain = Kit.ring(p, 0.12, 0.145, Vector3(0, 1.32, 0.19), GOLD, 0.6)
			chain.rotation.x = 1.25
			Kit.box(p, Vector3(0.42, 0.34, 0.14), Vector3(-0.56, 0.62, 0), Color("#1864ab"))
		"gym":
			for side in [-1.0, 1.0]:
				Kit.ball(p, 0.13, Vector3(side * 0.4, 1.3, 0), skin)
		"neta":
			var garland = Kit.ring(p, 0.17, 0.25, Vector3(0, 1.28, 0.15), Color("#ff922b"))
			garland.rotation.x = 1.3
		"broker":
			Kit.cyl(p, 0.015, 0.015, 1.5, Vector3(0.45, 1.3, 0), Color("#212529"), 6)
			Kit.cyl(p, 0.02, 0.55, 0.22, Vector3(0.45, 2.15, 0), Color("#212529"), 10)
		"maveli":
			Kit.ball(p, 0.34, Vector3(0, 1.02, 0.1), skin)
			var sash = Kit.ring(p, 0.2, 0.27, Vector3(0, 1.38, 0.08), GOLD, 0.6)
			sash.rotation.x = 1.3
			Kit.cyl(head, 0.19, 0.24, 0.2, Vector3(0, 0.28, 0), GOLD, 14, false, 0.6)
			Kit.cyl(head, 0.0, 0.17, 0.3, Vector3(0, 0.5, 0), GOLD, 14, false, 0.6)
			Kit.ball(head, 0.05, Vector3(0, 0.29, 0.23), Color("#e03131"))
			# olakkuda, the palm leaf umbrella
			Kit.cyl(p, 0.02, 0.02, 1.9, Vector3(0.62, 1.45, 0), Color("#8d5524"), 6)
			Kit.cyl(p, 0.03, 0.75, 0.3, Vector3(0.62, 2.5, 0), Color("#d9a441"), 14)

	if look == "kid":
		p.scale = Vector3(0.8, 0.8, 0.8)
	Kit.squash(p)
	Kit.use("paint")
	return p


# Poses a person for this frame. action: idle, walk, drink, angry or wave.
static func animate(p, t, action):
	var arms = p.get_meta("arms")
	var legs = p.get_meta("legs")
	var head = p.get_meta("head")
	var right = Vector3(sin(t * 1.7) * 0.05, 0, -0.08)
	var left = Vector3(-sin(t * 1.7) * 0.05, 0, 0.08)
	var step = 0.0
	head.rotation = Vector3(0, sin(t * 0.7) * 0.22, sin(t * 1.1) * 0.04)
	head.position.y = 1.72 + sin(t * 2.2) * 0.012
	if action == "walk":
		step = sin(t * 8.0) * 0.55
		right.x = -step * 0.8
		left.x = step * 0.8
		head.rotation = Vector3(0.04, 0, sin(t * 8.0) * 0.05)
	elif action == "drink":
		right = Vector3(-2.25, 0, 0.35)
		head.rotation = Vector3(-0.3, 0, 0)
		left.z = 0.3 + sin(t * 12.0) * 0.15
	elif action == "angry":
		right = Vector3(sin(t * 17.0) * 0.4, 0, -2.3)
		left = Vector3(-sin(t * 17.0) * 0.4, 0, 2.3)
		head.rotation = Vector3(0.1, sin(t * 14.0) * 0.3, 0)
	elif action == "wave":
		right = Vector3(0, 0, -2.4 - sin(t * 9.0) * 0.35)
	arms[0].rotation = right
	arms[1].rotation = left
	legs[0].rotation.x = step
	legs[1].rotation.x = -step
	p.get_meta("cup").visible = action == "drink"


static func lorry(parent):
	var l = Kit.node(parent)
	Kit.shadow(l, 1.6)
	Kit.use("vehicle", true)
	Kit.box(l, Vector3(2.6, 1.25, 1.35), Vector3(-0.45, 1.15, 0), Color("#d9480f"))
	Kit.box(l, Vector3(2.62, 0.14, 1.37), Vector3(-0.45, 1.65, 0), Color("#ffd43b"))
	Kit.box(l, Vector3(1.0, 1.35, 1.3), Vector3(1.45, 1.05, 0), Color("#1971c2"))
	Kit.box(l, Vector3(0.75, 0.5, 1.33), Vector3(1.55, 1.4, 0), Color("#a5d8ff"))
	for x in [-1.25, 0.25, 1.45]:
		for z in [-0.65, 0.65]:
			wheel(l, Vector3(x, 0.36, z), 0.36)
	Kit.text(l, "ശുഭയാത്ര", Vector3(-0.45, 1.2, 0.7), 0.34, Color.WHITE)
	Kit.use("paint")
	return l


# 1 = smile, 0 = flat, -1 = frown
static func set_mood(p, mood):
	var mouth = p.get_meta("mouth")
	mouth[0].position.y = -0.12 + 0.035 * mood
	mouth[1].position.y = -0.12 - 0.012 * mood
	mouth[2].position.y = -0.12 + 0.035 * mood


static func cow(parent):
	var c = Kit.node(parent)
	Kit.shadow(c, 0.75)
	Kit.use("skin", true)
	var white = Color("#f1ece2")
	var brown = Color("#8a5a36")
	Kit.box(c, Vector3(1.2, 0.62, 0.55), Vector3(0, 0.88, 0), white)
	Kit.box(c, Vector3(0.4, 0.4, 0.57), Vector3(-0.2, 0.95, 0), brown)
	for x in [-0.45, 0.45]:
		for z in [-0.18, 0.18]:
			Kit.cyl(c, 0.08, 0.07, 0.6, Vector3(x, 0.3, z), white, 8)
	Kit.box(c, Vector3(0.42, 0.4, 0.36), Vector3(0.75, 1.2, 0.08), brown)
	Kit.box(c, Vector3(0.2, 0.22, 0.38), Vector3(1.0, 1.1, 0.08), Color("#e8a598"))
	for z in [-0.1, 0.26]:
		Kit.cyl(c, 0.0, 0.05, 0.2, Vector3(0.7, 1.5, z), Color("#d9c8a0"), 6)
		Kit.ball(c, 0.04, Vector3(0.93, 1.3, z), INK)
	var tail = Kit.cyl(c, 0.025, 0.025, 0.6, Vector3(-0.66, 0.88, 0), brown, 6)
	tail.rotation.z = -0.3
	Kit.use("paint")
	return c


static func elephant(parent):
	var e = Kit.node(parent)
	Kit.shadow(e, 1.5)
	Kit.use("wall", true)
	var grey = Color("#6c6f75")
	Kit.ball(e, 0.95, Vector3(0, 1.55, 0), grey, Vector3(1.25, 0.95, 0.9))
	for x in [-0.65, 0.65]:
		for z in [-0.45, 0.45]:
			Kit.cyl(e, 0.24, 0.22, 1.1, Vector3(x, 0.55, z), grey, 10)
	Kit.ball(e, 0.55, Vector3(1.25, 2.0, 0), grey)
	for z in [-0.55, 0.55]:
		Kit.ball(e, 0.45, Vector3(1.05, 2.0, z), grey.darkened(0.12), Vector3(0.35, 1.15, 0.8))
		Kit.ball(e, 0.06, Vector3(1.68, 2.12, z * 0.55), INK)
		var tusk = Kit.cyl(e, 0.02, 0.06, 0.55, Vector3(1.72, 1.55, z * 0.4), Color("#fff9db"), 8)
		tusk.rotation.z = -0.8
	for i in range(5):
		Kit.ball(e, 0.2 - i * 0.022, Vector3(1.68 + i * 0.07, 1.75 - i * 0.27, 0), grey)
	# nettipattam and muthukkuda
	var gold_face = Kit.box(e, Vector3(0.08, 0.7, 0.3), Vector3(1.76, 2.15, 0), GOLD, false, 0.6)
	gold_face.rotation.z = 0.25
	Kit.box(e, Vector3(1.1, 0.12, 1.75), Vector3(0, 2.38, 0), Color("#c92a2a"))
	Kit.cyl(e, 0.03, 0.03, 0.9, Vector3(0, 2.85, 0), GOLD, 6)
	Kit.cyl(e, 0.02, 0.7, 0.35, Vector3(0, 3.35, 0), Color("#e03131"), 14)
	Kit.ring(e, 0.6, 0.72, Vector3(0, 3.18, 0), GOLD, 0.5)
	Kit.use("paint")
	return e


static func crow(parent):
	var c = Kit.node(parent)
	var black = Color("#141414")
	Kit.use("cloth", true)
	Kit.ball(c, 0.16, Vector3.ZERO, black, Vector3(1.4, 0.9, 0.9))
	Kit.ball(c, 0.1, Vector3(0.21, 0.13, 0), Color("#2b2b2b"))
	var beak = Kit.cyl(c, 0.0, 0.04, 0.17, Vector3(0.36, 0.12, 0), Color("#f08c00"), 6)
	beak.rotation.z = -PI * 0.5
	for z in [-0.06, 0.06]:
		Kit.ball(c, 0.022, Vector3(0.27, 0.17, z), Color.WHITE)
	var wings = []
	for z in [-0.17, 0.17]:
		var wing = Kit.box(c, Vector3(0.24, 0.035, 0.18), Vector3(-0.04, 0.03, z), black)
		wing.set_meta("keep", true)
		wings.append(wing)
	Kit.box(c, Vector3(0.2, 0.04, 0.12), Vector3(-0.3, 0.03, 0), black)
	c.set_meta("wings", wings)
	Kit.use("paint")
	return c


static func wheel(parent, pos, radius):
	Kit.use("plain", true)
	var w = Kit.cyl(parent, radius, radius, 0.16, pos, Color("#1b1b1d"), 14)
	w.rotation.x = PI * 0.5
	var hub = Kit.cyl(parent, radius * 0.4, radius * 0.4, 0.18, pos, Color("#adb5bd"), 10)
	hub.rotation.x = PI * 0.5


static func auto_rickshaw(parent):
	var a = Kit.node(parent)
	var yellow = Color("#f9c80e")
	Kit.shadow(a, 0.9)
	Kit.use("vehicle", true)
	Kit.box(a, Vector3(1.5, 0.55, 0.85), Vector3(0, 0.55, 0), Color("#1f2421"))
	Kit.box(a, Vector3(1.3, 0.12, 0.9), Vector3(-0.08, 1.55, 0), yellow)
	Kit.box(a, Vector3(0.45, 0.45, 0.7), Vector3(0.85, 0.55, 0), yellow)
	for x in [-0.68, 0.5]:
		for z in [-0.4, 0.4]:
			Kit.box(a, Vector3(0.07, 0.72, 0.07), Vector3(x, 1.17, z), yellow)
	wheel(a, Vector3(0.85, 0.22, 0), 0.22)
	wheel(a, Vector3(-0.5, 0.22, 0.45), 0.22)
	wheel(a, Vector3(-0.5, 0.22, -0.45), 0.22)
	Kit.text(a, "സ്നേഹം", Vector3(-0.1, 0.6, 0.44), 0.2, Color.WHITE)
	Kit.use("paint")
	return a


static func bus(parent):
	var b = Kit.node(parent)
	Kit.shadow(b, 1.9)
	Kit.use("vehicle", true)
	Kit.box(b, Vector3(4.6, 1.8, 1.4), Vector3(0, 1.3, 0), Color("#c92a2a"))
	Kit.box(b, Vector3(4.62, 0.16, 1.42), Vector3(0, 1.18, 0), Color("#ffd43b"))
	for i in range(5):
		Kit.box(b, Vector3(0.68, 0.55, 1.43), Vector3(-1.7 + i * 0.85, 1.7, 0), Color("#a5d8ff"))
	Kit.text(b, "KSRTC • ആനവണ്ടി", Vector3(0, 0.82, 0.72), 0.34, Color.WHITE)
	for x in [-1.5, 1.5]:
		for z in [-0.7, 0.7]:
			wheel(b, Vector3(x, 0.4, z), 0.4)
	Kit.use("paint")
	return b


static func boat(parent):
	var b = Kit.node(parent)
	var wood = Color("#5c3b1e")
	Kit.use("wood", true)
	Kit.box(b, Vector3(2.6, 0.28, 0.7), Vector3(0, 0.14, 0), wood)
	for side in [-1.0, 1.0]:
		var tip = Kit.cyl(b, 0.0, 0.3, 0.9, Vector3(side * 1.7, 0.24, 0), wood, 6)
		tip.rotation.z = -side * 1.35
	var rower = person(b, "moustache", Color("#1c7ed6"))
	rower.scale = Vector3(0.6, 0.6, 0.6)
	rower.position.y = 0.25
	return b


static func palm(parent, pos, height, lean):
	var p = Kit.node(parent, pos)
	p.set_meta("height", height)
	Kit.use("wood")
	var trunk = Kit.cyl(p, 0.11, 0.19, height, Vector3(lean * height * 0.06, height * 0.5, 0), Color("#7a5230"), 7)
	trunk.rotation.z = -lean * 0.12
	var top = Kit.node(p, Vector3(lean * height * 0.12, height, 0))
	p.set_meta("top", top)
	Kit.use("leaf")
	for i in range(7):
		var leaf = Kit.node(top)
		leaf.rotation = Vector3(0, TAU * i / 7.0, -0.38)
		Kit.ball(leaf, 0.3, Vector3(0.95, 0, 0), Color("#2f9e44") if i % 2 == 0 else Color("#37b24d"), Vector3(3.2, 0.12, 0.85))
	for i in range(3):
		Kit.ball(top, 0.16, Vector3(cos(i * 2.1) * 0.17, -0.18, sin(i * 2.1) * 0.17), Color("#6b8e23"))
	Kit.use("paint")
	return p
