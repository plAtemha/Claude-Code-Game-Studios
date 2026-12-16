class_name DedDisplay
extends Node2D
## Veri giriş ekranı (DED): 5 satır x 24 karakter yeşil metin. Sayfa ICP tuşlarıyla seçilir
## (CNI, COM1, COM2, IFF, LIST, A-A, A-G, STPT, TIME ...).

var cp: Cockpit
var size := Vector2(100, 34)


## Kokpit bağlantısı.
func setup(cockpit: Cockpit) -> void:
	cp = cockpit


func _lines() -> Array:
	var ac := cp.ac
	var fm := ac.fm
	var h := ac.world.hours
	var clock := "%02d:%02d:%02d" % [int(h), int(fmod(h, 1.0) * 60.0), int(fmod(h * 3600.0, 60.0))]
	match ac.ded_page:
		"COM1":
			return ["UHF  ON      BOTH", "", " 305.00   PRE  4", "", "NB  TOD  MAN"]
		"COM2":
			return ["VHF  ON", "", " 121.50   PRE  1", "", "WB"]
		"IFF":
			return ["IFF  ON  MAN", "M1 12  M3 1234", "M2 4567  M4 A", "M C   POS", ""]
		"LIST":
			return ["LIST      1 DEST", "2 BNGO  3 VIP", "4 NAV  5 MAN 6 INS", "7 EWS  8 MODE 9 VRP", "0 MISC"]
		"A-A":
			return ["A-A  MODE", "", " AIM-120C  SLAVE", " AIM-9X    BORE", "GUN  EEGS"]
		"A-G":
			return ["A-G  MODE", "", " CCRP  PROF 1", " MK-82  RP 1", "AD 0.50 SEC"]
		"STPT":
			return ["STPT  %d  AUTO" % ac.steerpoint, "LAT N 40°58.2'", "LNG E 28°49.1'", "ELEV  %dFT" % int(World.AIRPORT_ELEV * 3.28), "TOS  " + clock]
		"TIME":
			return ["TIME", "SYSTEM  " + clock, "HACK    00:00:00", "DELTA TOS 00:00", "MM/DD/YY 12/16/26"]
		"T-ILS":
			return ["TCN  REC  ILS ON", "CHAN 76X  CMD STRG", "FRQ  110.30", "CRS  360°", ""]
		"ALOW":
			return ["ALOW", "CARA ALOW  300FT", "MSL FLOOR 10000FT", "TF ADV  400FT", ""]
		"CRUS":
			return ["CRUS  TOS", "FUEL %5d LBS" % int(fm.fuel_kg * 2.20462), "BNGO  2500", "WIND 270° 12KT", ""]
		_:
			var stp := "%2d" % ac.steerpoint
			return ["UHF 305.00  STPT %sA" % stp, "", "VHF 121.50  " + clock, "", "M3 1234 MAN  T 76X"]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.03, 0.0))
	if cp == null or not cp.ac.avionics():
		return
	var lines := _lines()
	var c := Color(0.45, 1.0, 0.35)
	for i in lines.size():
		PixelFont.draw_text(self, Vector2(2, 2 + i * 6), lines[i], c)
