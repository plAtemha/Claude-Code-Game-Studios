class_name Cockpit
extends Node3D
## F-16C Block 50/52 kokpiti. Tüm geometri prosedürel olarak, gerçek F-16 yerleşimine göre
## (ön panel, ICP/DED, iki MFD, standby göstergeler, sol/sağ yardımcı konsollar, sol konsol:
## gaz kolu + yakıt/elektrik/ışık/radyo panelleri, sağ konsol: yan dirgen + sensör/HUD/
## aydınlatma/avyonik panelleri, ACES II koltuk, pilot, kanopi) üretilir.
##
## Koordinatlar: orijin = pilot göz noktası, -Z ileri, +Y yukarı, +X sağ, birim metre.
## Panel etiketleri ve vida/çizgi detayları tek bir doku atlasına "piksel-art" olarak boyanır
## (1 texel = TEXEL metre) ve etiketler arkadan yeşil aydınlatılır (emisyon).

const TEXEL := 0.0015
const PANEL_COL := Color(0.12, 0.125, 0.135)
const CONSOLE_COL := Color(0.15, 0.155, 0.165)
const LABEL_COL := Color(0.86, 0.88, 0.84)
const LABEL_GLOW := Color(0.55, 1.0, 0.55)
const METAL := Color(0.62, 0.63, 0.65)
const BLACK := Color(0.06, 0.06, 0.07)

var ac: Aircraft
var atlas := TexAtlas.new(2048)
var kit := MeshKit.new()       ## statik, vertex renkli
var mkit := MeshKit.new()      ## statik, metalik
var tkit := MeshKit.new()      ## statik, atlas dokulu
var mat_vc: StandardMaterial3D
var mat_metal: StandardMaterial3D
var mat_atlas: StandardMaterial3D
var mat_fabric: StandardMaterial3D

var interactables: Array[Interactable] = []
var by_id: Dictionary = {}
var stick_input := Vector2.ZERO

# dinamik parçalar
var needles: Dictionary = {}      ## ad -> Node3D (yerel Z etrafında döner)
var lamps: Dictionary = {}        ## ad -> [MeshInstance3D, renk]
var adi_ball: Node3D
var sby_ball: Node3D
var hsi_card: Node3D
var throttle_node: Node3D
var stick_node: Node3D
var canopy_node: Node3D
var left_hand: Node3D
var right_hand: Node3D
var _arms: Array = []             ## [MeshInstance3D, omuz/dirsek Vector3, bilek hedef Node3D]
var _lamp_on: Dictionary = {}
var _lamp_mats: Dictionary = {}
var _flood: SpotLight3D
var _flood2: OmniLight3D

# ekranlar
var hud_vp: SubViewport
var mfd_l_vp: SubViewport
var mfd_r_vp: SubViewport
var ded_vp: SubViewport
var rd_vp: SubViewport
var tgp_vp: SubViewport
var tgp_cam: Camera3D
var hud_disp: HudDisplay
var mfd_l: MfdDisplay
var mfd_r: MfdDisplay
var ded: DedDisplay
var readouts: ReadoutDisplay
var hud_mat: StandardMaterial3D
var _disp_mats: Array[StandardMaterial3D] = []
var _t := 0.0

## HUD birleştirici cam geometrisi (göz uzayı): merkez, genişlik, yükseklik.
const HUD_Z := -0.78
const HUD_W := 0.22
const HUD_H := 0.2
const HUD_CY := 0.02


## Kokpiti kurar. `aircraft` sistem durumunun kaynağıdır.
func setup(aircraft: Aircraft) -> void:
	ac = aircraft
	_make_materials()
	_build_displays()
	_build_tub()
	_build_glareshield_hud()
	_build_front_panel()
	_build_left_aux()
	_build_right_aux()
	_build_left_console()
	_build_right_console()
	_build_seat()
	_build_pilot()
	_build_canopy()
	_finalize()
	sync_from_systems()


func _make_materials() -> void:
	mat_vc = StandardMaterial3D.new()
	mat_vc.vertex_color_use_as_albedo = true
	mat_vc.roughness = 0.82
	mat_metal = StandardMaterial3D.new()
	mat_metal.vertex_color_use_as_albedo = true
	mat_metal.roughness = 0.32
	mat_metal.metallic = 0.75
	mat_fabric = StandardMaterial3D.new()
	mat_fabric.vertex_color_use_as_albedo = true
	mat_fabric.roughness = 1.0
	mat_fabric.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat_atlas = StandardMaterial3D.new()
	mat_atlas.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat_atlas.roughness = 0.75
	mat_atlas.emission_enabled = true
	mat_atlas.emission_energy_multiplier = 0.6


func _finalize() -> void:
	var texs := atlas.build()
	mat_atlas.albedo_texture = texs[0]
	mat_atlas.emission_texture = texs[1]
	for pair in [[kit, mat_vc, "Static"], [mkit, mat_metal, "Metal"], [tkit, mat_atlas, "Panels"]]:
		var mi := MeshInstance3D.new()
		mi.name = pair[2]
		mi.mesh = (pair[0] as MeshKit).commit(pair[1])
		add_child(mi)
	# panel taşkın ışığı (glare shield altı)
	_flood = SpotLight3D.new()
	_flood.position = Vector3(0, -0.12, -0.6)
	_flood.rotation = Vector3(deg_to_rad(-120.0), 0, 0)
	_flood.spot_angle = 70.0
	_flood.spot_range = 0.9
	_flood.light_color = Color(0.75, 1.0, 0.8)
	_flood.shadow_enabled = false
	add_child(_flood)
	_flood2 = OmniLight3D.new()
	_flood2.position = Vector3(0, 0.1, 0.2)
	_flood2.omni_range = 1.4
	_flood2.light_color = Color(0.85, 0.95, 1.0)
	add_child(_flood2)


# =================================================================== yardımcılar
static func T(p: Vector3, r := Vector3.ZERO) -> Transform3D:
	return MeshKit.T(p, r)


## Panel oluşturur: plaka + atlas dokulu ön yüz. Dönen sözlük kumanda yerleşimi için kullanılır.
func _panel(xf: Transform3D, w: float, h: float, title := "", base := PANEL_COL, thick := 0.008) -> Dictionary:
	kit.box(xf * T(Vector3(0, 0, -thick * 0.5)), Vector3(w, h, thick), base.darkened(0.15), 0.002)
	var tw := int(round(w / TEXEL))
	var th := int(round(h / TEXEL))
	var r := atlas.alloc(tw, th)
	_paint_base(r, base)
	var p := {"xf": xf, "w": w, "h": h, "r": r, "node": null}
	if title != "":
		_label(p, w * 0.5, 0.008, title, LABEL_COL, true)
	tkit.quad(xf * T(Vector3(0, 0, 0.0004)), w, h, Color.WHITE, atlas.uv(r))
	var n := Node3D.new()
	n.transform = xf
	add_child(n)
	p.node = n
	return p


func _paint_base(r: Rect2i, base: Color) -> void:
	var img := atlas.albedo
	var rng := RandomNumberGenerator.new()
	rng.seed = r.position.x * 7919 + r.position.y
	for y in r.size.y:
		for x in r.size.x:
			var v := rng.randf_range(-0.012, 0.012)
			img.set_pixel(r.position.x + x, r.position.y + y, Color(base.r + v, base.g + v, base.b + v))
	# kenar: üst/sol açık, alt/sağ koyu (piksel-art kabartma)
	for x in r.size.x:
		img.set_pixel(r.position.x + x, r.position.y, base.lightened(0.25))
		img.set_pixel(r.position.x + x, r.position.y + r.size.y - 1, base.darkened(0.5))
	for y in r.size.y:
		img.set_pixel(r.position.x, r.position.y + y, base.lightened(0.2))
		img.set_pixel(r.position.x + r.size.x - 1, r.position.y + y, base.darkened(0.45))
	# Dzus vidaları dört köşede
	for c in [Vector2i(3, 3), Vector2i(r.size.x - 6, 3), Vector2i(3, r.size.y - 6), Vector2i(r.size.x - 6, r.size.y - 6)]:
		_screw(r.position + c)


func _screw(p: Vector2i) -> void:
	var img := atlas.albedo
	var hi := Color(0.5, 0.5, 0.5)
	var lo := Color(0.25, 0.25, 0.26)
	for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)]:
		img.set_pixel(p.x + d.x, p.y + d.y, hi)
	img.set_pixel(p.x + 2, p.y + 2, lo)
	img.set_pixel(p.x, p.y + 1, lo)
	img.set_pixel(p.x + 1, p.y + 1, Color(0.12, 0.12, 0.12))


## Panel üstünde (u,v metre, sol-üstten) etiket yazar.
func _label(p: Dictionary, u: float, v: float, text: String, col := LABEL_COL, glow := true) -> void:
	var r: Rect2i = p.r
	var x := r.position.x + int(round(u / TEXEL))
	var y := r.position.y + int(round(v / TEXEL))
	var w := PixelFont.text_width(text)
	x -= w / 2
	y -= 2
	# atlas bölgesine taşmayı önle
	x = clampi(x, r.position.x + 1, r.end.x - w - 1)
	y = clampi(y, r.position.y + 1, r.end.y - 6)
	PixelFont.blit_text(atlas.albedo, x, y, text, col)
	if glow:
		PixelFont.blit_text(atlas.emission, x, y, text, LABEL_GLOW)


## Panel üstünde çizgi/çerçeve boyar (texel cinsinden ince çizgiler).
func _rect_line(p: Dictionary, u: float, v: float, w: float, h: float, col := Color(0.55, 0.57, 0.55)) -> void:
	var r: Rect2i = p.r
	var x0 := r.position.x + int(u / TEXEL)
	var y0 := r.position.y + int(v / TEXEL)
	var x1 := r.position.x + int((u + w) / TEXEL)
	var y1 := r.position.y + int((v + h) / TEXEL)
	for x in range(x0, x1 + 1):
		atlas.albedo.set_pixel(clampi(x, r.position.x, r.end.x - 1), clampi(y0, r.position.y, r.end.y - 1), col)
		atlas.albedo.set_pixel(clampi(x, r.position.x, r.end.x - 1), clampi(y1, r.position.y, r.end.y - 1), col)
	for y in range(y0, y1 + 1):
		atlas.albedo.set_pixel(clampi(x0, r.position.x, r.end.x - 1), clampi(y, r.position.y, r.end.y - 1), col)
		atlas.albedo.set_pixel(clampi(x1, r.position.x, r.end.x - 1), clampi(y, r.position.y, r.end.y - 1), col)


## Panel yerel konumu (u,v) -> panel düğümü uzayında dönüşüm.
func _at(p: Dictionary, u: float, v: float, z := 0.0) -> Transform3D:
	return T(Vector3(u - p.w * 0.5, p.h * 0.5 - v, z))


func _mesh_node(parent: Node3D, k: MeshKit, mat: Material, name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if name != "":
		mi.name = name
	mi.mesh = k.commit(mat)
	parent.add_child(mi)
	return mi


func _register(it: Interactable) -> void:
	interactables.append(it)
	by_id[it.id] = it


const AXIS_Z := Vector3(90, 0, 0)  ## (derece) silindir eksenini (Y) panel normaline (Z) çevirir


## Geçişli (toggle) anahtar. `pos_labels` en alttan en üste konum adları.
func _toggle(p: Dictionary, u: float, v: float, id: String, label: String, title: String,
		pos_labels: Array = ["OFF", "ON"], guard := false, big := false) -> Interactable:
	var n: int = pos_labels.size()
	var it := Interactable.new()
	it.id = id
	it.label = label
	it.kind = Interactable.Kind.TOGGLE
	it.positions = n
	it.transform = _at(p, u, v)
	(p.node as Node3D).add_child(it)
	var xf: Transform3D = p.xf * _at(p, u, v)
	mkit.cyl(xf * T(Vector3(0, 0, 0.0016), Vector3(90, 30, 0)), 0.0048, 0.0032, 6, METAL.darkened(0.25))
	mkit.cyl(xf * T(Vector3(0, 0, 0.0038), Vector3(90, 0, 0)), 0.0028, 0.002, 8, METAL)
	var mv := Node3D.new()
	mv.position = Vector3(0, 0, 0.004)
	it.add_child(mv)
	var lk := MeshKit.new()
	var len := 0.02 if big else 0.016
	lk.cyl(T(Vector3(0, 0, len * 0.5), AXIS_Z), 0.0013, len, 6, METAL.lightened(0.1))
	lk.lathe(T(Vector3(0, 0, len), AXIS_Z), [Vector2(0.0, -0.0025), Vector2(0.0024, -0.0012), Vector2(0.0026, 0.0008), Vector2(0.0, 0.0025)], 8, METAL.lightened(0.2))
	it.meshes.append(_mesh_node(mv, lk, mat_metal))
	it.moving = mv
	var ang := 0.5
	for i in n:
		var a := ang - (2.0 * ang) * (float(i) / float(maxi(n - 1, 1)))
		it.pose_rot.append(Vector3(a, 0, 0))
	it.pick_box = AABB(Vector3(-0.01, -0.016, -0.002), Vector3(0.02, 0.032, 0.026))
	if guard:
		var gk := MeshKit.new()
		var red := Color(0.62, 0.08, 0.06)
		gk.box(T(Vector3(-0.007, 0, 0.007)), Vector3(0.0025, 0.02, 0.014), red)
		gk.box(T(Vector3(0.007, 0, 0.007)), Vector3(0.0025, 0.02, 0.014), red)
		gk.box(T(Vector3(0, 0.0095, 0.007)), Vector3(0.016, 0.0025, 0.014), red)
		_mesh_node(it, gk, mat_vc)
	_label(p, u, v - 0.019, title)
	if n >= 2:
		_label(p, u, v + 0.017, pos_labels[0], LABEL_COL.darkened(0.25), false)
		_label(p, u, v - 0.012 if false else v - 0.0125 - 0.0, "", LABEL_COL, false)
	_register(it)
	return it


## Basmalı buton (üstünde piksel yazı). `lit` = arkadan aydınlatmalı.
func _button(p: Dictionary, u: float, v: float, id: String, label: String, legend: String,
		w := 0.012, h := 0.011, cap_col := Color(0.12, 0.12, 0.13), legend_col := LABEL_COL, title := "") -> Interactable:
	var it := Interactable.new()
	it.id = id
	it.label = label
	it.kind = Interactable.Kind.BUTTON
	it.transform = _at(p, u, v)
	(p.node as Node3D).add_child(it)
	var xf: Transform3D = p.xf * _at(p, u, v)
	kit.box(xf * T(Vector3(0, 0, 0.001)), Vector3(w + 0.003, h + 0.003, 0.002), BLACK, 0.0005)
	var mv := Node3D.new()
	it.add_child(mv)
	var bk := MeshKit.new()
	bk.box(T(Vector3(0, 0, 0.0035)), Vector3(w, h, 0.005), cap_col, 0.0012)
	it.meshes.append(_mesh_node(mv, bk, mat_vc))
	if legend != "":
		var tw := int(round(w / TEXEL))
		var th := int(round(h / TEXEL))
		var r := atlas.alloc(tw, th)
		for yy in th:
			for xx in tw:
				atlas.albedo.set_pixel(r.position.x + xx, r.position.y + yy, cap_col)
		var lines := legend.split("\n")
		for li in lines.size():
			var ly := r.position.y + th / 2 - lines.size() * 3 + li * 6 + 1
			PixelFont.blit_text(atlas.albedo, r.position.x + tw / 2 - PixelFont.text_width(lines[li]) / 2, ly, lines[li], legend_col)
			PixelFont.blit_text(atlas.emission, r.position.x + tw / 2 - PixelFont.text_width(lines[li]) / 2, ly, lines[li], LABEL_GLOW * 0.8)
		var qk := MeshKit.new()
		qk.quad(T(Vector3(0, 0, 0.0061)), w - 0.0016, h - 0.0016, Color.WHITE, atlas.uv(r))
		it.meshes.append(_mesh_node(mv, qk, mat_atlas))
	it.moving = mv
	it.pose_pos = [Vector3.ZERO]
	it.pick_box = AABB(Vector3(-w * 0.5 - 0.002, -h * 0.5 - 0.002, -0.001), Vector3(w + 0.004, h + 0.004, 0.012))
	if title != "":
		_label(p, u, v - h * 0.5 - 0.006, title)
	_register(it)
	return it


## Döner düğme (tırtıllı). `steps` konum sayısı, `sweep` toplam dönüş (radyan).
func _knob(p: Dictionary, u: float, v: float, id: String, label: String, title: String,
		steps := 5, r := 0.009, sweep := 4.2, col := Color(0.1, 0.1, 0.11)) -> Interactable:
	var it := Interactable.new()
	it.id = id
	it.label = label
	it.kind = Interactable.Kind.KNOB
	it.positions = steps
	it.transform = _at(p, u, v)
	(p.node as Node3D).add_child(it)
	var xf: Transform3D = p.xf * _at(p, u, v)
	kit.cyl(xf * T(Vector3(0, 0, 0.001), AXIS_Z), r * 1.35, 0.002, 12, Color(0.22, 0.22, 0.23))
	var mv := Node3D.new()
	it.add_child(mv)
	var kk := MeshKit.new()
	var cols: Array = []
	for i in 16:
		cols.append(col if i % 2 == 0 else col.lightened(0.12))
	kk.lathe(T(Vector3(0, 0, 0.0), AXIS_Z), [Vector2(r, 0.0), Vector2(r, -0.009), Vector2(r * 0.85, -0.0115), Vector2(0.0, -0.0115)], 16, col, [])
	kk.lathe(T(Vector3(0, 0, 0.0), AXIS_Z), [Vector2(r * 1.02, 0.0), Vector2(r * 1.02, -0.006)], 16, col.lightened(0.1))
	# gösterge çizgisi
	kk.box(T(Vector3(0, r * 0.5, 0.0118)), Vector3(0.0014, r * 0.9, 0.0008), Color(0.92, 0.92, 0.88))
	it.meshes.append(_mesh_node(mv, kk, mat_vc))
	it.moving = mv
	for i in steps:
		var a := sweep * 0.5 - sweep * float(i) / float(maxi(steps - 1, 1))
		it.pose_rot.append(Vector3(0, 0, a))
	it.pick_box = AABB(Vector3(-r * 1.3, -r * 1.3, -0.001), Vector3(r * 2.6, r * 2.6, 0.016))
	# kadran çentikleri
	var rr: Rect2i = p.r
	var cx := rr.position.x + int(round(u / TEXEL))
	var cy := rr.position.y + int(round(v / TEXEL))
	for i in steps:
		var a := -(sweep * 0.5 - sweep * float(i) / float(maxi(steps - 1, 1))) - PI * 0.5
		var rad := r * 1.65 / TEXEL
		atlas.albedo.set_pixel(cx + int(cos(a) * rad), cy + int(sin(a) * rad), LABEL_COL)
		atlas.emission.set_pixel(cx + int(cos(a) * rad), cy + int(sin(a) * rad), LABEL_GLOW)
	if title != "":
		_label(p, u, v - r * 2.1 - 0.004, title)
	_register(it)
	return it


## Gösterge ışığı (lamba). Durumu `set_lamp(name, on)` ile değişir.
func _lamp(p: Dictionary, u: float, v: float, name: String, col: Color, w := 0.008, h := 0.006, legend := "") -> void:
	var xf: Transform3D = p.xf * _at(p, u, v)
	kit.box(xf * T(Vector3(0, 0, 0.001)), Vector3(w + 0.003, h + 0.003, 0.002), BLACK)
	var lk := MeshKit.new()
	lk.box(T(Vector3(0, 0, 0.0025)), Vector3(w, h, 0.003), Color.WHITE, 0.0006)
	var mi := MeshInstance3D.new()
	mi.mesh = lk.commit()
	mi.transform = _at(p, u, v)
	(p.node as Node3D).add_child(mi)
	lamps[name] = [mi, col]
	_set_lamp_mat(name, false)
	if legend != "":
		_label(p, u, v + h * 0.5 + 0.004, legend, LABEL_COL, false)


func _lamp_material(col: Color, on: bool) -> StandardMaterial3D:
	var key := "%s_%s" % [col.to_html(), on]
	if _lamp_mats.has(key):
		return _lamp_mats[key]
	var m := StandardMaterial3D.new()
	if on:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 2.5
	else:
		m.albedo_color = col.darkened(0.78)
		m.roughness = 0.3
	_lamp_mats[key] = m
	return m


func _set_lamp_mat(name: String, on: bool) -> void:
	if not lamps.has(name):
		return
	if _lamp_on.get(name, null) == on:
		return
	_lamp_on[name] = on
	var l: Array = lamps[name]
	(l[0] as MeshInstance3D).material_override = _lamp_material(l[1], on)


## Lambayı aç/kapat.
func set_lamp(name: String, on: bool) -> void:
	_set_lamp_mat(name, on)


## Yuvarlak analog gösterge: kare çerçeve, 4 vida, boyalı kadran, ibre(ler).
func _gauge(p: Dictionary, u: float, v: float, r: float, kind: String) -> void:
	var xf: Transform3D = p.xf * _at(p, u, v)
	var s := r * 2.0 + 0.012
	kit.box(xf * T(Vector3(0, 0, 0.0015)), Vector3(s, s, 0.003), Color(0.1, 0.1, 0.11), 0.0012)
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		mkit.cyl(xf * T(Vector3(c.x * (s * 0.5 - 0.0035), c.y * (s * 0.5 - 0.0035), 0.0034), AXIS_Z), 0.0016, 0.001, 6, METAL.darkened(0.3))
	kit.lathe(xf * T(Vector3(0, 0, 0.0065), AXIS_Z), [Vector2(r + 0.002, 0.0), Vector2(r + 0.0012, 0.0015), Vector2(r, 0.0005), Vector2(r, -0.004)], 20, Color(0.14, 0.14, 0.15))
	if kind == "adi" or kind == "sby":
		_adi(p, u, v, r, kind)
		return
	var tw := int(round(r * 2.0 / TEXEL))
	var rr := atlas.alloc(tw, tw)
	_paint_dial(rr, kind)
	tkit.quad(xf * T(Vector3(0, 0, 0.0032)), r * 2.0, r * 2.0, Color.WHITE, atlas.uv(rr))
	var nn := Node3D.new()
	nn.transform = _at(p, u, v, 0.0045)
	(p.node as Node3D).add_child(nn)
	var nk := MeshKit.new()
	var ncol := Color(0.95, 0.95, 0.9)
	nk.box(T(Vector3(0, r * 0.42, 0.0005)), Vector3(0.0016, r * 0.86, 0.0008), ncol)
	nk.box(T(Vector3(0, -r * 0.12, 0.0005)), Vector3(0.0022, r * 0.25, 0.0008), Color(0.2, 0.2, 0.2))
	nk.cyl(T(Vector3(0, 0, 0.001), AXIS_Z), 0.0022, 0.0015, 8, Color(0.3, 0.3, 0.3))
	_mesh_node(nn, nk, mat_vc)
	needles[kind] = nn
	if kind in ["alt", "fuel", "hyd"]:
		var n2 := Node3D.new()
		n2.transform = _at(p, u, v, 0.0052)
		(p.node as Node3D).add_child(n2)
		var nk2 := MeshKit.new()
		var c2 := Color(0.95, 0.55, 0.2) if kind != "alt" else Color(0.95, 0.95, 0.9)
		nk2.box(T(Vector3(0, r * 0.28, 0.0005)), Vector3(0.0026, r * 0.56, 0.0008), c2)
		_mesh_node(n2, nk2, mat_vc)
		needles[kind + "2"] = n2
	if kind == "hsi":
		hsi_card = nn
		# HSI'da kart döner; ibre yerine pusula gülü + sabit uçak sembolü
		for c in nn.get_children():
			c.queue_free()
		var ck := MeshKit.new()
		var cr := atlas.alloc(tw, tw)
		_paint_compass(cr)
		ck.quad(T(Vector3(0, 0, 0.0002)), r * 1.9, r * 1.9, Color.WHITE, atlas.uv(cr))
		_mesh_node(nn, ck, mat_atlas)
		var pk := MeshKit.new()
		pk.box(T(Vector3(0, 0, 0.0)), Vector3(0.0016, r * 0.7, 0.0008), Color(0.95, 0.85, 0.3))
		pk.box(T(Vector3(0, -r * 0.1, 0.0)), Vector3(r * 0.5, 0.0016, 0.0008), Color(0.95, 0.85, 0.3))
		var pm := MeshInstance3D.new()
		pm.mesh = pk.commit(mat_vc)
		pm.transform = _at(p, u, v, 0.0062)
		(p.node as Node3D).add_child(pm)


func _paint_dial(r: Rect2i, kind: String) -> void:
	var img := atlas.albedo
	var emi := atlas.emission
	var w := r.size.x
	var c := Vector2(w, w) * 0.5
	var face := Color(0.05, 0.05, 0.055)
	var white := Color(0.9, 0.9, 0.86)
	for y in w:
		for x in w:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			img.set_pixel(r.position.x + x, r.position.y + y, face if d < w * 0.5 else Color(0.1, 0.1, 0.11))
	# kadran tanımı: [başlangıç açısı (derece, saat 12'den saat yönünde), tarama, büyük çentik sayısı, etiketler]
	var spec := {
		"asi": [0.0, 330.0, 9, ["0", "1", "2", "3", "4", "5", "6", "7", "8"], "KNOTS"],
		"alt": [0.0, 360.0, 10, ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9"], "ALT"],
		"vvi": [-90.0, 180.0, 7, ["6", "4", "2", "0", "2", "4", "6"], "VVI"],
		"rpm": [-150.0, 300.0, 6, ["0", "2", "4", "6", "8", "10"], "RPM %"],
		"ftit": [-150.0, 300.0, 6, ["2", "4", "6", "8", "10", "12"], "FTIT"],
		"noz": [-90.0, 180.0, 5, ["0", "", "50", "", "100"], "NOZ POS"],
		"oil": [-120.0, 240.0, 5, ["0", "", "50", "", "100"], "OIL"],
		"fuel": [-150.0, 300.0, 7, ["0", "", "2", "", "4", "", "6"], "FUEL"],
		"hyd": [-120.0, 240.0, 5, ["0", "1", "2", "3", "4"], "HYD"],
		"clock": [0.0, 360.0, 12, ["12", "", "", "3", "", "", "6", "", "", "9", "", ""], ""],
		"aoa": [-150.0, 300.0, 5, ["0", "", "20", "", "40"], "AOA"],
		"cabin": [-150.0, 300.0, 6, ["0", "", "20", "", "40", ""], "CABIN"],
	}
	if not spec.has(kind):
		return
	var sp: Array = spec[kind]
	var a0: float = sp[0]
	var sw: float = sp[1]
	var majors: int = sp[2]
	var labels: Array = sp[3]
	var full := is_equal_approx(sw, 360.0)
	var segs := majors if full else majors - 1
	var minors := segs * 5
	for i in minors + (0 if full else 1):
		var a := deg_to_rad(a0 + sw * float(i) / float(minors)) - PI * 0.5
		var major := i % 5 == 0
		var r0 := w * (0.36 if major else 0.42)
		var r1 := w * 0.47
		var steps := 4
		for s in steps + 1:
			var rr := lerpf(r0, r1, float(s) / steps)
			var px := r.position.x + int(c.x + cos(a) * rr)
			var py := r.position.y + int(c.y + sin(a) * rr)
			img.set_pixel(px, py, white)
			if major:
				emi.set_pixel(px, py, LABEL_GLOW * 0.5)
	for i in labels.size():
		var lbl: String = labels[i]
		if lbl == "":
			continue
		var a := deg_to_rad(a0 + sw * float(i) / float(segs)) - PI * 0.5
		var lx := r.position.x + int(c.x + cos(a) * w * 0.27)
		var ly := r.position.y + int(c.y + sin(a) * w * 0.27)
		PixelFont.blit_text_centered(img, lx, ly, lbl, white)
		PixelFont.blit_text_centered(emi, lx, ly, lbl, LABEL_GLOW * 0.6)
	var name: String = sp[4]
	if name != "":
		PixelFont.blit_text_centered(img, r.position.x + int(c.x), r.position.y + int(c.y + w * 0.2), name, Color(0.7, 0.72, 0.7))


func _paint_compass(r: Rect2i) -> void:
	var img := atlas.albedo
	var w := r.size.x
	var c := Vector2(w, w) * 0.5
	var white := Color(0.9, 0.9, 0.86)
	for y in w:
		for x in w:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			img.set_pixel(r.position.x + x, r.position.y + y, Color(0.06, 0.06, 0.065) if d < w * 0.5 else Color(0.1, 0.1, 0.11))
	for i in 72:
		var a := deg_to_rad(i * 5.0) - PI * 0.5
		var major := i % 6 == 0
		for s in (5 if major else 3):
			var rr := w * 0.47 - s
			img.set_pixel(r.position.x + int(c.x + cos(a) * rr), r.position.y + int(c.y + sin(a) * rr), white)
	var names := ["N", "3", "6", "E", "12", "15", "S", "21", "24", "W", "30", "33"]
	for i in 12:
		var a := deg_to_rad(i * 30.0) - PI * 0.5
		PixelFont.blit_text_centered(img, r.position.x + int(c.x + cos(a) * w * 0.32), r.position.y + int(c.y + sin(a) * w * 0.32), names[i],
			Color(0.95, 0.85, 0.3) if names[i].length() == 1 else white)


## ADI: arkasında dönen yapay ufuk küresi (gök mavisi / toprak kahvesi), önünde sabit uçak sembolü.
func _adi(p: Dictionary, u: float, v: float, r: float, kind: String) -> void:
	# küre panelin içine gömülemediği için öne doğru basık (lens gibi) çizilir
	var squash := Node3D.new()
	squash.transform = _at(p, u, v, 0.0012)
	squash.scale = Vector3(1, 1, 0.12)
	(p.node as Node3D).add_child(squash)
	var ball := Node3D.new()
	squash.add_child(ball)
	var bk := MeshKit.new()
	# yarı küreler, enlem bantlarıyla (pitch çizgileri)
	var rings := 18
	var segs := 20
	for j in rings:
		var a0 := PI * j / rings - PI * 0.5
		var a1 := PI * (j + 1) / rings - PI * 0.5
		var sky := (a0 + a1) * 0.5 > 0.0
		var col := Color(0.24, 0.5, 0.78) if sky else Color(0.42, 0.27, 0.14)
		if j % 2 == 0:
			col = col.darkened(0.06)
		if j == rings / 2 or j == rings / 2 - 1:
			col = col.lightened(0.05)
		for k in segs:
			var t0 := TAU * k / segs
			var t1 := TAU * (k + 1) / segs
			var q := func(a: float, t: float) -> Vector3:
				return Vector3(cos(a) * sin(t), sin(a), cos(a) * cos(t)) * r * 0.98
			var pa: Vector3 = q.call(a0, t0)
			var pb: Vector3 = q.call(a0, t1)
			var pc: Vector3 = q.call(a1, t1)
			var pd: Vector3 = q.call(a1, t0)
			bk.quad4(pa, pb, pc, pd, (pa + pc) * 0.5, col)
	# ufuk çizgisi (beyaz bant)
	bk.lathe(T(Vector3.ZERO), [Vector2(r * 0.985, -0.0008), Vector2(r * 0.985, 0.0008)], 24, Color(0.95, 0.95, 0.95))
	_mesh_node(ball, bk, mat_vc)
	if kind == "adi":
		adi_ball = ball
	else:
		sby_ball = ball
	# ön maske (çerçeve deliği): siyah halka
	var xf: Transform3D = p.xf * _at(p, u, v)
	kit.lathe(xf * T(Vector3(0, 0, 0.004), AXIS_Z), [Vector2(r * 1.25, 0.0), Vector2(r * 0.86, 0.0), Vector2(r * 0.86, -0.002)], 24, Color(0.08, 0.08, 0.09))
	# uçak sembolü (turuncu W)
	var yel := Color(0.98, 0.62, 0.12)
	kit.box(xf * T(Vector3(-r * 0.36, 0, 0.0055)), Vector3(r * 0.42, 0.002, 0.001), yel)
	kit.box(xf * T(Vector3(r * 0.36, 0, 0.0055)), Vector3(r * 0.42, 0.002, 0.001), yel)
	kit.box(xf * T(Vector3(0, 0, 0.0055)), Vector3(0.003, 0.003, 0.001), yel)
	# yatış ölçeği çentikleri üstte
	for d in [-60, -30, -20, -10, 0, 10, 20, 30, 60]:
		var a := deg_to_rad(float(d)) + PI * 0.5
		kit.box(xf * Transform3D(Basis(Vector3.BACK, a - PI * 0.5), Vector3(cos(a) * r * 0.93, sin(a) * r * 0.93, 0.0045)),
			Vector3(0.0012, 0.004 if d % 30 == 0 else 0.0025, 0.001), Color(0.9, 0.9, 0.9))


# =================================================================== ekranlar
func _build_displays() -> void:
	hud_vp = _make_vp(Vector2i(104, 94), true)
	hud_disp = HudDisplay.new()
	hud_disp.setup(self)
	hud_vp.add_child(hud_disp)
	mfd_l_vp = _make_vp(Vector2i(96, 96), false)
	mfd_l = MfdDisplay.new()
	mfd_l.setup(self, true)
	mfd_l_vp.add_child(mfd_l)
	mfd_r_vp = _make_vp(Vector2i(96, 96), false)
	mfd_r = MfdDisplay.new()
	mfd_r.setup(self, false)
	mfd_r_vp.add_child(mfd_r)
	ded_vp = _make_vp(Vector2i(100, 34), false)
	ded = DedDisplay.new()
	ded.setup(self)
	ded_vp.add_child(ded)
	rd_vp = _make_vp(Vector2i(64, 48), false)
	readouts = ReadoutDisplay.new()
	readouts.setup(self)
	rd_vp.add_child(readouts)
	# hedefleme podu (TGP) kamerası: dünyayı küçük ayrı bir görünümde çizer
	tgp_vp = _make_vp(Vector2i(80, 80), false)
	tgp_vp.world_3d = null
	tgp_cam = Camera3D.new()
	tgp_cam.fov = 9.0
	tgp_cam.far = 40000.0
	tgp_vp.add_child(tgp_cam)
	mfd_l.tgp_texture = tgp_vp.get_texture()
	mfd_r.tgp_texture = tgp_vp.get_texture()


func _make_vp(size: Vector2i, transparent: bool) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = transparent
	vp.disable_3d = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(vp)
	return vp


func _display_mat(vp: SubViewport, energy := 1.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = vp.get_texture()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.albedo_color = Color(energy, energy, energy)
	_disp_mats.append(m)
	return m


func _screen(parent: Node3D, xf: Transform3D, w: float, h: float, vp: SubViewport, energy := 1.3) -> MeshInstance3D:
	var k := MeshKit.new()
	k.quad(xf, w, h, Color.WHITE)
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(_display_mat(vp, energy))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# =================================================================== kokpit kabı
func _build_tub() -> void:
	var wall := Color(0.17, 0.18, 0.19)
	var dark := Color(0.11, 0.115, 0.12)
	# taban ve pedal bölgesi
	kit.box(T(Vector3(0, -1.08, -0.35)), Vector3(1.0, 0.04, 1.6), dark)
	# yan duvarlar (konsol üstünden kanopi rayına), iç yüzde yatay takviye kirişleri
	for s in [-1.0, 1.0]:
		kit.box(T(Vector3(s * 0.545, -0.39, -0.3)), Vector3(0.03, 0.26, 1.5), wall, 0.006)
		for i in 7:
			kit.box(T(Vector3(s * 0.528, -0.39, -0.95 + i * 0.2)), Vector3(0.008, 0.24, 0.014), wall.darkened(0.2), 0.002)
		kit.box(T(Vector3(s * 0.53, -0.47, -0.3)), Vector3(0.012, 0.012, 1.4), wall.lightened(0.08))
		# kanopi rayı (sill) + iç tutamak
		kit.box(T(Vector3(s * 0.52, -0.255, 0.15)), Vector3(0.09, 0.05, 2.3), Color(0.21, 0.22, 0.23), 0.01)
		kit.box(T(Vector3(s * 0.48, -0.25, 0.15)), Vector3(0.012, 0.035, 2.3), Color(0.13, 0.13, 0.14))
		for i in 10:
			mkit.cyl(T(Vector3(s * 0.52, -0.229, -0.85 + i * 0.22), Vector3.ZERO), 0.004, 0.003, 6, METAL.darkened(0.2))
		# konsol gövdesi (yan konsolların altı)
		kit.box(T(Vector3(s * 0.41, -0.8, -0.15)), Vector3(0.24, 0.56, 1.0), dark, 0.01)
		# pedallar
		var pk := Color(0.22, 0.22, 0.23)
		kit.box(T(Vector3(s * 0.15, -0.96, -0.98), Vector3(-25, 0, 0)), Vector3(0.1, 0.14, 0.02), pk, 0.005)
		kit.box(T(Vector3(s * 0.15, -1.0, -0.94)), Vector3(0.03, 0.03, 0.12), pk)
	# arka perde (koltuk arkası)
	kit.box(T(Vector3(0, -0.5, 0.48)), Vector3(1.05, 1.1, 0.04), dark)
	# ön panelin altındaki kutu (diz boşluğu tavanı) ve orta konsol
	kit.box(T(Vector3(0, -0.6, -0.86)), Vector3(0.64, 0.12, 0.32), dark, 0.01)


func _build_glareshield_hud() -> void:
	var gs := Color(0.1, 0.1, 0.105)
	# glare shield kaportası: ön panelin üstünde, öne doğru uzanan yarı elips
	var cowl := [
		[-0.76, -0.135, 0.36, 0.05],
		[-0.9, -0.14, 0.36, 0.06],
		[-1.05, -0.15, 0.32, 0.055],
		[-1.2, -0.165, 0.24, 0.03],
	]
	kit.loft(Transform3D.IDENTITY, cowl, 12, gs, PI, 0.0)
	kit.poly([Vector3(-0.36, -0.135, -0.76), Vector3(0.36, -0.135, -0.76), Vector3(0.36, -0.14, -0.9), Vector3(-0.36, -0.14, -0.9)], Vector3.DOWN, gs)
	# yastıklı ön kenar
	kit.cyl(T(Vector3(0, -0.122, -0.758), Vector3(0, 0, 90)), 0.011, 0.7, 8, Color(0.07, 0.065, 0.06))
	# yan kapaklar (konsol ile glare shield arası)
	for s in [-1.0, 1.0]:
		kit.box(T(Vector3(s * 0.43, -0.2, -0.82), Vector3(0, s * -20.0, 0)), Vector3(0.16, 0.14, 0.22), gs, 0.01)
	# HUD gövdesi
	var hud_col := Color(0.12, 0.125, 0.13)
	kit.box(T(Vector3(0, -0.075, -0.9)), Vector3(0.2, 0.07, 0.24), hud_col, 0.008)
	kit.box(T(Vector3(0, -0.04, -0.82)), Vector3(0.18, 0.02, 0.09), hud_col.darkened(0.2), 0.004)
	# birleştirici cam çerçevesi: iki dikme (referanstaki gibi), üst bağlantı
	var post := Color(0.16, 0.165, 0.17)
	for s in [-1.0, 1.0]:
		kit.box(T(Vector3(s * (HUD_W * 0.5 + 0.008), HUD_CY - 0.005, HUD_Z - 0.01), Vector3(-6, 0, 0)), Vector3(0.012, HUD_H + 0.06, 0.016), post, 0.003)
		mkit.cyl(T(Vector3(s * (HUD_W * 0.5 + 0.008), HUD_CY + HUD_H * 0.5 + 0.02, HUD_Z - 0.006), AXIS_Z), 0.004, 0.02, 6, METAL.darkened(0.3))
	kit.box(T(Vector3(0, -0.05, HUD_Z - 0.005)), Vector3(HUD_W + 0.03, 0.012, 0.02), post, 0.003)
	# cam paneller (hafif yeşilimsi, yansıtıcı)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.55, 0.75, 0.7, 0.1)
	glass.roughness = 0.05
	glass.metallic = 0.2
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gk := MeshKit.new()
	gk.quad(T(Vector3(0, HUD_CY, HUD_Z - 0.012), Vector3(-6, 0, 0)), HUD_W, HUD_H, Color.WHITE)
	var gmi := MeshInstance3D.new()
	gmi.mesh = gk.commit(glass)
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gmi)
	# HUD sembolojisi (eklemeli, yeşil)
	hud_mat = StandardMaterial3D.new()
	hud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hud_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hud_mat.albedo_texture = hud_vp.get_texture()
	hud_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	hud_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	hud_mat.albedo_color = Color(0.45, 1.0, 0.5)
	hud_mat.no_depth_test = false
	var hk := MeshKit.new()
	hk.quad(T(Vector3(0, HUD_CY, HUD_Z)), HUD_W, HUD_H, Color.WHITE)
	var hmi := MeshInstance3D.new()
	hmi.name = "HudGlass"
	hmi.mesh = hk.commit(hud_mat)
	hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hmi)
	# AOA indeksleyici (HUD solu) ve NWS/AR indeksleyici (sağ)
	var lp := _panel(T(Vector3(-0.15, -0.085, -0.8), Vector3(-10, 8, 0)), 0.03, 0.05, "", Color(0.1, 0.1, 0.1), 0.012)
	_lamp(lp, 0.015, 0.012, "aoa_hi", Color(0.2, 1.0, 0.3), 0.012, 0.007)
	_lamp(lp, 0.015, 0.025, "aoa_on", Color(1.0, 0.65, 0.1), 0.012, 0.007)
	_lamp(lp, 0.015, 0.038, "aoa_lo", Color(1.0, 0.2, 0.15), 0.012, 0.007)
	var rp := _panel(T(Vector3(0.15, -0.085, -0.8), Vector3(-10, -8, 0)), 0.03, 0.05, "", Color(0.1, 0.1, 0.1), 0.012)
	_lamp(rp, 0.015, 0.012, "rdy", Color(0.3, 0.85, 1.0), 0.012, 0.007)
	_lamp(rp, 0.015, 0.025, "ar_nws", Color(0.2, 1.0, 0.3), 0.012, 0.007)
	_lamp(rp, 0.015, 0.038, "disc", Color(1.0, 0.65, 0.1), 0.012, 0.007)


# =================================================================== ön panel
func _build_front_panel() -> void:
	var pxf := T(Vector3(0, -0.34, -0.7), Vector3(-15, 0, 0))
	var fp := _panel(pxf, 0.62, 0.42, "")
	# panel bölmeleri (çizgiler)
	_rect_line(fp, 0.2, 0.0, 0.22, 0.2)
	_rect_line(fp, 0.17, 0.2, 0.28, 0.2)

	# --- ana uyarı lambaları (sol üst) ---
	_button(fp, 0.205, 0.215, "master_caution", "MASTER CAUTION — uyarıyı sıfırla", "MASTER\nCAUTN", 0.024, 0.016, Color(0.18, 0.13, 0.04), Color(1.0, 0.75, 0.2))
	_lamp(fp, 0.205, 0.245, "warn", Color(1.0, 0.15, 0.1), 0.024, 0.014, "")
	_label(fp, 0.205, 0.26, "WARN")
	_lamp(fp, 0.415, 0.215, "eng_fire", Color(1.0, 0.15, 0.1), 0.022, 0.012)
	_label(fp, 0.415, 0.229, "ENG FIRE")
	_lamp(fp, 0.415, 0.245, "engine", Color(1.0, 0.7, 0.15), 0.022, 0.012)
	_label(fp, 0.415, 0.26, "ENGINE")

	# --- ICP (Integrated Control Panel), ortada yukarıda, panelden taşar ---
	var icp_xf: Transform3D = pxf * _at(fp, 0.31, 0.062, 0.012)
	kit.box(icp_xf * T(Vector3(0, 0, -0.006)), Vector3(0.18, 0.11, 0.024), Color(0.12, 0.125, 0.13), 0.004)
	var icp := _panel(icp_xf, 0.17, 0.1, "", Color(0.14, 0.145, 0.15), 0.004)
	var top := ["COM\n1", "COM\n2", "IFF", "LIST", "A-A", "A-G"]
	for i in top.size():
		_button(icp, 0.022 + i * 0.0255, 0.014, "icp_" + top[i].replace("\n", "").to_lower(), "ICP " + top[i].replace("\n", " ") + " — DED sayfası", top[i], 0.019, 0.013)
	var nums := [["1\nT-ILS", "2\nALOW", "3"], ["4\nSTPT", "5\nCRUS", "6\nTIME"], ["7\nMARK", "8\nFIX", "9\nA-CAL"], ["RCL", "0\nM-SEL", "ENTR"]]
	for row in nums.size():
		for col in 3:
			var leg: String = nums[row][col]
			var key := leg.split("\n")[0].to_lower()
			_button(icp, 0.035 + col * 0.026, 0.036 + row * 0.0175, "icp_" + key, "ICP %s" % leg.replace("\n", " "), leg, 0.02, 0.014)
	# DCS (4 yönlü) ve tekerlekler
	_button(icp, 0.135, 0.048, "dcs_up", "DCS YUKARI — DED satırı", "^", 0.01, 0.01)
	_button(icp, 0.135, 0.072, "dcs_dn", "DCS AŞAĞI — DED satırı", "V", 0.01, 0.01)
	_button(icp, 0.122, 0.06, "dcs_rtn", "DCS RTN — CNI sayfası", "<", 0.01, 0.01)
	_button(icp, 0.148, 0.06, "dcs_seq", "DCS SEQ", ">", 0.01, 0.01)
	_knob(icp, 0.135, 0.088, "hud_sym", "HUD SYM parlaklığı", "", 6, 0.006, 3.0)
	_toggle(icp, 0.155, 0.088, "drift_co", "DRIFT C/O", "", ["NORM", "C/O"])

	# --- DED (ICP'nin altında, yeşil veri ekranı) ---
	var ded_xf: Transform3D = pxf * _at(fp, 0.31, 0.135, 0.0)
	kit.box(ded_xf * T(Vector3(0, 0, 0.004)), Vector3(0.112, 0.044, 0.008), Color(0.09, 0.09, 0.095), 0.003)
	_screen(self, ded_xf * T(Vector3(0, 0, 0.0095)), 0.1, 0.034, ded_vp, 1.3)
	_label(fp, 0.31, 0.164, "DED")

	# --- MFD'ler (pilota doğru içe dönük) ---
	_mfd(fp, 0.112, 0.105, true)
	_mfd(fp, 0.508, 0.105, false)

	# --- uçuş göstergeleri (orta sütun) ---
	_gauge(fp, 0.31, 0.215, 0.034, "adi")
	_gauge(fp, 0.235, 0.29, 0.03, "asi")
	_gauge(fp, 0.385, 0.29, 0.03, "alt")
	_gauge(fp, 0.31, 0.315, 0.036, "hsi")
	_gauge(fp, 0.235, 0.365, 0.024, "vvi")
	_gauge(fp, 0.385, 0.37, 0.022, "aoa")
	_label(fp, 0.31, 0.405, "HSI")
	# altimetre sayaç penceresi (dinamik okuma)
	var alt_xf: Transform3D = pxf * _at(fp, 0.385, 0.297, 0.0075)
	_readout_quad(alt_xf, 0.03, 0.009, Rect2(0, 0, 64, 12))
	_label(fp, 0.235, 0.255, "AIRSPEED")
	_label(fp, 0.385, 0.255, "ALTITUDE")
	# saat (sol alt)
	_gauge(fp, 0.06, 0.365, 0.024, "clock")
	_label(fp, 0.06, 0.332, "CLOCK")
	# motor göstergeleri (sağ alt sütun)
	_gauge(fp, 0.47, 0.225, 0.021, "rpm")
	_gauge(fp, 0.53, 0.225, 0.021, "ftit")
	_gauge(fp, 0.59, 0.225, 0.021, "oil")
	_gauge(fp, 0.47, 0.285, 0.021, "noz")
	_gauge(fp, 0.53, 0.345, 0.024, "fuel")
	_readout_quad(pxf * _at(fp, 0.53, 0.388, 0.002), 0.03, 0.008, Rect2(0, 12, 64, 12))
	_label(fp, 0.53, 0.4, "TOTAL LBS")
	_gauge(fp, 0.59, 0.295, 0.02, "hyd")
	# standby ADI (küçük)
	_gauge(fp, 0.12, 0.3, 0.022, "sby")
	_label(fp, 0.12, 0.268, "SBY ATT")
	_knob(fp, 0.06, 0.29, "alt_baro", "Altimetre basınç ayarı (BARO)", "BARO", 8, 0.006, 6.0)
	_lamp(fp, 0.47, 0.33, "fuel_low", Color(1.0, 0.7, 0.15), 0.022, 0.01)
	_label(fp, 0.47, 0.343, "FUEL LOW")
	_lamp(fp, 0.47, 0.358, "hydoil", Color(1.0, 0.7, 0.15), 0.022, 0.01)
	_label(fp, 0.47, 0.371, "HYD/OIL")


func _mfd(fp: Dictionary, u: float, v: float, left: bool) -> void:
	var yaw := 9.0 if left else -9.0
	var xf: Transform3D = fp.xf * _at(fp, u, v, 0.006) * T(Vector3.ZERO, Vector3(0, yaw, 0))
	var bez := Color(0.12, 0.125, 0.13)
	var size := 0.168
	kit.box(xf * T(Vector3(0, 0, -0.004)), Vector3(size, size, 0.022), bez, 0.005)
	var mp := _panel(xf * T(Vector3(0, 0, 0.0072)), size, size, "", Color(0.13, 0.135, 0.14), 0.003)
	# ekran çukuru
	kit.box(xf * T(Vector3(0, 0, 0.0072)), Vector3(0.118, 0.118, 0.001), Color(0.02, 0.02, 0.02))
	_screen(self, xf * T(Vector3(0, 0, 0.0098)), 0.112, 0.112, mfd_l_vp if left else mfd_r_vp, 1.25)
	# 20 OSB: üst 1-5 (soldan sağa), sağ 6-10 (yukarıdan aşağı), alt 11-15 (sağdan sola), sol 16-20 (aşağıdan yukarı)
	var side := "l" if left else "r"
	var c := size * 0.5
	var pitch := 0.021
	for i in 5:
		var off := (i - 2) * pitch
		_button(mp, c + off, 0.012, "%smfd_osb_%d" % [side, i + 1], "MFD OSB %d" % (i + 1), "", 0.013, 0.011)
		_button(mp, size - 0.012, c + off, "%smfd_osb_%d" % [side, i + 6], "MFD OSB %d" % (i + 6), "", 0.011, 0.013)
		_button(mp, c - off, size - 0.012, "%smfd_osb_%d" % [side, i + 11], "MFD OSB %d" % (i + 11), "", 0.013, 0.011)
		_button(mp, 0.012, c - off, "%smfd_osb_%d" % [side, i + 16], "MFD OSB %d" % (i + 16), "", 0.011, 0.013)
	# köşe rocker anahtarları: GAIN, SYM, BRT, CON
	for corner in [[0.014, 0.014, "GAIN"], [size - 0.014, 0.014, "SYM"], [0.014, size - 0.014, "BRT"], [size - 0.014, size - 0.014, "CON"]]:
		var cx: float = corner[0]
		var cy: float = corner[1]
		kit.box(mp.xf * _at(mp, cx, cy, 0.003), Vector3(0.011, 0.011, 0.004), Color(0.09, 0.09, 0.09), 0.0015)
		kit.box(mp.xf * _at(mp, cx, cy, 0.006), Vector3(0.004, 0.009, 0.003), Color(0.2, 0.2, 0.2), 0.001)
	_label(mp, 0.03, 0.0035, "")


func _readout_quad(xf: Transform3D, w: float, h: float, src: Rect2) -> void:
	var k := MeshKit.new()
	var s := Vector2(rd_vp.size)
	k.quad(xf, w, h, Color.WHITE, Rect2(src.position / s, src.size / s))
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(_display_mat(rd_vp, 1.0))
	add_child(mi)


# =================================================================== yardımcı konsollar
func _build_left_aux() -> void:
	# sol yardımcı konsol: iniş takımı paneli, MASTER ARM, CMDS
	var xf := T(Vector3(-0.395, -0.4, -0.6), Vector3(-12, 38, 0))
	kit.box(xf * T(Vector3(0, 0, -0.06)), Vector3(0.17, 0.26, 0.12), Color(0.12, 0.125, 0.13), 0.006)
	var p := _panel(xf, 0.16, 0.25, "")
	_rect_line(p, 0.004, 0.004, 0.152, 0.13)
	_label(p, 0.08, 0.01, "LANDING GEAR")
	# iniş takımı kolu: tekerlek biçimli tutamak, içinde kırmızı ışık
	var it := Interactable.new()
	it.id = "gear_handle"
	it.label = "İniş takımı kolu (G)"
	it.kind = Interactable.Kind.LEVER
	it.positions = 2
	it.transform = _at(p, 0.05, 0.07)
	(p.node as Node3D).add_child(it)
	kit.box(p.xf * _at(p, 0.05, 0.07, 0.002), Vector3(0.014, 0.08, 0.004), Color(0.05, 0.05, 0.05))
	var mv := Node3D.new()
	it.add_child(mv)
	var gk := MeshKit.new()
	gk.box(T(Vector3(0, 0, 0.02)), Vector3(0.008, 0.008, 0.04), METAL.darkened(0.2))
	gk.lathe(T(Vector3(0, 0, 0.045), AXIS_Z), [Vector2(0.0, -0.007), Vector2(0.014, -0.007), Vector2(0.016, -0.003), Vector2(0.016, 0.003), Vector2(0.014, 0.007), Vector2(0.0, 0.007)], 12,
		Color(0.85, 0.85, 0.82))
	it.meshes.append(_mesh_node(mv, gk, mat_vc))
	var lk := MeshKit.new()
	lk.cyl(T(Vector3(0, 0, 0.053), AXIS_Z), 0.006, 0.002, 8, Color.WHITE)
	var lmi := MeshInstance3D.new()
	lmi.mesh = lk.commit()
	mv.add_child(lmi)
	lamps["gear_handle"] = [lmi, Color(1.0, 0.12, 0.08)]
	it.moving = mv
	it.pose_pos = [Vector3(0, 0.025, 0), Vector3(0, -0.025, 0)]
	it.pick_box = AABB(Vector3(-0.022, -0.05, 0.0), Vector3(0.044, 0.1, 0.06))
	_label(p, 0.05, 0.026, "UP")
	_label(p, 0.05, 0.12, "DN")
	_register(it)
	# 3 yeşil takım ışığı
	_lamp(p, 0.115, 0.045, "gear_nose", Color(0.2, 1.0, 0.25), 0.012, 0.012)
	_lamp(p, 0.1, 0.068, "gear_left", Color(0.2, 1.0, 0.25), 0.012, 0.012)
	_lamp(p, 0.13, 0.068, "gear_right", Color(0.2, 1.0, 0.25), 0.012, 0.012)
	_label(p, 0.115, 0.032, "NOSE")
	_label(p, 0.115, 0.085, "L    R")
	_button(p, 0.115, 0.11, "dn_lock_rel", "DN LOCK REL", "DN\nLOCK", 0.018, 0.013)
	_toggle(p, 0.025, 0.17, "alt_flaps", "ALT FLAPS — flaplar (F)", "ALT FLAPS", ["NORM", "EXTEND"])
	_toggle(p, 0.065, 0.17, "hook", "Kuyruk kancası", "HOOK", ["UP", "DN"])
	_toggle(p, 0.105, 0.17, "landing_light", "İniş/taksi ışığı (L)", "LIGHTS", ["OFF", "TAXI", "LANDING"])
	_toggle(p, 0.145, 0.17, "parking_brake", "Park freni / anti-skid (P)", "BRAKES", ["ANTI-SKID", "PARKING"])
	_rect_line(p, 0.004, 0.2, 0.152, 0.046)
	_toggle(p, 0.03, 0.225, "master_arm", "MASTER ARM (M)", "MASTER ARM", ["OFF", "SIM", "ARM"])
	_toggle(p, 0.08, 0.225, "laser_arm", "LASER ARM", "LASER", ["OFF", "ARM"])
	_lamp(p, 0.128, 0.225, "stores", Color(1.0, 0.7, 0.15), 0.022, 0.01)
	_label(p, 0.128, 0.238, "STORES")


func _build_right_aux() -> void:
	# sağ yardımcı konsol: uyarı ışıkları paneli (caution panel), FUEL QTY SEL, EPU
	var xf := T(Vector3(0.395, -0.4, -0.6), Vector3(-12, -38, 0))
	kit.box(xf * T(Vector3(0, 0, -0.06)), Vector3(0.17, 0.26, 0.12), Color(0.12, 0.125, 0.13), 0.006)
	var p := _panel(xf, 0.16, 0.25, "")
	_label(p, 0.08, 0.01, "CAUTION")
	var cautions := [
		["FLCS FAULT", "ENGINE FAULT", "AVIONICS"], ["SEAT NOT ARM", "ELEC SYS", "SEC"],
		["EQUIP HOT", "NWS FAIL", "PROBE HEAT"], ["FUEL OIL HOT", "RADAR ALT", "ANTI SKID"],
		["CADC", "INLET ICING", "IFF"], ["HOOK", "STORES CONF", "OVERHEAT"],
		["NUCLEAR", "OBOGS", "ATF NOT ENGD"], ["EEC", "BUC", "CABIN PRESS"],
	]
	for row in cautions.size():
		for col in 3:
			var name: String = cautions[row][col]
			var u := 0.03 + col * 0.05
			var vv := 0.025 + row * 0.0145
			_lamp(p, u, vv, "c_" + name.to_lower().replace(" ", "_"), Color(1.0, 0.72, 0.15), 0.044, 0.011)
			var words := name.split(" ")
			_label(p, u, vv - 0.0005, words[0] if words.size() > 0 else "", Color(0.2, 0.18, 0.12), false)
	_rect_line(p, 0.004, 0.142, 0.152, 0.104)
	_knob(p, 0.04, 0.19, "fuel_qty_sel", "Yakıt miktarı seçici", "FUEL QTY SEL", 6, 0.008, 3.6)
	_toggle(p, 0.09, 0.19, "ext_fuel_trans", "Harici yakıt transferi", "EXT FUEL", ["NORM", "WING FIRST"])
	_toggle(p, 0.135, 0.19, "epu", "EPU", "EPU", ["OFF", "NORM", "ON"], true)
	_lamp(p, 0.135, 0.226, "epu_run", Color(0.2, 1.0, 0.25), 0.02, 0.008)
	_label(p, 0.135, 0.238, "RUN")
	_label(p, 0.06, 0.232, "CAUTION PANEL")


# =================================================================== sol konsol
func _build_left_console() -> void:
	var top := -0.5
	var xf_base := T(Vector3(-0.41, top, 0.0), Vector3(-90, 0, 0))  # panel düzlemi yatay, "yukarı" = ileri
	kit.box(T(Vector3(-0.41, top - 0.03, -0.15)), Vector3(0.23, 0.05, 0.98), Color(0.13, 0.135, 0.14), 0.006)
	# gaz kolu kızağı
	var qp := _panel(xf_base * T(Vector3(0.0, 0.43, 0.001)), 0.22, 0.24, "", CONSOLE_COL)
	_label(qp, 0.11, 0.008, "THROTTLE")
	_label(qp, 0.03, 0.04, "AB")
	_label(qp, 0.03, 0.09, "MIL")
	_label(qp, 0.03, 0.2, "IDLE")
	_label(qp, 0.03, 0.225, "OFF")
	_rect_line(qp, 0.09, 0.02, 0.04, 0.21, Color(0.05, 0.05, 0.05))
	_button(qp, 0.185, 0.06, "ab_reset", "AB RESET", "AB\nRESET", 0.022, 0.014)
	_toggle(qp, 0.185, 0.12, "eng_cont", "Motor kontrolü (PRI/SEC)", "ENG CONT", ["SEC", "PRI"], true)
	_toggle(qp, 0.185, 0.185, "jfs", "Jet yakıt marş (JFS)", "JFS", ["START 1", "OFF", "START 2"])
	_build_throttle(qp)

	var y := 0.43 - 0.12 - 0.005
	var fuel := _panel(xf_base * T(Vector3(0.0, y - 0.05, 0.001)), 0.22, 0.1, "FUEL", CONSOLE_COL)
	_toggle(fuel, 0.035, 0.05, "fuel_master", "FUEL MASTER (dikkat: motoru durdurur)", "MASTER", ["OFF", "MASTER"], true)
	_toggle(fuel, 0.08, 0.05, "tank_inert", "Tank inerting", "INERTING", ["OFF", "TANK INERT"])
	_knob(fuel, 0.135, 0.05, "eng_feed", "Motor besleme seçici", "ENG FEED", 4, 0.009, 2.4)
	_toggle(fuel, 0.188, 0.05, "air_refuel", "Havada yakıt ikmali kapağı", "AIR REFUEL", ["CLOSE", "OPEN"])
	y -= 0.1
	var radio := _panel(xf_base * T(Vector3(0.0, y - 0.055, 0.001)), 0.22, 0.11, "UHF RADIO", CONSOLE_COL)
	_knob(radio, 0.04, 0.06, "uhf_mode", "UHF fonksiyon", "FUNCTION", 4, 0.01, 2.4)
	_knob(radio, 0.18, 0.06, "uhf_chan", "UHF kanal", "CHAN", 20, 0.011, 5.8)
	var rxf: Transform3D = radio.xf * _at(radio, 0.11, 0.06, 0.003)
	kit.box(rxf, Vector3(0.05, 0.016, 0.005), Color(0.03, 0.03, 0.03), 0.001)
	_readout_quad(rxf * T(Vector3(0, 0, 0.003)), 0.046, 0.011, Rect2(0, 24, 64, 12))
	_label(radio, 0.11, 0.09, "MAN FREQ")
	y -= 0.11
	var audio := _panel(xf_base * T(Vector3(0.0, y - 0.045, 0.001)), 0.22, 0.09, "AUDIO 1", CONSOLE_COL)
	for i in 4:
		var names := ["COMM 1", "COMM 2", "MSL", "TF"]
		_knob(audio, 0.03 + i * 0.054, 0.055, "audio_%d" % i, "Ses: " + names[i], names[i], 6, 0.0075, 4.0)
	y -= 0.09
	var elec := _panel(xf_base * T(Vector3(0.0, y - 0.05, 0.001)), 0.22, 0.1, "ELEC", CONSOLE_COL)
	_toggle(elec, 0.04, 0.055, "main_pwr", "MAIN PWR (OFF / BATT / MAIN)", "MAIN PWR", ["OFF", "BATT", "MAIN"], false, true)
	_button(elec, 0.1, 0.05, "elec_caution_reset", "ELEC CAUTION RESET", "CAUTN\nRESET", 0.022, 0.014)
	_lamp(elec, 0.16, 0.035, "flcs_pmg", Color(1.0, 0.7, 0.15), 0.024, 0.008, "")
	_label(elec, 0.16, 0.047, "FLCS PMG")
	_lamp(elec, 0.16, 0.062, "main_gen", Color(1.0, 0.7, 0.15), 0.024, 0.008, "")
	_label(elec, 0.16, 0.074, "MAIN GEN")
	y -= 0.1
	var ext := _panel(xf_base * T(Vector3(0.0, y - 0.05, 0.001)), 0.22, 0.1, "EXT LIGHTING", CONSOLE_COL)
	_toggle(ext, 0.035, 0.055, "anticoll", "Çarpışma önleyici ışık", "ANTI-COLL", ["OFF", "ON"])
	_toggle(ext, 0.09, 0.055, "nav_lights", "Seyrüsefer ışıkları (N)", "POSITION", ["OFF", "STEADY", "FLASH"])
	_knob(ext, 0.155, 0.055, "form_lights", "Formasyon ışıkları", "FORM", 6, 0.008, 4.0)
	_toggle(ext, 0.2, 0.055, "master_light", "Dış ışık ana anahtar", "MASTER", ["OFF", "NORM"])


func _build_throttle(qp: Dictionary) -> void:
	# gaz kolu: konsol altında pivot, öne itince AB
	var it := Interactable.new()
	it.id = "throttle"
	it.label = "Gaz kolu (sürükle / teker / Shift-Ctrl)"
	it.kind = Interactable.Kind.DRAG
	var base: Transform3D = qp.xf * _at(qp, 0.11, 0.12, 0.0)
	it.transform = Transform3D(Basis.IDENTITY, (base * Vector3.ZERO) + Vector3(0, -0.165, 0))
	add_child(it)
	var mv := Node3D.new()
	it.add_child(mv)
	throttle_node = mv
	var k := MeshKit.new()
	var grey := Color(0.17, 0.17, 0.18)
	k.box(T(Vector3(0, 0.1, 0)), Vector3(0.016, 0.2, 0.022), METAL.darkened(0.45), 0.003)
	# kavrama gövdesi (ergonomik blok)
	k.box(T(Vector3(0.0, 0.215, -0.005), Vector3(-10, 0, 0)), Vector3(0.05, 0.055, 0.075), grey, 0.012)
	k.box(T(Vector3(0.022, 0.235, -0.01), Vector3(-10, 0, 0)), Vector3(0.012, 0.035, 0.06), grey.darkened(0.15), 0.004)
	# düğmeler: mikrofon, menzil kontrol, imleç
	k.box(T(Vector3(0.0, 0.248, -0.04), Vector3(-10, 0, 0)), Vector3(0.012, 0.008, 0.012), Color(0.35, 0.35, 0.36), 0.002)
	k.cyl(T(Vector3(-0.012, 0.245, 0.0), Vector3.ZERO), 0.005, 0.008, 8, Color(0.08, 0.08, 0.08))
	k.box(T(Vector3(0.026, 0.215, -0.03), Vector3(-10, 0, 0)), Vector3(0.006, 0.01, 0.014), Color(0.45, 0.45, 0.45), 0.002)
	k.box(T(Vector3(-0.026, 0.22, -0.025), Vector3(-10, 0, 0)), Vector3(0.006, 0.012, 0.012), Color(0.3, 0.3, 0.3), 0.002)
	it.meshes.append(_mesh_node(mv, k, mat_vc))
	it.moving = mv
	it.pose_rot = [Vector3.ZERO]
	it.pick_box = AABB(Vector3(-0.035, 0.18, -0.05), Vector3(0.07, 0.08, 0.09))
	_register(it)
	# hava freni anahtarı (kavrama üzerinde, ayrı etkileşimli)
	var sb := Interactable.new()
	sb.id = "speedbrake"
	sb.label = "Hava freni anahtarı (B)"
	sb.kind = Interactable.Kind.TOGGLE
	sb.positions = 2
	sb.position = Vector3(0.03, 0.225, -0.012)
	sb.rotation = Vector3(0, PI * 0.5, 0)
	mv.add_child(sb)
	var smv := Node3D.new()
	sb.add_child(smv)
	var sk := MeshKit.new()
	sk.box(T(Vector3(0, 0, 0.004)), Vector3(0.006, 0.016, 0.006), Color(0.55, 0.55, 0.56), 0.0015)
	sb.meshes.append(_mesh_node(smv, sk, mat_metal))
	sb.moving = smv
	sb.pose_pos = [Vector3(0, -0.004, 0), Vector3(0, 0.004, 0)]
	sb.pick_box = AABB(Vector3(-0.01, -0.015, -0.002), Vector3(0.02, 0.03, 0.016))
	_register(sb)
	# sol el: gaz kolunu kavrar
	left_hand = Node3D.new()
	mv.add_child(left_hand)
	_glove(left_hand, T(Vector3(0.0, 0.222, -0.004), Vector3(-10, 0, 0)), true)


func _glove(parent: Node3D, xf: Transform3D, left: bool) -> void:
	## Kavramayı saran eldiven: `xf` kavrama merkezinde, -Z ileri, +Y yukarı.
	## Avuç dış yanda, dört parmak kavramanın önünü sarar, başparmak üstte, manşet arkada.
	var k := MeshKit.new()
	var g := Color(0.3, 0.32, 0.2)
	var gd := g.darkened(0.25)
	var s := -1.0 if left else 1.0  # avucun bulunduğu yan (sol el dışta = -X)
	# avuç + elin sırtı
	k.box(xf * T(Vector3(s * 0.02, 0.006, 0.01)), Vector3(0.026, 0.07, 0.075), g, 0.011)
	k.box(xf * T(Vector3(s * 0.006, 0.03, 0.012)), Vector3(0.05, 0.022, 0.07), g.lightened(0.03), 0.009)
	# dört parmak: kavramanın önünde, iç yana doğru kıvrık
	for i in 4:
		var y := 0.024 - i * 0.017
		k.box(xf * T(Vector3(s * 0.006, y, -0.03), Vector3(0, 0, 0)), Vector3(0.05, 0.015, 0.018), g, 0.006)
		k.box(xf * T(Vector3(-s * 0.022, y, -0.018), Vector3(0, s * 35.0, 0)), Vector3(0.016, 0.014, 0.026), g.lightened(0.05), 0.005)
		k.box(xf * T(Vector3(s * 0.006, y - 0.0075, -0.03)), Vector3(0.05, 0.0015, 0.019), gd)
	# başparmak üstte (düğmelere uzanır)
	k.box(xf * T(Vector3(-s * 0.004, 0.05, -0.012), Vector3(-30, 0, s * 15.0)), Vector3(0.017, 0.016, 0.04), g, 0.006)
	# manşet (bilek)
	k.box(xf * T(Vector3(s * 0.016, -0.004, 0.058)), Vector3(0.05, 0.06, 0.04), gd, 0.01)
	# avuç içi deri yaması ve dikiş
	k.box(xf * T(Vector3(s * 0.0335, 0.0, 0.01)), Vector3(0.002, 0.05, 0.055), Color(0.4, 0.31, 0.2))
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(mat_fabric)
	parent.add_child(mi)


# =================================================================== sağ konsol
func _build_right_console() -> void:
	var top := -0.5
	var xf_base := T(Vector3(0.41, top, 0.0), Vector3(-90, 0, 0))
	kit.box(T(Vector3(0.41, top - 0.03, -0.15)), Vector3(0.23, 0.05, 0.98), Color(0.13, 0.135, 0.14), 0.006)
	# ön: yan dirgen tabanı paneli
	var sp := _panel(xf_base * T(Vector3(0.0, 0.43, 0.001)), 0.22, 0.24, "", CONSOLE_COL)
	_label(sp, 0.11, 0.008, "FLCS")
	_rect_line(sp, 0.03, 0.03, 0.09, 0.09, Color(0.05, 0.05, 0.05))
	_toggle(sp, 0.18, 0.05, "snsr_fcr", "Radar (FCR) gücü", "FCR", ["OFF", "FCR"])
	_toggle(sp, 0.18, 0.11, "snsr_rdr_alt", "Radar altimetre", "RDR ALT", ["OFF", "STBY", "RDR ALT"])
	_toggle(sp, 0.18, 0.17, "snsr_hdpt", "Hardpoint sensör gücü", "HDPT", ["OFF", "ON"])
	_build_stick(sp)
	# kol dayanağı
	kit.box(T(Vector3(0.38, top + 0.03, -0.08)), Vector3(0.1, 0.05, 0.26), Color(0.09, 0.085, 0.08), 0.015)
	kit.box(T(Vector3(0.38, top + 0.058, -0.08)), Vector3(0.085, 0.01, 0.24), Color(0.14, 0.12, 0.1), 0.004)

	var y := 0.43 - 0.12 - 0.005
	var hud := _panel(xf_base * T(Vector3(0.0, y - 0.055, 0.001)), 0.22, 0.11, "HUD", CONSOLE_COL)
	_toggle(hud, 0.03, 0.05, "hud_power", "HUD gücü (H)", "HUD", ["OFF", "ON"])
	_toggle(hud, 0.07, 0.05, "hud_scales", "HUD ölçekleri", "SCALES", ["OFF", "VAH", "VV/VAH"])
	_toggle(hud, 0.11, 0.05, "hud_fpm", "Uçuş yolu işareti", "FPM", ["OFF", "FPM", "ATT/FPM"])
	_toggle(hud, 0.15, 0.05, "hud_speed", "HUD hız tipi", "VELOCITY", ["GND", "TAS", "CAS"])
	_toggle(hud, 0.19, 0.05, "hud_alt", "HUD irtifa tipi", "ALT", ["BARO", "AUTO", "RADAR"])
	_toggle(hud, 0.07, 0.092, "hud_brt", "HUD parlaklık modu", "BRT", ["NIGHT", "AUTO", "DAY"])
	_knob(hud, 0.16, 0.088, "hud_bright", "HUD parlaklığı", "SYM BRT", 6, 0.008, 3.6)
	y -= 0.11
	var light := _panel(xf_base * T(Vector3(0.0, y - 0.05, 0.001)), 0.22, 0.1, "INTERIOR LIGHTING", CONSOLE_COL)
	_knob(light, 0.032, 0.058, "light_console", "Konsol arka aydınlatması", "CONSOLES", 5, 0.0085, 3.6)
	_knob(light, 0.082, 0.058, "light_inst", "Gösterge paneli aydınlatması", "INST PNL", 5, 0.0085, 3.6)
	_knob(light, 0.132, 0.058, "light_flood", "Taşkın (flood) aydınlatma", "FLOOD", 5, 0.0085, 3.6)
	_toggle(light, 0.185, 0.058, "mal_ind", "Uyarı ışıkları testi", "MAL & IND", ["BRT", "DIM"])
	y -= 0.1
	var av := _panel(xf_base * T(Vector3(0.0, y - 0.05, 0.001)), 0.22, 0.1, "AVIONIC POWER", CONSOLE_COL)
	var avs := ["MMC", "ST STA", "MFD", "UFC", "GPS", "DL"]
	for i in avs.size():
		_toggle(av, 0.022 + i * 0.035, 0.055, "av_" + avs[i].to_lower().replace(" ", "_"), "Avyonik: " + avs[i], avs[i], ["OFF", avs[i]])
	y -= 0.1
	var env := _panel(xf_base * T(Vector3(0.0, y - 0.05, 0.001)), 0.22, 0.1, "AIR COND", CONSOLE_COL)
	_knob(env, 0.04, 0.058, "air_temp", "Kabin sıcaklığı", "TEMP", 7, 0.009, 4.2)
	_knob(env, 0.1, 0.058, "air_source", "Hava kaynağı", "AIR SOURCE", 5, 0.009, 3.0)
	_gauge(env, 0.165, 0.055, 0.02, "cabin")
	y -= 0.1
	var oxy := _panel(xf_base * T(Vector3(0.0, y - 0.05, 0.001)), 0.22, 0.1, "OXYGEN", CONSOLE_COL)
	_toggle(oxy, 0.035, 0.058, "oxy_supply", "Oksijen beslemesi", "SUPPLY", ["OFF", "ON", "PBG"], false, true)
	_toggle(oxy, 0.085, 0.058, "oxy_dil", "Oksijen karışımı", "DILUTER", ["NORM", "100%"])
	_toggle(oxy, 0.135, 0.058, "oxy_emerg", "Acil oksijen", "EMERG", ["NORM", "TEST", "EMERG"])
	_lamp(oxy, 0.185, 0.058, "oxy_flow", Color(0.85, 0.9, 0.3), 0.018, 0.018)
	_label(oxy, 0.185, 0.078, "FLOW")
	# kanopi kolu (sağ ray üzerinde)
	var cp := _panel(T(Vector3(0.48, -0.3, 0.12), Vector3(0, -90, 0)), 0.16, 0.06, "CANOPY", Color(0.18, 0.18, 0.19))
	var it := Interactable.new()
	it.id = "canopy_handle"
	it.label = "Kanopi kolu (K) — yalnız yerde"
	it.kind = Interactable.Kind.LEVER
	it.positions = 2
	it.transform = _at(cp, 0.08, 0.035)
	(cp.node as Node3D).add_child(it)
	var mv := Node3D.new()
	it.add_child(mv)
	var hk := MeshKit.new()
	hk.box(T(Vector3(0.0, 0, 0.012)), Vector3(0.1, 0.014, 0.012), Color(0.85, 0.75, 0.1), 0.003)
	for i in 5:
		hk.box(T(Vector3(-0.04 + i * 0.02, 0, 0.0185)), Vector3(0.008, 0.0142, 0.001), Color(0.05, 0.05, 0.05))
	it.meshes.append(_mesh_node(mv, hk, mat_vc))
	it.moving = mv
	it.pose_rot = [Vector3.ZERO, Vector3(0, 0, -0.6)]
	it.pick_box = AABB(Vector3(-0.06, -0.015, 0.0), Vector3(0.12, 0.03, 0.03))
	_register(it)


func _build_stick(sp: Dictionary) -> void:
	var base: Transform3D = sp.xf * _at(sp, 0.075, 0.075, 0.0)
	mkit.lathe(base * T(Vector3(0, 0, 0.0), AXIS_Z), [Vector2(0.035, 0.0), Vector2(0.03, 0.01), Vector2(0.014, 0.018), Vector2(0.0, 0.018)], 12, Color(0.12, 0.12, 0.12))
	stick_node = Node3D.new()
	stick_node.transform = Transform3D(Basis.IDENTITY, base * Vector3(0, 0, 0.012))
	add_child(stick_node)
	var k := MeshKit.new()
	var grey := Color(0.14, 0.14, 0.15)
	# F-16 yan dirgeni: kısa, öne-dışa eğik ergonomik kabza
	k.cyl(T(Vector3(0, 0.02, 0)), 0.011, 0.04, 8, Color(0.08, 0.08, 0.08))
	k.box(T(Vector3(0, 0.075, -0.004), Vector3(-12, 0, -8)), Vector3(0.038, 0.09, 0.045), grey, 0.012)
	k.box(T(Vector3(0, 0.125, -0.012), Vector3(-25, 0, -8)), Vector3(0.042, 0.03, 0.055), grey.lightened(0.04), 0.012)
	# tetik
	k.box(T(Vector3(0, 0.08, -0.03), Vector3(10, 0, 0)), Vector3(0.012, 0.03, 0.008), Color(0.08, 0.08, 0.08), 0.002)
	# pickle (kırmızı), trim şapkası, TMS/DMS
	k.cyl(T(Vector3(-0.008, 0.142, -0.022), Vector3(-25, 0, 0)), 0.006, 0.006, 8, Color(0.75, 0.08, 0.06))
	k.box(T(Vector3(0.01, 0.142, -0.005), Vector3(-25, 0, 0)), Vector3(0.008, 0.006, 0.008), Color(0.4, 0.4, 0.4), 0.0015)
	k.box(T(Vector3(0.012, 0.135, -0.03), Vector3(-25, 0, 0)), Vector3(0.007, 0.006, 0.007), Color(0.25, 0.25, 0.25), 0.0015)
	k.box(T(Vector3(-0.02, 0.11, -0.012)), Vector3(0.006, 0.01, 0.01), Color(0.3, 0.3, 0.3), 0.0015)
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(mat_vc)
	stick_node.add_child(mi)
	right_hand = Node3D.new()
	stick_node.add_child(right_hand)
	_glove(right_hand, T(Vector3(0.0, 0.085, 0.0), Vector3(-12, 0, -8)), false)


# =================================================================== koltuk ve pilot
func _build_seat() -> void:
	var seat := Color(0.16, 0.17, 0.15)
	var cush := Color(0.12, 0.13, 0.1)
	# koltuk kovası yanları
	for s in [-1.0, 1.0]:
		kit.box(T(Vector3(s * 0.25, -0.88, -0.1)), Vector3(0.03, 0.2, 0.55), seat, 0.008)
		kit.box(T(Vector3(s * 0.235, -0.6, 0.13), Vector3(-20, 0, 0)), Vector3(0.03, 0.55, 0.06), seat, 0.01)
		# yan tutamaklar / emniyet kemeri ayar kolları
		kit.box(T(Vector3(s * 0.27, -0.8, -0.3)), Vector3(0.02, 0.03, 0.08), Color(0.25, 0.25, 0.25), 0.004)
	# oturak minderi
	kit.box(T(Vector3(0, -0.89, -0.12)), Vector3(0.46, 0.07, 0.5), cush, 0.02)
	# sırt minderi (20° yatık)
	kit.box(T(Vector3(0, -0.4, 0.21), Vector3(-20, 0, 0)), Vector3(0.44, 0.95, 0.07), cush, 0.02)
	# baş dayanağı / paraşüt paketi
	kit.box(T(Vector3(0, 0.07, 0.26), Vector3(-20, 0, 0)), Vector3(0.3, 0.3, 0.16), Color(0.2, 0.22, 0.17), 0.02)
	kit.box(T(Vector3(0, 0.07, 0.175), Vector3(-20, 0, 0)), Vector3(0.22, 0.2, 0.012), Color(0.14, 0.15, 0.12), 0.004)
	# ejection uyarı üçgeni (kırmızı) baş dayanağında
	kit.extrude(T(Vector3(0.11, 0.13, 0.17), Vector3(-20, 0, 0)), PackedVector2Array([Vector2(-0.025, -0.02), Vector2(0.025, -0.02), Vector2(0, 0.022)]), 0.004, Color(0.75, 0.12, 0.08))
	# fırlatma kolu: koltuk önünde sarı-siyah çizgili D halkası
	var it := Interactable.new()
	it.id = "eject"
	it.label = "Fırlatma kolu (emniyetli — simülasyonda devre dışı)"
	it.kind = Interactable.Kind.BUTTON
	it.position = Vector3(0, -0.83, -0.385)
	add_child(it)
	var mv := Node3D.new()
	it.add_child(mv)
	var ek := MeshKit.new()
	var n := 12
	for i in n:
		var a0 := PI * i / n
		var a1 := PI * (i + 1) / n
		var p0 := Vector3(cos(a0) * 0.06, 0.0, -sin(a0) * 0.05)
		var p1 := Vector3(cos(a1) * 0.06, 0.0, -sin(a1) * 0.05)
		var col := Color(0.95, 0.78, 0.08) if i % 2 == 0 else Color(0.05, 0.05, 0.05)
		var mid := (p0 + p1) * 0.5
		var dir := (p1 - p0)
		var b := Basis.looking_at(dir.normalized(), Vector3.UP)
		ek.box(Transform3D(b, mid), Vector3(0.014, 0.014, dir.length() + 0.002), col, 0.003)
	it.meshes.append(_mesh_node(mv, ek, mat_vc))
	it.moving = mv
	it.pose_pos = [Vector3.ZERO]
	it.pick_box = AABB(Vector3(-0.07, -0.02, -0.06), Vector3(0.14, 0.04, 0.07))
	_register(it)
	# acil oksijen halkası (yeşil), koltuğun sol yanında
	kit.lathe(T(Vector3(-0.275, -0.82, -0.2), Vector3(0, 0, 90)), [Vector2(0.016, -0.003), Vector2(0.02, 0.0), Vector2(0.016, 0.003)], 10, Color(0.2, 0.45, 0.2))


func _build_pilot() -> void:
	var suit := Color(0.33, 0.35, 0.24)
	var gsuit := Color(0.27, 0.3, 0.2)
	var k := MeshKit.new()
	# gövde (yelek + koşum), aşağı bakınca görünür
	k.box(T(Vector3(0, -0.47, 0.04), Vector3(-20, 0, 0)), Vector3(0.38, 0.48, 0.2), Color(0.27, 0.29, 0.2), 0.04)
	k.box(T(Vector3(0, -0.245, 0.08), Vector3(-20, 0, 0)), Vector3(0.42, 0.05, 0.2), suit, 0.02)
	# koşum kayışları
	for s in [-1.0, 1.0]:
		k.box(T(Vector3(s * 0.09, -0.4, -0.055), Vector3(-20, 0, s * 8)), Vector3(0.045, 0.4, 0.012), Color(0.55, 0.5, 0.36), 0.003)
	mkit.box(T(Vector3(0, -0.55, -0.07), Vector3(-20, 0, 0)), Vector3(0.07, 0.05, 0.02), METAL, 0.004)
	# oksijen hortumu (tırtıllı) göğüsten sol konsola
	for i in 9:
		var t := float(i) / 8.0
		var pp := Vector3(-0.03, -0.17, -0.12).lerp(Vector3(-0.22, -0.56, -0.02), t) + Vector3(0, 0, -sin(t * PI) * 0.05)
		k.cyl(T(pp, Vector3(60, 0, 30)), 0.017, 0.045, 8, Color(0.12, 0.13, 0.11) if i % 2 == 0 else Color(0.17, 0.18, 0.15))
	# bacaklar: uyluk (anti-G pantolonu), diz, baldır, bot
	for s in [-1.0, 1.0]:
		var hip := Vector3(s * 0.11, -0.8, -0.12)
		var knee := Vector3(s * 0.135, -0.64, -0.56)
		var ankle := Vector3(s * 0.15, -0.97, -0.86)
		_limb(k, hip, knee, Vector2(0.15, 0.14), gsuit, 0.035)
		_limb(k, knee, ankle, Vector2(0.11, 0.11), suit, 0.03)
		k.sphere(T(knee), 0.068, 4, 8, gsuit.lightened(0.05))
		# G-suit cep ve fermuar detayları
		k.box(T(hip.lerp(knee, 0.55) + Vector3(s * 0.065, 0.02, 0), Vector3(0, 0, 0)), Vector3(0.012, 0.06, 0.16), gsuit.darkened(0.2), 0.004)
		k.box(T(hip.lerp(knee, 0.45) + Vector3(0, 0.068, 0), Vector3(-20, 0, 0)), Vector3(0.09, 0.006, 0.15), gsuit.darkened(0.12))
		# bot
		k.box(T(ankle + Vector3(0, -0.04, -0.05), Vector3(-25, 0, 0)), Vector3(0.1, 0.09, 0.24), Color(0.07, 0.065, 0.06), 0.015)
	# diz tahtası (sağ uyluk): kâğıt + kıskaç
	var kb := Vector3(0.13, -0.665, -0.38)
	k.box(T(kb, Vector3(-70, 0, 0)), Vector3(0.12, 0.17, 0.008), Color(0.2, 0.2, 0.2), 0.003)
	var mi := MeshInstance3D.new()
	mi.name = "Pilot"
	mi.mesh = k.commit(mat_fabric)
	add_child(mi)
	var kp := _panel(T(kb + Vector3(0, 0.006, 0.0), Vector3(-70, 0, 0)) * T(Vector3(0, 0, 0.0045)), 0.11, 0.155, "", Color(0.85, 0.84, 0.78))
	var lines := ["MSN 1 - CAP", "STPT  HDG  ALT", "1 RWY  360   12", "2 WP1  045  3000", "3 ORB  090  6000", "BINGO 2500", "JOKER 3500", "UHF 305.00", "VHF 121.50", "TACAN 76X"]
	for i in lines.size():
		var r: Rect2i = kp.r
		PixelFont.blit_text(atlas.albedo, r.position.x + 4, r.position.y + 5 + i * 9, lines[i], Color(0.12, 0.12, 0.2))
	kit.box(T(kb + Vector3(0, 0.03, -0.065), Vector3(-70, 0, 0)), Vector3(0.06, 0.012, 0.012), METAL.darkened(0.3), 0.003)
	# kollar: omuzdan dirseğe sabit, dirsekten bileğe ele bağlı (her karede hizalanır)
	for s in [-1.0, 1.0]:
		var shoulder := Vector3(s * 0.2, -0.27, 0.11)
		var elbow := Vector3(s * 0.34, -0.5, 0.02) if s < 0.0 else Vector3(0.37, -0.42, 0.06)
		var ak := MeshKit.new()
		_limb(ak, shoulder, elbow, Vector2(0.1, 0.1), suit, 0.03)
		var ami := MeshInstance3D.new()
		ami.mesh = ak.commit(mat_fabric)
		add_child(ami)
		var fk := MeshKit.new()
		fk.box(T(Vector3(0, 0, -0.5)), Vector3(0.085, 0.085, 1.0), suit, 0.025)
		var fmi := MeshInstance3D.new()
		fmi.mesh = fk.commit(mat_fabric)
		add_child(fmi)
		_arms.append([fmi, elbow, left_hand if s < 0.0 else right_hand])


func _limb(k: MeshKit, a: Vector3, b: Vector3, thick: Vector2, col: Color, bevel: float) -> void:
	var d := b - a
	var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.FORWARD
	var basis := Basis.looking_at(d.normalized(), up)
	k.box(Transform3D(basis, (a + b) * 0.5), Vector3(thick.x, thick.y, d.length() + thick.y * 0.3), col, bevel)


func _update_arms() -> void:
	for a in _arms:
		var mi: MeshInstance3D = a[0]
		var elbow: Vector3 = a[1]
		var hand: Node3D = a[2]
		if hand == null:
			continue
		var wrist := to_local(hand.global_transform * Vector3(-0.016 if hand == left_hand else 0.016, 0.215 if hand == left_hand else 0.075, 0.075))
		var d := wrist - elbow
		if d.length() < 0.01:
			continue
		var b := Basis.looking_at(d.normalized(), Vector3.UP)
		mi.transform = Transform3D(b.scaled(Vector3(1, 1, d.length())), elbow)


# =================================================================== kanopi
func _build_canopy() -> void:
	canopy_node = Node3D.new()
	canopy_node.name = "Canopy"
	canopy_node.position = Vector3(0, -0.25, 1.2)  # menteşe arkada
	add_child(canopy_node)
	var off := Vector3(0, 0.25, -1.2)
	var sections := [
		[-1.18, -0.16, 0.3, 0.05],
		[-1.0, -0.2, 0.42, 0.28],
		[-0.7, -0.25, 0.5, 0.5],
		[-0.3, -0.25, 0.54, 0.62],
		[0.1, -0.25, 0.55, 0.66],
		[0.5, -0.25, 0.53, 0.6],
		[0.9, -0.25, 0.46, 0.46],
		[1.3, -0.25, 0.34, 0.22],
	]
	var shifted := []
	for s in sections:
		shifted.append([s[0] + off.z, s[1] + off.y, s[2], s[3]])
	var gk := MeshKit.new()
	gk.loft(Transform3D.IDENTITY, shifted, 22, Color.WHITE, PI, 0.0)
	var glass := ShaderMaterial.new()
	glass.shader = load("res://assets/shaders/spatial_fx_canopy.gdshader")
	var gmi := MeshInstance3D.new()
	gmi.name = "Glass"
	gmi.mesh = gk.commit(glass)
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	canopy_node.add_child(gmi)
	# kanopi çerçevesi: yan raylar + arka kemer (koltuk arkasında) + ayna kolları
	var fk := MeshKit.new()
	var fc := Color(0.14, 0.145, 0.15)
	for s in [-1.0, 1.0]:
		fk.box(T(Vector3(s * 0.535, -0.235 + off.y, -0.1 + off.z)), Vector3(0.05, 0.035, 2.5), fc, 0.008)
	var arch := [[0.5 + off.z, -0.25 + off.y, 0.535, 0.61], [0.56 + off.z, -0.25 + off.y, 0.53, 0.6]]
	fk.loft(Transform3D.IDENTITY, arch, 18, fc, PI, 0.0)
	var arch_in := [[0.56 + off.z, -0.25 + off.y, 0.49, 0.555], [0.5 + off.z, -0.25 + off.y, 0.495, 0.56]]
	fk.loft(Transform3D.IDENTITY, arch_in, 18, fc.darkened(0.2), PI, 0.0)
	# arka kemerdeki tutamak ve kanopi kilidi
	fk.box(T(Vector3(0, 0.33 + off.y, 0.52 + off.z)), Vector3(0.12, 0.02, 0.03), Color(0.75, 0.62, 0.1), 0.004)
	# dikiz aynaları (3): ön üstte cam iç yüzeyine bağlı
	for m in [[0.0, 0.33, -0.48, 0.0], [-0.32, 0.18, -0.42, 30.0], [0.32, 0.18, -0.42, -30.0]]:
		var mp := Vector3(m[0], m[1], m[2]) + off
		fk.box(T(mp + Vector3(0, 0.03, 0)), Vector3(0.01, 0.05, 0.01), fc)
		fk.box(T(mp, Vector3(15, m[3], 0)), Vector3(0.11, 0.035, 0.012), Color(0.1, 0.1, 0.1), 0.003)
	var fmi := MeshInstance3D.new()
	fmi.mesh = fk.commit(mat_vc)
	canopy_node.add_child(fmi)
	var mk := MeshKit.new()
	for m in [[0.0, 0.33, -0.48, 0.0], [-0.32, 0.18, -0.42, 30.0], [0.32, 0.18, -0.42, -30.0]]:
		var mp := Vector3(m[0], m[1], m[2]) + off
		mk.quad(T(mp + Vector3(0, 0, 0.0065), Vector3(15, m[3], 0)), 0.1, 0.028, Color(0.75, 0.78, 0.8))
	var mirror := StandardMaterial3D.new()
	mirror.vertex_color_use_as_albedo = true
	mirror.metallic = 1.0
	mirror.roughness = 0.08
	var mmi := MeshInstance3D.new()
	mmi.mesh = mk.commit(mirror)
	canopy_node.add_child(mmi)


# =================================================================== etkileşim
## Tüm kumandaların sinyalini bağlar.
func connect_interactables(cb: Callable) -> void:
	for it in interactables:
		it.activated.connect(cb)


## Işın ile en yakın kumandayı seçer.
func pick(origin: Vector3, dir: Vector3) -> Interactable:
	var best: Interactable = null
	var best_t := 1.2
	for it in interactables:
		if not it.is_visible_in_tree():
			continue
		var t := it.ray_hit(origin, dir)
		if t >= 0.0 and t < best_t:
			best_t = t
			best = it
	return best


## Klavye kısayolu ile bir kumandayı çalıştırır (animasyon dahil).
func press(id: String, dir := 1) -> void:
	var it: Interactable = by_id.get(id)
	if it == null:
		return
	it.click(dir)


## Değeri zorla ayarlar (komut satırı/test).
func force_value(id: String, v: int) -> void:
	var it: Interactable = by_id.get(id)
	if it:
		it.set_value(v)


## Gaz kolu sürükleme: fare dikey hareketi gaz oranını değiştirir.
func drag(it: Interactable, rel: Vector2) -> void:
	if it.id == "throttle":
		ac.fm.throttle = clampf(ac.fm.throttle - rel.y * 0.004, 0.0, 1.0)


## Fare tekerleği: düğmeleri döndürür, gaz kolunu kademeli iter.
func wheel(it: Interactable, dir: int) -> void:
	if it.id == "throttle":
		ac.fm.throttle = clampf(ac.fm.throttle + dir * 0.05, 0.0, 1.0)
	else:
		it.click(dir)


## Kumanda değişince sistem durumunu günceller; oyuncuya gösterilecek kısa mesaj döner.
func apply_control(it: Interactable, v: int) -> String:
	var fm := ac.fm
	match it.id:
		"gear_handle":
			if not fm.on_ground or v == 1:
				fm.gear_down = v == 1
			else:
				it.set_value(1, false)
				return "Yerde iniş takımı kaldırılamaz (WOW kilidi)"
			return "İniş takımı: " + ("AŞAĞI" if v == 1 else "YUKARI")
		"alt_flaps":
			fm.flaps_down = v == 1
			return "Flaplar: " + ("AÇIK" if v == 1 else "NORMAL")
		"speedbrake":
			fm.airbrake_open = v == 1
			return "Hava freni: " + ("AÇIK" if v == 1 else "KAPALI")
		"parking_brake":
			fm.parking_brake = v == 1
			return "Park freni: " + ("ÇEKİLİ" if v == 1 else "BIRAKILDI")
		"landing_light":
			ac.landing_light = v
			return "Işık: " + ["KAPALI", "TAKSİ", "İNİŞ"][v]
		"master_arm":
			ac.master_arm = v
			return "MASTER ARM: " + ["OFF", "SIM", "ARM"][v]
		"main_pwr":
			ac.main_power = v
			return "Ana güç: " + ["KAPALI", "BATARYA", "ANA"][v]
		"hud_power":
			ac.hud_on = v == 1
			return "HUD " + ("AÇIK" if v == 1 else "KAPALI")
		"hud_bright", "hud_sym":
			ac.hud_brightness = 5 - v if it.id == "hud_sym" else v
		"snsr_fcr":
			ac.fcr_on = v == 1
			return "Radar " + ("AÇIK" if v == 1 else "KAPALI")
		"fuel_master":
			fm.fuel_cutoff = v == 0
			if v == 0:
				return "FUEL MASTER KAPALI — motor yakıtsız kalıyor!"
			fm.engine_running = true
			return "FUEL MASTER açık"
		"canopy_handle":
			if not fm.on_ground:
				it.set_value(0, false)
				return "Kanopi uçuşta açılamaz"
			ac.canopy_closed = v == 0
			return "Kanopi " + ("KAPANIYOR" if v == 0 else "AÇILIYOR")
		"anticoll":
			ac.anticoll = v == 1
		"nav_lights":
			ac.nav_lights = v
		"light_console":
			ac.panel_light = v
		"light_inst":
			ac.inst_light = v
		"light_flood":
			ac.flood_light = v
		"master_caution":
			ac.master_caution = false
			return "Ana uyarı sıfırlandı"
		"eject":
			return "Fırlatma kolu emniyette (simülasyon)"
		"jfs":
			ac.jfs = v
		"eng_cont":
			ac.eng_cont = v
		"dcs_rtn":
			ac.ded_page = "CNI"
		"ab_reset":
			return "AB RESET"
		_:
			if it.id.begins_with("icp_"):
				var key := it.id.substr(4).to_upper()
				var map := {"COM1": "COM1", "COM2": "COM2", "IFF": "IFF", "LIST": "LIST", "A-A": "A-A", "A-G": "A-G", "4": "STPT", "6": "TIME", "1": "T-ILS", "2": "ALOW", "5": "CRUS"}
				if map.has(key):
					ac.ded_page = map[key]
				elif key == "RCL":
					ac.ded_page = "CNI"
				elif key == "4":
					ac.steerpoint = (ac.steerpoint % 5) + 1
			elif it.id.contains("mfd_osb_"):
				var left := it.id.begins_with("l")
				var n := int(it.id.get_slice("_", 2))
				var pages := {1: "FCR", 2: "TGP", 3: "HSD", 4: "SMS", 5: "FCS", 14: "FCR", 13: "HSD", 12: "TGP"}
				if pages.has(n):
					if left:
						ac.mfd_page_l = pages[n]
					else:
						ac.mfd_page_r = pages[n]
	return ""


## Kumandaların görünen konumlarını sistem durumuyla eşitler (sıfırlama sonrası).
func sync_from_systems() -> void:
	var fm := ac.fm
	var setv := func(id: String, v: int) -> void:
		var it: Interactable = by_id.get(id)
		if it:
			it.set_value(v, false)
	setv.call("gear_handle", 1 if fm.gear_down else 0)
	setv.call("alt_flaps", 1 if fm.flaps_down else 0)
	setv.call("speedbrake", 1 if fm.airbrake_open else 0)
	setv.call("parking_brake", 1 if fm.parking_brake else 0)
	setv.call("main_pwr", ac.main_power)
	setv.call("hud_power", 1 if ac.hud_on else 0)
	setv.call("snsr_fcr", 1 if ac.fcr_on else 0)
	setv.call("fuel_master", 0 if fm.fuel_cutoff else 1)
	setv.call("landing_light", ac.landing_light)
	setv.call("master_arm", ac.master_arm)
	setv.call("canopy_handle", 0 if ac.canopy_closed else 1)
	setv.call("anticoll", 1 if ac.anticoll else 0)
	setv.call("nav_lights", ac.nav_lights)
	setv.call("light_console", ac.panel_light)
	setv.call("light_inst", ac.inst_light)
	setv.call("light_flood", ac.flood_light)
	setv.call("hud_bright", ac.hud_brightness)
	setv.call("eng_cont", 1)
	setv.call("jfs", 1)
	setv.call("oxy_supply", 1)
	setv.call("eng_feed", 1)
	setv.call("air_source", 1)
	setv.call("snsr_rdr_alt", 2)
	setv.call("snsr_hdpt", 1)
	setv.call("hud_scales", 2)
	setv.call("hud_fpm", 2)
	setv.call("hud_speed", 2)
	setv.call("hud_alt", 1)
	setv.call("hud_brt", 2)
	setv.call("master_light", 1)
	setv.call("epu", 1)
	for n in ["mmc", "st_sta", "mfd", "ufc", "gps", "dl"]:
		setv.call("av_" + n, 1)
	for i in 4:
		setv.call("audio_%d" % i, 3)
	setv.call("uhf_mode", 1)


# =================================================================== göstergeler
## Her kare göstergeleri, ışıkları, kolları ve ekranları uçak durumuyla günceller.
func update_instruments(delta: float) -> void:
	_t += delta
	var fm := ac.fm
	var power := ac.avionics()
	var batt := ac.main_power > 0
	var kts := fm.airspeed * 1.94384
	var alt_ft := fm.position.y * 3.28084
	var vvi_fpm := fm.vertical_speed * 196.85
	var nr := func(name: String, ang: float) -> void:
		if needles.has(name):
			var n: Node3D = needles[name]
			n.rotation.z = lerp_angle(n.rotation.z, -ang, clampf(delta * 12.0, 0.0, 1.0))
	nr.call("asi", deg_to_rad(clampf(kts / 800.0, 0.0, 1.0) * 330.0))
	nr.call("alt", deg_to_rad(fmod(alt_ft, 1000.0) / 1000.0 * 360.0))
	nr.call("alt2", deg_to_rad(fmod(alt_ft, 10000.0) / 10000.0 * 360.0))
	nr.call("vvi", deg_to_rad(clampf(vvi_fpm / 6000.0, -1.0, 1.0) * 90.0))
	var rpm := lerpf(0.0, 0.7, clampf(fm.engine / 0.05, 0.0, 1.0)) + fm.engine * 0.3 if fm.engine_running else fm.engine
	nr.call("rpm", deg_to_rad(-150.0 + clampf(rpm, 0.0, 1.1) / 1.0 * 300.0 * 0.91))
	nr.call("ftit", deg_to_rad(-150.0 + clampf((420.0 + fm.engine * 560.0 - 200.0) / 1000.0, 0.0, 1.0) * 300.0) if fm.engine_running else deg_to_rad(-150.0))
	var noz := 1.0 - clampf(fm.engine / float(fm.cfg.throttle_mil), 0.0, 1.0) * 0.9
	if fm.engine > float(fm.cfg.throttle_mil):
		noz = (fm.engine - float(fm.cfg.throttle_mil)) / (1.0 - float(fm.cfg.throttle_mil))
	nr.call("noz", deg_to_rad(-90.0 + noz * 180.0))
	nr.call("oil", deg_to_rad(-120.0 + (0.45 + fm.engine * 0.2) * 240.0) if fm.engine_running else deg_to_rad(-120.0))
	var fuel_lbs := fm.fuel_kg * 2.20462
	nr.call("fuel", deg_to_rad(-150.0 + clampf(fuel_lbs * 0.55 / 6000.0, 0.0, 1.0) * 300.0))
	nr.call("fuel2", deg_to_rad(-150.0 + clampf(fuel_lbs * 0.45 / 6000.0, 0.0, 1.0) * 300.0))
	nr.call("hyd", deg_to_rad(-120.0 + (0.75 if fm.engine_running else 0.0) * 240.0))
	nr.call("hyd2", deg_to_rad(-120.0 + (0.74 if fm.engine_running else 0.0) * 240.0))
	nr.call("aoa", deg_to_rad(-150.0 + clampf(rad_to_deg(fm.alpha) / 40.0, 0.0, 1.0) * 300.0))
	nr.call("cabin", deg_to_rad(-150.0 + clampf(alt_ft / 50000.0 * 0.6, 0.0, 1.0) * 300.0))
	var tod := ac.world.hours
	nr.call("clock", deg_to_rad(fmod(tod, 12.0) / 12.0 * 360.0))
	# ADI küreleri: uçağın yönelimine ters döner
	var pitch := deg_to_rad(fm.pitch_deg())
	var bank := deg_to_rad(fm.bank_deg())
	for ball in [adi_ball, sby_ball]:
		if ball:
			ball.basis = Basis.from_euler(Vector3(0, 0, bank)) * Basis.from_euler(Vector3(-pitch, 0, 0))
	if hsi_card:
		hsi_card.rotation.z = deg_to_rad(fm.heading_deg())
	# gaz kolu ve dirgen
	if throttle_node:
		var t := fm.throttle
		throttle_node.rotation.x = lerpf(throttle_node.rotation.x, deg_to_rad(lerpf(28.0, -24.0, t)), clampf(delta * 14.0, 0.0, 1.0))
	if stick_node:
		var target := Vector3(-stick_input.y * deg_to_rad(7.0), 0, -stick_input.x * deg_to_rad(7.0))
		stick_node.rotation = stick_node.rotation.lerp(target, clampf(delta * 16.0, 0.0, 1.0))
	_update_arms()
	if canopy_node:
		canopy_node.rotation.x = deg_to_rad(38.0) * smoothstep(0.0, 1.0, ac.canopy_pos)
	# ışıklar
	var gear_locked := fm.gear_pos > 0.999
	set_lamp("gear_nose", gear_locked and batt)
	set_lamp("gear_left", gear_locked and batt)
	set_lamp("gear_right", gear_locked and batt)
	var transit := fm.gear_pos > 0.001 and fm.gear_pos < 0.999
	var gear_warn := not fm.gear_down and fm.position.y - ac.world.height_at(fm.position.x, fm.position.z) < 300.0 and kts < 190.0 and fm.vertical_speed < 0.0
	set_lamp("gear_handle", batt and (transit or (gear_warn and fmod(_t, 0.5) < 0.25)))
	var a_deg := rad_to_deg(fm.alpha)
	var aoa_show := fm.gear_pos > 0.5 and not fm.on_ground and batt
	set_lamp("aoa_hi", aoa_show and a_deg > 14.0)
	set_lamp("aoa_on", aoa_show and a_deg >= 11.0 and a_deg <= 15.0)
	set_lamp("aoa_lo", aoa_show and a_deg < 12.0)
	set_lamp("ar_nws", batt and fm.on_ground)
	var fuel_low := fuel_lbs < 1500.0
	var eng_bad := not fm.engine_running
	if (fuel_low or eng_bad or fm.stall_warning) and batt:
		if not ac.master_caution and fmod(_t, 1.0) < 0.02:
			ac.master_caution = true
	set_lamp("fuel_low", batt and fuel_low)
	set_lamp("engine", batt and eng_bad)
	set_lamp("warn", batt and (fm.stall_warning or gear_warn) and fmod(_t, 0.4) < 0.2)
	set_lamp("c_engine_fault", batt and eng_bad)
	set_lamp("c_elec_sys", batt and ac.main_power == 1)
	set_lamp("c_hook", by_id.has("hook") and (by_id["hook"] as Interactable).value == 1 and batt)
	set_lamp("c_anti_skid", batt and fm.parking_brake)
	set_lamp("c_radar_alt", batt and not ac.fcr_on)
	set_lamp("main_gen", ac.main_power == 1)
	set_lamp("flcs_pmg", ac.main_power == 0)
	set_lamp("epu_run", false)
	set_lamp("stores", batt and ac.master_arm == 2)
	set_lamp("oxy_flow", batt and fmod(_t, 4.0) < 1.6)
	set_lamp("rdy", false)
	set_lamp("disc", false)
	set_lamp("hydoil", batt and eng_bad)
	set_lamp("eng_fire", false)
	# master caution buton ışığı: arka plan buton kapağının rengi değişmez; lamba yerine emisyonu atlasta
	# aydınlatma
	var day := clampf(ac.world.sun_dir.y * 4.0 + 0.4, 0.0, 1.0)
	mat_atlas.emission_energy_multiplier = (float(ac.panel_light) / 4.0) * (0.45 + 1.1 * (1.0 - day)) if batt else 0.0
	_flood.light_energy = (float(ac.flood_light) / 4.0) * 0.8 * (0.3 + 0.7 * (1.0 - day)) if batt else 0.0
	_flood2.light_energy = (float(ac.flood_light) / 4.0) * 0.25 * (1.0 - day) if batt else 0.0
	var disp_on := power
	for m in _disp_mats:
		var e := 1.25 if disp_on else 0.0
		m.albedo_color = Color(e, e, e)
	hud_mat.albedo_color = Color(0.5, 1.0, 0.55) * (float(ac.hud_brightness) / 5.0 * 1.8 + 0.3) if (ac.hud_on and power) else Color(0, 0, 0)
	# TGP kamerası: burun altından ileri-aşağı, havaalanına kilitli
	if tgp_cam and (ac.mfd_page_l == "TGP" or ac.mfd_page_r == "TGP"):
		if tgp_vp.world_3d == null:
			tgp_vp.world_3d = get_viewport().world_3d
		var pod := ac.global_transform * Vector3(0.4, -1.2, -2.5)
		var tgt := Vector3(250, World.AIRPORT_ELEV, 150)
		if pod.distance_to(tgt) > 25000.0 or (tgt - pod).normalized().dot(-ac.global_transform.basis.z) < 0.1:
			tgt = pod + (-ac.global_transform.basis.z * 3000.0) + Vector3.DOWN * 1500.0
		tgp_cam.global_position = pod
		tgp_cam.look_at(tgt, Vector3.UP)
		tgp_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	elif tgp_vp:
		tgp_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hud_disp.queue_redraw()
	mfd_l.queue_redraw()
	mfd_r.queue_redraw()
	ded.queue_redraw()
	readouts.queue_redraw()
	mfd_l.fg.queue_redraw()
	mfd_r.fg.queue_redraw()
