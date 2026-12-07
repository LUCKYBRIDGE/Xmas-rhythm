shader_type canvas_item;

uniform float stride = 0.0;
uniform float upgrade = 0.0;
uniform bool fever = false;

void fragment() {
	vec2 uv = UV;
	float reindeer = 1.0 - smoothstep(0.20, 0.36, uv.y);
	float side = step(0.5, uv.x);
	uv.y += sin(stride * 2.45 + side * 2.8) * 0.009 * reindeer;
	uv.x += cos(stride * 1.9 + side * 1.8) * 0.003 * reindeer;
	vec4 sprite = texture(TEXTURE, uv);
	if (upgrade > 0.0 || fever) {
		float power = fever ? 1.0 : upgrade * 0.37;
		vec3 accent = upgrade < 1.5 && !fever ? vec3(0.61, 0.84, 1.0) : vec3(1.0, 0.79, 0.34);
		vec2 pixel = TEXTURE_PIXEL_SIZE * (2.6 + power * 4.2);
		float edge = max(max(texture(TEXTURE, uv + vec2(pixel.x, 0.0)).a,
			texture(TEXTURE, uv - vec2(pixel.x, 0.0)).a), max(
			texture(TEXTURE, uv + vec2(0.0, pixel.y)).a,
			texture(TEXTURE, uv - vec2(0.0, pixel.y)).a));
		float trim = smoothstep(0.40, 0.90, sprite.r) * smoothstep(0.23, 0.78, sprite.g);
		sprite.rgb = mix(sprite.rgb, mix(sprite.rgb, accent, power * 0.26), trim);
		float glow = edge * (1.0 - sprite.a) * power * (0.66 + sin(stride * 4.4) * 0.11);
		sprite.rgb = mix(sprite.rgb, accent, glow / max(sprite.a + glow, 0.001));
		sprite.a = max(sprite.a, glow);
	}
	COLOR = sprite;
}
