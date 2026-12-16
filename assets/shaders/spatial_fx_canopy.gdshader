shader_type spatial;
// Hedef: Godot 4.8 GL Compatibility, PC. Bütçe: tek geçiş, doku okuması yok, saydam.
// F-16 kanopi camı: hafif altın/yeşil tonlu (ITO kaplama), kenarlara doğru artan
// fresnel yansıması, güneş parlaması (yüksek speküler) ve piksel ızgarasına oturan ince
// toz/çizik deseni. İki yüzlü çizilir: içeriden bakılır.
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx;

group_uniforms glass;
uniform vec3 tint : source_color = vec3(0.8, 0.82, 0.7);
uniform float base_alpha = 0.015;
uniform float fresnel_alpha = 0.14;
uniform float dust_amount = 0.05;
group_uniforms;

varying vec3 local_pos;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float nv = abs(dot(NORMAL, VIEW));
	float fres = pow(1.0 - nv, 3.0);
	// 6 mm'lik voksel ızgarasında toz lekeleri
	float dust = step(0.9985, hash(floor(local_pos * 160.0))) * dust_amount;
	ALBEDO = tint * 0.25 + vec3(dust);
	ALPHA = clamp(base_alpha + fres * fresnel_alpha + dust, 0.0, 0.85);
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 1.0;
}
