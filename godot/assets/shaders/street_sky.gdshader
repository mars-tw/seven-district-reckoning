shader_type sky;
// 東面是月亮。側後方只取雲層與窗燈，沿同一高度繞回，不重複月亮。
uniform sampler2D dusk : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D evening : source_color, repeat_enable, filter_linear_mipmap;
uniform float day = 0.0;
uniform float glow = 1.0;
uniform float night = 0.0;
uniform float rain = 0.0;

void sky() {
	vec2 uv = SKY_COORDS;
	vec3 warm = texture(dusk, uv).rgb;
	float cloud = clamp(dot(warm, vec3(0.45, 0.35, 0.20)) * 1.7 - 0.25, 0.0, 1.0);
	float high = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 noon = mix(vec3(0.62, 0.74, 0.83), vec3(0.16, 0.37, 0.66), pow(high, 0.55));
	noon = mix(noon * vec3(0.79, 0.9, 1.0), vec3(0.93, 0.94, 0.95), smoothstep(0.35, 0.95, cloud) * 0.48);
	vec3 color = mix(warm * glow, noon, day);
	color = mix(color, vec3(0.34, 0.37, 0.41) * (0.75 + 0.4 * cloud), rain * (0.64 + 0.2 * high));
	if (night > 0.0) {
		float az = atan(EYEDIR.z, EYEDIR.x + 0.00001) - 0.10;
		float a = fract(az / TAU + 0.5) - 0.5;
		float bearing = abs(a) * 3.0;
		float x = 0.5 + sign(a) * abs(mod(bearing + 0.5, 1.0) - 0.5);
		// 3:1 的原圖佔 120 度。另兩個扇區在月亮處接至兩側雲層。
		float y = clamp(0.976 - asin(high) * 1.43, 0.004, 0.996);
		float offset = smoothstep(0.51, 0.95, bearing);
		float wing = mix(x, 0.5 + sign(a) * (0.102 + abs(x - 0.5) * 0.796), offset);
		vec3 dark = texture(evening, vec2(wing, y)).rgb;
		// 背面接縫兩側收向同一個色值。僅在窄縫內多讀一次材質。
		if (bearing > 1.46) {
			dark = mix(dark, texture(evening, vec2(1.0 - wing, y)).rgb, 0.5 * smoothstep(1.46, 1.5, bearing));
		}
		dark = mix(dark, vec3(0.028, 0.060, 0.153), smoothstep(0.53, 0.71, high));
		dark = mix(dark, vec3(0.045, 0.067, 0.145) + dark * vec3(0.69, 0.71, 0.75), rain * 0.65);
		dark *= mix(vec3(0.80, 0.84, 0.88), vec3(1.0), smoothstep(0.72, 1.0, dark.r));
		COLOR = mix(color, dark, smoothstep(0.0, 0.87, night));
	} else {
		COLOR = color;
	}
}
