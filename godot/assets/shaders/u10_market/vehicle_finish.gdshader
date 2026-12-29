shader_type spatial;
// 保留原車身的烤漆遮罩、刮痕、窗框、燈殼與輪胎。車頂吃天光，裙下壓冷色。
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap;
uniform sampler2D brush : filter_linear_mipmap, repeat_enable;
uniform vec4 from_a;
uniform vec4 to_a : source_color = vec4(0.0);
uniform vec4 tint : source_color = vec4(1.0);
uniform float roof = 1.85;
uniform bool motorbike = false;
global uniform float street_night;
varying float skyline;
varying vec2 stroke;

void vertex() {
	skyline = smoothstep(0.16, roof, VERTEX.y);
	stroke = vec2(VERTEX.x + VERTEX.z, VERTEX.y + 0.18 * VERTEX.x) * 0.56;
}

// 橘紅色原廠漆帶跨過色環零度。篩掉金屬、白色字樣與玻璃。
float body_mask(vec3 c) {
	vec4 k = vec4(0.0, -1.0/3.0, 2.0/3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b,c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x,c.r));
	float d = q.x - min(q.w, q.y);
	float hue = abs(q.z + (q.w-q.y)/(6.0*d + 0.00001));
	float gap = abs(fract(hue - from_a.x + 0.5) - 0.5);
	return (1.0-smoothstep(from_a.y*0.7,from_a.y,gap)) * smoothstep(from_a.z*0.6,from_a.z,d/(q.x+0.00001));
}

void fragment() {
	vec3 c = texture(albedo_map, UV).rgb * tint.rgb;
	float lum = dot(c, vec3(0.30,0.59,0.11));
	if (to_a.a > 0.001 && !motorbike) {
		c = mix(c, to_a.rgb * clamp(lum / from_a.w, 0.30, 2.10), body_mask(c) * to_a.a);
	}
	vec3 orm = texture(orm_map, UV).rgb;
	vec3 grain = texture(brush, stroke).rgb;
	vec3 coat = mix(vec3(0.77,0.84,0.96), vec3(1.08,1.03,0.94), smoothstep(0.20,0.65,skyline));
	c *= coat * (vec3(0.68) + grain * 0.44);
	ALBEDO = max(vec3(0.0), mix(vec3(dot(c,vec3(0.3,0.59,0.11))),c,1.10));
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.32;
	ROUGHNESS = clamp(orm.g * 0.81, 0.26, 0.84);
	METALLIC = orm.b * 0.72;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 0.52;
	SPECULAR = 0.37;
	RIM = 0.31;
	RIM_TINT = 0.62;
	// 沿著真實車身法線補一條天空反光，遠處可讀到車頂和輪拱。
	float rim = 1.0 - smoothstep(0.06,0.39,abs(dot(NORMAL,VIEW)));
	EMISSION = vec3(0.50,0.78,1.0) * rim * (0.035 + 0.064 * skyline) * (1.0 - 0.72*street_night);
}
