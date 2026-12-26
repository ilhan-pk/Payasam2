shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
// One cheap shader for every solid surface. There are no live lights: a fixed
// warm sun and cool shade are worked out per corner, and the ground shadows come
// from a picture painted once by scripts/baker.gd.

uniform vec4 tint : source_color = vec4(1.0);
uniform bool vertex_paint = false; // merged meshes carry their colours
uniform float full_bright = 0.0; // bulbs and flames
uniform vec3 day_tint = vec3(1.0);
uniform bool baked = false;
uniform sampler2D bake_tex : repeat_disable, filter_linear, hint_default_white;

const vec3 SUN = vec3(-0.704, 0.444, 0.553);

varying vec3 shade;
varying vec3 world_pos;
varying float up_amount;

void vertex() {
	vec3 paint = tint.rgb;
	float lit = 1.0 - full_bright;
	if (vertex_paint) {
		paint = pow(COLOR.rgb, vec3(2.2));
		lit = COLOR.a;
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	up_amount = n.y;
	vec3 light = vec3(0.50, 0.52, 0.62)
		+ vec3(0.68, 0.52, 0.32) * max(dot(n, SUN), 0.0)
		+ vec3(0.14, 0.13, 0.11) * max(n.y, 0.0);
	// darker towards the foot of walls
	float side = 1.0 - clamp(n.y, 0.0, 1.0);
	light *= mix(1.0, mix(0.68, 1.0, smoothstep(0.0, 0.7, world_pos.y)), side);
	shade = paint * mix(vec3(1.25), light * day_tint, lit);
}

void fragment() {
	vec3 col = shade;
	if (baked && up_amount > 0.7 && world_pos.y < 0.25) {
		// the area matches Baker.AREA
		vec2 map = textureLod(bake_tex, (world_pos.xz - vec2(-32.0, -30.0)) / vec2(64.0, 44.0), 0.0).rg;
		col *= mix(vec3(0.52, 0.55, 0.70), vec3(1.0), map.r) * mix(0.65, 1.0, map.g);
	}
	ALBEDO = col;
}
