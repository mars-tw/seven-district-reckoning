shader_type spatial;
// 車燈的光暈：永遠面向鏡頭，天越黑越亮，背對的時候看不到。
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D glow : source_color, filter_linear_mipmap;
uniform vec4 tone : source_color = vec4(1.0, 0.92, 0.74, 1.0);
uniform float power = 1.0;
global uniform float street_night;
varying float facing;

void vertex() {
	vec3 out_way = normalize((MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	vec3 at = MODEL_MATRIX[3].xyz;
	facing = smoothstep(0.05, 0.55, dot(out_way, normalize(CAMERA_POSITION_WORLD - at)));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	ALBEDO = tone.rgb * texture(glow, UV).rgb * texture(glow, UV).a * power * facing * mix(0.10, 1.0, street_night);
}
