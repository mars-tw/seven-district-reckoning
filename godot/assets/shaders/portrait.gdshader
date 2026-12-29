shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D brush : filter_linear_mipmap, repeat_enable;
uniform int surface = 0; // 膚色、眉眼及底髮
uniform float contrast = 0.5;

void fragment() {
	vec3 pigment = texture(brush, UV2).rgb;
	vec3 color = COLOR.rgb;
	if (surface == 0) {
		color *= mix(vec3(1.0), pigment / vec3(0.806, 0.737, 0.699), 0.37);
	} else {
		color = mix(color, color * vec3(1.24,1.14,1.22) + vec3(0.012,0.009,0.017), 0.48);
	}
	ALBEDO = clamp(color, vec3(0.0), vec3(1.0));
	float contour = pow(1.0 - clamp(dot(NORMAL, VIEW),0.0,1.0), 3.1);
	float top = smoothstep(-0.65, 0.58, NORMAL.y - NORMAL.x * 0.3);
	vec3 edge = mix(vec3(0.17,0.27,0.38),vec3(1.0,0.64,0.28),top);
	EMISSION = ALBEDO * vec3(0.063,0.076,0.107) + contour * edge * (0.10 + top * 0.23);
	if (surface == 1) {
		EMISSION += max(ALBEDO - vec3(0.34),vec3(0.0)) * 0.72;
	}
	ROUGHNESS = 0.93;
}

void light() {
	float n = dot(NORMAL,LIGHT);
	float half_light = smoothstep(-0.34 + contrast*0.26,0.55 - contrast*0.21,n);
	float sun = smoothstep(0.49,0.97,n);
	vec3 reflected = vec3(0.075,0.092,0.162);
	vec3 key = mix(reflected,vec3(0.52,0.54,0.61),half_light) + sun * vec3(0.145,0.155,0.18);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * key / PI;
}