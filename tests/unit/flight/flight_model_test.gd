extends RefCounted
## FlightModel birim testleri. Değerler assets/data/f16_config.json'dan okunur;
## dosya G/Ç yerine fixture olarak bir kez yüklenip modele enjekte edilir.

const DT := 1.0 / 120.0


func _cfg() -> Dictionary:
	var txt := FileAccess.get_file_as_string("res://assets/data/f16_config.json")
	return (JSON.parse_string(txt) as Dictionary).flight


func _check(cond: bool, msg: String) -> void:
	(get_meta("runner") as Object).call("check", cond, msg)


func _run(fm: FlightModel, seconds: float, inp: Dictionary, ground_h := 0.0, runway := true) -> void:
	var n := int(seconds / DT)
	for i in n:
		fm.step(DT, inp, ground_h, runway)
		if fm.crashed:
			return


func test_takeoff_full_ab_lifts_off_within_runway() -> void:
	var fm := FlightModel.new(_cfg())
	fm.reset_on_ground(Vector3.ZERO, 0.0, 0.0)
	fm.throttle = 1.0
	var t := 0.0
	var lifted := false
	while t < 60.0:
		var pitch_in := 0.6 if fm.airspeed > 75.0 else 0.0
		fm.step(DT, {"pitch": pitch_in}, 0.0, true)
		t += DT
		if fm.position.y > 30.0:
			lifted = true
			break
	_check(not fm.crashed, "kalkışta çarpmamalı: " + fm.crash_reason)
	_check(lifted, "60 sn içinde 30 m'ye çıkmalı (y=%.1f)" % fm.position.y)
	_check(-fm.position.z < 3000.0, "pist uzunluğu içinde kalkmalı (%.0f m)" % -fm.position.z)


func test_level_cruise_holds_altitude_with_neutral_stick() -> void:
	var fm := FlightModel.new(_cfg())
	fm.reset_airborne(Vector3(0, 3000, 0), 0.0, 220.0)
	fm.throttle = 0.75
	_run(fm, 20.0, {})
	_check(not fm.crashed, "düz uçuş çarpmamalı")
	_check(absf(fm.position.y - 3000.0) < 150.0, "irtifa ±150 m korunmalı (%.0f)" % fm.position.y)


func test_pull_up_climbs_and_altimeter_rises() -> void:
	var fm := FlightModel.new(_cfg())
	fm.reset_airborne(Vector3(0, 2000, 0), 0.0, 230.0)
	fm.throttle = 1.0
	_run(fm, 3.0, {"pitch": 0.5})
	_run(fm, 6.0, {})
	_check(fm.position.y > 2300.0, "çekişten sonra tırmanmalı (%.0f)" % fm.position.y)
	_check(fm.vertical_speed > 10.0, "dikey hız pozitif olmalı (%.1f)" % fm.vertical_speed)


func test_g_limiter_caps_load_factor() -> void:
	var fm := FlightModel.new(_cfg())
	fm.reset_airborne(Vector3(0, 3000, 0), 0.0, 280.0)
	fm.throttle = 1.0
	var max_g := 0.0
	for i in int(4.0 / DT):
		fm.step(DT, {"pitch": 1.0}, 0.0, false)
		max_g = maxf(max_g, fm.g_load)
	_check(max_g < 10.0, "G sınırı ~9 tutmalı (max %.1f)" % max_g)
	_check(max_g > 6.0, "tam çekişte yüksek G oluşmalı (max %.1f)" % max_g)


func test_roll_right_banks_right() -> void:
	var fm := FlightModel.new(_cfg())
	fm.reset_airborne(Vector3(0, 3000, 0), 0.0, 220.0)
	_run(fm, 0.3, {"roll": 1.0})
	_check(fm.bank_deg() > 20.0, "sağa yatış pozitif olmalı (%.1f)" % fm.bank_deg())


func test_banked_turn_changes_heading() -> void:
	var fm := FlightModel.new(_cfg())
	fm.reset_airborne(Vector3(0, 3000, 0), 0.0, 200.0)
	fm.throttle = 0.85
	_run(fm, 0.25, {"roll": 1.0})
	_run(fm, 8.0, {"pitch": 0.3})
	var h := fm.heading_deg()
	_check(h > 30.0 and h < 330.0, "dönüşte baş değişmeli (%.0f)" % h)


func test_gear_up_ground_contact_crashes() -> void:
	var fm := FlightModel.new(_cfg())
	fm.reset_airborne(Vector3(0, 3.0, 0), 0.0, 80.0)
	fm.gear_down = false
	fm.gear_pos = 0.0
	fm.velocity.y = -2.0
	_run(fm, 3.0, {})
	_check(fm.crashed, "takımsız temas çarpma olmalı")


func test_hard_landing_crashes_soft_landing_does_not() -> void:
	var cfg := _cfg()
	var hard := FlightModel.new(cfg)
	hard.reset_airborne(Vector3(0, 3.0, 0), 0.0, 75.0)
	hard.gear_down = true
	hard.gear_pos = 1.0
	hard.velocity.y = -8.0
	_run(hard, 1.0, {})
	_check(hard.crashed, "8 m/s çöküş sert iniş olmalı")
	var soft := FlightModel.new(cfg)
	soft.reset_airborne(Vector3(0, 2.2, 0), 0.0, 72.0)
	soft.gear_down = true
	soft.gear_pos = 1.0
	soft.throttle = 0.0
	soft.engine = 0.0
	soft.velocity.y = -1.5
	_run(soft, 1.0, {"brake": 1.0})
	_check(not soft.crashed, "1.5 m/s çöküş güvenli olmalı: " + soft.crash_reason)
	_check(soft.on_ground, "temastan sonra yerde olmalı")


func test_throttle_spools_engine_gradually() -> void:
	var fm := FlightModel.new(_cfg())
	fm.reset_on_ground(Vector3.ZERO, 0.0, 0.0)
	fm.parking_brake = true
	fm.throttle = 0.8
	_run(fm, 0.5, {})
	_check(fm.engine < 0.8 and fm.engine > 0.1, "motor anında değil kademeli hızlanmalı (%.2f)" % fm.engine)


func test_airbrake_increases_deceleration() -> void:
	var cfg := _cfg()
	var a := FlightModel.new(cfg)
	a.reset_airborne(Vector3(0, 3000, 0), 0.0, 200.0)
	a.throttle = 0.3
	var b := FlightModel.new(cfg)
	b.reset_airborne(Vector3(0, 3000, 0), 0.0, 200.0)
	b.throttle = 0.3
	b.airbrake_open = true
	_run(a, 5.0, {})
	_run(b, 5.0, {})
	_check(b.airspeed < a.airspeed - 3.0, "hava freni yavaşlatmalı (%.1f vs %.1f)" % [b.airspeed, a.airspeed])


func test_fuel_cutoff_stops_engine() -> void:
	var fm := FlightModel.new(_cfg())
	fm.reset_airborne(Vector3(0, 3000, 0), 0.0, 200.0)
	fm.fuel_cutoff = true
	_run(fm, 5.0, {})
	_check(fm.thrust_n < 1.0, "yakıt kesilince itki sıfırlanmalı (%.0f)" % fm.thrust_n)
