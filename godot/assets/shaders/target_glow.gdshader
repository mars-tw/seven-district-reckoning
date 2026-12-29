shader_type spatial;
// 要找的人和東西：只在輪廓最邊上描一條很細的暖光，像背後有盞路燈。臉和衣服的顏色都不動。
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform vec4 tone : source_color = vec4(1.0, 0.56, 0.14, 1.0);
uniform float strength : hint_range(0.0, 2.0) = 1.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 5.0);
	ALBEDO = tone.rgb * rim * 0.42 * (0.9 + 0.1 * sin(TIME * 2.2)) * strength;
}
