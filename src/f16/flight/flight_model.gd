class_name FlightModel
extends RefCounted
## F-16C için yarı-gerçekçi, fly-by-wire (oran komutlu) uçuş modeli.
## Sahne ağacından bağımsızdır: tüm değerler `cfg` sözlüğünden (assets/data/f16_config.json
## "flight" bölümü) gelir, zemin yüksekliği çağıran tarafından verilir. Bu sayede
## tests/unit/flight/ altında başsız (headless) test edilebilir.
##
## Eksenler (Godot): -Z ileri (burun), +Y yukarı, +X sağ kanat.
## `rates` = (pitch, yaw, roll) pilot anlamında rad/s: pitch+ burun yukarı,
## yaw+ burun sağa, roll+ sağ kanat aşağı.

const G := 9.80665

var cfg: Dictionary

# --- durum ---
var position := Vector3.ZERO
var velocity := Vector3.ZERO
var basis := Basis.IDENTITY
var rates := Vector3.ZERO

var throttle := 0.0        ## gaz kolu komutu 0..1 (0.8 = MIL, 1.0 = tam AB)
var engine := 0.0          ## gerçek motor çıkışı 0..1 (spool gecikmeli)
var engine_running := true
var fuel_kg := 0.0
var fuel_cutoff := false   ## FUEL MASTER kapalı => motor söner

var gear_down := true      ## komut
var gear_pos := 1.0        ## 0 yukarı .. 1 aşağı-kilitli
var flaps_down := false
var flaps_pos := 0.0
var airbrake_open := false
var airbrake_pos := 0.0
var wheel_brake := 0.0     ## 0..1
var parking_brake := false

# --- türetilmiş (okuma) ---
var on_ground := false
var crashed := false
var crash_reason := ""
var alpha := 0.0           ## hücum açısı (rad)
var beta := 0.0            ## yanal kayma (rad)
var g_load := 1.0          ## normal yük faktörü
var airspeed := 0.0        ## gerçek hava hızı m/s
var mach := 0.0
var vertical_speed := 0.0  ## m/s
var thrust_n := 0.0
var stall_warning := false
var touchdown_sink := 0.0  ## son temas çöküş hızı (m/s)


func _init(config: Dictionary) -> void:
	cfg = config
	fuel_kg = cfg.fuel_internal_kg


## Toplam kütle (kg).
func mass() -> float:
	return float(cfg.mass_empty_kg) + fuel_kg


## Hava yoğunluğu (kg/m³), üstel atmosfer.
func air_density(alt_m: float) -> float:
	return float(cfg.sea_level_rho) * exp(-maxf(alt_m, 0.0) / float(cfg.rho_scale_height_m))


## Ses hızı (m/s), irtifaya göre basit doğrusal model (11 km'ye kadar).
func speed_of_sound(alt_m: float) -> float:
	var t := 288.15 - 0.0065 * clampf(alt_m, 0.0, 11000.0)
	return sqrt(1.4 * 287.05 * t)


## Gaz kolu konumundan (0..1) itki (N). MIL altı üstel, MIL üstü AB doğrusal.
func thrust_for(level: float, alt_m: float) -> float:
	var mil_t := float(cfg.throttle_mil)
	var idle := float(cfg.thrust_idle_frac)
	var t: float
	if level <= mil_t:
		var x := level / mil_t
		t = float(cfg.thrust_mil_n) * (idle + (1.0 - idle) * pow(x, 1.6))
	else:
		var x := (level - mil_t) / (1.0 - mil_t)
		t = lerpf(float(cfg.thrust_mil_n) * 1.08, float(cfg.thrust_ab_n), x)
	var rho_ratio := air_density(alt_m) / float(cfg.sea_level_rho)
	return t * pow(rho_ratio, 0.7)


## Kaldırma katsayısı; stall sonrası düşer.
func lift_coef(a: float, flaps: float) -> float:
	var a_st := float(cfg.alpha_stall_rad)
	var cl_max := float(cfg.cl0) + float(cfg.cl_alpha_per_rad) * a_st
	var cl: float
	if absf(a) <= a_st:
		cl = float(cfg.cl0) + float(cfg.cl_alpha_per_rad) * a
	else:
		var over := absf(a) - a_st
		cl = signf(a) * maxf(cl_max * (1.0 - over * 1.6), 0.35)
	return cl + float(cfg.cl_flaps) * flaps


## Sürükleme katsayısı (parazit + indüklenmiş + dalga + konfigürasyon).
func drag_coef(cl: float, m: float) -> float:
	var cd := float(cfg.cd0) + float(cfg.cd_induced_k) * cl * cl
	cd += float(cfg.cd_wave_max) * smoothstep(0.85, 1.05, m)
	cd += float(cfg.cd_gear) * gear_pos + float(cfg.cd_flaps) * flaps_pos + float(cfg.cd_airbrake) * airbrake_pos
	return cd


## Uçağı pistte, motor rölantide, verilen konum ve başta yerleştirir.
func reset_on_ground(pos: Vector3, heading_rad: float, ground_h: float) -> void:
	basis = Basis(Vector3.UP, heading_rad)
	position = Vector3(pos.x, ground_h + float(cfg.gear_height_m), pos.z)
	velocity = Vector3.ZERO
	rates = Vector3.ZERO
	throttle = 0.0
	engine = 0.0
	engine_running = true
	fuel_kg = cfg.fuel_internal_kg
	fuel_cutoff = false
	gear_down = true
	gear_pos = 1.0
	flaps_down = false
	flaps_pos = 0.0
	airbrake_open = false
	airbrake_pos = 0.0
	parking_brake = false
	on_ground = true
	crashed = false
	crash_reason = ""


## Uçağı havada, düz uçuşta başlatır.
func reset_airborne(pos: Vector3, heading_rad: float, speed: float) -> void:
	basis = Basis(Vector3.UP, heading_rad)
	position = pos
	velocity = -basis.z * speed
	rates = Vector3.ZERO
	throttle = 0.72
	engine = 0.72
	engine_running = true
	fuel_kg = cfg.fuel_internal_kg
	fuel_cutoff = false
	gear_down = false
	gear_pos = 0.0
	flaps_down = false
	flaps_pos = 0.0
	airbrake_open = false
	airbrake_pos = 0.0
	parking_brake = false
	on_ground = false
	crashed = false
	crash_reason = ""


## Bir zaman adımı ilerletir.
## `inp`: {pitch, roll, yaw: -1..1, brake: 0..1}.
## `ground_h`: uçağın altındaki zemin yüksekliği (m). `on_runway`: pist yüzeyi mi.
func step(dt: float, inp: Dictionary, ground_h: float, on_runway: bool) -> void:
	if crashed:
		velocity = Vector3.ZERO
		rates = Vector3.ZERO
		engine = move_toward(engine, 0.0, dt * 0.3)
		return
	_step_systems(dt)

	var alt := position.y
	var rho := air_density(alt)
	var m := mass()
	var fwd := -basis.z
	var up := basis.y
	var right := basis.x

	airspeed = velocity.length()
	mach = airspeed / speed_of_sound(alt)
	var vb := basis.inverse() * velocity
	var u := maxf(-vb.z, 0.5)
	alpha = atan2(-vb.y, u) if airspeed > 1.0 else 0.0
	beta = atan2(vb.x, u) if airspeed > 1.0 else 0.0
	var q := 0.5 * rho * airspeed * airspeed
	var s := float(cfg.wing_area_m2)

	var cl := lift_coef(alpha, flaps_pos)
	var cd := drag_coef(cl, mach)
	var force := Vector3.ZERO
	if airspeed > 0.5:
		var vdir := velocity / airspeed
		var lift_dir := (up - vdir * vdir.dot(up))
		if lift_dir.length_squared() > 1e-6:
			force += lift_dir.normalized() * q * s * cl
		force += -vdir * q * s * cd
		force += -right * q * s * float(cfg.side_force_coef) * beta * 0.25
	thrust_n = thrust_for(engine, alt) if engine_running else 0.0
	force += fwd * thrust_n
	force += Vector3.DOWN * m * G

	# normal yük (gövde Y ekseni boyunca aerodinamik kuvvet / ağırlık)
	var aero_up := (force - fwd * thrust_n + Vector3.UP * m * G).dot(up)
	g_load = aero_up / (m * G)
	stall_warning = alpha > float(cfg.alpha_limit_rad) * 0.85 and not on_ground

	_step_rates(dt, inp, q)

	# yönelimi gövde açısal hızlarıyla döndür
	var w := Vector3(rates.x, -rates.y, -rates.z)
	var wl := w.length()
	if wl > 1e-7:
		basis = (basis * Basis(w / wl, wl * dt)).orthonormalized()

	# öteleme
	velocity += force / m * dt
	position += velocity * dt
	vertical_speed = velocity.y

	_ground_contact(dt, inp, ground_h, on_runway)


func _step_systems(dt: float) -> void:
	var cmd := throttle
	if fuel_cutoff or fuel_kg <= 0.0:
		cmd = 0.0
		if engine < 0.02:
			engine_running = false
	elif not engine_running and throttle > 0.0:
		engine_running = true
	var rate := float(cfg.spool_rate_per_s)
	if cmd > float(cfg.throttle_mil):
		rate *= 1.6  # AB yakılması hızlı
	engine = move_toward(engine, cmd, rate * dt)
	if engine_running:
		var burn: float
		if engine <= float(cfg.throttle_mil):
			burn = lerpf(0.12, float(cfg.fuel_burn_mil_kg_s), engine / float(cfg.throttle_mil))
		else:
			burn = lerpf(float(cfg.fuel_burn_mil_kg_s), float(cfg.fuel_burn_ab_kg_s), (engine - float(cfg.throttle_mil)) / (1.0 - float(cfg.throttle_mil)))
		fuel_kg = maxf(fuel_kg - burn * dt, 0.0)
	gear_pos = move_toward(gear_pos, 1.0 if gear_down else 0.0, dt / float(cfg.gear_transit_s))
	flaps_pos = move_toward(flaps_pos, 1.0 if flaps_down else 0.0, dt / float(cfg.flaps_transit_s))
	airbrake_pos = move_toward(airbrake_pos, 1.0 if airbrake_open else 0.0, dt / float(cfg.airbrake_transit_s))


func _step_rates(dt: float, inp: Dictionary, q: float) -> void:
	var auth := clampf(q / float(cfg.q_full_authority_pa), 0.04, 1.0)
	var p_in: float = clampf(inp.get("pitch", 0.0), -1.0, 1.0)
	var r_in: float = clampf(inp.get("roll", 0.0), -1.0, 1.0)
	var y_in: float = clampf(inp.get("yaw", 0.0), -1.0, 1.0)

	var max_p := float(cfg.max_pitch_rate_rad_s)
	var tp: float
	if on_ground:
		# yerde: oran komutu (kalkışta burnu kaldırmak için)
		tp = p_in * max_p * auth
	else:
		# havada: F-16 FLCS gibi G komutu. Nötr çubuk = mevcut uçuş yolunu koru.
		var pitch := asin(clampf(-basis.z.y, -1.0, 1.0))
		var bank := absf(atan2(-basis.x.y, basis.y.y))
		# orta yatışlarda irtifayı koruyacak kadar otomatik çek (oyuncu dostu)
		var hold := 1.0 / maxf(cos(minf(bank, deg_to_rad(65.0))), 0.42) if bank < deg_to_rad(80.0) else 1.0
		var g_cmd := cos(pitch) * hold
		if p_in >= 0.0:
			g_cmd = lerpf(g_cmd, float(cfg.g_limit_pos), p_in)
		else:
			g_cmd = lerpf(g_cmd, float(cfg.g_limit_neg), -p_in)
		tp = clampf((g_cmd - g_load) * float(cfg.g_command_gain), -max_p, max_p)
		# düşük dinamik basınçta kumanda etkinliği azalır
		tp = lerpf(p_in * max_p * auth, tp, auth)
	var tr := r_in * float(cfg.max_roll_rate_rad_s) * auth
	var ty := y_in * float(cfg.max_yaw_rate_rad_s) * auth

	# FLCS sınırlayıcıları: AoA ve G
	var a_lim := float(cfg.alpha_limit_rad)
	if alpha > a_lim * 0.9 and tp > 0.0:
		tp *= clampf((a_lim - alpha) / (a_lim * 0.1), 0.0, 1.0)
	if alpha > a_lim:
		tp = minf(tp, -(alpha - a_lim) * 2.0)
	if g_load > float(cfg.g_limit_pos) - 0.6 and tp > 0.0:
		tp *= clampf((float(cfg.g_limit_pos) - g_load) / 0.6, 0.0, 1.0)
	if g_load < float(cfg.g_limit_neg) + 0.4 and tp < 0.0:
		tp *= clampf((g_load - float(cfg.g_limit_neg)) / 0.4, 0.0, 1.0)

	# düşük hızda burun hız vektörüne doğru düşer (stall)
	var weak := 1.0 - auth
	tp += -alpha * 1.4 * weak * (0.0 if on_ground else 1.0)
	# koordineli dönüş: kaymayı yok et
	if not on_ground:
		ty += beta * 2.0 * auth
	var target := Vector3(tp, ty, tr)
	if on_ground:
		target.z = 0.0
		var spd := airspeed
		var steer := clampf(y_in + r_in * 0.6, -1.0, 1.0)
		target.y = steer * float(cfg.steer_rate_rad_s) * clampf(1.0 - spd / 90.0, 0.15, 1.0) * clampf(spd / 3.0, 0.0, 1.0)
	var k := clampf(dt / float(cfg.rate_response_s), 0.0, 1.0)
	rates = rates.lerp(target, k)


func _ground_contact(dt: float, inp: Dictionary, ground_h: float, on_runway: bool) -> void:
	var gear_h := float(cfg.gear_height_m) * (0.55 + 0.45 * gear_pos)
	var bottom := position.y - gear_h
	if bottom > ground_h + 0.02:
		on_ground = false
		return
	# temas
	var fwd := -basis.z
	var pitch := asin(clampf(fwd.y, -1.0, 1.0))
	var bank := atan2(basis.x.y, basis.y.y)
	var sink := -velocity.y
	if not on_ground:
		touchdown_sink = sink
	if gear_pos < 0.98:
		_crash("İniş takımı açık değil — gövde üstü temas")
		return
	if not on_runway and airspeed > 35.0:
		_crash("Pist dışına temas")
		return
	if sink > float(cfg.crash_sink_rate_ms):
		_crash("Sert iniş (%.1f m/s çöküş)" % sink)
		return
	if absf(rad_to_deg(bank)) > float(cfg.crash_bank_deg):
		_crash("Kanat yere değdi")
		return
	if pitch < deg_to_rad(-4.0):
		_crash("Burun dikmesi önce temas etti")
		return
	on_ground = true
	position.y = ground_h + gear_h
	if velocity.y < 0.0:
		velocity.y = 0.0
	# yatışı ve negatif pitch'i düzelt
	var heading := atan2(-fwd.x, -fwd.z)
	var p := clampf(pitch, 0.0, deg_to_rad(float(cfg.tail_strike_pitch_deg)))
	if pitch > deg_to_rad(float(cfg.tail_strike_pitch_deg)):
		rates.x = minf(rates.x, 0.0)
	p = lerpf(pitch, p, clampf(dt * 10.0, 0.0, 1.0))
	if p < 0.002 and rates.x < 0.0:
		rates.x = 0.0
	basis = Basis.from_euler(Vector3(p, heading, 0.0), EULER_ORDER_YXZ)
	# tekerlek: yanal kayma yok, sürtünme + fren
	var hfwd := Vector3(-sin(heading), 0, -cos(heading))
	var vh := Vector3(velocity.x, 0, velocity.z)
	var along := vh.dot(hfwd)
	var brake: float = clampf(float(inp.get("brake", 0.0)) + (1.0 if parking_brake else 0.0), 0.0, 1.0)
	wheel_brake = brake
	var decel := (float(cfg.rolling_friction_g) + float(cfg.brake_decel_g) * brake) * G
	along = move_toward(along, 0.0, decel * dt) if absf(along) > 0.0 else 0.0
	velocity.x = hfwd.x * along
	velocity.z = hfwd.z * along


func _crash(reason: String) -> void:
	crashed = true
	crash_reason = reason
	velocity = Vector3.ZERO
	rates = Vector3.ZERO


## Pusula başı (derece, 0 = kuzey = -Z, saat yönünde).
func heading_deg() -> float:
	var f := -basis.z
	return fposmod(rad_to_deg(atan2(f.x, -f.z)), 360.0)


## Burun yunuslama açısı (derece).
func pitch_deg() -> float:
	return rad_to_deg(asin(clampf(-basis.z.y, -1.0, 1.0)))


## Yatış açısı (derece, sağ kanat aşağı +).
func bank_deg() -> float:
	return rad_to_deg(atan2(-basis.x.y, basis.y.y))
