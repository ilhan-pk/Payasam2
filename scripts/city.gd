extends RefCounted
# The town around your shop. It grows each time the shop grows. Buildings are
# merged into a few big meshes so that a whole city stays cheap on a phone.

const Kit = preload("res://scripts/kit.gd")
const Models = preload("res://scripts/models.gd")

# visual layer 2: lit by the shadowless far sun
const LAYER = 2
const WALLS = ["#f7c59f", "#a5d8ff", "#ffe066", "#b2f2bb", "#eebefa", "#ffc9c9", "#f1ece2", "#96f2d7"]
const ROOFS = ["#c2410c", "#9c2a00", "#8a3b12", "#495057"]
const SHOPS = ["ഹോട്ടൽ", "മെഡിക്കൽസ്", "ഫാൻസി സ്റ്റോർ", "ജ്വല്ലറി", "മൊബൈൽ കട", "തുണിക്കട", "പൂക്കട", "സൈക്കിൾ വർക്സ്"]


static func build(parent, stage):
	# the far side sits behind the wide road
	var town = Kit.node(parent, Vector3(0, 0, -5.0))
	var trees = Kit.node(town)
	var solid = Kit.node(town)
	var here = Kit.node(solid, Vector3(0, 0, 5.0))
	_ground(solid)
	_near_rows(solid, town)
	_tall_row(solid, town)
	_landmarks(solid, town)
	_side_streets(here)
	_gardens(here)
	_far_bank(here)
	_hills(solid)
	if stage >= 1:
		_street_lamps(solid)
		_bunting(solid)
		_cinema(solid, town)
	if stage >= 2:
		_clock_tower(solid, town)
		_hoarding(solid, town)
	if stage >= 3:
		_festival_lights(solid)
	for i in range(12 + stage * 4):
		var side = -1.0 if i % 2 == 0 else 1.0
		var spot = Vector3(side * (11.5 + fmod(i * 3.7, 24.0)), 0, -18.0 - fmod(i * 5.3, 14.0))
		Models.palm(trees, spot, 6.0 + (i % 4), side)
	merge(trees)
	merge(solid)
	Kit.use("paint")
	return town


# Joins every mesh under "root" that shares a material into one mesh.
static func merge(root):
	var groups = {}
	_collect(root, Transform3D.IDENTITY, groups)
	for child in root.get_children():
		root.remove_child(child)
		child.queue_free()
	for group in groups:
		var material = group[0]
		var st = SurfaceTool.new()
		for part in groups[group]:
			st.append_from(part[0], 0, part[1])
		var mi = MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = material
		mi.layers = LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


static func _collect(node, xform, groups):
	for child in node.get_children():
		if not child is Node3D:
			continue
		var t = xform * child.transform
		if child is MeshInstance3D:
			var key = [child.material_override, Vector2i(floori((t.origin.x + 8.0) / 16.0), floori(t.origin.z / 20.0))]
			if not groups.has(key):
				groups[key] = []
			groups[key].append([child.mesh, t])
		_collect(child, t, groups)


static func _house(solid, town, x, z, width, height, pick, front = 1.0, label = ""):
	Kit.occluder(town, Vector3(width - 0.2, height - 0.1, 2.2), Vector3(x, height * 0.5, z))
	Kit.use("wall")
	Kit.box(solid, Vector3(width, height, 2.4), Vector3(x, height * 0.5, z), Color(WALLS[pick % WALLS.size()]))
	Kit.use("tin")
	var roof = Kit.box(solid, Vector3(width + 0.4, 0.18, 3.0), Vector3(x, height + 0.12, z + front * 0.15), Color(ROOFS[pick % ROOFS.size()]))
	roof.rotation.x = front * 0.14
	Kit.use("plain")
	var face = z + front * 1.22
	var floors = int(height / 1.4)
	for f in range(floors):
		for i in range(int(width / 1.1)):
			var wx = x - width * 0.5 + 0.65 + i * 1.1
			var lit = (pick + f * 3 + i) % 4 == 0
			Kit.box(solid, Vector3(0.55, 0.7, 0.06), Vector3(wx, 0.75 + f * 1.35, face), Color("#ffd27a") if lit else Color("#2f3b48"), lit)
	if label != "":
		Kit.box(solid, Vector3(width * 0.9, 0.55, 0.1), Vector3(x, 2.05, face + front * 0.06), Color(ROOFS[(pick + 1) % ROOFS.size()]).darkened(0.2))
		var t = Kit.text(town, label, Vector3(x, 2.05, face + front * 0.13), 0.36, Color.WHITE, 0.0 if front > 0.0 else PI)
		t.layers = LAYER


static func _ground(solid):
	Kit.use("ground")
	Kit.box(solid, Vector3(110, 0.1, 42), Vector3(0, -0.2, -38.0), Color("#8f6a3c"))
	Kit.use("road")
	Kit.box(solid, Vector3(110, 0.02, 3.6), Vector3(0, -0.1, -19.0), Color("#3a3d42"))


static func _near_rows(solid, town):
	var n = 0
	for side in [-1.0, 1.0]:
		for i in range(5):
			var x = side * (13.8 + i * 4.6)
			_house(solid, town, x, -15.0, 4.0, 2.7 + (n % 3) * 0.7, n + 2, 1.0, SHOPS[n % SHOPS.size()])
			n += 1


static func _tall_row(solid, town):
	for i in range(19):
		var x = -40.5 + i * 4.5
		_house(solid, town, x, -23.0 - (i % 3) * 0.8, 3.8, 5.6 + ((i * 7) % 5) * 0.7, i)
		if i % 4 == 1:
			Kit.use("plain")
			Kit.cyl(solid, 0.55, 0.55, 0.8, Vector3(x, 6.9 + ((i * 7) % 5) * 0.7, -23.0 - (i % 3) * 0.8), Color("#212529"), 12)


static func _landmarks(solid, _town):
	# temple with tiered tiled roofs
	Kit.use("wall")
	Kit.box(solid, Vector3(4.6, 5.0, 3.0), Vector3(-13.0, 2.5, -29.0), Color("#f1e3c4"))
	Kit.use("tin")
	for i in range(3):
		var r = Kit.cyl(solid, 1.5 - i * 0.4, 3.7 - i * 0.9, 1.2, Vector3(-13.0, 5.6 + i * 1.55, -29.0), Color("#9c3d14"), 4)
		r.rotation.y = PI * 0.25
	Kit.use("metal")
	Kit.cyl(solid, 0.0, 0.22, 1.0, Vector3(-13.0, 9.8, -29.0), Color("#ffd43b"), 8, false, 0.7)
	# church
	Kit.use("wall")
	Kit.box(solid, Vector3(4.0, 6.0, 3.0), Vector3(12.5, 3.0, -29.0), Color("#f8f9fa"))
	Kit.box(solid, Vector3(1.6, 9.0, 1.6), Vector3(12.5, 4.5, -28.2), Color("#e9ecef"))
	Kit.cyl(solid, 0.0, 1.2, 1.3, Vector3(12.5, 9.6, -28.2), Color("#a5d8ff"), 4)
	Kit.use("plain")
	Kit.box(solid, Vector3(0.14, 1.0, 0.14), Vector3(12.5, 10.7, -28.2), Color("#ffd43b"))
	Kit.box(solid, Vector3(0.6, 0.14, 0.14), Vector3(12.5, 10.85, -28.2), Color("#ffd43b"))
	# mosque with dome and minarets
	Kit.use("wall")
	Kit.box(solid, Vector3(5.0, 5.0, 3.0), Vector3(24.0, 2.5, -29.0), Color("#d3f9d8"))
	Kit.ball(solid, 1.7, Vector3(24.0, 5.2, -29.0), Color("#2f9e44"))
	for x in [21.2, 26.8]:
		Kit.cyl(solid, 0.3, 0.35, 8.4, Vector3(x, 4.2, -28.4), Color("#f8f9fa"), 10)
		Kit.ball(solid, 0.45, Vector3(x, 8.6, -28.4), Color("#2f9e44"))


static func _side_streets(solid):
	for side in [-1.0, 1.0]:
		for i in range(3):
			var z = -0.8 + i * 4.6
			var height = 3.0 + ((i + int(side)) % 3) * 0.9
			Kit.use("wall")
			Kit.box(solid, Vector3(3.0, height, 3.8), Vector3(side * 17.5, height * 0.5, z), Color(WALLS[(i * 3 + 1) % WALLS.size()]))
			Kit.use("tin")
			var roof = Kit.box(solid, Vector3(3.8, 0.18, 4.3), Vector3(side * 17.3, height + 0.1, z), Color(ROOFS[i % ROOFS.size()]))
			roof.rotation.z = -side * 0.13
			Kit.use("plain")
			for w in [-0.8, 0.8]:
				Kit.box(solid, Vector3(0.6, 0.7, 0.06), Vector3(side * 17.5 + w, 1.6, z - 1.93), Color("#2f3b48"))
			Kit.box(solid, Vector3(0.6, 1.1, 0.06), Vector3(side * 17.5, 0.55, z - 1.94), Color("#5c3b1e"))
			for w in [-1.0, 1.0]:
				Kit.box(solid, Vector3(0.06, 0.8, 0.7), Vector3(side * 15.97, 1.3, z + w * 0.9), Color("#2f3b48"))


static func _gardens(solid):
	# lawns, compound walls and banana plants beside your shop
	for side in [-1.0, 1.0]:
		Kit.use("ground")
		Kit.box(solid, Vector3(9.0, 0.03, 12.0), Vector3(side * 11.0, -0.005, 3.0), Color("#5f7f3a"))
		Kit.use("wall")
		Kit.box(solid, Vector3(0.18, 0.75, 12.0), Vector3(side * 15.6, 0.37, 3.0), Color("#c9b79c"))
		Kit.use("leaf")
		for i in range(7):
			var at = Vector3(side * (7.0 + fmod(i * 2.9, 7.0)), 0, -1.6 + i * 1.6)
			Kit.cyl(solid, 0.07, 0.1, 1.2, at + Vector3(0, 0.6, 0), Color("#6b8e23"), 7)
			for n in range(5):
				var leaf = Kit.ball(solid, 0.3, at + Vector3(cos(n * 1.26) * 0.4, 1.3, sin(n * 1.26) * 0.4), Color("#37b24d"), Vector3(1.7, 0.12, 0.6))
				leaf.rotation = Vector3(0, -n * 1.26, -0.45)
			Kit.ball(solid, 0.35, at + Vector3(side * 0.9, 0.2, 0.5), Color("#2b8a3e"), Vector3(1.3, 0.8, 1.1))


static func _far_bank(solid):
	# village across the backwater, seen when the camera turns around
	Kit.use("ground")
	Kit.box(solid, Vector3(100, 0.3, 14), Vector3(0, 0.0, 23.0), Color("#6b8e23"))
	for i in range(15):
		var x = -35.0 + i * 5.0
		var z = 20.0 + (i % 3) * 2.0
		Kit.use("wall")
		Kit.box(solid, Vector3(2.6, 1.8, 2.0), Vector3(x, 1.0, z), Color(WALLS[(i * 5) % WALLS.size()]))
		Kit.use("tin")
		var roof = Kit.cyl(solid, 0.0, 2.3, 1.2, Vector3(x, 2.5, z), Color(ROOFS[i % ROOFS.size()]), 4)
		roof.rotation.y = PI * 0.25


static func _hills(solid):
	Kit.use("leaf")
	for i in range(13):
		var x = -72.0 + i * 12.0
		var tall = 9.0 + ((i * 5) % 7)
		Kit.ball(solid, 1.0, Vector3(x, 0.0, -54.0 - (i % 2) * 6.0), Color("#2b6a45") if i % 2 == 0 else Color("#3b7d55"), Vector3(11.0, tall, 6.0))


static func _street_lamps(solid):
	for x in [-14.0, -10.5, 10.5, 14.0]:
		Kit.use("metal")
		Kit.cyl(solid, 0.06, 0.09, 3.6, Vector3(x, 1.8, -8.7), Color("#495057"), 8, false, 0.4)
		Kit.box(solid, Vector3(0.6, 0.06, 0.06), Vector3(x, 3.6, -8.45), Color("#495057"))
		Kit.ball(solid, 0.16, Vector3(x, 3.48, -8.2), Color("#ffdf9a"), Vector3.ONE, true)


static func _bunting(solid):
	Kit.use("cloth")
	var colors = ["#e03131", "#fab005", "#2f9e44", "#1c7ed6", "#f76707"]
	for i in range(56):
		var x = -13.75 + i * 0.5
		var y = 2.95 - absf(sin(i * PI / 14.0)) * 0.3
		var flag = Kit.cyl(solid, 0.14, 0.0, 0.26, Vector3(x, y, -8.0), Color(colors[i % colors.size()]), 3)
		flag.scale = Vector3(1.0, 1.0, 0.2)


static func _cinema(solid, town):
	Kit.use("wall")
	Kit.box(solid, Vector3(8.0, 7.6, 3.0), Vector3(-26.0, 3.8, -28.0), Color("#862e9c"))
	var t = Kit.text(town, "ശ്രീ മുരുകൻ ടാക്കീസ്", Vector3(-26.0, 6.8, -26.4), 0.8, Color("#ffd43b"))
	t.layers = LAYER
	Kit.use("plain")
	for i in range(3):
		Kit.box(solid, Vector3(2.0, 2.8, 0.1), Vector3(-28.4 + i * 2.4, 3.6, -26.44), Color(["#e8590c", "#1971c2", "#c2255c"][i]))


static func _clock_tower(solid, _town):
	Kit.use("wall")
	Kit.box(solid, Vector3(1.8, 8.4, 1.8), Vector3(0, 4.2, -27.0), Color("#c92a2a"))
	Kit.use("tin")
	var cap = Kit.cyl(solid, 0.0, 1.7, 1.2, Vector3(0, 9.0, -27.0), Color("#5c3b1e"), 4)
	cap.rotation.y = PI * 0.25
	Kit.use("plain")
	var face = Kit.cyl(solid, 0.65, 0.65, 0.1, Vector3(0, 7.4, -26.05), Color("#fff9db"), 20)
	face.rotation.x = PI * 0.5
	Kit.box(solid, Vector3(0.07, 0.5, 0.04), Vector3(0, 7.6, -25.98), Color("#212529"))
	Kit.box(solid, Vector3(0.38, 0.07, 0.04), Vector3(0.16, 7.4, -25.98), Color("#212529"))


static func _hoarding(solid, town):
	Kit.use("metal")
	for x in [4.4, 8.0]:
		Kit.cyl(solid, 0.1, 0.1, 7.0, Vector3(x, 3.5, -20.6), Color("#495057"), 8)
	Kit.use("paint")
	Kit.box(solid, Vector3(5.4, 2.0, 0.15), Vector3(6.2, 7.4, -20.6), Color("#087f5b"))
	for line in [["കുട്ടൻസ് പായസം", 7.85, 0.62], ["നാട്ടിലെ No.1 മധുരം!", 7.0, 0.42]]:
		var t = Kit.text(town, line[0], Vector3(6.2, line[1], -20.5), line[2], Color("#ffec99"))
		t.layers = LAYER


static func _festival_lights(solid):
	Kit.use("plain")
	var colors = ["#ff6b6b", "#ffd43b", "#69db7c", "#74c0fc", "#f783ac"]
	for i in range(90):
		var x = -22.0 + i * 0.5
		var y = 5.3 - absf(sin(i * PI / 10.0)) * 0.5
		Kit.ball(solid, 0.09, Vector3(x, y, -13.6), Color(colors[i % colors.size()]), Vector3.ONE, true)
