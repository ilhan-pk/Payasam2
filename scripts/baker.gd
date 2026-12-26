extends RefCounted
# Baked lighting for the ground. The sun's shadows and the dark patches at the
# foot of every building are worked out once, when the town is built, and stored
# in a small texture: red = sunlight, green = openness. It costs nothing per frame.

const AREA = Rect2(-32.0, -30.0, 64.0, 44.0) # x, z
const WIDTH = 384
const HEIGHT = 264
const AO_REACH = 0.9


# palms: [position, height] of each tree that should throw a shadow
static func bake(root, sun_dir, palms = []):
	var boxes = []
	_collect(root, boxes)
	var sun = PackedFloat32Array()
	var open = PackedFloat32Array()
	sun.resize(WIDTH * HEIGHT)
	sun.fill(1.0)
	open.resize(WIDTH * HEIGHT)
	open.fill(1.0)
	var dir = sun_dir.normalized()
	for box in boxes:
		_cast_shadow(sun, box, dir)
		if box.position.y < 0.5:
			_darken_foot(open, box)
	for palm in palms:
		# a trunk line and a leafy blob, cast away from the sun
		var away = Vector3(-dir.x, 0, -dir.z).normalized() * palm[1] * 0.8
		for i in range(8):
			_stamp(sun, palm[0] + away * (i / 8.0), 0.22, 0.25)
		_stamp(sun, palm[0] + away, 1.5, 0.3)
	var data = PackedByteArray()
	data.resize(WIDTH * HEIGHT * 2)
	for y in range(HEIGHT):
		for x in range(WIDTH):
			# average the neighbours so shadow edges are soft
			var total = 0.0
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					total += sun[clampi(y + dy, 0, HEIGHT - 1) * WIDTH + clampi(x + dx, 0, WIDTH - 1)]
			var i = y * WIDTH + x
			data[i * 2] = int(total / 9.0 * 255.0)
			data[i * 2 + 1] = int(open[i] * 255.0)
	var image = Image.create_from_data(WIDTH, HEIGHT, false, Image.FORMAT_RG8, data)
	return ImageTexture.create_from_image(image)


static func _collect(node, boxes):
	for child in node.get_children():
		if child.is_queued_for_deletion():
			continue
		if child is OccluderInstance3D and child.occluder is BoxOccluder3D:
			var size = child.occluder.size
			boxes.append(child.global_transform * AABB(-size * 0.5, size))
		_collect(child, boxes)


static func _texel_range(from, to, origin, length, count):
	var first = clampi(int((from - origin) / length * count), 0, count)
	var last = clampi(int((to - origin) / length * count) + 1, 0, count)
	return range(first, last)


static func _world(x, y):
	return Vector3(AREA.position.x + (x + 0.5) / WIDTH * AREA.size.x, 0.02,
		AREA.position.y + (y + 0.5) / HEIGHT * AREA.size.y)


static func _cast_shadow(sun, box, dir):
	# the shadow can only fall between the box and its projection away from the sun
	var reach = Vector3(-dir.x, 0, -dir.z) * (box.end.y / maxf(dir.y, 0.05))
	var low = box.position.min(box.position + reach)
	var high = box.end.max(box.end + reach)
	for y in _texel_range(low.z, high.z, AREA.position.y, AREA.size.y, HEIGHT):
		for x in _texel_range(low.x, high.x, AREA.position.x, AREA.size.x, WIDTH):
			if box.intersects_ray(_world(x, y), dir) != null:
				sun[y * WIDTH + x] = 0.0


# a soft round shadow
static func _stamp(sun, centre, radius, strength):
	for y in _texel_range(centre.z - radius, centre.z + radius, AREA.position.y, AREA.size.y, HEIGHT):
		for x in _texel_range(centre.x - radius, centre.x + radius, AREA.position.x, AREA.size.x, WIDTH):
			var p = _world(x, y)
			var near = 1.0 - Vector2(p.x - centre.x, p.z - centre.z).length() / radius
			if near > 0.0:
				var i = y * WIDTH + x
				sun[i] = minf(sun[i], 1.0 - minf(1.0, near * 2.0) * (1.0 - strength))


static func _darken_foot(open, box):
	for y in _texel_range(box.position.z - AO_REACH, box.end.z + AO_REACH, AREA.position.y, AREA.size.y, HEIGHT):
		for x in _texel_range(box.position.x - AO_REACH, box.end.x + AO_REACH, AREA.position.x, AREA.size.x, WIDTH):
			var p = _world(x, y)
			var dx = maxf(maxf(box.position.x - p.x, p.x - box.end.x), 0.0)
			var dz = maxf(maxf(box.position.z - p.z, p.z - box.end.z), 0.0)
			var near = 1.0 - clampf(Vector2(dx, dz).length() / AO_REACH, 0.0, 1.0)
			var i = y * WIDTH + x
			open[i] = minf(open[i], 1.0 - 0.5 * near)
