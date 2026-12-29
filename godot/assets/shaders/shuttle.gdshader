shader_type spatial;
render_mode cull_disabled;
// 烤漆與車窗都保留原模型的頂點著色。車窗只反射天色，不用透明排序。
uniform sampler2D brush : filter_linear_mipmap, repeat_enable;
uniform float brake = 0.0;
uniform float flash = 0.0;
global uniform float street_night;
varying vec3 local;
varying vec3 base;

void vertex() {
	local = VERTEX;
	base = COLOR.rgb;
}

void fragment() {
	vec3 c = base;
	float wash = texture(brush, (local.zy + local.xy * 0.42) * 0.48).r;
	float edge = pow(1.0 - clamp(dot(NORMAL,VIEW),0.0,1.0),2.2);
	if (c.b > c.r * 2.1 && c.g > 0.29 && c.r < 0.026) {
		float ribbon = 1.0 - smoothstep(0.038,0.062,abs(local.y - 0.925 + local.z * 0.042));
		c = mix(c, vec3(0.96,0.56,0.10), ribbon);
	}
	vec3 light = vec3(0.0);
	if (local.z < -4.7 && c.r > 0.7 && c.g < 0.15) {
		light = vec3(1.0,0.03,0.01) * (0.36 + 0.45 * street_night + brake * 1.6);
	} else if (local.z > 4.8 && local.y < 1.1 && c.r > 0.9 && c.g > 0.81) {
		light = vec3(1.0,0.87,0.58) * (street_night + flash * 1.8);
	}
	ALBEDO = c * (0.81 + wash * 0.38);
	ROUGHNESS = 0.42;
	EMISSION = light + c * 0.16 + vec3(0.07,0.12,0.16) * edge;
}
