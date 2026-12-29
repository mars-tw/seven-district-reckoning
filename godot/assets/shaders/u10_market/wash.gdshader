shader_type spatial;
// 磚牆、帆布和攤位使用同一張人物筆觸。模型沿用原有的接縫、屋簷和窗框。
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
uniform sampler2D brush : filter_linear_mipmap, repeat_enable;
uniform sampler2D surface : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 pigment : source_color;
uniform float tex_scale = 1.0;
uniform float grain = 0.5;
uniform float gloss = 0.16;
varying vec2 projection;
varying float bounce;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	vec3 axis = abs((MODEL_MATRIX * vec4(NORMAL,0.0)).xyz);
	projection = axis.y > max(axis.z,axis.x) ? world.xz : vec2(axis.x > axis.z ? world.z : world.x, world.y);
	bounce = smoothstep(0.0, 3.0, world.y);
}

void fragment() {
	vec3 paper = texture(brush, projection * 0.37).rgb;
	vec3 old = texture(surface, projection * tex_scale).rgb;
	float value = dot(old, vec3(0.3,0.59,0.11));
	float lift = 0.78 + 0.65 * smoothstep(0.11,0.78,value);
	vec3 cool = mix(vec3(0.77,0.85,0.97), vec3(1.02,1.0,0.96), bounce);
	ALBEDO = pigment.rgb * cool * mix(1.0,lift,grain) * (vec3(0.50) + 0.68*paper);
	ROUGHNESS = clamp(1.0 - gloss + (paper.r - paper.g)*0.16, 0.20, 0.99);
	SPECULAR = gloss * 0.63;
	RIM = 0.09 + gloss * 0.17;
	RIM_TINT = 0.76;
}
