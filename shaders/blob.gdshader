shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
// Soft contact shadow: round, or squarish for counters and walls.

uniform float strength = 0.55;
uniform float square = 0.0;

void fragment() {
	vec2 d = abs(UV * 2.0 - vec2(1.0));
	float r = mix(length(d), max(d.x, d.y), square);
	ALBEDO = vec3(0.0);
	ALPHA = strength * (1.0 - smoothstep(0.3, 1.0, r));
}
