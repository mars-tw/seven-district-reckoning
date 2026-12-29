shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D swatches : filter_linear_mipmap, repeat_disable;
uniform float phase = 0.0;
uniform vec4 red : source_color;
uniform vec4 teal : source_color;
uniform vec4 ochre : source_color;
uniform vec4 denim : source_color;
uniform vec4 cream : source_color;
varying vec3 cloth;

void vertex() {
	float x = VERTEX.x;
	cloth = x < -1.14 ? red.rgb : (x < -0.48 ? denim.rgb : (x < 0.39 ? cream.rgb : (x < 1.26 ? teal.rgb : ochre.rgb)));
	// 領口跟著晾衣繩垂度固定，袖子和下擺各自受風。
	float drop = -VERTEX.y - 0.16 * (1.0 - x*x / 5.0176);
	float loose = smoothstep(0.12,0.69,drop);
	float gust = 0.069*sin(x*3.45+TIME*1.9+phase) + 0.033*sin(x*7.6+TIME*2.31+drop*1.3);
	VERTEX.z += gust*loose;
	VERTEX.y += gust*gust*loose;
	NORMAL.y += gust*loose;
	NORMAL = normalize(NORMAL);
}

void fragment() {
	float thread = texture(swatches, UV).r;
	ALBEDO = cloth*clamp(1.0+(thread-0.46)*1.85,0.38,1.45);
	ROUGHNESS = 0.80;
	SPECULAR = 0.19;
	RIM = 0.21;
	RIM_TINT = 0.80;
}
