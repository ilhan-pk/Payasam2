extends RefCounted
# Baked lighting for the ground. Sun shadows and the dark patches where things
# meet the floor are painted once, when the town is built, then blurred into
# soft edges: red = sunlight, green = openness. It costs nothing per frame.

const AREA = Rect2(-80.0, -30.0, 160.0, 44.0) # x, z
const SIZE = Vector2i(1280, 352)
const HALF = Vector2i(640, 176)
const Kit = preload("res://scripts/kit.gd")

# things that throw a shadow but do not hide others: [centre, size]
const CASTERS = [
	[Vector3(0, 3.3, 1.35), Vector3(8.2, 0.12, 3.9)], # shop roof
	[Vector3(0, 0.5, 0.0), Vector3(7.0, 1.0, 0.75)], # counter
	[Vector3(-3.75, 1.6, -0.35), Vector3(0.18, 3.2, 0.18)],
	[Vector3(3.75, 1.6, -0.35), Vector3(0.18, 3.2, 0.18)],
	[Vector3(5.6, 0.45, -2.3), Vector3(0.6, 0.9, 0.6)], # drums
	[Vector3(6.3, 0.45, -2.9), Vector3(0.6, 0.9, 0.6)],
	[Vector3(6.4, 0.45, -1.9), Vector3(0.6, 0.9, 0.6)],
	[Vector3(-8.6, 2.6, -14.2), Vector3(0.25, 5.2, 0.25)], # poles
	[Vector3(8.6, 2.6, -14.2), Vector3(0.25, 5.2, 0.25)],
]


# palms: [position, height] of each tree that should throw a shadow
static func bake(root, sun_dir, palms = []):
	var sun = _blank()
	var open = _blank()
	var dir = sun_dir.normalized()
	var boxes = []
	_collect(root, boxes)
	for box in boxes:
		if box.position.y < 0.5:
			_rect(open, box.grow(0.35), 0.55)
	for c in CASTERS:
		boxes.append(AABB(c[0] - c[1] * 0.5, c[1]))
	for box in boxes:
		_shadow(sun, box, dir)
	for palm in palms:
		# a thin trunk line and a leafy head, cast away from the sun
		var foot = Vector2(palm[0].x, palm[0].z)
		var head = foot - Vector2(dir.x, dir.z).normalized() * palm[1] * 0.8
		var side = (head - foot).orthogonal().normalized() * 0.14
		_fill(sun, PackedVector2Array([foot - side, head - side, head + side, foot + side]), 0.2)
		var crown = PackedVector2Array()
		for i in range(14):
			crown.append(head + Vector2.from_angle(TAU * i / 14.0) * (1.6 if i % 2 == 0 else 0.8))
		_fill(sun, crown, 0.3)
	for stain in Kit.stains:
		_rect(open, stain[0], 1.0 - stain[1] * 0.6)
	var red = _soften(sun)
	var green = _soften(open)
	var data = PackedByteArray()
	data.resize(red.size() * 2)
	for i in range(red.size()):
		data[i * 2] = red[i]
		data[i * 2 + 1] = green[i]
	var image = Image.create_from_data(HALF.x, HALF.y, false, Image.FORMAT_RG8, data)
	return ImageTexture.create_from_image(image)


static func _blank():
	var image = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_L8)
	image.fill(Color.WHITE)
	return image


# averaging down and back up blurs the hard edges into soft ones
static func _soften(image):
	image.shrink_x2()
	image.shrink_x2()
	image.resize(HALF.x, HALF.y, Image.INTERPOLATE_CUBIC)
	return image.get_data()


static func _collect(node, boxes):
	for child in node.get_children():
		if child.is_queued_for_deletion():
			continue
		if child is OccluderInstance3D and child.occluder is BoxOccluder3D:
			var size = child.occluder.size
			boxes.append(child.global_transform * AABB(-size * 0.5, size))
		_collect(child, boxes)


static func _shadow(image, box, dir):
	var points = PackedVector2Array()
	for i in range(8):
		var corner = box.get_endpoint(i)
		var drop = maxf(corner.y, 0.0) / maxf(dir.y, 0.05)
		points.append(Vector2(corner.x - dir.x * drop, corner.z - dir.z * drop))
	_fill(image, Geometry2D.convex_hull(points), 0.0)


static func _rect(image, box, value):
	var a = Vector2(box.position.x, box.position.z)
	var b = Vector2(box.end.x, box.end.z)
	_fill(image, PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]), value)


# Paints a polygon given in world x, z, one row at a time; keeps the darkest.
static func _fill(image, world_points, value):
	var scale = Vector2(SIZE) / AREA.size
	var points = []
	for p in world_points:
		points.append((p - AREA.position) * scale)
	var top = INF
	var bottom = -INF
	for p in points:
		top = minf(top, p.y)
		bottom = maxf(bottom, p.y)
	for y in range(clampi(int(top), 0, SIZE.y), clampi(int(bottom) + 1, 0, SIZE.y)):
		var crossings = []
		var row = y + 0.5
		for i in range(points.size()):
			var a = points[i]
			var b = points[(i + 1) % points.size()]
			if (a.y <= row) != (b.y <= row):
				crossings.append(a.x + (row - a.y) / (b.y - a.y) * (b.x - a.x))
		crossings.sort()
		for i in range(0, crossings.size() - 1, 2):
			var from = clampi(int(round(crossings[i])), 0, SIZE.x)
			var to = clampi(int(round(crossings[i + 1])), 0, SIZE.x)
			if value <= 0.0:
				# full shadow is darkest of all, so the row can be filled at once
				if to > from:
					image.fill_rect(Rect2i(from, y, to - from, 1), Color.BLACK)
				continue
			for x in range(from, to):
				if image.get_pixel(x, y).r > value:
					image.set_pixel(x, y, Color(value, value, value))
