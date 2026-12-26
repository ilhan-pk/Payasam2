shader_type sky;

uniform vec3 top_color : source_color = vec3(0.25, 0.36, 0.62);
uniform vec3 horizon_color : source_color = vec3(1.0, 0.66, 0.38);
uniform vec3 ground_color : source_color = vec3(0.24, 0.17, 0.13);
uniform vec3 sun_color : source_color = vec3(1.0, 0.72, 0.38);
uniform vec3 sun_dir = vec3(-0.7, 0.3, 0.55);
uniform sampler2D cloud_tex : repeat_enable, filter_linear;

void sky() {
	float h = EYEDIR.y;
	vec3 col = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), 0.55));
	float s = max(dot(EYEDIR, normalize(sun_dir)), 0.0);
	vec2 uv = EYEDIR.xz / (max(h, 0.0) + 0.3) * 0.22;
	float cloud = smoothstep(0.52, 0.82, texture(cloud_tex, uv).r) * smoothstep(0.02, 0.2, h);
	col = mix(col, mix(vec3(0.55, 0.3, 0.32), sun_color, pow(s, 3.0)), cloud * 0.75);
	col += sun_color * (pow(s, 1200.0) * 4.0 + pow(s, 12.0) * 0.45);
	col = mix(col, ground_color, 1.0 - smoothstep(-0.2, 0.0, h));
	COLOR = col;
}
