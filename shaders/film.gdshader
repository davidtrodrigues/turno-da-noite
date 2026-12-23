shader_type canvas_item;
// Grão de película, vinheta e uma ligeira aberração nas bordas. Por cima do 3D, por baixo do HUD.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float grain = 0.07;
uniform float vignette = 0.9;
uniform float aberration = 0.0009;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 q = uv - 0.5;
	float edge = dot(q, q);
	vec2 off = q * aberration * (1.0 + edge * 6.0);
	vec3 c;
	c.r = texture(screen_tex, uv + off).r;
	c.g = texture(screen_tex, uv).g;
	c.b = texture(screen_tex, uv - off).b;
	float n = hash(floor(uv * vec2(640.0, 360.0)) + floor(TIME * 24.0) * 7.31);
	c += (n - 0.5) * grain;
	c *= 1.0 - edge * vignette * 1.4;
	COLOR = vec4(c, 1.0);
}
