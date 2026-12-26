extends RefCounted
# Helpers for building low-poly 3D objects from code. Meshes and materials are
# cached and shared, and finished objects are squashed into few meshes, which
# keeps phones fast.

const FONT = preload("res://assets/FreeSansBold.ttf")
const SURFACE = preload("res://shaders/surface.gdshader")
const BLOB = preload("res://shaders/blob.gdshader")
const DETAIL = preload("res://assets/detail.png")
const LAYERS = 10
# surface type: [texture layer in assets/detail.png, repeats per metre]
const STYLES = {
	"paint": [1, 0.5], "wall": [1, 0.55], "wood": [2, 0.8], "cloth": [3, 2.0],
	"skin": [0, 1.0], "plain": [0, 1.0], "metal": [4, 1.6], "vehicle": [4, 0.8],
	"tin": [5, 0.7], "ground": [6, 0.35], "road": [7, 0.4], "leaf": [8, 1.4],
	"water": [9, 0.18],
}

static var _mats = {}
static var _meshes = {}
static var _arrays = {}
static var _paint_mat = null
static var _bake = null
static var _day = Vector3.ONE
static var _style = "paint"
static var _detail = null
# soft patches under still scenery, painted into the ground: [AABB, strength]
static var stains = []


# Picks the surface type, and so the texture, for whatever is built next.
static func use(style_name, _moving = false):
	_style = style_name


static func _textures():
	if _detail == null:
		var strip = DETAIL.get_image()
		if strip.is_compressed():
			strip.decompress()
		strip.convert(Image.FORMAT_RGB8)
		var side = strip.get_width()
		var images = []
		for i in range(LAYERS):
			var layer = strip.get_region(Rect2i(0, i * side, side, side))
			layer.generate_mipmaps()
			images.append(layer)
		_detail = Texture2DArray.new()
		_detail.create_from_images(images)
	return _detail


static func _surface():
	var m = ShaderMaterial.new()
	m.shader = SURFACE
	m.set_shader_parameter("detail", _textures())
	m.set_shader_parameter("day_tint", _day)
	m.set_shader_parameter("bake_tex", _bake)
	m.set_shader_parameter("baked", _bake != null)
	return m


static func _set_all(param, value):
	var list = _mats.values()
	list.append(_paint_mat)
	for m in list:
		if m is ShaderMaterial and m.shader == SURFACE:
			m.set_shader_parameter(param, value)


static func set_bake(tex):
	_bake = tex
	_set_all("bake_tex", tex)
	_set_all("baked", tex != null)


# Tints the whole world: evening, rain, power cut.
static func set_day(tint):
	_day = tint
	_set_all("day_tint", tint)


# A solid block that hides what is behind it, and casts the baked shadows.
static func occluder(parent, dims, pos):
	var shape = BoxOccluder3D.new()
	shape.size = dims
	var o = OccluderInstance3D.new()
	o.occluder = shape
	o.position = pos
	parent.add_child(o)
	return o


static func mat(color, unshaded = false, _metal = 0.0):
	var key = "%s|%s|%s" % [color.to_html(), unshaded, _style]
	if _mats.has(key):
		return _mats[key]
	var m
	if color.a < 1.0:
		m = StandardMaterial3D.new()
		m.albedo_color = color
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	else:
		m = _surface()
		var info = STYLES[_style]
		var tex = Vector2(0, 1.0) if unshaded else Vector2(info[0], info[1])
		m.set_shader_parameter("tint", color)
		m.set_shader_parameter("tex_info", tex)
		m.set_meta("tex", tex)
		m.set_shader_parameter("full_bright", 1.0 if unshaded else 0.0)
		# what squash() needs to carry the colour into a merged mesh
		m.set_meta("paint", Color(color.r, color.g, color.b, 0.0 if unshaded else 1.0))
	_mats[key] = m
	return m


# Merges the still parts of an object, one mesh per joint, so each person or
# vehicle costs a few draw calls instead of dozens. Parts marked "keep" stay.
static func squash(node):
	var parts = []
	for child in node.get_children():
		if child is MeshInstance3D and child.get_child_count() == 0 and child.visible \
				and not child.has_meta("keep") and child.material_override.has_meta("paint"):
			parts.append([child.mesh, child.transform, child.material_override.get_meta("paint"), child.material_override.get_meta("tex")])
			node.remove_child(child)
			child.free()
		elif child is Node3D:
			squash(child)
	if not parts.is_empty():
		_combine(node, parts)


# Merges everything under "root" into one mesh per map cell, so that the camera
# can skip the cells behind it. Only for scenery that never moves.
static func squash_cells(root):
	var cells = {}
	_gather(root, Transform3D.IDENTITY, cells)
	for cell in cells:
		_combine(root, cells[cell])


static func _gather(node, xform, cells):
	for child in node.get_children():
		if not child is Node3D:
			continue
		var t = xform * child.transform
		_gather(child, t, cells)
		if child is MeshInstance3D and child.has_meta("stain"):
			stains.append([t * child.mesh.get_aabb().grow(-0.15), child.get_meta("stain")])
			node.remove_child(child)
			child.free()
			continue
		if child is MeshInstance3D and child.material_override.has_meta("paint"):
			var cell = Vector2i(floori((t.origin.x + 8.0) / 16.0), floori(t.origin.z / 20.0))
			if not cells.has(cell):
				cells[cell] = []
			cells[cell].append([child.mesh, t, child.material_override.get_meta("paint"), child.material_override.get_meta("tex")])
			if child.get_child_count() == 0:
				node.remove_child(child)
				child.free()


static func _combine(parent, parts):
	var verts = PackedVector3Array()
	var normals = PackedVector3Array()
	var colors = PackedColorArray()
	var textures = PackedVector2Array()
	var indices = PackedInt32Array()
	for part in parts:
		var mesh = part[0]
		if not _arrays.has(mesh):
			_arrays[mesh] = mesh.get_mesh_arrays()
		var source = _arrays[mesh]
		var t = part[1]
		var base = verts.size()
		verts.append_array(t * source[Mesh.ARRAY_VERTEX])
		normals.append_array(Transform3D(t.basis.inverse().transposed(), Vector3.ZERO) * source[Mesh.ARRAY_NORMAL])
		var paint = PackedColorArray()
		paint.resize(source[Mesh.ARRAY_VERTEX].size())
		paint.fill(part[2])
		colors.append_array(paint)
		var tex = PackedVector2Array()
		tex.resize(paint.size())
		tex.fill(part[3])
		textures.append_array(tex)
		for i in source[Mesh.ARRAY_INDEX]:
			indices.append(base + i)
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV2] = textures
	arrays[Mesh.ARRAY_INDEX] = indices
	var merged = ArrayMesh.new()
	merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if _paint_mat == null:
		_paint_mat = _surface()
		_paint_mat.set_shader_parameter("vertex_paint", true)
	var mi = MeshInstance3D.new()
	mi.mesh = merged
	mi.material_override = _paint_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


static func _put(parent, mesh, pos, color, unshaded = false, metal = 0.0):
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color, unshaded, metal)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func node(parent, pos = Vector3.ZERO):
	var n = Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


static func box(parent, dims, pos, color, unshaded = false, metal = 0.0):
	var key = "box%s" % dims
	if not _meshes.has(key):
		var m = BoxMesh.new()
		m.size = dims
		_meshes[key] = m
	return _put(parent, _meshes[key], pos, color, unshaded, metal)


static func cyl(parent, top, bottom, height, pos, color, segs = 12, unshaded = false, metal = 0.0):
	var key = "cyl%.3f_%.3f_%.3f_%d" % [top, bottom, height, segs]
	if not _meshes.has(key):
		var m = CylinderMesh.new()
		m.top_radius = top
		m.bottom_radius = bottom
		m.height = height
		m.radial_segments = segs
		m.rings = 1
		_meshes[key] = m
	return _put(parent, _meshes[key], pos, color, unshaded, metal)


static func ball(parent, radius, pos, color, stretch = Vector3.ONE, unshaded = false, metal = 0.0):
	var key = "ball%.3f" % radius
	if not _meshes.has(key):
		var m = SphereMesh.new()
		m.radius = radius
		m.height = radius * 2.0
		m.radial_segments = 10
		m.rings = 6
		_meshes[key] = m
	var mi = _put(parent, _meshes[key], pos, color, unshaded, metal)
	mi.scale = stretch
	return mi


static func ring(parent, inner, outer, pos, color, metal = 0.0):
	var key = "ring%.3f_%.3f" % [inner, outer]
	if not _meshes.has(key):
		var m = TorusMesh.new()
		m.inner_radius = inner
		m.outer_radius = outer
		m.rings = 12
		m.ring_segments = 5
		_meshes[key] = m
	return _put(parent, _meshes[key], pos, color, false, metal)


# A round bar from one point to another (arms, sticks).
static func rod(parent, from, to, start_radius, end_radius, color):
	var way = to - from
	var mi = cyl(parent, end_radius, start_radius, way.length(), (from + to) * 0.5, color, 10)
	mi.basis = Basis(Quaternion(Vector3.UP, way.normalized()))
	return mi


# Flat text in the 3D world. "height" is the letter height in metres.
static func text(parent, content, pos, height, color, yaw = 0.0):
	var l = Label3D.new()
	l.text = content
	l.font = FONT
	l.font_size = 64
	l.pixel_size = height / 64.0
	l.modulate = color
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, 0.6)
	l.double_sided = false
	l.position = pos
	l.rotation.y = yaw
	parent.add_child(l)
	return l


# Soft dark patch where something meets the floor.
static func contact(parent, pos, width, depth, strength = 0.55, square = 0.0):
	var key = "plane%.2f_%.2f" % [width, depth]
	if not _meshes.has(key):
		var p = PlaneMesh.new()
		p.size = Vector2(width, depth)
		_meshes[key] = p
	var mat_key = "blob%.2f_%.2f" % [strength, square]
	if not _mats.has(mat_key):
		var m = ShaderMaterial.new()
		m.shader = BLOB
		m.set_shader_parameter("strength", strength)
		m.set_shader_parameter("square", square)
		_mats[mat_key] = m
	var mi = MeshInstance3D.new()
	mi.mesh = _meshes[key]
	mi.material_override = _mats[mat_key]
	mi.position = pos
	mi.set_meta("stain", strength)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func shadow(parent, radius):
	return contact(parent, Vector3(0, 0.016, 0), radius * 2.4, radius * 2.4, 0.5)
