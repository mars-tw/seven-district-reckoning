shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
uniform sampler2D fur : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D brush : filter_linear_mipmap, repeat_enable;
uniform vec4 coat : source_color;
uniform float phase = 0.0;
varying vec2 strokes;

void vertex() {
	strokes = vec2(VERTEX.x + VERTEX.z, VERTEX.y) * 2.2;
	// 腳掌和尾巴保持貼著木箱。頸部以下呼吸，頸部以上轉頭與動耳。
	float breath = sin(TIME*2.6 + phase);
	float chest = smoothstep(0.058,0.153,VERTEX.y) * (1.0-smoothstep(0.156,0.27,VERTEX.y));
	VERTEX.xz *= 1.0 + chest*breath*0.027;
	float neck = smoothstep(0.18,0.285,VERTEX.y);
	float gaze = sin(TIME*0.79+phase) + 0.31*sin(TIME*1.31+phase);
	float turn = 0.31 * smoothstep(0.0,0.65,abs(gaze)) * sign(gaze) * neck;
	mat2 yaw = mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)));
	VERTEX.xz = yaw * VERTEX.xz;
	NORMAL.xz = yaw * NORMAL.xz;
	float tip = smoothstep(0.431,0.493,VERTEX.y);
	VERTEX.z += 0.015 * tip * pow(max(0.0,sin(TIME*1.53+VERTEX.x*7.0+phase)),13.0);
	VERTEX.y += neck * breath * 0.0026;
}

void fragment() {
	vec3 base = texture(fur,UV).rgb;
	float lum = dot(base,vec3(0.30,0.59,0.11));
	float mask = smoothstep(0.055,0.16,lum)*(1.0-smoothstep(0.71,0.90,lum));
	mask *= 1.0 - smoothstep(0.04,0.23,base.r-base.b);
	vec3 pigment = mix(base,coat.rgb*lum*1.31,mask);
	ALBEDO = pigment * (vec3(0.74)+texture(brush,strokes).rgb*0.35);
	ROUGHNESS = mix(0.32,0.86,smoothstep(0.02,0.15,lum));
	SPECULAR = 0.23;
	RIM = 0.27;
	RIM_TINT = 0.55;
}
