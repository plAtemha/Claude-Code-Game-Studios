class_name TexAtlas
extends RefCounted
## Panel dokuları için raf (shelf) yerleşimli doku atlası. Albedo ve emisyon
## (arkadan aydınlatmalı etiketler) iki ayrı Image'da aynı düzenle tutulur.
## Tüm konsol/panel yüzleri tek malzeme ile çizilir: az çizim çağrısı.

var size: int
var albedo: Image
var emission: Image
var _x := 0
var _y := 0
var _row_h := 0


func _init(atlas_size := 2048) -> void:
	size = atlas_size
	albedo = Image.create(size, size, false, Image.FORMAT_RGBA8)
	albedo.fill(Color(0.5, 0.5, 0.5))
	emission = Image.create(size, size, false, Image.FORMAT_RGBA8)
	emission.fill(Color.BLACK)


## w x h texel'lik bölge ayırır (1 texel boşluklu). Yer yoksa push_error.
func alloc(w: int, h: int) -> Rect2i:
	if _x + w + 1 > size:
		_x = 0
		_y += _row_h + 1
		_row_h = 0
	if _y + h > size:
		push_error("TexAtlas dolu: %dx%d" % [w, h])
		return Rect2i(0, 0, w, h)
	var r := Rect2i(_x, _y, w, h)
	_x += w + 1
	_row_h = maxi(_row_h, h)
	return r


## Piksel dikdörtgenini 0-1 UV dikdörtgenine çevirir (yarım texel içe çekilmiş).
func uv(r: Rect2i) -> Rect2:
	var s := float(size)
	return Rect2((r.position.x + 0.02) / s, (r.position.y + 0.02) / s, (r.size.x - 0.04) / s, (r.size.y - 0.04) / s)


## Doku nesnelerini üretir.
func build() -> Array[ImageTexture]:
	var a := ImageTexture.create_from_image(albedo)
	var e := ImageTexture.create_from_image(emission)
	return [a, e]
