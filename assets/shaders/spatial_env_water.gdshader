shader_type spatial;
// Hedef: Godot 4.8 GL Compatibility, PC. Bütçe: tek geçiş, doku okuması yok.
render_mode cull_disabled, specular_schlick_ggx;
// Deniz: piksel dalga deseni, güneş parıltısı (glint) ve gökyüzünü yansıtan fresnel.

uniform vec3 deep_col : source_color = vec3(0.04, 0.12, 0.2);
uniform vec3 shallow_col : source_color = vec3(0.1, 0.3, 0.38);
uniform vec3 sky_col : source_color = vec3(0.6, 0.55, 0.6);
uniform vec3 sun_dir = vec3(0.0, 0.2, -1.0);
uniform vec3 sun_col : source_color = vec3(1.0, 0.8, 0.5);
uniform float wave_cell = 42.0;

varying vec3 wpos;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 cell = floor(wpos.xz / wave_cell);
	float n = hash2(cell + floor(TIME * 0.6));
	vec3 nrm = normalize(vec3((n - 0.5) * 0.22, 1.0, (hash2(cell.yx + 3.1) - 0.5) * 0.22));
	vec3 view = normalize(CAMERA_POSITION_WORLD - wpos);
	float fres = pow(1.0 - clamp(dot(view, nrm), 0.0, 1.0), 4.0);
	vec3 col = mix(deep_col, shallow_col, n * 0.35);
	col = mix(col, sky_col, clamp(fres * 0.9 + 0.12, 0.0, 1.0));
	vec3 r = reflect(-view, nrm);
	float g = pow(max(dot(r, normalize(sun_dir)), 0.0), 220.0);
	g = step(0.35, g) * 1.0 + step(0.08, g) * 0.35;
	col += sun_col * g * 1.6;
	ALBEDO = vec3(0.0);
	EMISSION = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
