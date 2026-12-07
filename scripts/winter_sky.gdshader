shader_type canvas_item;
render_mode unshaded;

uniform float mood : hint_range(-1.0, 1.0) = 0.0;
uniform float drift = 0.0;

void fragment() {
	vec4 sky = texture(TEXTURE, UV);
	if (mood > 0.0) {
		float curve = 0.22 + sin(UV.x * 6.4 - drift * 0.44) * 0.062;
		float flutter = 0.74 + 0.26 * sin(UV.x * 23.0 - drift * 0.76);
		float ribbon = (1.0 - smoothstep(0.0, 0.095, abs(UV.y - curve))) * flutter;
		float echo = 1.0 - smoothstep(0.0, 0.12, abs(UV.y - curve - 0.075));
		vec3 gleam = sky.rgb * vec3(1.21, 1.17, 1.14) + vec3(0.071, 0.039, 0.023);
		gleam += vec3(0.15, 0.40, 0.29) * ribbon + vec3(0.18, 0.10, 0.29) * echo * 0.63;
		sky.rgb = mix(sky.rgb, gleam, mood);
	} else if (mood < 0.0) {
		float luma = dot(sky.rgb, vec3(0.2126, 0.7152, 0.0722));
		vec3 gloom = mix(sky.rgb, vec3(luma), 0.67) * vec3(0.54, 0.63, 0.77);
		float gust = 0.5 + 0.5 * sin(UV.x * 15.0 + UV.y * 20.0 - drift * 0.9);
		float fog = smoothstep(0.19, 0.97, UV.y) * (0.19 + gust * 0.13);
		gloom = mix(gloom, vec3(0.23, 0.28, 0.36), fog);
		sky.rgb = mix(sky.rgb, gloom, -mood);
	}
	COLOR = sky;
}
