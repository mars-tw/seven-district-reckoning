shader_type spatial;
render_mode cull_disabled, specular_disabled;

// UV 是在模型轉折位置展開的色稿。染料只作用在車店的外套布面。
uniform sampler2D paint_map : source_color, filter_linear_mipmap_anisotropic;
uniform bool is_jacket = false;
uniform bool workwear = false;
uniform bool glaze = false;
uniform bool brushed_hair = false;
uniform bool yuan_skin = false;
uniform vec4 dye : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 twill : source_color = vec4(0.150, 0.158, 0.228, 1.0);

void fragment() {
	vec3 pigment = texture(paint_map,UV).rgb;
	if (glaze) {
		pigment = mix(pigment, texture(paint_map,UV2).rgb, COLOR.r) * COLOR.g;
	} else if (brushed_hair) {
		vec3 tint = OUTPUT_IS_SRGB ? pow(COLOR.rgb, vec3(0.4545)) : COLOR.rgb;
		float stroke = dot(pigment, vec3(0.3, 0.5, 0.2));
		pigment = tint * clamp(OUTPUT_IS_SRGB ? 0.43 + stroke * 2.8 : 0.26 + stroke * 14.0, 0.25, 1.72);
	} else if (workwear) {
		vec3 tint = OUTPUT_IS_SRGB ? pow(COLOR.rgb,vec3(0.4545)) : COLOR.rgb;
		pigment *= tint;
	} else if (is_jacket) {
		vec3 base = mix(twill.rgb, dye.rgb, dye.a);
		pigment = base * clamp(pigment / (OUTPUT_IS_SRGB ? vec3(0.772,0.754,0.743) : vec3(0.558,0.529,0.510)), 0.18, 1.62);
	}
	// Only the exposed face and ears receive the sun-tan. Leave the whites
	// of the eyes, teeth, eyebrows and other people's skin untouched.
	if (yuan_skin) {
		pigment *= OUTPUT_IS_SRGB ? vec3(0.86,0.77,0.70) : vec3(0.718,0.563,0.456);
	}
	float edge = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.6);
	float high = smoothstep(-0.44,0.7,NORMAL.y-0.22*NORMAL.x);
	vec3 rim = mix(vec3(0.036,0.052,0.086),vec3(0.19,0.125,0.064),high);
	ALBEDO = pigment * (OUTPUT_IS_SRGB ? 0.84 : 0.74);
	ROUGHNESS = 0.93;
	EMISSION = pigment * (is_jacket ? 0.08 : 0.22) + rim * edge * 0.72;
}

void light() {
	float n = dot(NORMAL,LIGHT);
	float key = smoothstep(-0.18,0.37,n);
	float high = smoothstep(0.45,0.92,n);
	vec3 fill = vec3(0.078,0.093,0.143);
	vec3 light_color = mix(fill,vec3(0.433,0.409,0.412),key) + high*vec3(0.123,0.128,0.156);
	DIFFUSE_LIGHT += light_color * LIGHT_COLOR * ATTENUATION / PI;
}
