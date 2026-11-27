// Textura del mundo proyectada en coordenadas de mundo (como proto_texture),
// pero con filtro lineal y mipmaps (guía de arte) y manchas grandes de
// suciedad para que las paredes largas no se vean repetidas.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
// Metros que ocupa una repetición de la textura.
uniform float meters_per_tile = 2.0;
// Para objetos que se mueven: la textura se pega al objeto.
uniform bool object_space = false;
// Cuánto oscurecen las manchas de suciedad (0 = nada).
uniform float grime : hint_range(0.0, 0.6) = 0.18;
// Tamaño de las manchas (m).
uniform float grime_scale = 6.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.9;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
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
	vec3 color = texture(albedo_texture, p / meters_per_tile).rgb * tint.rgb;
	float g = noise(world_pos / grime_scale) * 0.65 + noise(world_pos / (grime_scale * 0.27)) * 0.35;
	color *= 1.0 - grime * smoothstep(0.35, 0.9, g);
	ALBEDO = color;
	ROUGHNESS = roughness_value;
	METALLIC = 0.0;
}
