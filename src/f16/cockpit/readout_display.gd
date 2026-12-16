class_name ReadoutDisplay
extends Node2D
## Göstergelerdeki küçük sayısal pencereler (altimetre sayacı, yakıt toplamı, UHF frekans)
## tek bir 64x48 dokuda satır satır çizilir; her pencere bu dokunun bir şeridini örnekler.

var cp: Cockpit


## Kokpit bağlantısı.
func setup(cockpit: Cockpit) -> void:
	cp = cockpit


func _draw() -> void:
	draw_rect(Rect2(0, 0, 64, 48), Color(0.02, 0.02, 0.02))
	if cp == null:
		return
	var fm := cp.ac.fm
	var white := Color(0.92, 0.92, 0.88)
	var alt := int(round(fm.position.y * 3.28084 / 10.0) * 10)
	PixelFont.draw_text(self, Vector2(4, 1), "%05d" % clampi(alt, 0, 99999), white, PixelFont.BIG)
	PixelFont.draw_text(self, Vector2(4, 13), "%05d" % int(fm.fuel_kg * 2.20462), white, PixelFont.BIG)
	if cp.ac.main_power > 0:
		PixelFont.draw_text(self, Vector2(2, 25), "305.00", Color(1.0, 0.55, 0.2), PixelFont.BIG)
