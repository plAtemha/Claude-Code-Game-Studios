class_name Overlay
extends CanvasLayer
## Ekran köşelerindeki piksel-art bilgi panelleri (referans görseldeki düzen):
## sol üst uçuş verisi, sağ üst pusula/radar mini haritası, sağ alt konfigürasyon
## (flap/takım/hava freni), sol alt etkileşim ipucu; ortada nişangâh ve mesajlar; F1 yardımı.
## 3D sahneyle aynı düşük çözünürlüklü SubViewport'ta çizildiği için pikselleri aynı ölçektedir.

var ac: Aircraft
var hovered: Interactable
var message := ""
var cursor_mode := false
var cursor_pos := Vector2.ZERO
var show_help := false
var _draw_node: Node2D

const BG := Color(0.03, 0.05, 0.06, 0.62)
const FRAME := Color(0.55, 0.62, 0.6, 0.55)
const TXT := Color(0.9, 0.93, 0.9)
const ACC := Color(0.45, 1.0, 0.5)


## Uçak bağlantısı.
func setup(aircraft: Aircraft) -> void:
	ac = aircraft
	_draw_node = Node2D.new()
	add_child(_draw_node)
	_draw_node.draw.connect(_draw_all)


func _process(_delta: float) -> void:
	_draw_node.queue_redraw()


func _box(r: Rect2) -> void:
	_draw_node.draw_rect(r, BG)
	_draw_node.draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2(1, 1)), FRAME, false, 1.0)


func _t(p: Vector2, s: String, c := TXT, font := PixelFont.SMALL) -> void:
	PixelFont.draw_text(_draw_node, p, s, c, font)


func _draw_all() -> void:
	if ac == null:
		return
	var vs := _draw_node.get_viewport_rect().size
	var fm := ac.fm
	# --- sol üst: uçuş verisi ---
	var lines := [
		["F-16C BLOCK 50", ""],
		["HIZ", "%d KTS" % int(round(fm.airspeed * 1.94384))],
		["İRTİFA", "%s FT" % _thousands(int(round(fm.position.y * 3.28084)))],
		["BAŞ", "%03d°" % int(round(fm.heading_deg()))],
		["GAZ", "%d%%%s" % [int(round(fm.throttle * 100.0)), "  AB" if fm.throttle > float(fm.cfg.throttle_mil) + 0.01 else ""]],
		["MACH / G", "%.2f / %.1f" % [fm.mach, fm.g_load]],
	]
	_box(Rect2(4, 4, 136, 8 + lines.size() * 11))
	for i in lines.size():
		var y := 8 + i * 11
		_t(Vector2(8, y), lines[i][0], ACC if i == 0 else TXT, PixelFont.BIG)
		if lines[i][1] != "":
			_t(Vector2(8 + 6 * 9, y), ": " + lines[i][1], TXT, PixelFont.BIG)

	# --- sağ üst: pusula / mini radar ---
	var mr := Rect2(vs.x - 74, 4, 70, 70)
	_box(mr)
	var c := mr.get_center()
	_draw_node.draw_line(Vector2(mr.position.x + 8, c.y), Vector2(mr.end.x - 8, c.y), Color(0.4, 0.6, 0.5, 0.5))
	_draw_node.draw_line(Vector2(c.x, mr.position.y + 9), Vector2(c.x, mr.end.y - 9), Color(0.4, 0.6, 0.5, 0.5))
	PixelFont.draw_text_centered(_draw_node, Vector2(c.x, mr.position.y + 5), "N", TXT, PixelFont.BIG)
	PixelFont.draw_text_centered(_draw_node, Vector2(c.x, mr.end.y - 5), "S", TXT, PixelFont.BIG)
	PixelFont.draw_text_centered(_draw_node, Vector2(mr.position.x + 5, c.y), "W", TXT, PixelFont.BIG)
	PixelFont.draw_text_centered(_draw_node, Vector2(mr.end.x - 5, c.y), "E", TXT, PixelFont.BIG)
	var scale := 26.0 / 20000.0
	var rel := Vector2(0.0 - fm.position.x, 0.0 - fm.position.z) * scale
	if rel.length() < 28.0:
		_draw_node.draw_line(c + rel + Vector2(0, -2), c + rel + Vector2(0, 2), Color(0.9, 0.9, 0.9))
	var hd := deg_to_rad(fm.heading_deg())
	var fwd := Vector2(sin(hd), -cos(hd))
	var rgt := Vector2(-fwd.y, fwd.x)
	var tri := PackedVector2Array([c + fwd * 5.0, c - fwd * 3.0 + rgt * 3.5, c - fwd * 1.5, c - fwd * 3.0 - rgt * 3.5])
	_draw_node.draw_colored_polygon(tri, ACC)
	var t := Time.get_ticks_msec() / 1000.0
	for k in 7:
		var a := float(k) * 2.3 + t * 0.03
		var d := 10.0 + fmod(k * 7.3, 18.0)
		_draw_node.draw_rect(Rect2((c + Vector2(cos(a), sin(a)) * d).floor(), Vector2(1, 1)), Color(0.4, 1.0, 0.45, 0.8))

	# --- sağ alt: konfigürasyon ---
	var gear := "AŞAĞI" if fm.gear_pos > 0.99 else ("YUKARI" if fm.gear_pos < 0.01 else "HAREKETTE")
	var cfgl := [
		["FLAP", "%d%%" % int(round(fm.flaps_pos * 100.0))],
		["TAKIM", gear],
		["HAVA FRENİ", "AÇIK" if fm.airbrake_pos > 0.05 else "KAPALI"],
		["FREN", "PARK" if fm.parking_brake else ("BASILI" if fm.wheel_brake > 0.0 and fm.on_ground else "-")],
	]
	var bw := 134.0
	var bh := 8.0 + cfgl.size() * 11.0
	_box(Rect2(vs.x - bw - 4, vs.y - bh - 4, bw, bh))
	for i in cfgl.size():
		var y := vs.y - bh + i * 11 + 1
		_t(Vector2(vs.x - bw + 4, y), cfgl[i][0], TXT, PixelFont.BIG)
		_t(Vector2(vs.x - bw + 4 + 6 * 10, y), ": " + cfgl[i][1], TXT, PixelFont.BIG)

	# --- sol alt: etkileşim ipucu ---
	var hint := "[F1] KONTROLLER"
	if hovered:
		hint = "[E] " + hovered.label
	var hw := PixelFont.text_width(hint, PixelFont.BIG) + 10
	_box(Rect2(4, vs.y - 19, hw, 15))
	_t(Vector2(9, vs.y - 14), hint, TXT, PixelFont.BIG)

	# --- nişangâh / imleç ---
	var cp := cursor_pos.floor()
	var cc := ACC if hovered else Color(1, 1, 1, 0.7)
	if cursor_mode:
		_draw_node.draw_line(cp, cp + Vector2(0, 7), Color.BLACK)
		_draw_node.draw_line(cp, cp + Vector2(5, 5), Color.BLACK)
		_draw_node.draw_line(cp + Vector2(1, 1), cp + Vector2(1, 5), cc)
	else:
		_draw_node.draw_rect(Rect2(cp - Vector2(1, 1), Vector2(2, 2)), cc)
		if hovered:
			_draw_node.draw_arc(cp, 5.0, 0, TAU, 12, cc, 1.0)

	# --- mesaj ---
	if message != "":
		var mw := PixelFont.text_width(message, PixelFont.BIG) + 12
		var mrr := Rect2(Vector2((vs.x - mw) * 0.5, vs.y * 0.66), Vector2(mw, 15))
		_box(mrr)
		_t(mrr.position + Vector2(6, 5), message, Color(1.0, 0.9, 0.5), PixelFont.BIG)
	if fm.crashed:
		var s := "ÇARPMA — R: YENİDEN BAŞLA"
		var w := PixelFont.text_width(s, PixelFont.BIG) + 16
		_box(Rect2(Vector2((vs.x - w) * 0.5, vs.y * 0.4), Vector2(w, 18)))
		_t(Vector2((vs.x - w) * 0.5 + 8, vs.y * 0.4 + 6), s, Color(1, 0.4, 0.3), PixelFont.BIG)

	if show_help:
		_help(vs)


func _help(vs: Vector2) -> void:
	var rows := [
		"KONTROLLER",
		"FARE        BAŞ / BAKIŞ    C  BAKIŞI ORTALA",
		"SOL TIK / E ETKİLEŞİM      SAĞ TIK  TERS YÖN",
		"TEKER       DÜĞME / GAZ / YAKINLAŞ   V  ZOOM",
		"TAB         İMLEÇ MODU     ESC  FAREYİ BIRAK",
		"W / S       BURUN AŞAĞI / YUKARI",
		"A / D       SOLA / SAĞA YATIŞ",
		"Z / X       DÜMEN (YAW)",
		"SHIFT/CTRL  GAZ ARTIR / AZALT   9/0  AB / RÖLANTİ",
		"G TAKIM  F FLAP  B HAVA FRENİ  SPACE FREN",
		"P PARK FRENİ  L İNİŞ IŞIĞI  N NAV IŞIK",
		"H HUD  M MASTER ARM  K KANOPİ  1-5 SAĞ MFD",
		"T GÜN SAATİ  R PİSTE DÖN  F2 HAVADA BAŞLA",
	]
	var w := 300.0
	var h := 10.0 + rows.size() * 11.0
	var r := Rect2((vs - Vector2(w, h)) * 0.5, Vector2(w, h))
	_draw_node.draw_rect(r, Color(0.02, 0.03, 0.04, 0.88))
	_draw_node.draw_rect(r, FRAME, false, 1.0)
	for i in rows.size():
		_t(r.position + Vector2(8, 6 + i * 11), rows[i], ACC if i == 0 else TXT, PixelFont.BIG)


static func _thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
