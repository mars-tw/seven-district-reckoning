shader_type spatial;
// Kenney City Kit Roads 的原烤漆色票。只點亮三個燈罩內原有的透鏡面。
uniform sampler2D palette : source_color, filter_linear_mipmap;
uniform int lit = 0;

void fragment() {
	vec3 color = texture(palette, UV).rgb;
	int swatch = int(floor(UV.x * 8.0));
	int lens = swatch == 4 ? 0 : (swatch == 5 ? 1 : (swatch == 7 ? 2 : -1));
	if (lens >= 0) {
		vec3 led = lens == 0 ? vec3(1.0,0.034,0.010) :
			(lens == 1 ? vec3(1.0,0.46,0.01) : vec3(0.04,1.0,0.43));
		color = led * (lit == lens ? 0.63 : 0.075);
		EMISSION = led * (lit == lens ? 1.75 : 0.0);
	}
	ALBEDO = color * 0.76;
	ROUGHNESS = 0.76;
}
