// Postproceso de pantalla: viñeta, grano, algo de desaturación y un leve
// corrimiento de color en los bordes. Da el toque de "captura de los 2000".
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform float vignette : hint_range(0.0, 1.5) = 0.45;
uniform float grain : hint_range(0.0, 0.2) = 0.035;
uniform float saturation : hint_range(0.0, 1.5) = 0.88;
uniform float chroma : hint_range(0.0, 0.01) = 0.0018;
uniform vec3 tint = vec3(1.03, 1.0, 0.95);

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - 0.5;
	float r = texture(screen_texture, uv + d * chroma).r;
	float g = texture(screen_texture, uv).g;
	float b = texture(screen_texture, uv - d * chroma).b;
	vec3 c = vec3(r, g, b);

	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(luma), c, saturation) * tint;
	c *= 1.0 - vignette * dot(d, d) * 2.0;

	float noise = fract(sin(dot(uv * 1000.0 + fract(TIME * 7.13), vec2(12.9898, 78.233))) * 43758.5453);
	c += (noise - 0.5) * grain;

	COLOR = vec4(c, 1.0);
}
