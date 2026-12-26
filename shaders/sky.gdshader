shader_type sky;
// A painted evening sky: peach horizon, rose band, deep blue above, two layers
// of soft clouds lit from the sun side. No TIME, so it is only redrawn when the
// colours change.

uniform vec3 top_color : source_color = vec3(0.16, 0.36, 0.72);
uniform vec3 horizon_color : source_color = vec3(1.0, 0.72, 0.46);
uniform vec3 ground_color : source_color = vec3(0.35, 0.28, 0.22);
uniform vec3 sun_color : source_color = vec3(1.0, 0.80, 0.48);
uniform vec3 sun_dir = vec3(-0.7, 0.45, 0.55);
uniform sampler2D cloud_tex : repeat_enable, filter_linear_mipmap;

void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	float s = max(dot(EYEDIR, normalize(sun_dir)), 0.0);
	// horizon, a rosy band, then light and deep blue
	vec3 rose = mix(horizon_color, vec3(0.90, 0.46, 0.55), 0.5);
	vec3 col = mix(horizon_color, rose, smoothstep(0.02, 0.12, h));
	col = mix(col, mix(top_color, vec3(0.62, 0.76, 0.95), 0.55), smoothstep(0.08, 0.30, h));
	col = mix(col, top_color, smoothstep(0.25, 0.75, h));

	vec2 uv = EYEDIR.xz / (h + 0.22);
	// big heaped clouds, broken up by a finer copy of the same noise
	float big = texture(cloud_tex, uv * 0.17).r;
	float fine = texture(cloud_tex, uv * 0.55 + vec2(0.31, 0.67)).r;
	float shape = big + (fine - 0.5) * 0.45;
	float cloud = smoothstep(0.53, 0.70, shape) * smoothstep(0.03, 0.16, h);
	// sample a little towards the sun: thinner there means a lit edge
	float toward = texture(cloud_tex, uv * 0.17 + normalize(sun_dir.xz) * 0.03).r;
	float edge = clamp((big - toward) * 7.0 + 0.45, 0.0, 1.0);
	vec3 shade = mix(vec3(0.55, 0.45, 0.66), horizon_color, 0.3);
	vec3 bright = mix(vec3(1.0, 0.95, 0.90), sun_color, 0.35);
	col = mix(col, mix(shade, bright, edge), cloud * 0.93);
	// thin streaks higher up
	float wisp = texture(cloud_tex, vec2(uv.x * 0.09, uv.y * 0.6)).r;
	col = mix(col, vec3(1.0, 0.82, 0.78), smoothstep(0.55, 0.85, wisp) * smoothstep(0.15, 0.45, h) * 0.35);

	// sun and its glow
	col += sun_color * (smoothstep(0.9993, 0.9997, s) * 1.5 + pow(s, 80.0) * 0.45 + pow(s, 8.0) * 0.22);
	col = mix(col, ground_color, smoothstep(0.0, 0.25, -EYEDIR.y));
	COLOR = col;
}
