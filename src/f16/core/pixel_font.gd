class_name PixelFont
extends RefCounted
## Bilinçli piksel estetiği için iki bitmap font: 3x5 (panel etiketleri, MFD, DED, HUD)
## ve 5x7 (ekran köşesi bilgi panelleri). Türkçe büyük harfler (Ç Ğ İ Ö Ş Ü) 5x7'de
## aksanlarıyla çizilir. Metin her zaman büyük harfe çevrilir.
##
## Kullanım: PixelFont.draw_text(canvas_item, pos, "HIZ", color, PixelFont.SMALL)
##           PixelFont.blit_text(image, x, y, "MAIN PWR", color)

const SMALL := 0  ## 3x5, karakter adımı 4 px, satır 6 px
const BIG := 1    ## 5x7 (+2 aksan satırı üstte, 1 sedil satırı altta), adım 6 px, satır 11 px

const _S3: Dictionary = {
	"A": "010101111101101", "B": "110101110101110", "C": "011100100100011",
	"D": "110101101101110", "E": "111100110100111", "F": "111100110100100",
	"G": "011100101101011", "H": "101101111101101", "I": "111010010010111",
	"J": "001001001101010", "K": "101101110101101", "L": "100100100100111",
	"M": "101111111101101", "N": "110101101101101", "O": "010101101101010",
	"P": "110101110100100", "Q": "010101101110011", "R": "110101110101101",
	"S": "011100010001110", "T": "111010010010010", "U": "101101101101111",
	"V": "101101101101010", "W": "101101111111101", "X": "101101010101101",
	"Y": "101101010010010", "Z": "111001010100111",
	"0": "111101101101111", "1": "010110010010111", "2": "110001010100111",
	"3": "110001010001110", "4": "101101111001001", "5": "111100110001110",
	"6": "011100111101111", "7": "111001010010010", "8": "111101111101111",
	"9": "111101111001110",
	".": "000000000000010", ":": "000010000010000", "-": "000000111000000",
	"+": "000010111010000", "/": "001001010100100", "%": "101001010100101",
	"°": "010101010000000", "(": "001010010010001", ")": "100010010010100",
	"<": "001010100010001", ">": "100010001010100", "=": "000111000111000",
	"!": "010010010000010", "?": "110001010000010", "*": "101010101000000",
	"_": "000000000000111", "#": "101111101111101", ",": "000000000010100",
	"'": "010010000000000", "[": "110100100100110", "]": "011001001001011",
	"|": "010010010010010", "^": "010101000000000",
}

const _S5: Dictionary = {
	"A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
	"B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
	"C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
	"D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
	"E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
	"F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
	"G": ["01110", "10001", "10000", "10111", "10001", "10001", "01111"],
	"H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
	"I": ["01110", "00100", "00100", "00100", "00100", "00100", "01110"],
	"J": ["00111", "00010", "00010", "00010", "00010", "10010", "01100"],
	"K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
	"L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
	"M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
	"N": ["10001", "10001", "11001", "10101", "10011", "10001", "10001"],
	"O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
	"P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
	"Q": ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
	"R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
	"S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
	"T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
	"U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
	"V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
	"W": ["10001", "10001", "10001", "10101", "10101", "10101", "01010"],
	"X": ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
	"Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
	"Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
	"0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
	"1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
	"2": ["01110", "10001", "00001", "00010", "00100", "01000", "11111"],
	"3": ["11111", "00010", "00100", "00010", "00001", "10001", "01110"],
	"4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
	"5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
	"6": ["00110", "01000", "10000", "11110", "10001", "10001", "01110"],
	"7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
	"8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
	"9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
	".": ["00000", "00000", "00000", "00000", "00000", "01100", "01100"],
	",": ["00000", "00000", "00000", "00000", "01100", "00100", "01000"],
	":": ["00000", "01100", "01100", "00000", "01100", "01100", "00000"],
	"-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
	"+": ["00000", "00100", "00100", "11111", "00100", "00100", "00000"],
	"/": ["00001", "00010", "00010", "00100", "01000", "01000", "10000"],
	"%": ["11001", "11010", "00010", "00100", "01000", "01011", "10011"],
	"°": ["01100", "10010", "10010", "01100", "00000", "00000", "00000"],
	"(": ["00010", "00100", "01000", "01000", "01000", "00100", "00010"],
	")": ["01000", "00100", "00010", "00010", "00010", "00100", "01000"],
	"[": ["01110", "01000", "01000", "01000", "01000", "01000", "01110"],
	"]": ["01110", "00010", "00010", "00010", "00010", "00010", "01110"],
	"<": ["00010", "00100", "01000", "10000", "01000", "00100", "00010"],
	">": ["01000", "00100", "00010", "00001", "00010", "00100", "01000"],
	"=": ["00000", "00000", "11111", "00000", "11111", "00000", "00000"],
	"!": ["00100", "00100", "00100", "00100", "00100", "00000", "00100"],
	"?": ["01110", "10001", "00001", "00010", "00100", "00000", "00100"],
	"'": ["00100", "00100", "01000", "00000", "00000", "00000", "00000"],
	"_": ["00000", "00000", "00000", "00000", "00000", "00000", "11111"],
	"*": ["00000", "10101", "01110", "11111", "01110", "10101", "00000"],
	"#": ["01010", "01010", "11111", "01010", "11111", "01010", "01010"],
	"·": ["00000", "00000", "00000", "00100", "00000", "00000", "00000"],
	"|": ["00100", "00100", "00100", "00100", "00100", "00100", "00100"],
	"^": ["00100", "01010", "10001", "00000", "00000", "00000", "00000"],
}

## Türkçe aksanlı harf -> [temel harf, üst aksan satırları (2), alt satır (sedil)]
const _TR: Dictionary = {
	"Ç": ["C", ["00000", "00000"], "00100"],
	"Ş": ["S", ["00000", "00000"], "00100"],
	"Ğ": ["G", ["10001", "01110"], "00000"],
	"Ö": ["O", ["00000", "01010"], "00000"],
	"Ü": ["U", ["00000", "01010"], "00000"],
	"İ": ["I", ["00000", "00100"], "00000"],
}

const _SMALL_FALLBACK: Dictionary = {"Ç": "C", "Ş": "S", "Ğ": "G", "Ö": "O", "Ü": "U", "İ": "I"}

static var _tex: ImageTexture
static var _rects: Dictionary = {}  # "s:A" / "b:A" -> Rect2


## Metni Türkçe kurallarıyla büyük harfe çevirir (i -> İ, ı -> I).
static func upper(text: String) -> String:
	return text.replace("i", "İ").replace("ı", "I").to_upper()


static func _rows_small(ch: String) -> Array:
	var key := ch
	if not _S3.has(key):
		key = _SMALL_FALLBACK.get(ch, "")
	if not _S3.has(key):
		return []
	var s: String = _S3[key]
	var rows: Array = []
	for r in 5:
		rows.append(s.substr(r * 3, 3))
	return rows


static func _rows_big(ch: String) -> Array:
	# 10 satırlık hücre: 0-1 aksan, 2-8 gövde, 9 sedil
	var rows: Array = ["00000", "00000"]
	var tail := "00000"
	var key := ch
	if _TR.has(ch):
		var tr: Array = _TR[ch]
		key = tr[0]
		rows = (tr[1] as Array).duplicate()
		tail = tr[2]
	if not _S5.has(key):
		return []
	rows.append_array(_S5[key])
	rows.append(tail)
	return rows


static func _ensure_atlas() -> void:
	if _tex != null:
		return
	var chars: Array = []
	for k in _S5.keys():
		chars.append(k)
	for k in _TR.keys():
		chars.append(k)
	var img := Image.create(512, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var x := 0
	var y := 0
	for ch in chars:
		var rows := _rows_small(ch)
		if not rows.is_empty():
			if x + 4 > 512:
				x = 0
				y += 12
			for r in rows.size():
				for c in 3:
					if (rows[r] as String)[c] == "1":
						img.set_pixel(x + c, y + r, Color.WHITE)
			_rects["s:" + ch] = Rect2(x, y, 3, 5)
			x += 4
	x = 0
	y += 12
	for ch in chars:
		var rows := _rows_big(ch)
		if rows.is_empty():
			continue
		if x + 6 > 512:
			x = 0
			y += 11
		for r in rows.size():
			for c in 5:
				if (rows[r] as String)[c] == "1":
					img.set_pixel(x + c, y + r, Color.WHITE)
		_rects["b:" + ch] = Rect2(x, y, 5, 10)
		x += 6
	_tex = ImageTexture.create_from_image(img)


## Karakter adımı (piksel).
static func advance(font: int) -> int:
	return 4 if font == SMALL else 6


## Satır yüksekliği (piksel).
static func line_height(font: int) -> int:
	return 6 if font == SMALL else 11


## Metnin piksel genişliği.
static func text_width(text: String, font: int = SMALL) -> int:
	return maxi(0, text.length() * advance(font) - 1)


## Bir CanvasItem içine piksel metin çizer. `pos` metnin sol-üst köşesidir
## (BIG için aksan satırları dahil değildir; gövdenin üstü pos.y'dir).
static func draw_text(ci: CanvasItem, pos: Vector2, text: String, color: Color, font: int = SMALL, scale: int = 1) -> void:
	_ensure_atlas()
	var t := upper(text)
	var p := pos.floor()
	var prefix := "s:" if font == SMALL else "b:"
	var yoff := 0.0 if font == SMALL else -2.0
	for i in t.length():
		var ch := t[i]
		if ch != " ":
			var key := prefix + ch
			if _rects.has(key):
				var r: Rect2 = _rects[key]
				ci.draw_texture_rect_region(_tex, Rect2(p + Vector2(0, yoff * scale), r.size * scale), r, color)
		p.x += advance(font) * scale


## Metni ortalayarak çizer.
static func draw_text_centered(ci: CanvasItem, center: Vector2, text: String, color: Color, font: int = SMALL) -> void:
	var w := text_width(text, font)
	var h := 5 if font == SMALL else 7
	draw_text(ci, (center - Vector2(w, h) * 0.5).round(), text, color, font)


## Bir Image üzerine piksel metin basar (panel dokuları için).
static func blit_text(img: Image, x: int, y: int, text: String, color: Color, font: int = SMALL) -> void:
	var t := upper(text)
	var cx := x
	for i in t.length():
		var ch := t[i]
		var rows := _rows_small(ch) if font == SMALL else _rows_big(ch)
		var yo := 0 if font == SMALL else -2
		for r in rows.size():
			var row: String = rows[r]
			for c in row.length():
				if row[c] == "1":
					var px := cx + c
					var py := y + r + yo
					if px >= 0 and py >= 0 and px < img.get_width() and py < img.get_height():
						img.set_pixel(px, py, color)
		cx += advance(font)


## Image üzerine ortalanmış metin.
static func blit_text_centered(img: Image, cx: int, cy: int, text: String, color: Color, font: int = SMALL) -> void:
	var w := text_width(text, font)
	var h := 5 if font == SMALL else 7
	blit_text(img, cx - w / 2, cy - h / 2, text, color, font)
