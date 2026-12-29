shader_type spatial;
// 雨絲：罩在鏡頭外圍的幾層筒子，貼圖往下捲。路燈附近會被照亮。
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D streaks : repeat_enable, filter_linear_mipmap;
uniform float speed = 2.4;
uniform vec2 repeat = vec2(9.0, 2.0);
uniform float lean = 0.12;
uniform vec4 tone : source_color = vec4(0.62, 0.70, 0.82, 1.0);
global uniform float street_rain;
global uniform float street_night;
uniform vec4 eaves;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV * repeat;
	uv.x += UV.y * lean;
	uv.y -= TIME * speed;
	float s = texture(streaks, uv).r;
	float edge = smoothstep(0.0, 0.22, UV.y) * (1.0 - smoothstep(0.72, 1.0, UV.y));
	// 雨落在騎樓外。鏡頭進屋簷下時，街上的雨仍然可見。
	vec2 cover = min(world.xz - eaves.xy, eaves.zw - world.xz);
	edge *= 1.0 - smoothstep(-0.1, 0.1, min(cover.x, cover.y)) * (1.0 - smoothstep(2.85, 3.1, world.y));
	ALBEDO = tone.rgb * mix(0.55, 0.30, street_night);
	ALPHA = s * edge * street_rain * 0.55;
}
