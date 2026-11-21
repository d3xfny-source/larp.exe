// Textura de prototipo proyectada en coordenadas de mundo (triplanar simple).
// No necesita UVs: cada cara toma la textura según hacia dónde mira, así que
// cualquier caja o bloque queda con la cuadrícula alineada al mundo.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_texture : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
// Metros que ocupa una repetición de la textura.
uniform float meters_per_tile = 2.0;
// Para objetos que se mueven (cajas con física): la textura se pega al objeto
// en vez de quedarse fija en el mundo.
uniform bool object_space = false;
// Variación de tono entre baldosas (suciedad).
uniform float grime : hint_range(0.0, 0.5) = 0.06;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.9;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	if (object_space) {
		world_pos = VERTEX + vec3(meters_per_tile * 0.5);
		world_normal = NORMAL;
	} else {
		world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	}
}

void fragment() {
	vec3 n = abs(world_normal);
	vec2 p;
	if (n.x > n.y && n.x > n.z) {
		p = vec2(-world_pos.z * sign(world_normal.x), -world_pos.y);
	} else if (n.y > n.z) {
		p = world_pos.xz;
	} else {
		p = vec2(world_pos.x * sign(world_normal.z), -world_pos.y);
	}
	vec2 uv = p / meters_per_tile;
	vec3 color = texture(albedo_texture, uv).rgb * tint.rgb;
	color *= 1.0 - grime * hash(floor(uv));
	ALBEDO = color;
	ROUGHNESS = roughness_value;
	METALLIC = 0.0;
}
