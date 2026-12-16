class_name MfdDisplay
extends Node2D
## Çok fonksiyonlu ekran (MFD). Sayfalar: FCR (B-scope radar), TGP (hedefleme podu kamera
## görüntüsü, yeşil-tek renkli), HSD (yatay durum haritası), SMS (mühimmat), FCS (uçuş
## kumanda yüzeyleri). OSB etiketleri kenarlarda; aktif sayfa ters video ile gösterilir.

var cp: Cockpit
var left := true
var size := Vector2(96, 96)
var tgp_texture: Texture2D
var img: TextureRect
var fg: Node2D
var green := Color(0.35, 1.0, 0.4)
var dim := Color(0.15, 0.55, 0.2)
var _sweep := 0.0
var _sweep_dir := 1.0


## Kokpit bağlantısı; `is_left` sol MFD mi.
func setup(cockpit: Cockpit, is_left: bool) -> void:
	cp = cockpit
	left = is_left
	img = TextureRect.new()
	img.position = Vector2(6, 9)
	img.size = Vector2(84, 76)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_SCALE
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\n// TGP: siyah-sıcak yeşil tek renk, 3 bit\nvoid fragment(){ vec3 c = texture(TEXTURE, UV).rgb; float l = dot(c, vec3(0.3,0.59,0.11)); l = clamp(pow(l,0.5)*1.5,0.0,1.0); l = floor(l*8.0)/8.0; COLOR = vec4(vec3(0.25,1.0,0.35)*l*1.1, 1.0);}"
	mat.shader = sh
	img.material = mat
	img.visible = false
	add_child(img)
	fg = Node2D.new()
	add_child(fg)
	fg.draw.connect(_draw_fg)


func _page() -> String:
	return cp.ac.mfd_page_l if left else cp.ac.mfd_page_r


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.03, 0.015))


func _t(p: Vector2, s: String, c := Color(0.35, 1.0, 0.4)) -> void:
	PixelFont.draw_text(self.fg, p, s, c)


func _tc(p: Vector2, s: String, c := Color(0.35, 1.0, 0.4)) -> void:
	PixelFont.draw_text_centered(fg, p, s, c)


func _draw_fg() -> void:
	if cp == null or not cp.ac.avionics():
		img.visible = false
		return
	var page := _page()
	img.visible = page == "TGP"
	if img.visible and img.texture != tgp_texture:
		img.texture = tgp_texture
	# OSB etiketleri (üst 1-5)
	var tops := ["FCR", "TGP", "HSD", "SMS", "FCS"]
	for i in 5:
		var x := 48.0 + (i - 2) * 17.0
		if tops[i] == page:
			fg.draw_rect(Rect2(x - 7, 1, 14, 7), green)
			_tc(Vector2(x, 4.5), tops[i], Color(0.0, 0.05, 0.0))
		else:
			_tc(Vector2(x, 4.5), tops[i])
	match page:
		"FCR":
			_fcr()
		"TGP":
			_tgp()
		"HSD":
			_hsd()
		"SMS":
			_sms()
		"FCS":
			_fcs()
	# alt OSB
	_tc(Vector2(48 - 34, 91), "SWAP")
	_tc(Vector2(48, 91), "DCLT")
	_tc(Vector2(48 + 34, 91), "MENU")


func _fcr() -> void:
	var ac := cp.ac
	if not ac.fcr_on:
		_tc(Vector2(48, 48), "FCR OFF", dim)
		return
	var r := Rect2(10, 12, 76, 72)
	# B-scope ızgarası
	for i in 5:
		var x := r.position.x + r.size.x * i / 4.0
		for y in range(int(r.position.y), int(r.end.y), 3):
			fg.draw_rect(Rect2(x, y, 1, 1), dim)
	for i in 1:
		pass
	for j in 4:
		var y := r.position.y + r.size.y * (j + 1) / 4.0
		for x in range(int(r.position.x), int(r.end.x), 3):
			fg.draw_rect(Rect2(x, y, 1, 1), dim)
	# tarama çubuğu (±60°)
	var dt := get_process_delta_time()
	_sweep += _sweep_dir * dt * 0.9
	if absf(_sweep) > 1.0:
		_sweep_dir *= -1.0
		_sweep = clampf(_sweep, -1.0, 1.0)
	var sx := r.position.x + (_sweep * 0.5 + 0.5) * r.size.x
	fg.draw_line(Vector2(sx, r.position.y), Vector2(sx, r.end.y), dim, 1.0)
	# hedefler: havaalanı çevresinde turlayan 3 temas
	var fm := ac.fm
	var t := Time.get_ticks_msec() / 1000.0
	var contacts := [
		Vector3(sin(t * 0.02) * 18000.0, 4500.0, -20000.0 + cos(t * 0.02) * 6000.0),
		Vector3(-12000.0 + t * 30.0 - floor(t * 30.0 / 24000.0) * 24000.0, 7000.0, -32000.0),
		Vector3(9000.0, 3000.0, -12000.0 + sin(t * 0.05) * 4000.0),
	]
	var range_m := 40.0 * 1852.0
	for c in contacts:
		var rel: Vector3 = fm.basis.inverse() * (c - fm.position)
		var d := Vector2(rel.x, rel.z).length()
		var az := rad_to_deg(atan2(rel.x, -rel.z))
		if absf(az) > 60.0 or d > range_m or -rel.z < 0.0:
			continue
		var px := r.position.x + (az / 120.0 + 0.5) * r.size.x
		var py := r.end.y - d / range_m * r.size.y
		fg.draw_rect(Rect2(px - 2, py - 1, 4, 3), green)
	# imleç
	var cx := r.position.x + r.size.x * 0.5
	fg.draw_line(Vector2(cx - 3, 50), Vector2(cx - 3, 56), green)
	fg.draw_line(Vector2(cx + 3, 50), Vector2(cx + 3, 56), green)
	_t(Vector2(2, 12), "40")
	_t(Vector2(2, 80), "A6")
	_t(Vector2(74, 12), "RWS")
	_t(Vector2(70, 80), "%d" % int(fm.position.y * 3.28084 / 1000.0))
	# ufuk çizgisi
	var bank := deg_to_rad(fm.bank_deg())
	var pc := Vector2(48, 48 + fm.pitch_deg() * 0.6)
	var dirv := Vector2(cos(bank), sin(bank)) * 14.0
	fg.draw_line(pc - dirv * 2.0, pc - dirv, green)
	fg.draw_line(pc + dirv, pc + dirv * 2.0, green)


func _tgp() -> void:
	var c := Vector2(48, 47)
	var g := Color(0.6, 1.0, 0.6)
	fg.draw_line(c + Vector2(-12, 0), c + Vector2(-3, 0), g)
	fg.draw_line(c + Vector2(3, 0), c + Vector2(12, 0), g)
	fg.draw_line(c + Vector2(0, -12), c + Vector2(0, -3), g)
	fg.draw_line(c + Vector2(0, 3), c + Vector2(0, 12), g)
	fg.draw_rect(Rect2(c - Vector2(6, 6), Vector2(12, 12)), g, false)
	_t(Vector2(2, 12), "A-G", g)
	_t(Vector2(2, 80), "WHOT", g)
	_t(Vector2(70, 12), "NARO", g)
	_t(Vector2(70, 80), "AREA", g)
	var fm := cp.ac.fm
	var d := Vector2(fm.position.x - 250.0, fm.position.z - 150.0).length() / 1852.0
	_t(Vector2(34, 80), "%04.1f" % d, g)


func _hsd() -> void:
	var fm := cp.ac.fm
	var c := Vector2(48, 66)
	var scale := 42.0 / 15000.0  # 15 km yarıçap
	for rr in [14.0, 28.0, 42.0]:
		fg.draw_arc(c, rr, PI * 1.05, PI * 1.95, 20, dim, 1.0)
	var hdg := deg_to_rad(fm.heading_deg())
	var to_scr := func(w: Vector2) -> Vector2:
		var d: Vector2 = w - Vector2(fm.position.x, fm.position.z)
		var rx := d.x * cos(hdg) + d.y * sin(hdg)
		var ry := -(-d.x * sin(hdg) + d.y * cos(hdg))
		return c + Vector2(rx, -ry) * scale
	# pist
	var a: Vector2 = to_scr.call(Vector2(0, World.RUNWAY_HALF_LEN))
	var b: Vector2 = to_scr.call(Vector2(0, -World.RUNWAY_HALF_LEN))
	fg.draw_line(a, b, green, 2.0)
	# yönlendirme noktaları
	var stps := [Vector2(0, World.RUNWAY_HALF_LEN), Vector2(6000, -9000), Vector2(14000, -18000), Vector2(-9000, -6000), Vector2(-4000, 6000)]
	var prev := Vector2.ZERO
	for i in stps.size():
		var p: Vector2 = to_scr.call(stps[i])
		if i > 0:
			fg.draw_line(prev, p, dim)
		fg.draw_arc(p, 2.0, 0, TAU, 6, green if i + 1 == cp.ac.steerpoint else dim)
		prev = p
	# kıyı çizgisi (batı)
	for z in range(-24000, 24000, 2000):
		var p: Vector2 = to_scr.call(Vector2(-5200.0, float(z)))
		fg.draw_rect(Rect2(p, Vector2(1, 1)), Color(0.2, 0.6, 1.0))
	# kendi uçağı
	fg.draw_line(c + Vector2(0, -4), c + Vector2(0, 4), green)
	fg.draw_line(c + Vector2(-4, 0), c + Vector2(4, 0), green)
	fg.draw_line(c + Vector2(-2, 3), c + Vector2(2, 3), green)
	_tc(Vector2(48, 13), "%03d" % int(round(fm.heading_deg())))
	_t(Vector2(2, 80), "DEP")
	_t(Vector2(2, 12), "15")


func _sms() -> void:
	var lines := ["INV", "", "1 AIM-9X", "2 AIM-120C", "3 370 GAL", "5 CL", "7 370 GAL", "8 AIM-120C", "9 AIM-9X", "", "GUN 510 PGU28"]
	for i in lines.size():
		_t(Vector2(8, 13 + i * 6), lines[i])
	var arm: String = ["OFF", "SIM", "ARM"][cp.ac.master_arm]
	_t(Vector2(70, 13), arm, Color(1, 1, 0.4) if cp.ac.master_arm == 2 else green)


func _fcs() -> void:
	var fm := cp.ac.fm
	_tc(Vector2(48, 13), "FLCS")
	var bar := func(x: float, label: String, v: float) -> void:
		fg.draw_rect(Rect2(x - 3, 22, 6, 50), dim, false)
		var h := clampf(v, -1.0, 1.0) * 24.0
		fg.draw_rect(Rect2(x - 2, 47 - maxf(h, 0.0), 4, absf(h) + 1.0), green)
		_tc(Vector2(x, 77), label)
	bar.call(14, "LEF", fm.flaps_pos)
	bar.call(30, "FLP", fm.flaps_pos * 0.8 + cp.stick_input.x * 0.4)
	bar.call(46, "HT", -cp.stick_input.y * 0.7)
	bar.call(62, "RUD", 0.0)
	bar.call(78, "SPD", fm.airbrake_pos)
	_t(Vector2(2, 84), "G %.1f" % fm.g_load)
