class_name HeadCamera
extends Node3D
## Pilotun başı: fareyle sağa/sola/yukarı/aşağı bakar. Hedef açılara üstel yumuşatma
## ile yaklaşır; geriye bakarken baş omuz üzerinden hafifçe yana kayar ve öne eğilir
## (gerçek pilotun gövdesini çevirmesi gibi). Konum kanopi içinde bir elipsoide
## kıstırılır: kamera kokpit geometrisinin dışına çıkmaz.

var cam: Camera3D
var yaw := 0.0
var pitch := 0.0
var target_yaw := 0.0
var target_pitch := 0.0
var fov := 78.0
var fov_zoom := 38.0
var zoom := false
var yaw_limit := deg_to_rad(165.0)
var pitch_up := deg_to_rad(85.0)
var pitch_down := deg_to_rad(-72.0)
var smooth := 18.0
var sens := 0.0022
## Hafif G etkisi: yük altında baş aşağı bastırılır.
var g_offset := 0.0


## Ayarları config "camera" bölümünden uygular.
func configure(c: Dictionary) -> void:
	fov = c.get("fov_deg", fov)
	fov_zoom = c.get("fov_zoom_deg", fov_zoom)
	sens = c.get("mouse_sens", sens)
	yaw_limit = deg_to_rad(c.get("yaw_limit_deg", 165.0))
	pitch_up = deg_to_rad(c.get("pitch_up_deg", 85.0))
	pitch_down = deg_to_rad(c.get("pitch_down_deg", -72.0))
	smooth = c.get("smooth", smooth)


func _ready() -> void:
	cam = Camera3D.new()
	cam.near = 0.015
	cam.far = 90000.0
	cam.fov = fov
	add_child(cam)
	cam.current = true


## Fare hareketi (piksel cinsinden).
func look(rel: Vector2) -> void:
	var s := sens * (cam.fov / fov)
	target_yaw = clampf(target_yaw - rel.x * s, -yaw_limit, yaw_limit)
	target_pitch = clampf(target_pitch - rel.y * s, pitch_down, pitch_up)


## Bakışı doğrudan ayarlar (derece).
func set_look_deg(y: float, p: float, instant := false) -> void:
	target_yaw = clampf(deg_to_rad(y), -yaw_limit, yaw_limit)
	target_pitch = clampf(deg_to_rad(p), pitch_down, pitch_up)
	if instant:
		yaw = target_yaw
		pitch = target_pitch


## Bakışı ortalar.
func center() -> void:
	target_yaw = 0.0
	target_pitch = deg_to_rad(-17.0)


func _process(delta: float) -> void:
	var k := 1.0 - exp(-smooth * delta)
	yaw = lerpf(yaw, target_yaw, k)
	pitch = lerpf(pitch, target_pitch, k)
	var back := smoothstep(deg_to_rad(70.0), deg_to_rad(160.0), absf(yaw))
	var down := smoothstep(deg_to_rad(-20.0), deg_to_rad(-70.0), pitch)
	# geriye bakarken baş yana ve öne kayar; aşağı bakarken öne eğilir
	var off := Vector3(-signf(yaw) * 0.3 * back, 0.04 * back - g_offset, -0.12 * back - 0.07 * down)
	# kanopi içi elipsoid sınırı (yarıçaplar: x 0.36, y 0.3, z 0.4)
	var r := Vector3(0.38, 0.3, 0.4)
	var q := off / r
	if q.length() > 1.0:
		off = (q.normalized()) * r
	cam.position = off
	cam.rotation = Vector3(pitch, yaw, 0.0)
	cam.fov = lerpf(cam.fov, fov_zoom if zoom else fov, k)
