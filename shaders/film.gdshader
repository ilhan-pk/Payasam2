shader_type canvas_item;
// Vignette and a little moving film grain.

void fragment() {
	float edge = smoothstep(0.38, 0.78, length(UV - vec2(0.5)));
	float noise = fract(sin(dot(UV * 431.0 + vec2(fract(TIME) * 7.0), vec2(12.9898, 78.233))) * 43758.5453);
	COLOR = vec4(vec3(noise * 0.45), 0.012 + edge * 0.3);
}
