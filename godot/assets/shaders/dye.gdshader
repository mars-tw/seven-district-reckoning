shader_type spatial;
// 換色：只動指定色相的那一塊（外套、背包、車漆），布紋、縫線、髒污和反光條都留著。
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap;
uniform sampler2D glow_map : source_color, hint_default_black, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float normal_depth = 1.0;
uniform float rough = 1.0;
uniform float metal = 1.0;
// 兩組換色：x 原本的色相、y 容許範圍、z 最低彩度、w 原本布料的平均亮度；to_* 是新顏色，alpha 0 表示不換。
uniform vec4 from_a = vec4(0.625, 0.07, 0.42, 0.0385);
uniform vec4 to_a : source_color = vec4(0.0);
uniform vec4 from_b = vec4(0.03, 0.05, 0.60, 0.178);
uniform vec4 to_b : source_color = vec4(0.0);
uniform float rim_power = 0.35;

vec3 hsv(vec3 c) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-5)), d / (q.x + 1e-5), q.x);
}

vec3 dye(vec3 color, vec4 source, vec4 target) {
	if (target.a < 0.01) return color;
	vec3 h = hsv(color);
	float gap = abs(fract(h.x - source.x + 0.5) - 0.5);
	float hit = (1.0 - smoothstep(source.y * 0.7, source.y, gap)) * smoothstep(source.z * 0.6, source.z, h.y);
	// 保留原布料的明暗起伏，只換掉顏色本身。
	float light = dot(color, vec3(0.30, 0.59, 0.11));
	vec3 fresh = target.rgb * clamp(light / max(source.w, 0.004), 0.30, 2.1);
	return mix(color, fresh, hit * target.a);
}

void fragment() {
	vec3 color = texture(albedo_map, UV).rgb * tint.rgb;
	color = dye(color, from_a, to_a);
	color = dye(color, from_b, to_b);
	vec3 orm = texture(orm_map, UV).rgb;
	ALBEDO = color;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = clamp(orm.g * rough, 0.05, 1.0);
	METALLIC = orm.b * metal;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	EMISSION = texture(glow_map, UV).rgb;
	RIM = rim_power;
	RIM_TINT = 0.5;
}
