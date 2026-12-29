shader_type spatial;
// 營業中的燈箱從白天就透光，天黑後調亮。COLOR.r 是亮度，COLOR.g 控制閃爍。
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D brush : filter_linear_mipmap, repeat_enable;
uniform vec4 business = vec4(1.0);
global uniform float street_night;
varying flat vec3 trait;
varying vec2 strokes;

void vertex() {
	// 同一批燈箱以頂點透明度編碼各店的營業時段，維持不透明材質。
	trait = vec3(COLOR.rg, business[int(round(COLOR.a * 3.0))]);
	strokes = vec2(VERTEX.x + VERTEX.z, VERTEX.y) * 0.44;
}

void fragment() {
	vec3 face = texture(art, UV).rgb;
	// 留住原字的輪廓，陰面偏青、透光的紙面稍暖，打烊時保留印刷本色。
	float lightness = dot(face, vec3(0.30,0.59,0.11));
	vec3 page = texture(brush,strokes).rgb;
	vec3 ink = max(vec3(0.0),mix(vec3(lightness),face,1.16));
	ink *= mix(vec3(0.79,0.93,1.02),vec3(1.0,0.95,0.85),smoothstep(0.14,0.71,lightness));
	face = mix(ink * (vec3(0.75)+page*0.34), face, street_night*0.75);
	float beat = 1.0;
	if (trait.y > 0.01) {
		float t = TIME * (0.6 + trait.y);
		beat = 0.72 + 0.28 * step(0.12, fract(sin(floor(t * 9.0) * 12.99) * 43758.5)) * step(0.05, fract(t * 0.23));
	}
	ALBEDO = face * mix(0.63, 0.10, street_night);
	ROUGHNESS = 0.49;
	RIM = 0.12;
	RIM_TINT = 0.62;
	EMISSION = (face * face * beat * mix(0.37, 1.35, street_night) + face * mix(0.12, 0.20, street_night)) * trait.x * trait.z;
}
