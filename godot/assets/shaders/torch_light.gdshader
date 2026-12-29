shader_type spatial;
// 保全手電筒照在地上的光：中間亮、邊緣散，照到牆就停。UV.x 是離手電筒多遠，UV.y 是偏左偏右。
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tone : source_color = vec4(1.0, 0.90, 0.68, 1.0);
uniform float power = 1.0;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;

void fragment() {
	float side = abs(UV.y * 2.0 - 1.0);
	float beam = pow(1.0 - side, 0.75) * smoothstep(0.02, 0.16, UV.x) * pow(1.0 - UV.x, 0.8);
	float hot = exp(-pow((UV.x - 0.42) / 0.30, 2.0)) * exp(-pow(side / 0.62, 2.0));
	float glass = 0.86 + 0.14 * texture(noise_map, UV * vec2(0.9, 1.4)).r;
	ALBEDO = tone.rgb * (beam * 0.34 + hot * 0.42) * glass * power;
}
