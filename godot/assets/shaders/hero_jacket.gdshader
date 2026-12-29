shader_type spatial;
// 原 UV 保留斜紋與換裝。UV2 的正面沿裁片中央開襟，側面和袖子改用無拉鍊的布樣。
uniform sampler2D fabric_texture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D shell : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D swatches : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 dye : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 sleeve_color : source_color = vec4(0.96, 0.68, 0.15, 1.0);

uniform sampler2D brush : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec3 fiber = texture(fabric_texture, UV).rgb;
	float front = smoothstep(0.53, 0.92, COLOR.a);
	float arm = 1.0 - smoothstep(0.04, 0.47, COLOR.a);
	vec2 cuff_uv = vec2(0.018 + 0.464 * UV2.x, UV2.y * 0.45 + 0.525);
	float sleeve = texture(swatches, cuff_uv).r;
	float back = texture(swatches, vec2(0.515,0.015)+0.47*UV2).r;
	float creases = mix(0.46 + (back - 0.46) * 0.68, 0.46 + (sleeve - 0.46) * 0.68, arm);
	float panel = texture(shell, clamp(UV2,vec2(0.006),vec2(0.994))).r;
	float detail = mix(creases, panel, front);
	float weave = dot(fiber, vec3(0.30, 0.59, 0.11)) / (OUTPUT_IS_SRGB ? 0.157 : 0.0236);
	float fold = mix(0.44, 1.15, COLOR.b);
	vec3 navy = OUTPUT_IS_SRGB ? vec3(0.084,0.167,0.26) : vec3(0.0077,0.024,0.055);
	vec3 cloth = mix(max(fiber, navy), dye.rgb, dye.a);
	float band = step(0.99, COLOR.g) * step(0.40, COLOR.r) * (1.0 - step(0.54, COLOR.r));
	float teeth = (1.0 - smoothstep(0.012, 0.023, abs(UV2.x - 0.501))) * front;
	float stitch = clamp((detail - 0.58) * 4.0, 0.0, 0.75);
	float luma = clamp(1.0 + (detail - 0.455) * (OUTPUT_IS_SRGB ? 1.88 : 3.4), 0.28, 1.65);
	vec3 fabric = mix(cloth, sleeve_color.rgb, band) * clamp(weave, 0.84, 1.13) * fold;
	fabric = fabric * luma + stitch * (OUTPUT_IS_SRGB ? 0.135 : 0.033);
	vec3 metal = vec3(0.91, 0.91, 0.87) * pow(max(panel, 0.01), OUTPUT_IS_SRGB ? 1.16 : 2.1);
	ALBEDO = mix(fabric, metal, teeth) * (1.0 - 0.32 * smoothstep(0.945, 0.985, UV2.y));
	ROUGHNESS = mix(0.88 - detail * 0.32 - band * 0.18, 0.37, teeth);
	METALLIC = 0.46 * teeth;
	SPECULAR = 0.31 + 0.08 * arm;
	RIM = 0.13;
	RIM_TINT = 0.8;
	vec2 paint_uv = UV2;

	vec3 pigment = texture(brush, paint_uv * 1.5).rgb;
	ALBEDO *= mix(vec3(1.0), pigment / vec3(0.806,0.737,0.699),0.55);
	float edge = pow(1.0-clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float sky = smoothstep(-0.42,0.46,NORMAL.y - 0.26*NORMAL.x);
	EMISSION = ALBEDO * 0.09 + edge * mix(vec3(0.018,0.045,0.085),vec3(0.27,0.17,0.075),sky);
}

void light() {
	float n = dot(NORMAL,LIGHT);
	vec3 shade = mix(vec3(0.072,0.095,0.15),vec3(0.59,0.57,0.54),smoothstep(-0.12,0.39,n));
	shade += vec3(0.27,0.24,0.22) * smoothstep(0.52,0.96,n);
	DIFFUSE_LIGHT += shade * LIGHT_COLOR * ATTENUATION / PI;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * pow(max(dot(NORMAL,normalize(VIEW+LIGHT)),0.0),16.0) * 0.015;
}