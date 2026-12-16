class_name Aircraft
extends Node3D
## F-16C uçağı: uçuş modelini (FlightModel) dünyaya bağlar, uçak sistemlerinin durumunu
## (elektrik, ışıklar, kanopi, ekran sayfaları) tutar ve kokpitten görünen dış gövdeyi
## (burun, LERX, kanatlar, flaplar, hava freni, kuyruk, AB alevi) üretip canlandırır.
##
## Orijin = ağırlık merkezi. Pilot göz noktası EYE'dadır (kokpit düğümü orada).

signal crashed(reason: String)

const EYE := Vector3(0.0, 1.05, -4.25)

var fm: FlightModel
var world: World

# --- sistemler (kokpit kumandaları bunları değiştirir) ---
var main_power := 2          ## 0 OFF, 1 BATT, 2 MAIN
var hud_on := true
var master_arm := 0          ## 0 OFF, 1 SIM, 2 ARM
var landing_light := 0       ## 0 OFF, 1 TAXI, 2 LANDING
var nav_lights := 1          ## 0 OFF, 1 STEADY, 2 FLASH
var anticoll := true
var canopy_closed := true
var canopy_pos := 0.0        ## 0 kapalı .. 1 açık
var panel_light := 2         ## konsol arka aydınlatma kademesi 0..4
var inst_light := 2          ## gösterge paneli aydınlatma 0..4
var flood_light := 1         ## tavan/flood 0..4
var hud_brightness := 4      ## 0..5
var fcr_on := true
var mfd_page_l := "FCR"
var mfd_page_r := "TGP"
var ded_page := "CNI"
var master_caution := false
var jfs := 0
var eng_cont := 0
var steerpoint := 1

var _was_crashed := false
var _lef: Array[Node3D] = []
var _lef_axis: Array[Vector3] = []  ## hücum kenarı menteşe ekseni (ok açılı)
var _flaperons: Array[Node3D] = []
var _airbrake: Array[Node3D] = []
var _ab_flame: MeshInstance3D
var _ab_mat: StandardMaterial3D
var _nav_l: OmniLight3D
var _land_spot: SpotLight3D
var _strobe_mat: StandardMaterial3D
var _t := 0.0


func _init(flight_cfg: Dictionary, w: World) -> void:
	fm = FlightModel.new(flight_cfg)
	world = w


func _ready() -> void:
	_build_exterior()


## Avyonik güç var mı (MFD/DED/HUD çalışır)?
func avionics() -> bool:
	return main_power == 2 or (main_power == 1 and fm.engine_running)


## Pist başında, motor rölantide başlat.
func start_on_runway() -> void:
	var z := World.RUNWAY_HALF_LEN - 120.0
	fm.reset_on_ground(Vector3(0, 0, z), 0.0, world.height_at(0, z))
	canopy_closed = true
	_was_crashed = false
	_sync_transform()


## Havada başlat (irtifa, hız config'den).
func start_airborne(alt: float, speed: float) -> void:
	fm.reset_airborne(Vector3(0, alt, World.RUNWAY_HALF_LEN + 9000.0), 0.0, speed)
	_was_crashed = false
	_sync_transform()


## Bir fizik adımı. `inp` FlightModel.step girdisi.
func physics_step(dt: float, inp: Dictionary) -> void:
	var p := fm.position
	if canopy_pos > 0.05 and not fm.on_ground:
		canopy_closed = true
	fm.step(dt, inp, world.height_at(p.x, p.z), world.is_runway(p.x, p.z))
	# arazi çarpması (gövde, iniş takımı dışında)
	if not fm.crashed and not fm.on_ground and fm.position.y < world.height_at(fm.position.x, fm.position.z) + 0.6:
		fm.crashed = true
		fm.crash_reason = "Araziye çarpma"
	if fm.crashed and not _was_crashed:
		_was_crashed = true
		crashed.emit(fm.crash_reason)
	_sync_transform()


func _sync_transform() -> void:
	transform = Transform3D(fm.basis, fm.position)


func _process(delta: float) -> void:
	_t += delta
	var target := 0.0 if canopy_closed else 1.0
	if not fm.on_ground:
		target = 0.0
	canopy_pos = move_toward(canopy_pos, target, delta / 6.0)
	# hareketli yüzeyler
	var droop := deg_to_rad(25.0) * fm.flaps_pos + deg_to_rad(4.0) * clampf(fm.alpha * 4.0, 0.0, 1.0)
	for i in _lef.size():
		var ax := _lef_axis[i]
		_lef[i].basis = Basis(ax, -signf(ax.x) * droop)
	for n in _flaperons:
		n.rotation.x = deg_to_rad(20.0) * fm.flaps_pos
	for i in _airbrake.size():
		_airbrake[i].rotation.x = (1.0 if i % 2 == 0 else -1.0) * deg_to_rad(60.0) * fm.airbrake_pos
	var ab := clampf((fm.engine - float(fm.cfg.throttle_mil)) / (1.0 - float(fm.cfg.throttle_mil)), 0.0, 1.0)
	_ab_flame.visible = ab > 0.02 and fm.engine_running
	_ab_flame.scale = Vector3(1, 0.6 + ab * 0.8 + sin(_t * 40.0) * 0.05, 1)
	_ab_mat.emission_energy_multiplier = 2.0 + ab * 3.0
	_land_spot.visible = landing_light > 0 and avionics() and fm.gear_pos > 0.9
	_land_spot.spot_range = 900.0 if landing_light == 2 else 250.0
	_nav_l.visible = nav_lights > 0 and main_power > 0
	var strobe := anticoll and main_power > 0 and fmod(_t, 1.2) < 0.08
	_strobe_mat.emission_energy_multiplier = 8.0 if strobe else 0.0


# ------------------------------------------------------------------ dış model
func _build_exterior() -> void:
	var k := MeshKit.new()
	var top := Color(0.47, 0.51, 0.54)
	var light := Color(0.58, 0.62, 0.64)
	var dark := Color(0.33, 0.36, 0.38)
	var radome := Color(0.5, 0.52, 0.53)
	var e := EYE
	# burun/radom (ön gövde): göz önünde 4.7 m'de uç
	var nose := [
		[e.z - 4.75, e.y - 0.75, 0.02, 0.02],
		[e.z - 4.35, e.y - 0.73, 0.2, 0.2],
		[e.z - 3.7, e.y - 0.7, 0.4, 0.4],
		[e.z - 3.0, e.y - 0.68, 0.5, 0.52],
		[e.z - 2.35, e.y - 0.66, 0.56, 0.6],
	]
	k.loft(Transform3D.IDENTITY, nose, 14, radome)
	# radom ek yeri bandı ve pitot
	k.loft(Transform3D.IDENTITY, [[e.z - 2.37, e.y - 0.66, 0.57, 0.61], [e.z - 2.3, e.y - 0.66, 0.57, 0.61]], 14, dark)
	k.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, e.y - 0.75, e.z - 5.25)), 0.025, 1.0, 6, Color(0.7, 0.7, 0.72))
	# kokpit önü üst gövde (ön cam altı) — gövde üst yarısı
	var fore := [
		[e.z - 2.3, e.y - 0.66, 0.57, 0.61],
		[e.z - 1.6, e.y - 0.64, 0.62, 0.55],
		[e.z - 1.15, e.y - 0.63, 0.64, 0.48],
	]
	k.loft(Transform3D.IDENTITY, fore, 16, top)
	# kokpit bölgesi: yalnızca alt yarı (kanopi rayının altı), iç kabı dışarıdan sarar
	var tub := [
		[e.z - 1.15, e.y - 0.27, 0.64, 0.84],
		[e.z + 0.4, e.y - 0.27, 0.68, 0.9],
		[e.z + 1.4, e.y - 0.27, 0.7, 0.92],
	]
	k.loft(Transform3D.IDENTITY, tub, 16, top, PI, PI)
	# kokpit arkası orta/arka gövde
	var mid := [
		[e.z + 1.4, e.y - 0.75, 0.7, 0.55],
		[e.z + 2.6, e.y - 0.85, 0.8, 0.66],
		[e.z + 6.0, e.y - 0.9, 0.85, 0.7],
		[e.z + 10.0, e.y - 0.95, 0.75, 0.62],
		[e.z + 11.3, e.y - 0.95, 0.6, 0.55],
	]
	k.loft(Transform3D.IDENTITY, mid, 16, top)
	# sırt (kanopi arkası)
	var spine := [
		[e.z + 1.35, e.y - 0.25, 0.32, 0.16],
		[e.z + 3.0, e.y - 0.3, 0.42, 0.18],
		[e.z + 6.0, e.y - 0.42, 0.45, 0.12],
		[e.z + 9.5, e.y - 0.6, 0.3, 0.06],
	]
	k.loft(Transform3D.IDENTITY, spine, 10, top, PI, 0.0)
	# LERX (kanat kökü uzantısı) iki yanda
	for s in [-1.0, 1.0]:
		var lerx := PackedVector2Array([
			Vector2(0.62, e.z - 1.6), Vector2(0.9, e.z + 0.2), Vector2(1.55, e.z + 2.6),
			Vector2(0.82, e.z + 3.4), Vector2(0.68, e.z + 0.6)])
		for i in lerx.size():
			lerx[i].x *= s
		k.extrude(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, e.y - 0.82, 0)), lerx, 0.07, light)
	# kanatlar (40° ok açılı), uçta füze rayı ve AIM-9
	var wy := e.y - 1.0
	var root_le := e.z + 2.6
	var root_te := e.z + 7.2
	for s in [-1.0, 1.0]:
		var span := 4.7
		var tip_le := root_le + (span - 0.8) * tan(deg_to_rad(40.0))
		var tip_te := root_te - 0.25
		var wing := PackedVector2Array([
			Vector2(s * 0.8, root_le), Vector2(s * span, tip_le), Vector2(s * span, tip_te), Vector2(s * 0.8, root_te)])
		k.extrude(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, wy, 0)), wing, 0.12, top)
		# kanat üstü panel çizgileri
		for f in [0.3, 0.55, 0.8]:
			var x := lerpf(0.8, span, f)
			var le := lerpf(root_le, tip_le, f)
			var te := lerpf(root_te, tip_te, f)
			k.box(MeshKit.T(Vector3(s * x, wy + 0.062, (le + te) * 0.5)), Vector3(0.02, 0.005, (te - le) * 0.8), dark)
		# uç rayı + füze
		var mz := tip_le + 0.9
		k.box(MeshKit.T(Vector3(s * (span + 0.06), wy, mz)), Vector3(0.1, 0.16, 3.0), dark, 0.02)
		k.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * (span + 0.08), wy - 0.16, mz - 0.2)), 0.065, 2.9, 8, Color(0.82, 0.82, 0.8))
		k.cyl(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(s * (span + 0.08), wy - 0.16, mz - 1.72)), 0.065, 0.15, 8, Color(0.3, 0.3, 0.32), 0.0)
		for fa in 4:
			var fb := Basis(Vector3.FORWARD, PI * 0.25 + fa * PI * 0.5)
			k.box(Transform3D(fb, Vector3(s * (span + 0.08), wy - 0.16, mz + 1.0)) * MeshKit.T(Vector3(0, 0.12, 0)), Vector3(0.01, 0.16, 0.3), Color(0.8, 0.8, 0.78))
			k.box(Transform3D(fb, Vector3(s * (span + 0.08), wy - 0.16, mz - 1.2)) * MeshKit.T(Vector3(0, 0.09, 0)), Vector3(0.01, 0.1, 0.12), Color(0.8, 0.8, 0.78))
		# kanat altı pilon + 370 gal yakıt tankı
		var tx: float = s * 2.4
		k.box(MeshKit.T(Vector3(tx, wy - 0.25, root_le + 2.2)), Vector3(0.08, 0.4, 1.6), dark)
		k.lathe(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(tx, wy - 0.68, root_le + 2.1)),
			[Vector2(0.0, -2.6), Vector2(0.18, -2.2), Vector2(0.36, -1.4), Vector2(0.4, 0.2), Vector2(0.34, 1.4), Vector2(0.1, 2.2), Vector2(0.0, 2.35)], 10, light)
		# hareketli: hücum kenarı flapı (LEF)
		var lef := Node3D.new()
		lef.position = Vector3(s * 0.8, wy, root_le)
		lef.rotation.y = -s * deg_to_rad(40.0) * 0.0
		add_child(lef)
		var lk := MeshKit.new()
		var lpts := PackedVector2Array([
			Vector2(0, 0), Vector2(s * (span - 0.8), tip_le - root_le), Vector2(s * (span - 0.8), tip_le - root_le - 0.45), Vector2(0, -0.45)])
		lk.extrude(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), lpts, 0.1, light)
		_add_part(lef, lk)
		_lef.append(lef)
		_lef_axis.append(Vector3(s * (span - 0.8), 0.0, tip_le - root_le).normalized())
		# flaperon
		var flp := Node3D.new()
		flp.position = Vector3(s * 0.9, wy, root_te - 0.05)
		add_child(flp)
		var fk := MeshKit.new()
		fk.box(MeshKit.T(Vector3(s * 1.2, 0, 0.35)), Vector3(2.4, 0.08, 0.7), top.darkened(0.06))
		_add_part(flp, fk)
		_flaperons.append(flp)
		# yatay stabilizeler
		var stab := PackedVector2Array([
			Vector2(s * 0.75, e.z + 8.6), Vector2(s * 2.9, e.z + 10.4), Vector2(s * 2.9, e.z + 11.1), Vector2(s * 0.75, e.z + 11.2)])
		k.extrude(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, e.y - 1.1, 0)), stab, 0.08, top)
		# karın kanatçığı (ventral fin)
		k.extrude(Transform3D(Basis(Vector3.UP, PI * 0.5).rotated(Vector3.FORWARD, s * 0.35), Vector3(s * 0.5, e.y - 1.5, 0)),
			PackedVector2Array([Vector2(-(e.z + 8.0), 0), Vector2(-(e.z + 9.4), 0), Vector2(-(e.z + 9.2), -0.6), Vector2(-(e.z + 8.6), -0.6)]), 0.05, dark)
	# dikey kuyruk
	var tail := PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(3.5, 0.0), Vector2(3.6, 3.4), Vector2(2.6, 3.45), Vector2(1.3, 1.0)])
	var tail_xf := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(0, e.y - 0.55, e.z + 7.0))
	k.extrude(tail_xf, tail, 0.12, top)
	k.extrude(tail_xf * MeshKit.T(Vector3(0, 0, 0)), PackedVector2Array([Vector2(2.75, 3.2), Vector2(3.6, 3.2), Vector2(3.62, 3.4), Vector2(2.65, 3.45)]), 0.13, dark)
	# kuyruk tabanı paraşüt yuvası
	k.box(MeshKit.T(Vector3(0, e.y - 0.45, e.z + 11.0)), Vector3(0.5, 0.35, 1.0), top, 0.05)
	# egzoz lülesi
	k.lathe(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, e.y - 0.95, e.z + 11.9)),
		[Vector2(0.58, -0.7), Vector2(0.6, -0.2), Vector2(0.52, 0.5), Vector2(0.45, 0.55)], 14, Color(0.3, 0.28, 0.26),
		[Color(0.34, 0.31, 0.28), Color(0.42, 0.36, 0.3), Color(0.25, 0.22, 0.2)])
	# hava freni (kuyruk iki yanı, açılır petal)
	for s in [-1.0, 1.0]:
		for up in [1.0, -1.0]:
			var n := Node3D.new()
			n.position = Vector3(s * 0.62, e.y - 0.95 + up * 0.08, e.z + 10.6)
			add_child(n)
			var bk := MeshKit.new()
			bk.box(MeshKit.T(Vector3(0, up * 0.2, 0.75)), Vector3(0.05, 0.4, 1.5), top.darkened(0.05))
			_add_part(n, bk)
			_airbrake.append(n)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.55
	mat.metallic = 0.15
	var mi := MeshInstance3D.new()
	mi.name = "Exterior"
	mi.mesh = k.commit(mat)
	add_child(mi)

	# AB alevi
	_ab_mat = StandardMaterial3D.new()
	_ab_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ab_mat.albedo_color = Color(1.0, 0.55, 0.2)
	_ab_mat.emission_enabled = true
	_ab_mat.emission = Color(1.0, 0.5, 0.15)
	var fk2 := MeshKit.new()
	fk2.cyl(MeshKit.T(Vector3(0, 1.2, 0)), 0.42, 2.4, 10, Color(1, 0.6, 0.2), 0.05)
	_ab_flame = MeshInstance3D.new()
	_ab_flame.mesh = fk2.commit(_ab_mat)
	_ab_flame.rotation.x = PI * 0.5
	_ab_flame.position = Vector3(0, e.y - 0.95, e.z + 12.4)
	_ab_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ab_flame)
	# ışıklar
	_land_spot = SpotLight3D.new()
	_land_spot.position = Vector3(0, e.y - 2.2, e.z - 1.0)
	_land_spot.rotation.x = deg_to_rad(-4.0)
	_land_spot.spot_angle = 14.0
	_land_spot.light_energy = 6.0
	_land_spot.light_color = Color(1.0, 0.97, 0.88)
	add_child(_land_spot)
	_nav_l = OmniLight3D.new()
	_nav_l.position = Vector3(0, e.y + 2.9, e.z + 10.4)
	_nav_l.omni_range = 4.0
	_nav_l.light_color = Color(1, 1, 1)
	add_child(_nav_l)
	_strobe_mat = StandardMaterial3D.new()
	_strobe_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_strobe_mat.albedo_color = Color(1, 0.3, 0.25)
	_strobe_mat.emission_enabled = true
	_strobe_mat.emission = Color(1, 0.2, 0.15)
	var sk := MeshKit.new()
	sk.box(MeshKit.T(Vector3(0, e.y + 2.95, e.z + 10.5)), Vector3(0.12, 0.1, 0.2), Color.WHITE)
	var smi := MeshInstance3D.new()
	smi.mesh = sk.commit(_strobe_mat)
	add_child(smi)


func _add_part(parent: Node3D, k: MeshKit) -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.55
	mat.metallic = 0.15
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(mat)
	parent.add_child(mi)
