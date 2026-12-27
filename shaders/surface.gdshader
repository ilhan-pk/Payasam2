shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
// One cheap shader for every solid surface: one texture read, a fixed warm sun
// and cool shade worked out per corner, and soft ground shadows from a picture
// painted once by scripts/baker.gd. No live lights.

uniform vec4 tint : source_color = vec4(1.0);
uniform bool vertex_paint = false; // merged meshes carry colour and texture
uniform float full_bright = 0.0; // bulbs and flames
uniform vec2 tex_info = vec2(0.0, 1.0); // texture layer, repeats per metre
uniform sampler2DArray detail : repeat_enable, filter_linear_mipmap;
uniform vec3 day_tint = vec3(1.0);
uniform bool baked = false;
uniform sampler2D bake_tex : repeat_disable, filter_linear, hint_default_white;

const vec3 SUN = vec3(-0.705, 0.453, 0.554);
const float ROAD = 7.0;

varying vec3 shade;
varying vec3 world_pos;
varying vec3 obj_pos;
varying vec3 obj_nrm;
varying float up_amount;
varying flat vec2 tex_id;

void vertex() {
	vec3 paint = tint.rgb;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// OpenGL (phones without Vulkan) hands colours over as they are, not as light
	paint = pow(paint, vec3(2.2));
#endif
	float lit = 1.0 - full_bright;
	tex_id = tex_info;
	if (vertex_paint) {
		paint = pow(COLOR.rgb, vec3(2.2));
		lit = COLOR.a;
		tex_id = UV2;
	}
	obj_pos = VERTEX;
	obj_nrm = NORMAL;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	up_amount = n.y;
	vec3 light = vec3(0.50, 0.52, 0.62)
		+ vec3(0.74, 0.56, 0.32) * max(dot(n, SUN), 0.0)
		+ vec3(0.14, 0.13, 0.11) * max(n.y, 0.0);
	// darker towards the foot of walls
	float side = 1.0 - clamp(n.y, 0.0, 1.0);
	light *= mix(1.0, mix(0.66, 1.0, smoothstep(0.0, 0.8, world_pos.y)), side);
	shade = paint * mix(vec3(1.25), light * day_tint, lit);
}

void fragment() {
	// lay the texture along whichever way the face points
	vec3 a = abs(obj_nrm);
	vec2 uv = a.y > 0.65 ? obj_pos.xz : (a.x > a.z ? obj_pos.zy : obj_pos.xy);
	vec3 col = shade * texture(detail, vec3(uv * tex_id.y, tex_id.x)).rgb * 2.0;
	float sun = 1.0;
	if (baked && up_amount > 0.7 && world_pos.y < 0.25) {
		// the area matches Baker.AREA
		vec2 map = textureLod(bake_tex, (world_pos.xz - vec2(-80.0, -30.0)) / vec2(160.0, 44.0), 0.0).rg;
		sun = map.r;
		col *= mix(vec3(0.50, 0.53, 0.70), vec3(1.0), map.r) * mix(0.6, 1.0, map.g);
	}
	// wet patches on the road catch the evening sky
	if (abs(tex_id.x - ROAD) < 0.5 && up_amount > 0.7) {
		float wet = smoothstep(0.47, 0.56, texture(detail, vec3(obj_pos.xz * 0.06, 6.0)).r);
		float glance = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		col = mix(col, vec3(0.75, 0.50, 0.34) * day_tint, wet * glance * (0.08 + 0.14 * sun));
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// and shows what it is given, so turn light back into screen colour here
	col = sqrt(col);
#endif
	ALBEDO = col;
}
