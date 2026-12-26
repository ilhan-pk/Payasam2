extends Control
# First person touch controls, plus the order bubbles drawn over the 3D view.
# Left thumb walks, drag elsewhere to look, short tap to use something.

const Data = preload("res://scripts/data.gd")
const L = preload("res://scripts/lang.gd")
const FONT = preload("res://assets/FreeSansBold.ttf")
const STICK = 85.0

var game
var world
var touches = {}


func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta):
	if game.paused or world.showing():
		release_all()
	queue_redraw()


func release_all():
	touches.clear()
	world.move = Vector2.ZERO


# ---------- touch ----------

func _unhandled_input(ev):
	# Only touches that did not land on a button arrive here.
	if game.paused or world.showing():
		return
	if ev is InputEventScreenTouch and ev.pressed:
		touches[ev.index] = {"start": ev.position, "now": ev.position, "mode": ""}


func _input(ev):
	if ev is InputEventScreenDrag and touches.has(ev.index):
		var t = touches[ev.index]
		t["now"] = ev.position
		if t["mode"] == "" and ev.position.distance_to(t["start"]) > 18.0:
			var left_side = t["start"].x < size.x * 0.35 and t["start"].y > size.y * 0.3
			t["mode"] = "walk" if left_side else "look"
		if t["mode"] == "walk":
			world.move = ((ev.position - t["start"]) / STICK).limit_length(1.0)
		elif t["mode"] == "look":
			world.look(ev.relative)
	elif ev is InputEventScreenTouch and not ev.pressed and touches.has(ev.index):
		var t = touches[ev.index]
		touches.erase(ev.index)
		if t["mode"] == "walk":
			world.move = Vector2.ZERO
		elif t["mode"] == "":
			tap(ev.position)


func _screen(pos):
	if world.camera.is_position_behind(pos):
		return Vector2(-10000, -10000)
	return world.camera.unproject_position(pos)


func _head_of(c, height):
	var node = world.people.get(c["id"])
	if node == null:
		return Vector2(-10000, -10000)
	return _screen(node.global_position + Vector3(0, height * node.scale.y, 0))


func tap(p):
	var type = game.event.get("type", "")
	if type == "crow" and p.distance_to(_screen(world.crow.global_position)) < 100.0:
		game.shoo()
		return
	if type == "cow" and p.distance_to(_screen(world.cow.global_position + Vector3(0, 0.9, 0))) < 130.0:
		game.shoo()
		return
	var best = 1.0
	var pot_key = ""
	var customer = null
	for key in world.pots:
		var spot = _screen(Vector3(world.pots[key]["x"], 1.3, 0))
		var score = p.distance_to(spot) / 85.0
		if score < best:
			best = score
			pot_key = key
	for c in game.customers:
		if c["state"] != "wait":
			continue
		var head = _head_of(c, 1.75)
		var chest = _head_of(c, 1.15)
		var bubble = _head_of(c, 2.3)
		var near = Geometry2D.get_closest_point_to_segment(p, bubble, chest)
		var score = minf(p.distance_to(near), p.distance_to(head)) / 80.0
		if score < best:
			best = score
			customer = c
			pot_key = ""
	if customer != null:
		game.serve(customer)
	elif pot_key != "":
		game.use_pot(pot_key)


# ---------- drawing ----------

func _box(rect, color, radius = 12, border = Color(0, 0, 0, 0), bw = 0):
	var sb = StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 3)
	sb.shadow_color = Color(0, 0, 0, 0.28)
	draw_style_box(sb, rect)


func _tail(x, y, color):
	draw_colored_polygon(PackedVector2Array([Vector2(x - 12, y), Vector2(x + 12, y), Vector2(x, y + 14)]), color)


func _text(content, x, y, width, fs, color):
	draw_string(FONT, Vector2(x - width * 0.5, y), content, HORIZONTAL_ALIGNMENT_CENTER, width, fs, color)


func _draw():
	if game == null or world.showing() or game.paused:
		return
	for key in world.pots:
		_draw_pot_tag(key)
	for c in game.customers:
		_draw_order(c)
	_draw_speech()
	_draw_floaters()
	_draw_pointer()
	for i in touches:
		var t = touches[i]
		if t["mode"] == "walk":
			draw_circle(t["start"], STICK, Color(1, 1, 1, 0.16))
			draw_circle(t["start"] + (t["now"] - t["start"]).limit_length(STICK), 34.0, Color(1, 1, 1, 0.55))


func _draw_pot_tag(key):
	var v = world.pots[key]
	var state = game.pots[key]
	var at = _screen(Vector3(v["x"], 1.13, 0.4))
	_box(Rect2(at.x - 30, at.y - 17, 60, 32), Color(0, 0, 0, 0.62), 10)
	_text(str(state["stock"]), at.x, at.y + 7, 60, 24, Color.WHITE)
	if state["batch"] > 0:
		var top = _screen(Vector3(v["x"], 1.72, 0))
		var done = clampf(1.0 - state["left"] / state["total"], 0.0, 1.0)
		_box(Rect2(top.x - 46, top.y, 92, 14), Color(0, 0, 0, 0.6), 7)
		_box(Rect2(top.x - 46, top.y, maxf(14.0, 92.0 * done), 14), Color("#51cf66"), 7)


func _draw_order(c):
	if c["state"] != "wait" or c["walk"] > 0.35:
		return
	var at = _head_of(c, 2.32)
	var rect = Rect2(at.x - 66, at.y - 44, 132, 72 if c["top"] == "" else 94)
	var can_serve = game.pots[c["want"]]["stock"] >= c["qty"]
	var border = Color("#2b8a3e") if can_serve else Color("#d8a02f")
	_tail(at.x, rect.end.y - 2, border)
	_box(rect, Color("#fff3d6"), 18, border, 5 if can_serve else 3)
	var dot = Vector2(rect.position.x + 26, rect.position.y + 23)
	draw_circle(dot, 13.0, Data.PAYASAM[c["want"]]["color"])
	draw_arc(dot, 13.0, 0.0, TAU, 18, Color("#5c3b1e"), 2.0)
	_text("×%d" % c["qty"], at.x + 14, rect.position.y + 33, 80, 28, Color("#212529"))
	_text(L.t(Data.PAYASAM[c["want"]]["ml"]), at.x, rect.position.y + 56, 126, 19, Color("#495057"))
	if c["top"] != "":
		var got = game.holding == c["top"]
		_text("+ " + L.t(Data.TOPPINGS[c["top"]]["ml"]), at.x, rect.position.y + 79, 126, 20,
			Color("#2b8a3e") if got else Color("#d9480f"))
	var p = clampf(c["patience"] / c["max"], 0.0, 1.0)
	var bar = Color("#e03131").lerp(Color("#2f9e44"), p)
	draw_rect(Rect2(rect.position.x + 10, rect.end.y - 9, 112 * p, 5), bar)


func _draw_speech():
	if game.speech.is_empty():
		return
	var at = Vector2(-10000, -10000)
	for c in game.customers:
		if c["id"] == game.speech["id"]:
			at = _head_of(c, 2.32)
	if at.x < -1000.0:
		return
	var width = 460.0
	var x = clampf(at.x, width * 0.5 + 10.0, size.x - width * 0.5 - 10.0)
	var y = clampf(at.y - 122.0, 92.0, size.y - 260.0)
	_box(Rect2(x - width * 0.5, y, width, 68), Color("#fff9db"), 16, Color("#e67700"), 3)
	_text(game.speech["who"], x, y + 23, width - 16, 17, Color("#c2410c"))
	_text(game.speech["text"], x, y + 53, width - 16, 23, Color("#212529"))


func _draw_floaters():
	for f in game.floaters:
		var base = _screen(Vector3(world.slot_x(f["slot"]), 2.0, -1.15))
		var y = base.y - (1.3 - f["t"]) * 90.0
		draw_string_outline(FONT, Vector2(base.x - 130, y), f["text"], HORIZONTAL_ALIGNMENT_CENTER, 260, 40, 9, Color("#14532d"))
		_text(f["text"], base.x, y, 260, 40, Color("#ffec99"))


# Arrow at the screen edge for anyone you cannot see right now.
func _draw_pointer():
	var left = false
	var right = false
	for c in game.customers:
		var node = world.people.get(c["id"])
		if node == null or c["state"] != "wait" or c["walk"] > 0.35:
			continue
		var at = _head_of(c, 1.75)
		if at.x >= 0.0 and at.x <= size.x:
			continue
		if world.camera.to_local(node.global_position).x < 0.0:
			left = true
		else:
			right = true
	if left:
		_text("◄", 30, size.y * 0.45, 60, 44, Color("#ffd43b"))
	if right:
		_text("►", size.x - 30, size.y * 0.45, 60, 44, Color("#ffd43b"))
