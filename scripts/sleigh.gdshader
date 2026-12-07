shader_type canvas_item;

uniform float stride = 0.0;

void fragment() {
	vec2 uv = UV;
	float reindeer = 1.0 - smoothstep(0.20, 0.36, uv.y);
	float side = step(0.5, uv.x);
	uv.y += sin(stride * 2.45 + side * 2.8) * 0.009 * reindeer;
	uv.x += cos(stride * 1.9 + side * 1.8) * 0.003 * reindeer;
	COLOR = texture(TEXTURE, uv);
}
