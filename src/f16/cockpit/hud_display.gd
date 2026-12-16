class_name HudDisplay
extends Node2D
## F-16 HUD sembolojisi. Birleştirici cama düşen doku içinde, göz noktasından bakışa göre
## konformal (dünyayla hizalı) çizilir: açı -> doku pikseli dönüşümü cam geometrisinden
## (Cockpit.HUD_*) tan() ile hesaplanır, böylece ufuk çizgisi gerçek ufukla çakışır.
## Öğeler: tabanca çarpısı, uçuş yolu işareti (FPM), FPM merkezli pitch merdiveni, hız ve
## irtifa kutuları + şeritler, alt baş şeridi, G/Mach/AOA, takım ve stall uyarıları.

var cp: Cockpit
var size := Vector2(104, 94)
var col := Color(1, 1, 1)


## Kokpit bağlantısı.
func setup(cockpit: Cockpit) -> void:
	cp = cockpit


## (azimut, yükselme) derece -> HUD doku pikseli. Göz (0,0,0), cam z = HUD_Z düzlemi.
func ang_to_px(az_deg: float, el_deg: float) -> Vector2:
	var d := -Cockpit.HUD_Z
	var x := tan(deg_to_rad(az_deg)) * d
	var y := tan(deg_to_rad(el_deg)) * d / cos(deg_to_rad(az_deg))
	var u := (x / Cockpit.HUD_W + 0.5) * size.x
	var v := (0.5 - (y - Cockpit.HUD_CY) / Cockpit.HUD_H) * size.y
	return Vector2(u, v)


func _line(a: Vector2, b: Vector2) -> void:
	draw_line(a.floor() + Vector2(0.5, 0.5), b.floor() + Vector2(0.5, 0.5), col, 1.0)


func _text(p: Vector2, s: String) -> void:
	PixelFont.draw_text(self, p, s, col)


func _text_r(p: Vector2, s: String) -> void:
	PixelFont.draw_text(self, p - Vector2(PixelFont.text_width(s), 0), s, col)


func _draw() -> void:
	if cp == null:
		return
	var ac := cp.ac
	if not ac.hud_on or not ac.avionics():
		return
	var fm := ac.fm
	var kts := fm.airspeed * 1.94384
	var alt_ft := fm.position.y * 3.28084
	var bore := ang_to_px(0.0, 0.0)
	var ppd := ang_to_px(0.0, -1.0).y - bore.y  # piksel/derece (dikey)

	# tabanca çarpısı (boresight)
	_line(bore + Vector2(-4, 0), bore + Vector2(-1, 0))
	_line(bore + Vector2(2, 0), bore + Vector2(5, 0))
	_line(bore + Vector2(0, -4), bore + Vector2(0, -1))

	# FPM: hız vektörünün gövde eksenlerindeki yönü
	var vb := fm.basis.inverse() * fm.velocity
	var fpm := bore
	if fm.airspeed > 15.0:
		var az := rad_to_deg(atan2(vb.x, -vb.z))
		var el := rad_to_deg(atan2(vb.y, -vb.z))
		fpm = ang_to_px(clampf(az, -6.0, 6.0), clampf(el, -9.0, 6.0))
	draw_arc(fpm, 3.0, 0, TAU, 10, col, 1.0)
	_line(fpm + Vector2(-8, 0), fpm + Vector2(-4, 0))
	_line(fpm + Vector2(4, 0), fpm + Vector2(8, 0))
	_line(fpm + Vector2(0, -4), fpm + Vector2(0, -7))

	# pitch merdiveni (FPM etrafında, yatışla döner)
	var bank := deg_to_rad(fm.bank_deg())
	var path_pitch := rad_to_deg(asin(clampf(fm.velocity.normalized().y, -1.0, 1.0))) if fm.airspeed > 15.0 else fm.pitch_deg()
	var up := Vector2(sin(bank), -cos(bank))   # ekranda "yukarı"
	var right := Vector2(cos(bank), sin(bank))
	var p0 := int(floor((path_pitch - 20.0) / 5.0)) * 5
	for p in range(p0, p0 + 45, 5):
		if p < -90 or p > 90:
			continue
		var off := (float(p) - path_pitch) * absf(ppd)
		if absf(off) > size.y * 0.42:
			continue
		var c := fpm + up * off
		if p == 0:
			# ufuk çizgisi: geniş, ortada boşluklu
			_line(c - right * 40.0, c - right * 10.0)
			_line(c + right * 10.0, c + right * 40.0)
			continue
		var half_gap := 9.0
		var len := 12.0
		var tick := 3.0 * (1.0 if p > 0 else -1.0)
		if p > 0:
			_line(c - right * (half_gap + len), c - right * half_gap)
			_line(c + right * half_gap, c + right * (half_gap + len))
		else:
			# negatif basamaklar kesikli
			for s in [-1.0, 1.0]:
				for seg in 3:
					var a: Vector2 = c + right * s * (half_gap + seg * 4.5)
					_line(a, a + right * s * 2.5)
		_line(c - right * (half_gap + len), c - right * (half_gap + len) + up * -tick)
		_line(c + right * (half_gap + len), c + right * (half_gap + len) + up * -tick)
		var lbl := str(absi(p))
		var lp := c + right * (half_gap + len + 3.0) - Vector2(0, 2)
		if absf(bank) < 1.2:
			_text(lp.round(), lbl)

	# hız kutusu ve şeridi (sol)
	var sx := 18.0
	var sy := bore.y + 8.0
	for i in range(-4, 5):
		var v: float = floor(kts / 10.0) * 10.0 + i * 10.0
		var y: float = sy - (v - kts) * 1.2
		if y < 20.0 or y > size.y - 30.0:
			continue
		var big := int(v) % 50 == 0
		_line(Vector2(sx + 9, y), Vector2(sx + (5 if big else 7), y))
	draw_rect(Rect2(sx - 16, sy - 4, 22, 9), col, false, 1.0)
	_text_r(Vector2(sx + 4, sy - 2), "%d" % int(round(kts)))
	_text(Vector2(sx - 15, sy + 9), "M%.2f" % fm.mach)
	# G ve maksimum G (sol üst)
	_text(Vector2(8, 22), "%.1f" % fm.g_load)
	_text(Vector2(8, 30), "AOA%d" % int(round(rad_to_deg(fm.alpha))))

	# irtifa kutusu ve şeridi (sağ)
	var ax := size.x - 18.0
	for i in range(-4, 5):
		var v: float = floor(alt_ft / 100.0) * 100.0 + i * 100.0
		var y: float = sy - (v - alt_ft) * 0.12
		if y < 20.0 or y > size.y - 30.0:
			continue
		var big := int(v) % 500 == 0
		_line(Vector2(ax - 9, y), Vector2(ax - (5 if big else 7), y))
	draw_rect(Rect2(ax - 6, sy - 4, 26, 9), col, false, 1.0)
	_text(Vector2(ax - 4, sy - 2), "%d" % int(round(alt_ft / 10.0) * 10))
	var agl := (fm.position.y - cp.ac.world.height_at(fm.position.x, fm.position.z)) * 3.28084
	if agl < 5000.0:
		_text(Vector2(ax - 4, sy + 9), "R%d" % int(maxf(agl - 5.0, 0.0)))
	# dikey hız
	_text_r(Vector2(size.x - 4, 22), "%d" % int(round(fm.vertical_speed * 196.85 / 10.0) * 10))

	# baş şeridi (alt)
	var hdg := fm.heading_deg()
	var hy := size.y - 22.0
	for i in range(-3, 4):
		var h: float = floor(hdg / 10.0) * 10.0 + i * 10.0
		var x: float = size.x * 0.5 + (h - hdg) * 3.0
		if x < 30.0 or x > size.x - 30.0:
			continue
		_line(Vector2(x, hy), Vector2(x, hy - 3))
		var hl := "%02d" % int(fposmod(h, 360.0) / 10.0)
		PixelFont.draw_text_centered(self, Vector2(x, hy + 5), hl, col)
	_line(Vector2(size.x * 0.5, hy - 5), Vector2(size.x * 0.5, hy - 8))
	PixelFont.draw_text_centered(self, Vector2(size.x * 0.5, hy - 14), "%03d" % int(round(hdg)) if false else "", col)

	# mod / uyarılar
	var mode := "NAV"
	if ac.master_arm == 2:
		mode = "ARM"
	elif ac.master_arm == 1:
		mode = "SIM"
	_text(Vector2(8, size.y - 12), mode)
	if fm.gear_pos > 0.5:
		_text_r(Vector2(size.x - 6, size.y - 12), "GEAR")
	if fm.airbrake_pos > 0.1:
		_text_r(Vector2(size.x - 6, size.y - 6), "SPDBRK")
	if fm.stall_warning and fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.3:
		PixelFont.draw_text_centered(self, Vector2(size.x * 0.5, 14), "AOA LIMIT", col)
	var gear_warn := not fm.gear_down and agl < 1000.0 and kts < 190.0 and fm.vertical_speed < 0.0
	if gear_warn and fmod(Time.get_ticks_msec() / 1000.0, 0.6) < 0.35:
		PixelFont.draw_text_centered(self, Vector2(size.x * 0.5, 8), "GEAR!", col)
	# yönlendirme noktası bilgisi (sağ alt)
	var stp := Vector2(0, World.RUNWAY_HALF_LEN)
	var dist_nm := Vector2(fm.position.x, fm.position.z).distance_to(stp) / 1852.0
	_text_r(Vector2(size.x - 6, size.y - 30), "%03d>%02d" % [int(dist_nm * 10.0), ac.steerpoint])
