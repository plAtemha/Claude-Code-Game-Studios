class_name World
extends Node3D
## Dış dünya: gün saatine bağlı gökyüzü + güneş, voksel bulutlar, kıyı, dağlar, deniz,
## havaalanı (pist, ışıklar, hangarlar, kule), ağaçlar ve köyler. Hepsi kokpitle aynı
## düz gölgeli, sınırlı paletli piksel estetiğinde prosedürel üretilir.
##
## Uçuş modeli için `height_at()` ve `is_runway()` sağlar.

const AIRPORT_ELEV := 12.0
const RUNWAY_HALF_LEN := 1500.0
const TERRAIN_HALF := 30000.0
const TERRAIN_CELLS := 220

var cfg: Dictionary
var hours := 19.5
var sun_dir := Vector3(0, 0.1, -1)
var sun_color := Color.WHITE
var sky_mat: ShaderMaterial
var water_mat: ShaderMaterial
var sun: DirectionalLight3D
var env: Environment
var light_mat: StandardMaterial3D  ## pist ışıkları: alacakaranlıkta parlar
var cloud_mm: MultiMesh
var _cloud_data: Array = []  # her küp için [yerel yükseklik oranı 0..1]

var _noise := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _coast := FastNoiseLite.new()
var _field := FastNoiseLite.new()


func _init(config: Dictionary) -> void:
	cfg = config
	_noise.seed = 1601
	_noise.frequency = 0.00018
	_noise.fractal_octaves = 5
	_ridge.seed = 52
	_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.frequency = 0.00016
	_ridge.fractal_octaves = 5
	_coast.seed = 7
	_coast.frequency = 0.00012
	_field.seed = 99
	_field.noise_type = FastNoiseLite.TYPE_CELLULAR
	_field.frequency = 0.004
	_field.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE


func _ready() -> void:
	_build_environment()
	_build_terrain()
	_build_water()
	_build_airport()
	_build_trees()
	_build_villages()
	_build_clouds()
	set_time(float(cfg.get("start_time_hours", 19.5)))


# ------------------------------------------------------------------ arazi
## Analitik arazi yüksekliği (m). Batı denize, doğu ve kuzey dağlara açılır.
func height_at(x: float, z: float) -> float:
	var base := _noise.get_noise_2d(x, z) * 140.0 + 70.0
	var dist := Vector2(x, z + 0.0).length()
	# kuzeydoğuda sıradağlar
	var m_w := smoothstep(3500.0, 12000.0, x * 0.8 - z * 0.6 + _coast.get_noise_2d(z, x) * 2500.0)
	var ridge := (_ridge.get_noise_2d(x, z) * 0.5 + 0.5)
	var h := base + pow(ridge, 2.2) * 2600.0 * m_w
	# batıda kıyı ve deniz
	var coast_x := -5200.0 + _coast.get_noise_2d(x * 0.3, z) * 2600.0
	var sea := smoothstep(coast_x + 900.0, coast_x - 600.0, x)
	h = lerpf(h, -70.0, sea)
	# dünyanın kenarları denize iner
	var edge := smoothstep(TERRAIN_HALF * 0.78, TERRAIN_HALF * 0.98, maxf(absf(x), absf(z)))
	h = lerpf(h, -80.0, edge)
	# havaalanı düzlüğü
	var ax := absf(x - 150.0)
	var az := absf(z)
	var flat := 1.0 - smoothstep(0.0, 900.0, maxf(ax - 450.0, 0.0) + maxf(az - RUNWAY_HALF_LEN - 500.0, 0.0))
	h = lerpf(h, AIRPORT_ELEV, flat)
	return h + dist * 0.0


## Konum pist/taksi/apron yüzeyi mi (tekerlekle teker koşusu yapılabilir alan)?
func is_runway(x: float, z: float) -> bool:
	var half_w := float(cfg.get("runway_width_m", 45.0)) * 0.5 + 6.0
	if absf(x) < half_w and absf(z) < RUNWAY_HALF_LEN + 60.0:
		return true
	if absf(x - 180.0) < 14.0 and absf(z) < RUNWAY_HALF_LEN:  # paralel taksi yolu
		return true
	if x > 0.0 and x < 190.0 and (absf(z - 1350.0) < 14.0 or absf(z + 1350.0) < 14.0 or absf(z) < 14.0):
		return true
	if x > 180.0 and x < 520.0 and absf(z - 200.0) < 160.0:  # apron
		return true
	return false


func _terrain_color(h: float, slope: float, x: float, z: float) -> Color:
	if h < -2.0:
		return Color(0.55, 0.5, 0.38)  # sığ deniz dibi (suyun altında)
	if h < 14.0 and not (absf(x - 150.0) < 1400.0 and absf(z) < 2600.0):
		return Color(0.72, 0.66, 0.46)  # kumsal
	if h > 1900.0 + _noise.get_noise_2d(x * 3.0, z * 3.0) * 250.0 and slope < 0.75:
		return Color(0.88, 0.9, 0.93)  # kar
	if slope > 0.62 or h > 1500.0:
		var r := 0.38 + _noise.get_noise_2d(x * 2.0, z * 2.0) * 0.06
		return Color(r, r * 0.92, r * 0.84)  # kaya
	if h > 650.0:
		return Color(0.2, 0.3, 0.17).lerp(Color(0.33, 0.35, 0.24), clampf((h - 650.0) / 850.0, 0.0, 1.0))
	# ova: tarla yamaları
	var f := _field.get_noise_2d(x, z)
	var palette := [
		Color(0.36, 0.48, 0.2), Color(0.44, 0.52, 0.24), Color(0.56, 0.54, 0.28),
		Color(0.3, 0.42, 0.18), Color(0.62, 0.56, 0.32), Color(0.26, 0.36, 0.16),
		Color(0.48, 0.44, 0.26),
	]
	var idx := clampi(int((f * 0.5 + 0.5) * palette.size()), 0, palette.size() - 1)
	return palette[idx]


func _build_terrain() -> void:
	var n := TERRAIN_CELLS
	var cell := TERRAIN_HALF * 2.0 / n
	var hs := PackedFloat32Array()
	hs.resize((n + 1) * (n + 1))
	for j in n + 1:
		for i in n + 1:
			var x := -TERRAIN_HALF + i * cell
			var z := -TERRAIN_HALF + j * cell
			hs[j * (n + 1) + i] = height_at(x, z)
	var kit := MeshKit.new()
	for j in n:
		for i in n:
			var x0 := -TERRAIN_HALF + i * cell
			var z0 := -TERRAIN_HALF + j * cell
			var p00 := Vector3(x0, hs[j * (n + 1) + i], z0)
			var p10 := Vector3(x0 + cell, hs[j * (n + 1) + i + 1], z0)
			var p01 := Vector3(x0, hs[(j + 1) * (n + 1) + i], z0 + cell)
			var p11 := Vector3(x0 + cell, hs[(j + 1) * (n + 1) + i + 1], z0 + cell)
			if p00.y < -40.0 and p10.y < -40.0 and p01.y < -40.0 and p11.y < -40.0:
				continue
			for t in [[p00, p10, p11], [p00, p11, p01]]:
				var a: Vector3 = t[0]
				var b: Vector3 = t[1]
				var c: Vector3 = t[2]
				var nn := (b - a).cross(c - a).normalized()
				if nn.y < 0.0:
					nn = -nn
				var cen := (a + b + c) / 3.0
				var col := _terrain_color(cen.y, 1.0 - nn.y, cen.x, cen.z)
				kit.tri(a, b, c, nn, col)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = kit.commit(mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_water() -> void:
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://assets/shaders/spatial_env_water.gdshader")
	var pm := PlaneMesh.new()
	pm.size = Vector2(400000, 400000)
	pm.subdivide_width = 0
	pm.subdivide_depth = 0
	var mi := MeshInstance3D.new()
	mi.name = "Sea"
	mi.mesh = pm
	mi.material_override = water_mat
	mi.position.y = 0.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ------------------------------------------------------------------ havaalanı
func _runway_texture() -> ImageTexture:
	var w := 40
	var h := 2048
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 36
	for y in h:
		for x in w:
			var v := 0.17 + rng.randf() * 0.035
			img.set_pixel(x, y, Color(v, v, v * 1.05))
	var m_per_px := RUNWAY_HALF_LEN * 2.0 / h
	var white := Color(0.86, 0.86, 0.82)
	# kenar çizgileri
	for y in h:
		img.set_pixel(1, y, white)
		img.set_pixel(w - 2, y, white)
	# orta çizgi kesikleri (30 m çizgi, 20 m boşluk)
	var y_m := 0.0
	while y_m < RUNWAY_HALF_LEN * 2.0:
		var y0 := int((y_m + 120.0) / m_per_px)
		var y1 := int((y_m + 150.0) / m_per_px)
		for y in range(y0, mini(y1, h - int(120.0 / m_per_px))):
			img.set_pixel(w / 2, y, white)
			img.set_pixel(w / 2 - 1, y, white)
		y_m += 50.0
	# eşik "piyano tuşları" ve sayılar iki uçta
	for end in [0, 1]:
		var base_y := 6 if end == 0 else h - 7
		var dir := 1 if end == 0 else -1
		for k in 8:
			var cx := 4 + k * 4 + (3 if k >= 4 else 0)
			for yy in 14:
				for xx in 2:
					img.set_pixel(clampi(cx + xx, 0, w - 1), base_y + dir * yy, white)
		# sayı
		var num := "18" if end == 0 else "36"
		var ny := base_y + dir * 22
		var tmp := Image.create(12, 9, false, Image.FORMAT_RGBA8)
		tmp.fill(Color(0, 0, 0, 0))
		PixelFont.blit_text(tmp, 0, 2, num, white, PixelFont.BIG)
		# büyük sayı: 2x ölçek, uçlara göre yön
		for yy in 9:
			for xx in 12:
				if tmp.get_pixel(xx, yy).a > 0.5:
					for sy in 3:
						for sx in 2:
							var px := w / 2 - 12 + xx * 2 + sx
							var py := ny + dir * (yy * 3 + sy) if end == 0 else ny + dir * ((8 - yy) * 3 + sy)
							if end == 0:
								px = w / 2 + 11 - xx * 2 - sx
							img.set_pixel(clampi(px, 0, w - 1), clampi(py, 0, h - 1), white)
		# temas bölgesi işaretleri ve hedef blokları
		for d in [150.0, 300.0, 450.0]:
			var yy0 := int(d / m_per_px)
			for yy in 6:
				for xx in [7, 8, 9, 30, 31, 32]:
					img.set_pixel(xx, base_y + dir * (yy0 + yy), white)
		var aim := int(300.0 / m_per_px)
		for yy in 14:
			for xx in [11, 12, 13, 26, 27, 28]:
				img.set_pixel(xx, base_y + dir * (aim + yy + 8), white)
		# lastik izleri
		for yy in range(int(200.0 / m_per_px), int(700.0 / m_per_px)):
			for xx in range(13, 27):
				if rng.randf() < 0.35:
					var c := img.get_pixel(xx, base_y + dir * yy)
					img.set_pixel(xx, base_y + dir * yy, c.darkened(0.35))
	var tex := ImageTexture.create_from_image(img)
	return tex


func _build_airport() -> void:
	var root := Node3D.new()
	root.name = "Airport"
	add_child(root)
	var rw := float(cfg.get("runway_width_m", 45.0))
	# pist
	var rk := MeshKit.new()
	rk.quad(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, AIRPORT_ELEV + 0.06, 0)), rw, RUNWAY_HALF_LEN * 2.0, Color.WHITE)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_texture = _runway_texture()
	rmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	rmat.roughness = 0.9
	var rmi := MeshInstance3D.new()
	rmi.mesh = rk.commit(rmat)
	rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rmi)

	var k := MeshKit.new()
	var asphalt := Color(0.24, 0.24, 0.25)
	var concrete := Color(0.5, 0.5, 0.48)
	var y0 := AIRPORT_ELEV + 0.04
	# kenar şeridi (shoulder)
	for s in [-1.0, 1.0]:
		k.box(MeshKit.T(Vector3(s * (rw * 0.5 + 4.0), y0 - 0.02, 0)), Vector3(8.0, 0.05, RUNWAY_HALF_LEN * 2.0 + 80.0), Color(0.3, 0.3, 0.28))
	# paralel taksi yolu + bağlantılar
	k.box(MeshKit.T(Vector3(180, y0, 0)), Vector3(23, 0.06, RUNWAY_HALF_LEN * 2.0), asphalt)
	for zc in [-1350.0, 0.0, 1350.0]:
		k.box(MeshKit.T(Vector3(95, y0, zc)), Vector3(170, 0.06, 23), asphalt)
	# taksi orta çizgisi (sarı)
	k.box(MeshKit.T(Vector3(180, y0 + 0.04, 0)), Vector3(0.6, 0.02, RUNWAY_HALF_LEN * 2.0), Color(0.85, 0.7, 0.15))
	# apron
	k.box(MeshKit.T(Vector3(350, y0, 200)), Vector3(340, 0.06, 320), concrete)
	for i in 9:
		k.box(MeshKit.T(Vector3(190 + i * 40, y0 + 0.04, 200)), Vector3(0.5, 0.02, 320), Color(0.62, 0.62, 0.58))
	# hangarlar (yarım silindir çatılı)
	for i in 4:
		var hx := 470.0
		var hz := 70.0 + i * 85.0
		k.box(MeshKit.T(Vector3(hx, AIRPORT_ELEV + 6.0, hz)), Vector3(50, 12, 64), Color(0.42, 0.44, 0.4), 0.4)
		k.cyl(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(hx, AIRPORT_ELEV + 12.0, hz)), 25.0, 64.0, 10, Color(0.36, 0.4, 0.36))
		k.box(MeshKit.T(Vector3(hx - 25.2, AIRPORT_ELEV + 5.0, hz)), Vector3(0.4, 10, 52), Color(0.26, 0.27, 0.27))
		for d in 6:
			k.box(MeshKit.T(Vector3(hx - 25.5, AIRPORT_ELEV + 5.0, hz - 22.5 + d * 9.0)), Vector3(0.3, 9.6, 0.4), Color(0.2, 0.2, 0.2))
	# HAS sığınakları (sertleştirilmiş)
	for i in 5:
		var sz := -600.0 - i * 160.0
		k.cyl(Transform3D(Basis(Vector3.FORWARD, PI * 0.5).rotated(Vector3.UP, PI * 0.5), Vector3(300, AIRPORT_ELEV, sz)), 13.0, 34.0, 8, Color(0.46, 0.45, 0.4))
		k.box(MeshKit.T(Vector3(250, y0, sz)), Vector3(80, 0.06, 20), asphalt)
	# kule
	var tx := 300.0
	var tz := 520.0
	k.box(MeshKit.T(Vector3(tx, AIRPORT_ELEV + 12, tz)), Vector3(8, 24, 8), Color(0.75, 0.74, 0.7), 0.3)
	k.box(MeshKit.T(Vector3(tx, AIRPORT_ELEV + 26.5, tz)), Vector3(12, 5, 12), Color(0.16, 0.22, 0.26), 0.3)
	k.box(MeshKit.T(Vector3(tx, AIRPORT_ELEV + 29.4, tz)), Vector3(13, 0.8, 13), Color(0.7, 0.7, 0.68), 0.2)
	k.box(MeshKit.T(Vector3(tx + 15, AIRPORT_ELEV + 4, tz)), Vector3(22, 8, 14), Color(0.68, 0.66, 0.6), 0.3)
	# akaryakıt tankları
	for i in 3:
		k.cyl(MeshKit.T(Vector3(560, AIRPORT_ELEV + 5, 420 + i * 24)), 9.0, 10.0, 12, Color(0.78, 0.78, 0.74))
	# rüzgar tulumu direği
	k.cyl(MeshKit.T(Vector3(-60, AIRPORT_ELEV + 4, 1000)), 0.15, 8.0, 6, Color(0.8, 0.8, 0.8))
	k.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + 0.2), Vector3(-60, AIRPORT_ELEV + 7.6, 997.5)), 0.7, 4.0, 6, Color(0.95, 0.45, 0.1), 0.35)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(mat)
	root.add_child(mi)

	# pist ışıkları (emisyonlu)
	light_mat = StandardMaterial3D.new()
	light_mat.vertex_color_use_as_albedo = true
	light_mat.emission_enabled = true
	light_mat.emission_energy_multiplier = 1.0
	light_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var lk := MeshKit.new()
	var z := -RUNWAY_HALF_LEN
	while z <= RUNWAY_HALF_LEN:
		for s in [-1.0, 1.0]:
			lk.box(MeshKit.T(Vector3(s * (rw * 0.5 + 1.5), AIRPORT_ELEV + 0.4, z)), Vector3(0.8, 0.8, 0.8), Color(1.0, 0.95, 0.8))
		z += 60.0
	for e in [-1.0, 1.0]:
		for i in 12:
			var lx := -rw * 0.5 + 2.0 + i * (rw - 4.0) / 11.0
			lk.box(MeshKit.T(Vector3(lx, AIRPORT_ELEV + 0.4, e * (RUNWAY_HALF_LEN + 2.0))), Vector3(0.9, 0.8, 0.9),
				Color(0.2, 1.0, 0.3) if e > 0.0 else Color(1.0, 0.2, 0.15))
	# yaklaşma ışık hattı (güney ucundan, kuzeye iniş için)
	for i in 20:
		var az := RUNWAY_HALF_LEN + 30.0 + i * 30.0
		lk.box(MeshKit.T(Vector3(0, AIRPORT_ELEV + 1.0 + i * 0.05, az)), Vector3(0.6, 2.0, 0.6), Color(0.35, 0.35, 0.35))
		var bar := 3 if i % 5 != 4 else 9
		for b in bar:
			lk.box(MeshKit.T(Vector3((b - (bar - 1) * 0.5) * 1.6, AIRPORT_ELEV + 2.2 + i * 0.05, az)), Vector3(0.9, 0.7, 0.9), Color(1.0, 0.96, 0.85))
	# PAPI (sol taraf, eşikten 300 m)
	for i in 4:
		var col := Color(1.0, 0.2, 0.2) if i < 2 else Color(1.0, 1.0, 0.95)
		lk.box(MeshKit.T(Vector3(-rw * 0.5 - 15.0 - i * 9.0, AIRPORT_ELEV + 0.8, RUNWAY_HALF_LEN - 300.0)), Vector3(1.6, 1.0, 1.2), col)
	var lmi := MeshInstance3D.new()
	lmi.mesh = lk.commit(light_mat)
	lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lmi)

	# apronda park etmiş F-16'lar (siluet)
	var pk := MeshKit.new()
	for i in 3:
		var px := 300.0 + i * 40.0
		var pz := 300.0
		_add_parked_jet(pk, Vector3(px, AIRPORT_ELEV, pz))
	var pmat := StandardMaterial3D.new()
	pmat.vertex_color_use_as_albedo = true
	pmat.roughness = 0.6
	var pmi := MeshInstance3D.new()
	pmi.mesh = pk.commit(pmat)
	root.add_child(pmi)


func _add_parked_jet(k: MeshKit, at: Vector3) -> void:
	var grey := Color(0.55, 0.58, 0.6)
	var xf := Transform3D(Basis(Vector3.UP, PI), at + Vector3(0, 2.1, 0))
	k.box(xf * MeshKit.T(Vector3(0, 0, 0)), Vector3(1.3, 1.3, 11.0), grey, 0.3)
	k.cyl(xf * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.1, -7.2)), 0.6, 3.4, 8, grey.darkened(0.1), 0.02)
	k.box(xf * MeshKit.T(Vector3(0, 0.75, -3.6)), Vector3(0.8, 0.6, 2.2), Color(0.25, 0.22, 0.12), 0.2)
	k.extrude(xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.1, 0)),
		PackedVector2Array([Vector2(-0.6, -2.5), Vector2(-4.7, 2.2), Vector2(-4.7, 3.3), Vector2(4.7, 3.3), Vector2(4.7, 2.2), Vector2(0.6, -2.5)]), 0.15, grey)
	k.extrude(xf * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0.6, 4.2)),
		PackedVector2Array([Vector2(1.6, 0), Vector2(-1.4, 0), Vector2(-2.6, 3.2), Vector2(-1.4, 3.2)]), 0.12, grey)
	for s in [-1.0, 1.0]:
		k.box(xf * MeshKit.T(Vector3(s * 0.9, -1.1, 0.8)), Vector3(0.25, 1.4, 0.4), Color(0.3, 0.3, 0.3))
	k.box(xf * MeshKit.T(Vector3(0, -1.1, -4.0)), Vector3(0.2, 1.4, 0.3), Color(0.3, 0.3, 0.3))


# ------------------------------------------------------------------ bitki örtüsü / köyler
func _build_trees() -> void:
	var tree := MeshKit.new()
	var dark := Color(0.14, 0.26, 0.12)
	var mid := Color(0.18, 0.33, 0.14)
	tree.box(MeshKit.T(Vector3(0, 1.5, 0)), Vector3(0.8, 3.0, 0.8), Color(0.3, 0.2, 0.12))
	tree.box(MeshKit.T(Vector3(0, 4.5, 0)), Vector3(5.0, 3.0, 5.0), dark, 0.6)
	tree.box(MeshKit.T(Vector3(0, 7.0, 0)), Vector3(3.6, 2.6, 3.6), mid, 0.5)
	tree.box(MeshKit.T(Vector3(0, 9.0, 0)), Vector3(2.0, 1.8, 2.0), mid.lightened(0.1), 0.3)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = tree.commit(mat)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var xfs: Array[Transform3D] = []
	var tries := 0
	while xfs.size() < 7000 and tries < 60000:
		tries += 1
		var x := rng.randf_range(-16000, 16000)
		var z := rng.randf_range(-16000, 16000)
		var h := height_at(x, z)
		if h < 18.0 or h > 1100.0:
			continue
		if absf(x - 150.0) < 1200.0 and absf(z) < 2300.0:
			continue
		var f := _field.get_noise_2d(x * 0.5, z * 0.5)
		if f < 0.1:
			continue
		var s := rng.randf_range(0.7, 1.6) * (3.0 if h > 300.0 else 2.2)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.3), s))
		xfs.append(Transform3D(b, Vector3(x, h - 0.5, z)))
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Trees"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_villages() -> void:
	var k := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var centers := [Vector2(-3800, -2500), Vector2(-4200, 3200), Vector2(2600, 5200), Vector2(-2000, -7000), Vector2(1800, -4800)]
	for c in centers:
		for i in 26:
			var p: Vector2 = c + Vector2(rng.randf_range(-380, 380), rng.randf_range(-380, 380))
			var h := height_at(p.x, p.y)
			if h < 4.0:
				continue
			var w := rng.randf_range(8, 14)
			var d := rng.randf_range(8, 12)
			var yaw := rng.randf() * PI
			var wall := Color(0.86, 0.82, 0.72).darkened(rng.randf() * 0.15)
			var roof := Color(0.66, 0.26, 0.18).darkened(rng.randf() * 0.2)
			var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, h, p.y))
			k.box(xf * MeshKit.T(Vector3(0, 3, 0)), Vector3(w, 6, d), wall, 0.2)
			k.extrude(xf * Transform3D(Basis.IDENTITY, Vector3(0, 6, 0)),
				PackedVector2Array([Vector2(-w * 0.55, 0), Vector2(w * 0.55, 0), Vector2(0, 3.6)]), d * 1.05, roof)
		# cami minaresi
		var hc := height_at(c.x, c.y)
		if hc > 4.0:
			k.cyl(MeshKit.T(Vector3(c.x + 30, hc + 14, c.y)), 1.3, 28.0, 8, Color(0.9, 0.88, 0.82))
			k.cyl(MeshKit.T(Vector3(c.x + 30, hc + 30.5, c.y)), 1.3, 5.0, 8, Color(0.5, 0.55, 0.6), 0.0)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	var mi := MeshInstance3D.new()
	mi.name = "Villages"
	mi.mesh = k.commit(mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ------------------------------------------------------------------ bulutlar
func _build_clouds() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	box.material = mat
	cloud_mm = MultiMesh.new()
	cloud_mm.transform_format = MultiMesh.TRANSFORM_3D
	cloud_mm.use_colors = true
	cloud_mm.mesh = box
	var rng := RandomNumberGenerator.new()
	rng.seed = 1977
	var xfs: Array[Transform3D] = []
	_cloud_data.clear()
	for c in 170:
		var center := Vector3(rng.randf_range(-26000, 26000), rng.randf_range(1700, 2500), rng.randf_range(-26000, 26000))
		if Vector2(center.x, center.z).length() < 2500.0:
			center.x += 5000.0
		var rx := rng.randf_range(350, 1100)
		var ry := rng.randf_range(180, 420)
		var rz := rng.randf_range(300, 900)
		var cubes := int(rx * rz / 9000.0) + 14
		for i in cubes:
			# yarı elipsoid: taban düz, tepe kabarık
			var u := Vector3(rng.randf_range(-1, 1), rng.randf_range(0, 1), rng.randf_range(-1, 1))
			if u.length() > 1.0:
				continue
			var sz := rng.randf_range(90, 190) * (1.0 - u.y * 0.35)
			var p := center + Vector3(u.x * rx, u.y * ry, u.z * rz)
			p = (p / 30.0).round() * 30.0  # voksel ızgarasına oturt
			xfs.append(Transform3D(Basis.from_scale(Vector3(sz, sz * 0.7, sz)), p))
			_cloud_data.append(u.y)
	# alçak deniz sisi bankası (batıda)
	for i in 500:
		var p := Vector3(rng.randf_range(-29000, -9000), rng.randf_range(250, 520), rng.randf_range(-28000, 28000))
		var sz := rng.randf_range(260, 520)
		xfs.append(Transform3D(Basis.from_scale(Vector3(sz, sz * 0.35, sz)), (p / 40.0).round() * 40.0))
		_cloud_data.append(rng.randf() * 0.5)
	cloud_mm.instance_count = xfs.size()
	for i in xfs.size():
		cloud_mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Clouds"
	mmi.multimesh = cloud_mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _recolor_clouds(top: Color, bottom: Color) -> void:
	for i in _cloud_data.size():
		var t: float = _cloud_data[i]
		var c := bottom.lerp(top, smoothstep(0.0, 0.85, t))
		var v := 1.0 - fmod(float(i) * 0.6180339, 1.0) * 0.06
		cloud_mm.set_instance_color(i, Color(c.r * v, c.g * v, c.b * v))


# ------------------------------------------------------------------ ışık / gün saati
func _build_environment() -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://assets/shaders/sky_env_pixel.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.000045
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.35
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 14.0
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 1.0
	sun.light_angular_distance = 0.0
	add_child(sun)


## Güneş yön vektörü (sahneden güneşe doğru) gün saatinden.
static func sun_direction(h: float) -> Vector3:
	var day := clampf((h - 5.0) / 14.8, -0.3, 1.3)
	var elev := deg_to_rad(62.0) * sin(PI * day)
	if h < 5.0 or h > 19.8:
		elev = deg_to_rad(-14.0)
	var az := deg_to_rad(lerpf(60.0, 300.0, clampf(day, 0.0, 1.0)))  # 0 = kuzey, saat yönü
	var horiz := Vector3(sin(az), 0, -cos(az))
	return (horiz * cos(elev) + Vector3.UP * sin(elev)).normalized()


## Gün saatini ayarlar (0-24). Gökyüzü, güneş, sis, deniz, bulut ve pist ışıkları güncellenir.
func set_time(h: float) -> void:
	hours = fposmod(h, 24.0)
	sun_dir = sun_direction(hours)
	var el := rad_to_deg(asin(sun_dir.y))
	var day := smoothstep(-6.0, 18.0, el)       # 0 gece .. 1 gündüz
	var golden := 1.0 - smoothstep(2.0, 22.0, absf(el - 2.0))  # ufka yakın altın saat
	var night := 1.0 - smoothstep(-8.0, 2.0, el)

	var zen := Color(0.03, 0.04, 0.1).lerp(Color(0.18, 0.34, 0.68), day)
	zen = zen.lerp(Color(0.2, 0.22, 0.48), golden * 0.6)
	var hor := Color(0.07, 0.08, 0.14).lerp(Color(0.66, 0.76, 0.86), day)
	hor = hor.lerp(Color(0.98, 0.62, 0.36), golden * 0.85)
	var glow := Color(1.0, 0.5, 0.2).lerp(Color(1.0, 0.92, 0.75), smoothstep(10.0, 35.0, el))
	sun_color = Color(1.0, 0.42, 0.16).lerp(Color(1.0, 0.96, 0.88), smoothstep(1.0, 28.0, el))

	sky_mat.set_shader_parameter("sun_dir", sun_dir)
	sky_mat.set_shader_parameter("zenith_col", zen)
	sky_mat.set_shader_parameter("horizon_col", hor)
	sky_mat.set_shader_parameter("glow_col", glow)
	sky_mat.set_shader_parameter("sun_col", sun_color)
	sky_mat.set_shader_parameter("ground_col", hor.darkened(0.6))
	sky_mat.set_shader_parameter("star_amount", night * 0.9)

	sun.look_at_from_position(Vector3.ZERO, -sun_dir, Vector3.UP if absf(sun_dir.y) < 0.99 else Vector3.FORWARD)
	sun.light_color = sun_color
	sun.light_energy = clampf(smoothstep(-3.0, 6.0, el), 0.0, 1.0) * (1.05 + 0.25 * day)
	sun.visible = el > -3.0
	env.ambient_light_energy = lerpf(0.18, 0.75, day)
	env.fog_light_color = hor.lerp(zen, 0.25)
	env.fog_sun_scatter = 0.25 + golden * 0.5

	water_mat.set_shader_parameter("sun_dir", sun_dir)
	water_mat.set_shader_parameter("sun_col", sun_color)
	water_mat.set_shader_parameter("sky_col", hor.lerp(zen, 0.3))
	water_mat.set_shader_parameter("deep_col", Color(0.02, 0.05, 0.1).lerp(Color(0.05, 0.16, 0.26), day))
	water_mat.set_shader_parameter("shallow_col", Color(0.04, 0.08, 0.12).lerp(Color(0.1, 0.32, 0.38), day))

	var top := Color(0.12, 0.13, 0.2).lerp(Color(0.98, 0.98, 1.0), day)
	top = top.lerp(Color(1.0, 0.72, 0.48), golden * 0.8)
	var bottom := Color(0.06, 0.07, 0.12).lerp(Color(0.66, 0.7, 0.78), day)
	bottom = bottom.lerp(Color(0.46, 0.36, 0.5), golden * 0.75)
	_recolor_clouds(top, bottom)

	light_mat.emission_energy_multiplier = lerpf(4.0, 0.6, day)
	light_mat.emission = Color(1, 1, 1)
	light_mat.albedo_color = Color(1, 1, 1)
