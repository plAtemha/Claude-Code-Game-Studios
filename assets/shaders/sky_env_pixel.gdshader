shader_type sky;
// Hedef: Godot 4.8 GL Compatibility, PC. Bütçe: tek geçiş, doku okuması yok.
// Gün saatine bağlı piksel gökyüzü: zenit/ufuk gradyanı, güneş diski ve halesi,
// gece yıldızları. Renkler world.gd tarafından güneş yüksekliğine göre beslenir.

uniform vec3 sun_dir = vec3(0.0, 0.2, -1.0);
uniform vec3 zenith_col : source_color = vec3(0.2, 0.35, 0.7);
uniform vec3 horizon_col : source_color = vec3(0.8, 0.7, 0.6);
uniform vec3 glow_col : source_color = vec3(1.0, 0.6, 0.3);
uniform vec3 sun_col : source_color = vec3(1.0, 0.9, 0.7);
uniform vec3 ground_col : source_color = vec3(0.12, 0.14, 0.18);
uniform float star_amount = 0.0;
uniform float bands = 96.0;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 s = normalize(sun_dir);
	float h = d.y;
	// gradyan: ufukta yoğun, zenitte koyu; bantlara bölünerek piksel-art basamakları
	float t = pow(clamp(h, 0.0, 1.0), 0.45);
	t = floor(t * bands) / bands;
	vec3 col = mix(horizon_col, zenith_col, t);
	// güneş tarafı hale
	float sd = max(dot(d, s), 0.0);
	float glow = pow(sd, 6.0) * (1.0 - t * 0.7);
	glow = floor(glow * 10.0) / 10.0;
	col = mix(col, glow_col, clamp(glow, 0.0, 1.0) * 0.85);
	// güneş diski (keskin, iki halka)
	if (sd > 0.99965) {
		col = sun_col * 1.6;
	} else if (sd > 0.9991) {
		col = mix(col, sun_col, 0.65);
	} else if (sd > 0.998) {
		col = mix(col, sun_col, 0.25);
	}
	// ufuk altı
	if (h < 0.0) {
		col = mix(horizon_col * 0.85, ground_col, clamp(-h * 4.0, 0.0, 1.0));
	}
	// yıldızlar
	if (star_amount > 0.0 && h > 0.05) {
		vec3 cell = floor(d * 380.0);
		float r = hash(cell);
		if (r > 0.9975) {
			col += vec3(star_amount) * (0.6 + 0.4 * hash(cell + 7.0));
		}
	}
	COLOR = col;
}
