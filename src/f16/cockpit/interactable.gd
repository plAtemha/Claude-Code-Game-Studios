class_name Interactable
extends Node3D
## Kokpitte fareyle tıklanabilen/sürüklenebilen fiziksel kumanda (anahtar, buton, düğme,
## kol). Hareketli parçası `moving` düğümüdür; animasyonu `_process` içinde yaylı
## (overshoot'lu) bir yaklaşımla oynatılır. Seçim, fizik motoru olmadan yerel AABB'ye
## karşı ışın testiyle yapılır (deterministik ve ucuz).

signal activated(it: Interactable, value: int)

enum Kind { TOGGLE, BUTTON, KNOB, LEVER, DRAG }

## Benzersiz kimlik (ör. "gear_handle"). Sistem mantığı bu kimliğe göre çalışır.
var id := ""
## Oyuncuya gösterilen isim (Türkçe açıklama).
var label := ""
var kind := Kind.TOGGLE
## Konum sayısı (TOGGLE/KNOB için); `value` 0..positions-1.
var positions := 2
var value := 0
## Seçim kutusu (yerel uzay).
var pick_box := AABB(Vector3(-0.012, -0.012, -0.012), Vector3(0.024, 0.024, 0.024))
## Animasyonlu parça ve her konumdaki dönüşü/ötelemesi.
var moving: Node3D
var pose_rot: Array = []   ## Vector3 (radyan) her konum için
var pose_pos: Array = []   ## Vector3 her konum için
## Klavye kısayolu açıklaması (araç ipucunda gösterilir).
var hotkey := ""
## Vurgulama için meshler.
var meshes: Array[MeshInstance3D] = []

var _press_t := 0.0
var _cur_rot := Vector3.ZERO
var _cur_pos := Vector3.ZERO
var _vel_rot := Vector3.ZERO
var _vel_pos := Vector3.ZERO
var _hover := false
static var hover_material: StandardMaterial3D


func _ready() -> void:
	if moving and not pose_rot.is_empty():
		_cur_rot = pose_rot[clampi(value, 0, pose_rot.size() - 1)]
	if moving and not pose_pos.is_empty():
		_cur_pos = pose_pos[clampi(value, 0, pose_pos.size() - 1)]
	_apply()


## Işın (yerel değil, dünya uzayı) bu kumandaya çarpıyor mu? Çarpma mesafesi ya da -1.
func ray_hit(origin: Vector3, dir: Vector3) -> float:
	var inv := global_transform.affine_inverse()
	var o := inv * origin
	var d := (inv.basis * dir)
	var tmin := -INF
	var tmax := INF
	for a in 3:
		if absf(d[a]) < 1e-9:
			if o[a] < pick_box.position[a] or o[a] > pick_box.end[a]:
				return -1.0
		else:
			var t1 := (pick_box.position[a] - o[a]) / d[a]
			var t2 := (pick_box.end[a] - o[a]) / d[a]
			tmin = maxf(tmin, minf(t1, t2))
			tmax = minf(tmax, maxf(t1, t2))
	if tmax < maxf(tmin, 0.0):
		return -1.0
	return maxf(tmin, 0.0)


## Fareyle tıklama. `dir` = +1 sol tık / ileri, -1 sağ tık / geri.
func click(dir := 1) -> void:
	match kind:
		Kind.TOGGLE, Kind.LEVER:
			if positions == 2:
				set_value(1 - value)
			else:
				set_value(clampi(value + dir, 0, positions - 1))
		Kind.KNOB:
			set_value(posmod(value + dir, positions))
		Kind.BUTTON:
			_press_t = 0.16
			activated.emit(self, value)
		Kind.DRAG:
			pass


## Değeri ayarlar ve sinyal yayar (sistem durumundan senkronda `emit=false`).
func set_value(v: int, emit := true) -> void:
	v = clampi(v, 0, maxi(positions - 1, 0))
	if v == value and emit:
		activated.emit(self, value)
		return
	value = v
	if emit:
		activated.emit(self, value)


## Üzerine gelme vurgusu.
func set_hover(on: bool) -> void:
	if on == _hover:
		return
	_hover = on
	if hover_material == null:
		hover_material = StandardMaterial3D.new()
		hover_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hover_material.albedo_color = Color(1.0, 0.85, 0.25, 0.35)
		hover_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hover_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		hover_material.no_depth_test = false
	for m in meshes:
		m.material_overlay = hover_material if on else null


func _process(delta: float) -> void:
	if moving == null:
		return
	var tr: Vector3 = pose_rot[clampi(value, 0, pose_rot.size() - 1)] if not pose_rot.is_empty() else Vector3.ZERO
	var tp: Vector3 = pose_pos[clampi(value, 0, pose_pos.size() - 1)] if not pose_pos.is_empty() else Vector3.ZERO
	if kind == Kind.BUTTON and _press_t > 0.0:
		_press_t -= delta
		tp = Vector3(0, 0, -0.003)
	# kritik altı sönümlü yay: anahtarlar "klik" diye yerine oturup hafif sekiyor
	var k := 900.0
	var c := 34.0
	var dt := minf(delta, 1.0 / 30.0)
	_vel_rot += ((tr - _cur_rot) * k - _vel_rot * c) * dt
	_cur_rot += _vel_rot * dt
	_vel_pos += ((tp - _cur_pos) * k - _vel_pos * c) * dt
	_cur_pos += _vel_pos * dt
	_apply()


func _apply() -> void:
	if moving == null:
		return
	moving.rotation = _cur_rot
	moving.position = _cur_pos


## Sürükleme kumandaları için hareketli parçanın doğrudan konumu (gaz kolu).
func set_drag_pose(rot: Vector3, pos: Vector3) -> void:
	pose_rot = [rot]
	pose_pos = [pos]
	value = 0
