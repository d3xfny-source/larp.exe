// Material de "desarrollo" con cuadrícula en coordenadas de mundo.
// Simula las texturas de prueba de baja resolución de los editores de mapas
// de los 2000, sin usar ninguna imagen: todo es procedimental.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.52, 0.52, 0.52, 1.0);
uniform vec4 line_color : source_color = vec4(0.36, 0.36, 0.36, 1.0);
uniform vec4 major_color : source_color = vec4(0.25, 0.25, 0.25, 1.0);
// Tamaño de una celda en metros.
uniform float cell_size = 0.5;
// Cada cuántas celdas hay una línea gruesa.
uniform float major_every = 4.0;
// Píxeles por celda: menos píxeles = aspecto más viejo.
uniform float texels_per_cell = 16.0;
// Variación de tono entre celdas (manchas de suciedad).
uniform float grime = 0.07;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.85;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(world_normal);
	vec2 p;
	if (n.x > n.y && n.x > n.z) {
		p = world_pos.zy;
	} else if (n.y > n.z) {
		p = world_pos.xz;
	} else {
		p = world_pos.xy;
	}

	float texel = cell_size / texels_per_cell;
	vec2 q = floor(p / texel) + 0.5;
	vec2 cell_uv = fract(q / texels_per_cell);
	vec2 major_uv = fract(q / (texels_per_cell * major_every));
	float line_w = 1.0 / texels_per_cell;

	float minor = max(step(cell_uv.x, line_w), step(cell_uv.y, line_w));
	float major = max(step(major_uv.x, line_w / major_every), step(major_uv.y, line_w / major_every));

	vec3 color = base_color.rgb;
	color = mix(color, line_color.rgb, minor);
	color = mix(color, major_color.rgb, major);

	vec2 cell = floor(p / cell_size);
	float stain = hash(cell) * 0.6 + hash(floor(q / 3.0)) * 0.4;
	color *= 1.0 - grime * stain;

	ALBEDO = color;
	ROUGHNESS = roughness_value;
	METALLIC = 0.0;
}
