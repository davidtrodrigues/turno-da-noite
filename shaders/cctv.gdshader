shader_type spatial;
render_mode unshaded, cull_disabled;
// Filtro de CCTV limpo: imagem legível, só um toque de verde, linhas muito leves e vinheta suave.
// O ruído forte fica reservado ao "sem sinal" e a interferências (glitch).

uniform sampler2D feed : source_color, filter_nearest;
uniform int mode = 1;            // 0 desligado, 1 com sinal, 2 sem sinal
uniform float glitch = 0.0;      // 0..1 interferência extra

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float t = floor(TIME * 24.0);
	vec3 col = vec3(0.0);
	if (mode == 1) {
		float jitter = (hash(vec2(floor(uv.y * 60.0), t)) - 0.5) * 0.0008 * (1.0 + glitch * 10.0);
		uv.x += jitter;
		vec3 c = texture(feed, uv).rgb;
		float l = dot(c, vec3(0.3, 0.59, 0.11));
		col = mix(vec3(l), c, 0.25) * vec3(0.8, 1.0, 0.88) * 2.0;
		float n = hash(uv * vec2(320.0, 240.0) + t);
		col = mix(col, vec3(n) * 0.8, 0.006 + glitch * 0.45);
		float band = smoothstep(0.0, 0.03, abs(fract(uv.y - TIME * 0.08) - 0.5) - 0.47);
		col += vec3(0.015, 0.025, 0.02) * (1.0 - band);
	} else if (mode == 2) {
		float n = hash(uv * vec2(320.0, 240.0) + t);
		float n2 = hash(vec2(floor(uv.y * 40.0), t));
		col = vec3(n * 0.3 + n2 * 0.06) * vec3(0.75, 0.9, 0.8);
	}
	if (mode != 0) {
		col *= 0.94 + 0.06 * sin(uv.y * 240.0 * 3.14159);
		vec2 d = uv - 0.5;
		col *= clamp(1.0 - dot(d, d) * 0.9, 0.0, 1.0);
	} else {
		col = vec3(0.004, 0.006, 0.005);
	}
	ALBEDO = col;
}
