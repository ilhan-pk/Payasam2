extends RefCounted
# Helpers for building low-poly 3D objects from code. Meshes, materials and the
# procedural textures are cached and shared, which keeps phones fast.

const FONT = preload("res://assets/FreeSansBold.ttf")
const SURFACE = preload("res://shaders/surface.gdshader")
const BLOB = preload("res://shaders/blob.gdshader")
const TEX = 256

# dirt, rust, bump, texture scale, roughness, normal map, wet, stretch
const STYLES = {
	"paint": [0.35, 0.05, 0.35, 0.9, 0.72, "dents", 0.0, Vector3.ONE],
	"wall": [0.3, 0.0, 0.35, 0.6, 0.9, "dents", 0.0, Vector3.ONE],
	"wood": [0.3, 0.0, 0.6, 1.0, 0.7, "folds", 0.0, Vector3(3.0, 0.5, 3.0)],
	"cloth": [0.12, 0.0, 0.75, 2.0, 0.95, "folds", 0.0, Vector3(1.6, 0.6, 1.6)],
	"skin": [0.03, 0.0, 0.12, 3.0, 0.62, "dents", 0.0, Vector3.ONE],
	"plain": [0.0, 0.0, 0.15, 2.0, 0.6, "dents", 0.0, Vector3.ONE],
	"metal": [0.2, 0.12, 0.45, 2.2, 0.3, "dents", 0.0, Vector3.ONE],
	"vehicle": [0.45, 0.4, 0.35, 0.9, 0.55, "dents", 0.0, Vector3.ONE],
	"tin": [0.4, 0.8, 0.5, 0.8, 0.55, "dents", 0.0, Vector3.ONE],
	"ground": [0.25, 0.0, 0.45, 0.7, 0.95, "gravel", 0.3, Vector3.ONE],
	"road": [0.2, 0.0, 0.85, 1.0, 0.8, "gravel", 0.85, Vector3.ONE],
	"water": [0.0, 0.0, 0.18, 0.3, 0.06, "folds", 0.0, Vector3.ONE],
	"leaf": [0.08, 0.0, 0.5, 2.0, 0.55, "folds", 0.0, Vector3.ONE],
}

static var style = "paint"
static var local = false
static var _mats = {}
static var _meshes = {}
static var _tex = {}


# Picks the surface type for whatever is built next. "moving" is for things
# that walk or drive, so their texture does not slide over them.
static func use(style_name, moving = false):
	style = style_name
	local = moving


static func _noise(kind, frequency, seed_value):
	var n = FastNoiseLite.new()
	n.noise_type = kind
	n.frequency = frequency
	n.seed = seed_value
	n.fractal_octaves = 4
	return n


static func _normal_map(noise, strength):
	var img = noise.get_seamless_image(TEX, TEX)
	img.bump_map_to_normal_map(strength)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# the baked ground lighting, shared by every solid material
static var bake_tex = null
static var bake_sun = 0.0


static func set_bake(tex, sun_amount):
	bake_tex = tex
	bake_sun = sun_amount
	for m in _mats.values():
		if m is ShaderMaterial and m.shader == SURFACE:
			m.set_shader_parameter("bake_tex", bake_tex)
			m.set_shader_parameter("bake_sun", bake_sun)
			m.set_shader_parameter("baked", bake_tex != null)


# A solid block that hides what is behind it, and casts the baked shadows.
static func occluder(parent, dims, pos):
	var shape = BoxOccluder3D.new()
	shape.size = dims
	var o = OccluderInstance3D.new()
	o.occluder = shape
	o.position = pos
	parent.add_child(o)
	return o


static func textures():
	if not _tex.is_empty():
		return _tex
	# red: big dirt blotches, green: fine grain
	var blotch = _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.018, 11).get_seamless_image(TEX, TEX)
	var grain = _noise(FastNoiseLite.TYPE_CELLULAR, 0.09, 5).get_seamless_image(TEX, TEX)
	var packed = Image.create(TEX, TEX, false, Image.FORMAT_RGB8)
	for y in range(TEX):
		for x in range(TEX):
			packed.set_pixel(x, y, Color(blotch.get_pixel(x, y).r, grain.get_pixel(x, y).r, 0.0))
	packed.generate_mipmaps()
	_tex["grime"] = ImageTexture.create_from_image(packed)

	var dents = _noise(FastNoiseLite.TYPE_CELLULAR, 0.028, 3)
	dents.fractal_type = FastNoiseLite.FRACTAL_NONE
	_tex["dents"] = _normal_map(dents, 5.0)
	var folds = _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.016, 21)
	folds.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	folds.domain_warp_enabled = true
	folds.domain_warp_amplitude = 20.0
	_tex["folds"] = _normal_map(folds, 7.0)
	_tex["gravel"] = _normal_map(_noise(FastNoiseLite.TYPE_CELLULAR, 0.11, 8), 4.0)
	return _tex


static func mat(color, unshaded = false, metal = 0.0):
	var surface = style
	if metal > 0.0 and surface != "vehicle":
		surface = "metal"
	var key = "%s|%s|%s|%s|%s" % [color.to_html(), unshaded, metal, surface, local]
	if _mats.has(key):
		return _mats[key]
	var m
	if unshaded or color.a < 1.0:
		m = StandardMaterial3D.new()
		m.albedo_color = color
		if unshaded:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if color.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		elif unshaded:
			# brighter than white, so flames and bulbs glow
			m.albedo_color = Color(color.r * 1.7, color.g * 1.7, color.b * 1.7)
	else:
		var s = STYLES[surface]
		var tex = textures()
		m = ShaderMaterial.new()
		m.shader = SURFACE
		m.set_shader_parameter("tint", color)
		m.set_shader_parameter("metal", metal)
		m.set_shader_parameter("dirt", s[0])
		m.set_shader_parameter("rust", s[1])
		m.set_shader_parameter("bump", s[2])
		m.set_shader_parameter("tex_scale", s[3])
		m.set_shader_parameter("base_rough", s[4])
		m.set_shader_parameter("normal_tex", tex[s[5]])
		m.set_shader_parameter("wet", s[6])
		m.set_shader_parameter("stretch", s[7])
		m.set_shader_parameter("local_space", local)
		m.set_shader_parameter("grime_tex", tex["grime"])
		m.set_shader_parameter("bake_tex", bake_tex)
		m.set_shader_parameter("bake_sun", bake_sun)
		m.set_shader_parameter("baked", bake_tex != null)
	_mats[key] = m
	return m


static func _put(parent, mesh, pos, color, unshaded = false, metal = 0.0):
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color, unshaded, metal)
	mi.position = pos
	if unshaded or color.a < 1.0:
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
		m.radial_segments = 16
		m.rings = 8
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
		m.rings = 20
		m.ring_segments = 8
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
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func shadow(parent, radius):
	return contact(parent, Vector3(0, 0.016, 0), radius * 2.4, radius * 2.4, 0.5)
