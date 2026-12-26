shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
// One shader for every solid surface: mottled paint, dirt, rust, puddles,
// dents and folds, plus built-in ambient occlusion. Triplanar, so no UVs.

uniform vec4 tint : source_color = vec4(1.0);
uniform float base_rough = 0.8;
uniform float metal = 0.0;
uniform float dirt = 0.3;
uniform float rust = 0.0;
uniform float bump = 0.4;
uniform float tex_scale = 1.0;
uniform float wet = 0.0;
uniform vec3 stretch = vec3(1.0);
uniform bool local_space = false;
uniform sampler2D grime_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_tex : repeat_enable, filter_linear_mipmap;
// baked by scripts/baker.gd; the area matches Baker.AREA
uniform bool baked = false;
uniform float bake_sun = 0.0;
uniform sampler2D bake_tex : repeat_disable, filter_linear, hint_default_white;

varying vec3 tex_pos;
varying vec3 tex_nrm;
varying vec3 world_pos;
varying float up_amount;
varying vec3 view_x;
varying vec3 view_y;
varying vec3 view_z;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	up_amount = wn.y;
	if (local_space) {
		// moving things keep their texture stuck to them
		vec3 stretched = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		tex_pos = VERTEX * stretched;
		tex_nrm = NORMAL;
		view_x = (VIEW_MATRIX * vec4(normalize(MODEL_NORMAL_MATRIX * vec3(1.0, 0.0, 0.0)), 0.0)).xyz;
		view_y = (VIEW_MATRIX * vec4(normalize(MODEL_NORMAL_MATRIX * vec3(0.0, 1.0, 0.0)), 0.0)).xyz;
		view_z = (VIEW_MATRIX * vec4(normalize(MODEL_NORMAL_MATRIX * vec3(0.0, 0.0, 1.0)), 0.0)).xyz;
	} else {
		tex_pos = world_pos;
		tex_nrm = wn;
		view_x = (VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
		view_y = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		view_z = (VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz;
	}
}

void fragment() {
	vec3 n = normalize(tex_nrm);
	vec3 weight = pow(abs(n), vec3(4.0));
	weight /= weight.x + weight.y + weight.z;
	vec3 p = tex_pos * tex_scale * stretch;
	vec2 g = texture(grime_tex, p.zy * 0.37).rg * weight.x
		+ texture(grime_tex, p.xz * 0.37).rg * weight.y
		+ texture(grime_tex, p.xy * 0.37).rg * weight.z;

	float side = 1.0 - clamp(up_amount, 0.0, 1.0);
	float low = (1.0 - smoothstep(0.05, 0.9, world_pos.y)) * side;
	float mud = clamp(dirt * (smoothstep(0.42, 0.72, g.r) + low * 1.2), 0.0, 1.0);
	float corrosion = rust * smoothstep(0.55, 0.68, g.r * 0.7 + g.g * 0.3 + low * 0.1);
	float flat_top = step(0.7, up_amount);
	float puddle = wet * flat_top * smoothstep(0.44, 0.60, texture(grime_tex, world_pos.xz * 0.09).r);
	float damp = wet * flat_top;

	vec3 col = tint.rgb * (0.84 + 0.30 * g.r) * (0.92 + 0.16 * g.g);
	col = mix(col, vec3(0.060, 0.035, 0.016), mud * 0.7);
	col = mix(col, vec3(0.19, 0.055, 0.012) * (0.5 + g.g), corrosion);
	col *= 1.0 - damp * 0.2 - puddle * 0.45;
	ALBEDO = col;

	float rough = base_rough + (g.g - 0.5) * 0.3 + mud * 0.15 + corrosion * 0.3;
	rough = mix(rough, 0.24, damp * 0.6);
	rough = mix(rough, 0.03, puddle);
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	METALLIC = metal * (1.0 - corrosion);
	SPECULAR = 0.5 + puddle * 0.4;

	float strength = bump * (1.0 - puddle * 0.95);
	vec3 tx = texture(normal_tex, p.zy).xyz * 2.0 - 1.0;
	vec3 ty = texture(normal_tex, p.xz).xyz * 2.0 - 1.0;
	vec3 tz = texture(normal_tex, p.xy).xyz * 2.0 - 1.0;
	vec3 nx = vec3(tx.xy * strength + n.zy, n.x);
	vec3 ny = vec3(ty.xy * strength + n.xz, n.y);
	vec3 nz = vec3(tz.xy * strength + n.xy, n.z);
	vec3 bent = normalize(nx.zyx * weight.x + ny.xzy * weight.y + nz.xyz * weight.z);
	NORMAL = normalize(view_x * bent.x + view_y * bent.y + view_z * bent.z);

	// dark in the gaps: near the ground, under things and in the pits
	float ground_ao = mix(1.0, mix(0.35, 1.0, smoothstep(0.0, 0.8, world_pos.y)), side);
	float under_ao = mix(0.45, 1.0, smoothstep(-0.9, 0.2, up_amount));
	float pit_ao = mix(0.7, 1.0, smoothstep(0.15, 0.55, g.g));
	AO = ground_ao * under_ao * pit_ao;
	AO_LIGHT_AFFECT = 0.5;

	// baked lighting on the ground
	if (baked && !local_space && up_amount > 0.7 && world_pos.y < 0.25) {
		vec2 light = textureLod(bake_tex, (world_pos.xz - vec2(-32.0, -30.0)) / vec2(64.0, 44.0), 0.0).rg;
		AO *= light.g;
		ALBEDO *= mix(1.0, 0.6, (1.0 - light.r) * bake_sun) * mix(0.8, 1.0, light.g);
	}
}
