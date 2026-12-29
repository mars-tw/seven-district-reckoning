shader_type spatial;
// 窗戶：白天反著天光；天黑以後一戶一戶亮，有的暖、有的冷白，有的還暗著。
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
uniform vec4 glass : source_color = vec4(0.22, 0.32, 0.36, 1.0);
uniform vec2 cell = vec2(2.55, 3.15);
uniform float lit_share = 0.55;
uniform float power = 1.0;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
uniform sampler2D interiors : source_color, filter_linear_mipmap_anisotropic;
global uniform float street_night;
global uniform vec4 street_sky;
varying vec3 world;
varying vec3 side;
varying vec2 pane;
varying flat float apartment;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// 台灣街屋二樓以上的窗戶共用 Blender 的局部尺寸。每扇窗固定選一種室內陳設。
	float column = round(VERTEX.x / 3.0);
	float floor_no = round((VERTEX.y - 1.6) / 3.6);
	pane = vec2((VERTEX.x - column * 3.0) / 2.10, (floor_no * 3.6 + 1.6 - VERTEX.y) / 1.52) + 0.5;
	float seed = fract(sin(dot(MODEL_MATRIX[3].xz + vec2(column, floor_no), vec2(6.83, 11.23))) * 1823.7);
	bool home = NORMAL.z > 0.9 && floor_no >= 1.0 && (abs(VERTEX.z - 2.7875) < 0.01 || abs(VERTEX.z - 5.1875) < 0.01);
	apartment = home ? floor(seed * 8.0) : -1.0;
}

void fragment() {
	float along = abs(side.x) > abs(side.z) ? world.z : world.x;
	vec2 at = vec2(along, world.y) / cell;
	vec2 id = floor(at);
	vec2 inside = fract(at);
	float seed = fract(sin(dot(id + floor(world.xz * 0.02), vec2(41.3, 289.1))) * 43758.5);
	float kind = fract(seed * 17.0);
	float lit = step(1.0 - lit_share, seed);
	vec3 warm = mix(vec3(1.0, 0.62, 0.28), vec3(1.0, 0.80, 0.52), kind);
	vec3 cool = vec3(0.70, 0.88, 1.0);
	vec3 tone = kind > 0.78 ? cool : warm;
	// 窗簾、天花板的燈、屋裡深處比較暗。
	float ceiling = smoothstep(0.0, 0.9, inside.y);
	float curtain = 0.62 + 0.38 * smoothstep(0.25, 0.6, texture(noise_map, vec2(along * 0.9 + seed * 7.0, seed)).r);
	float room = mix(0.35, 1.0, ceiling) * curtain * mix(0.45, 1.15, fract(seed * 5.0));
	vec3 eye = normalize(world - CAMERA_POSITION_WORLD);
	float fresnel = 0.06 + 0.94 * pow(1.0 - abs(dot(eye, side)), 5.0);
	ALBEDO = glass.rgb * mix(1.0, 0.35, street_night);
	ROUGHNESS = 0.16;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	EMISSION = tone * tone * lit * room * street_night * 1.15 * power + street_sky.rgb * street_sky.a * fresnel * 0.35;
	if (apartment >= 0.0) {
		vec2 atlas = vec2(552.0 + 101.5 * apartment, 770.0) + clamp(pane, 0.0, 1.0) * vec2(91.0, 120.0);
		vec3 home = texture(interiors, atlas / vec2(2048.0, 1408.0)).rgb;
		ALBEDO = mix(ALBEDO, home, 0.28 * (1.0 - fresnel));
		EMISSION = home * (1.0 - fresnel) * street_night * 1.55 * power + street_sky.rgb * street_sky.a * fresnel * 0.35;
	}
}
