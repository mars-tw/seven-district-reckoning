shader_type spatial;
render_mode cull_disabled;
// 同一張灰階布樣的四個區域。布色仍取原貼圖，髮束和眼眉使用不同表面。
uniform sampler2D fabric_texture : source_color, filter_linear_mipmap;
uniform sampler2D swatches : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 thread : source_color = vec4(1.0);
uniform int panel = 0; // 0 外衣，1 工作圍裙，2 髮束，3 褲管，4 肩帶

uniform sampler2D brush : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec2 uv = clamp(UV2, vec2(0.03), vec2(0.97));
	vec3 dyed = COLOR.rgb * thread.rgb;
	if (panel == 1 && thread.g > 0.94) { dyed = pow(max(dyed,vec3(0.002)),vec3(0.76)); }
	float sheen = 0.0;
	if (panel == 2) {
		float strand = texture(swatches, UV).r;
		float highlight = clamp(strand * 3.85, 0.26, 1.55);
		ALBEDO = dyed * highlight + vec3(1.0,0.86,0.73) * strand * (OUTPUT_IS_SRGB ? 0.26 : 0.043);
		sheen = clamp(strand * 1.8, 0.0, 0.9);
		ROUGHNESS = 0.64 - 0.23 * sheen;
		SPECULAR = 0.26;
		RIM = 0.17;
		RIM_TINT = 0.77;
	} else {
		vec2 sample_at = vec2(0.5,0.0) + uv * 0.5;
		if (panel == 1 || panel == 4) {
			sample_at = clamp(UV,vec2(0.03),vec2(0.97)) * 0.5 + vec2(0.5, panel == 1 ? 0.5 : 0.0);
		} else {
			if (panel == 3) { sample_at = vec2(0.0,0.5) + uv * 0.5; }
			dyed *= texture(fabric_texture, UV).rgb;
		}
		float thread_value = texture(swatches,sample_at).r;
		float lightness = clamp(1.0 + (thread_value - 0.45) * (OUTPUT_IS_SRGB ? 1.68 : 2.5),0.32,1.65);
		ALBEDO = dyed * lightness;
		ROUGHNESS = clamp(0.94 - thread_value * 0.34,0.51,0.94);
		SPECULAR = 0.24;
		RIM = 0.12;
		RIM_TINT = 0.84;
	}
	vec2 paint_uv = UV2;
if (panel == 2 || panel == 1 || panel == 4) { paint_uv = UV; }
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