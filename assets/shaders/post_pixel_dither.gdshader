shader_type canvas_item;
// Hedef: Godot 4.8 GL Compatibility, PC. Bütçe: piksel başına 1 doku okuması.
// Piksel-art son işlem: düşük çözünürlüklü görüntüyü en-yakın örnekleme ile büyütür,
// renk kanallarını sınırlı seviyeye indirger (posterize) ve 4x4 Bayer sıralı
// titreşim (dither) uygular; hafif vinyet ekler. Desen, kaynak piksel ızgarasına kilitlidir.

group_uniforms pixel_look;
uniform float color_levels = 40.0;     // kanal başına seviye sayısı
uniform float dither_strength = 0.55;  // 0 = yok, 1 = tam bir seviye adımı
uniform float vignette = 0.18;
group_uniforms;

const mat4 BAYER = mat4(
	vec4(0.0, 8.0, 2.0, 10.0),
	vec4(12.0, 4.0, 14.0, 6.0),
	vec4(3.0, 11.0, 1.0, 9.0),
	vec4(15.0, 7.0, 13.0, 5.0));

void fragment() {
	vec2 src_px = floor(UV / TEXTURE_PIXEL_SIZE);
	vec2 uv = (src_px + 0.5) * TEXTURE_PIXEL_SIZE;
	vec3 c = texture(TEXTURE, uv).rgb;
	int bx = int(mod(src_px.x, 4.0));
	int by = int(mod(src_px.y, 4.0));
	float threshold = BAYER[by][bx] / 16.0 - 0.5;   // -0.5 .. 0.47
	c += threshold * dither_strength / color_levels;
	c = floor(c * color_levels + 0.5) / color_levels;
	vec2 v = UV - 0.5;
	c *= 1.0 - dot(v, v) * vignette * 2.0;
	COLOR = vec4(c, 1.0);
}
