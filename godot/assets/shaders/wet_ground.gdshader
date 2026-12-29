shader_type spatial;
// 磨亮的石粒和地磚散射天光。雨水填平凹處時才有清楚的鏡面。
// 反射線與燈箱本身的平面求交，再回到同一張招牌圖集取色。
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
uniform sampler2D sky_map : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D sign_map : source_color, repeat_disable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tile = 0.16;
uniform float dry_rough = 0.92;
uniform float dry_gloss = 0.2;
uniform bool detail = true;
uniform float bump = 0.5;
uniform float puddles = 1.0;
uniform bool asphalt = false;
uniform vec4 eaves;
global uniform float street_wet;
global uniform float street_rain;
global uniform float street_night;
global uniform vec4 street_sky;
const int LAMPS = 8;
uniform vec4 lamp_at[8];    // xyz 位置，w 亮度
uniform vec4 lamp_tone[8];  // rgb 顏色，a 半高
uniform vec4 lamp_plane[8]; // xy 招牌橫軸，z 半寬，w 0 路燈、1 正招、2 側招
uniform vec4 lamp_uv[8];    // 圖集內縮後的左上、右下角
varying vec3 world;
varying vec3 up;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float ring(vec2 p, float t) {
	vec2 cell = floor(p);
	vec2 r = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5);
	float age = fract(t + r.x);
	float d = length(fract(p) - 0.2 - r * 0.6);
	return sin(clamp((d - age * 0.42) * 46.0, -3.14, 3.14)) * (1.0 - age) * step(age, 0.9);
}

void fragment() {
	bool flat_top = up.y > 0.5;
	vec2 uv = (flat_top ? world.xz : vec2(world.x + world.z, world.y)) * tile;
	vec3 base = texture(albedo_map, uv).rgb * tint.rgb;
	// 晴天的柏油受天空散射光照亮。降低砂粒反差，保留磁磚和雨夜的原色。
	float dry_day = (asphalt && flat_top) ? (1.0 - street_wet) * (1.0 - street_night) : 0.0;
	base = mix(base, base * 0.72 + vec3(0.128, 0.147, 0.168), dry_day);
	// 大片路面換個比例再疊一次，遠看才不會一格一格重複。
	base *= mix(0.86, 1.10, texture(noise_map, world.xz * 0.013).r);
	vec3 n = texture(normal_map, uv * 1.7).xyz * 2.0 - 1.0;
	float low = texture(noise_map, world.xz * 0.041 + 0.37).r * 0.65 + texture(noise_map, world.xz * 0.17).r * 0.35;
	vec2 cover = min(world.xz - eaves.xy, eaves.zw - world.xz);
	float shelter = smoothstep(-0.16, 0.62, min(cover.x, cover.y));
	float wet = street_wet * (flat_top ? 1.0 : 0.5) * (1.0 - 0.84 * shelter);
	float pool = flat_top ? smoothstep(0.50, 0.66, low + wet * 0.10) * puddles * smoothstep(0.35, 0.9, wet) : 0.0;
	float polish = dry_gloss * mix(0.16, 1.0, smoothstep(0.21, 0.70, low));
	float near_fade = 1.0 - smoothstep(14.0, 28.0, length(VERTEX));
	vec2 slope = n.xy * bump * mix(1.0, 0.05, pool) * (1.0 - 0.52 * dry_day);
	if (street_rain > 0.02 && flat_top) {
		float near = clamp(1.0 - length(VERTEX) / 22.0, 0.0, 1.0);
		float drops = ring(world.xz * 2.3, TIME * 1.3) + ring(world.xz * 3.1 + 7.3, TIME * 1.7 + 0.4);
		slope += vec2(dFdx(drops), dFdy(drops)) * 0.10 * street_rain * near * (0.4 + pool) * (1.0 - shelter);
	}
	vec3 normal = normalize(vec3(slope.x, 1.0, slope.y));
	vec3 eye = normalize(world - CAMERA_POSITION_WORLD);
	vec3 glint = vec3(0.0);
	float shine = mix(0.30, 0.045, pool) + street_rain * 0.035 * (1.0 - shelter);
	if (flat_top && (wet > 0.02 || (detail && near_fade > 0.0))) {
		vec3 r = reflect(eye, normal);
		r.y = abs(r.y) + 0.0005;
		float fresnel = 0.05 + 0.95 * pow(1.0 - clamp(-dot(eye, normal), 0.0, 1.0), 4.0);
		vec2 pano = vec2(atan(r.x, -r.z) / TAU + 0.5, acos(clamp(r.y, -1.0, 1.0)) / PI);
		vec3 evening = textureLod(sky_map, pano, mix(5.0, 2.2, pool)).rgb;
		vec3 heaven = mix(vec3(0.47, 0.65, 0.87), evening, street_night) * street_sky.rgb * street_sky.a;
		glint = heaven * fresnel * mix(0.21, 0.85, pool) * (1.0 - 0.72 * shelter);
		float flat_len = max(dot(r.xz, r.xz), 1e-4);
		for (int i = 0; i < LAMPS; i++) {
			if (lamp_at[i].w < 0.004) continue;
			vec3 d = lamp_at[i].xyz - world;
			vec4 board = lamp_plane[i];
			if (detail && board.w > 0.5) {
				vec2 facing = vec2(-board.y, board.x);
				float incidence = dot(r.xz, facing);
				if (abs(incidence) < 0.06 || (board.w < 1.5 && incidence > 0.0)) continue;
				float hit = dot(d.xz, facing) / incidence;
				if (hit < 0.0 || hit > 42.0) continue;
				vec3 offset = r * hit - d;
				float flip = incidence > 0.0 ? -1.0 : 1.0;
				vec2 panel = vec2(dot(offset.xz, board.xy) * flip, -offset.y);
				vec2 extent = vec2(board.z, lamp_tone[i].a);
				float scatter = min(1.6, hit * mix(0.085, 0.009, pool));
				vec2 rim = (abs(panel) - extent) / (scatter + 0.04);
				float edge = max(rim.x, rim.y);
				if (edge >= 1.0) continue;
				vec2 sheet_uv = clamp(panel * 0.5 / extent + 0.5, vec2(0.08), vec2(0.92));
				vec3 print_color = textureLod(sign_map, mix(lamp_uv[i].xy, lamp_uv[i].zw, sheet_uv), mix(3.2, 1.8, pool)).rgb;
				vec3 radiance = mix(print_color, lamp_tone[i].rgb, mix(0.33, 0.12, pool));
				float falloff = (1.0 - smoothstep(-0.8, 1.0, edge)) * extent.y / (extent.y + scatter * 0.6);
				glint += radiance * lamp_at[i].w * falloff * mix(0.40, 0.95, fresnel) * mix(1.45, 1.0, wet);
				continue;
			}
			float t = dot(d.xz, r.xz) / flat_len;
			if (t <= 0.0) continue;
			vec2 miss = d.xz - r.xz * t;
			float blur = t * shine;
			float wide = board.z + blur * 0.55 + 0.05;
			float tall = lamp_tone[i].a + blur * 2.6 + 0.05;
			float h = r.y * t - d.y;
			float a = exp(-dot(miss, miss) / (wide * wide)) * exp(-(h * h) / (tall * tall));
			// 模糊越大，光就越散：總量差不多，不會越糊越亮。
			a *= (board.z + 0.05) * (lamp_tone[i].a + 0.05) / (wide * tall) * 0.65 + 0.35;
			glint += lamp_tone[i].rgb * (lamp_at[i].w * a * mix(0.30, 1.0, fresnel) * mix(0.55, 1.35, pool));
		}
		glint *= mix(polish * near_fade, 1.0, wet) * mix(vec3(1.0), vec3(0.87, 1.04, 1.15), street_rain * fresnel);
	}
	ALBEDO = base * mix(1.0, mix(0.80, 0.46, pool), wet);
	ROUGHNESS = mix(dry_rough - polish * 0.65, mix(0.36, 0.15, pool), wet);
	SPECULAR = mix(0.22 + polish * 0.34, 0.50, wet);
	EMISSION = glint + dry_day * vec3(0.018, 0.023, 0.030);
	if (flat_top) NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
}
