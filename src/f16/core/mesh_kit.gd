class_name MeshKit
extends RefCounted
## Prosedürel, düz gölgeli (flat-shaded) geometri üreticisi.
## Pahlı kutular, silindirler, torna (lathe) profilleri, ekstrüzyonlar ve UV'li dörtgenler
## tek bir SurfaceTool'da birleştirilir; sonuçta tek çizim çağrılı bir ArrayMesh çıkar.
## Pah yüzleri hafif açık renkle boyanır: piksel-art "aşınmış kenar" vurgusu.

var _st := SurfaceTool.new()
var _empty := true
## Pah kenarlarının ana renge göre aydınlatma miktarı.
var edge_lighten := 0.18


func _init() -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


## Boş mu (hiç üçgen eklenmedi mi)?
func is_empty() -> bool:
	return _empty


## Tek bir üçgen ekler. Sarma yönü `outward` normale göre otomatik düzeltilir
## (Godot ön yüzü saat yönünde kabul eder).
func tri(a: Vector3, b: Vector3, c: Vector3, outward: Vector3, col: Color,
		ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-16:
		return
	# Godot ön yüzü: kameradan bakınca saat yönü => çapraz çarpım içe bakar.
	if n.dot(outward) > 0.0:
		var t := b
		b = c
		c = t
		var tu := ub
		ub = uc
		uc = tu
		n = -n
	var fn := -n.normalized()
	_st.set_color(col)
	_st.set_normal(fn)
	_st.set_uv(ua)
	_st.add_vertex(a)
	_st.set_color(col)
	_st.set_normal(fn)
	_st.set_uv(ub)
	_st.add_vertex(b)
	_st.set_color(col)
	_st.set_normal(fn)
	_st.set_uv(uc)
	_st.add_vertex(c)
	_empty = false


## Dörtgen (a,b,c,d sıralı çevre) ekler.
func quad4(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3, col: Color,
		ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO, ud := Vector2.ZERO) -> void:
	tri(a, b, c, outward, col, ua, ub, uc)
	tri(a, c, d, outward, col, ua, uc, ud)


## Konveks çokgen (merkezden yelpaze) ekler.
func poly(pts: Array, outward: Vector3, col: Color) -> void:
	for i in range(1, pts.size() - 1):
		tri(pts[0], pts[i], pts[i + 1], outward, col)


## XY düzleminde, +Z'ye bakan, merkezli w x h dörtgen; `uv` atlas dikdörtgeni (0-1).
func quad(xf: Transform3D, w: float, h: float, col: Color, uv := Rect2(0, 0, 1, 1)) -> void:
	var a := xf * Vector3(-w * 0.5, h * 0.5, 0)
	var b := xf * Vector3(w * 0.5, h * 0.5, 0)
	var c := xf * Vector3(w * 0.5, -h * 0.5, 0)
	var d := xf * Vector3(-w * 0.5, -h * 0.5, 0)
	var n := xf.basis.z.normalized()
	quad4(a, b, c, d, n, col, uv.position, Vector2(uv.end.x, uv.position.y), uv.end, Vector2(uv.position.x, uv.end.y))


## Pahlı kutu. `size` tam boyut, `bevel` pah genişliği (0 = keskin kutu).
func box(xf: Transform3D, size: Vector3, col: Color, bevel := 0.0, edge_col: Variant = null) -> void:
	var h := size * 0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.9)
	var ec: Color = edge_col if edge_col != null else col.lightened(edge_lighten)
	if b <= 0.0:
		for axis in 3:
			for s in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[axis] = s
				var u := Vector3.ZERO
				var v := Vector3.ZERO
				u[(axis + 1) % 3] = 1.0
				v[(axis + 2) % 3] = 1.0
				var c := n * h[axis]
				var hu: float = h[(axis + 1) % 3]
				var hv: float = h[(axis + 2) % 3]
				var p := [c - u * hu - v * hv, c + u * hu - v * hv, c + u * hu + v * hv, c - u * hu + v * hv]
				var wp := []
				for q in p:
					wp.append(xf * q)
				quad4(wp[0], wp[1], wp[2], wp[3], xf.basis * n, col)
		return
	var i := h - Vector3(b, b, b)
	# 6 ana yüz
	for axis in 3:
		for s in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var a1 := (axis + 1) % 3
			var a2 := (axis + 2) % 3
			var pts := []
			for sg in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var p := Vector3.ZERO
				p[axis] = s * h[axis]
				p[a1] = sg[0] * i[a1]
				p[a2] = sg[1] * i[a2]
				pts.append(xf * p)
			quad4(pts[0], pts[1], pts[2], pts[3], xf.basis * n, col)
	# 12 pah kenarı
	for axis in 3:  # kenarın uzandığı eksen
		var a1 := (axis + 1) % 3
		var a2 := (axis + 2) % 3
		for s1 in [-1.0, 1.0]:
			for s2 in [-1.0, 1.0]:
				var pts := []
				for t in [-1.0, 1.0]:
					var p1 := Vector3.ZERO
					p1[axis] = t * i[axis]
					p1[a1] = s1 * h[a1]
					p1[a2] = s2 * i[a2]
					var p2 := Vector3.ZERO
					p2[axis] = t * i[axis]
					p2[a1] = s1 * i[a1]
					p2[a2] = s2 * h[a2]
					pts.append(p1)
					pts.append(p2)
				var n := Vector3.ZERO
				n[a1] = s1
				n[a2] = s2
				quad4(xf * pts[0], xf * pts[1], xf * pts[3], xf * pts[2], xf.basis * n, ec)
	# 8 köşe üçgeni
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var a := Vector3(sx * h.x, sy * i.y, sz * i.z)
				var bb := Vector3(sx * i.x, sy * h.y, sz * i.z)
				var c := Vector3(sx * i.x, sy * i.y, sz * h.z)
				tri(xf * a, xf * bb, xf * c, xf.basis * Vector3(sx, sy, sz), ec)


## Y ekseni boyunca silindir/koni, tabanı y=-h/2, tepesi y=+h/2.
func cyl(xf: Transform3D, r: float, h: float, segs: int, col: Color,
		r_top := -1.0, caps := true, cap_col: Variant = null) -> void:
	var rt := r if r_top < 0.0 else r_top
	var cc: Color = cap_col if cap_col != null else col.lightened(edge_lighten * 0.6)
	for k in segs:
		var a0 := TAU * k / segs
		var a1 := TAU * (k + 1) / segs
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var p0 := d0 * r + Vector3(0, -h * 0.5, 0)
		var p1 := d1 * r + Vector3(0, -h * 0.5, 0)
		var p2 := d1 * rt + Vector3(0, h * 0.5, 0)
		var p3 := d0 * rt + Vector3(0, h * 0.5, 0)
		var n := xf.basis * ((d0 + d1) * 0.5)
		quad4(xf * p0, xf * p1, xf * p2, xf * p3, n, col)
		if caps:
			if rt > 0.0:
				tri(xf * Vector3(0, h * 0.5, 0), xf * p2, xf * p3, xf.basis * Vector3.UP, cc)
			if r > 0.0:
				tri(xf * Vector3(0, -h * 0.5, 0), xf * p0, xf * p1, xf.basis * Vector3.DOWN, cc)


## Torna profili: `prof` (yarıçap, y) noktaları Y ekseni çevresinde döndürülür.
func lathe(xf: Transform3D, prof: Array, segs: int, col: Color, cols: Array = []) -> void:
	for j in prof.size() - 1:
		var pa: Vector2 = prof[j]
		var pb: Vector2 = prof[j + 1]
		var c: Color = cols[j] if j < cols.size() else col
		for k in segs:
			var a0 := TAU * k / segs
			var a1 := TAU * (k + 1) / segs
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var q0 := d0 * pa.x + Vector3(0, pa.y, 0)
			var q1 := d1 * pa.x + Vector3(0, pa.y, 0)
			var q2 := d1 * pb.x + Vector3(0, pb.y, 0)
			var q3 := d0 * pb.x + Vector3(0, pb.y, 0)
			var mid := (d0 + d1) * 0.5
			var dr := pb.x - pa.x
			var dy := pb.y - pa.y
			var n := mid * dy - Vector3(0, dr, 0)  # profil normali (dışa)
			if n.length_squared() < 1e-12:
				n = Vector3(0, signf(pa.y), 0)
			quad4(xf * q0, xf * q1, xf * q2, xf * q3, xf.basis * n, c)


## 2B çokgeni (XY) Z boyunca `depth` kalınlıkta ekstrüde eder (z: -depth/2..+depth/2).
func extrude(xf: Transform3D, pts: PackedVector2Array, depth: float, col: Color, side_col: Variant = null) -> void:
	var sc: Color = side_col if side_col != null else col.darkened(0.08)
	var idx := Geometry2D.triangulate_polygon(pts)
	var hz := depth * 0.5
	for t in range(0, idx.size(), 3):
		var a := pts[idx[t]]
		var b := pts[idx[t + 1]]
		var c := pts[idx[t + 2]]
		tri(xf * Vector3(a.x, a.y, hz), xf * Vector3(b.x, b.y, hz), xf * Vector3(c.x, c.y, hz), xf.basis * Vector3.BACK, col)
		tri(xf * Vector3(a.x, a.y, -hz), xf * Vector3(b.x, b.y, -hz), xf * Vector3(c.x, c.y, -hz), xf.basis * Vector3.FORWARD, col)
	var ccw := _area(pts) > 0.0
	for k in pts.size():
		var a := pts[k]
		var b := pts[(k + 1) % pts.size()]
		var e := b - a
		var n2 := Vector2(e.y, -e.x) if ccw else Vector2(-e.y, e.x)
		quad4(xf * Vector3(a.x, a.y, hz), xf * Vector3(b.x, b.y, hz), xf * Vector3(b.x, b.y, -hz), xf * Vector3(a.x, a.y, -hz),
			xf.basis * Vector3(n2.x, n2.y, 0), sc)


func _area(pts: PackedVector2Array) -> float:
	var s := 0.0
	for k in pts.size():
		var a := pts[k]
		var b := pts[(k + 1) % pts.size()]
		s += a.x * b.y - b.x * a.y
	return s * 0.5


## Eliptik kesitlerden gövde (loft). `sections`: [z, merkez_y, yarı_genişlik, yarı_yükseklik]
## dizisi, z artan sırada. `arc` kesitin ne kadarının çizileceği (TAU = tam çevre),
## `arc_start` başlangıç açısı (0 = +X yönü, PI/2 = üst).
func loft(xf: Transform3D, sections: Array, segs: int, col: Color, arc := TAU, arc_start := 0.0, cols: Array = []) -> void:
	for j in sections.size() - 1:
		var a: Array = sections[j]
		var b: Array = sections[j + 1]
		for k in segs:
			var t0 := arc_start + arc * k / segs
			var t1 := arc_start + arc * (k + 1) / segs
			var p0 := Vector3(cos(t0) * a[2], a[1] + sin(t0) * a[3], a[0])
			var p1 := Vector3(cos(t1) * a[2], a[1] + sin(t1) * a[3], a[0])
			var p2 := Vector3(cos(t1) * b[2], b[1] + sin(t1) * b[3], b[0])
			var p3 := Vector3(cos(t0) * b[2], b[1] + sin(t0) * b[3], b[0])
			var tm := (t0 + t1) * 0.5
			var n := Vector3(cos(tm), sin(tm), 0)
			var c: Color = cols[k % cols.size()] if not cols.is_empty() else col
			quad4(xf * p0, xf * p1, xf * p2, xf * p3, xf.basis * n, c)


## Düşük poligonlu küre (piksel estetiğine uygun).
func sphere(xf: Transform3D, r: float, rings: int, segs: int, col: Color) -> void:
	var prof := []
	for j in rings + 1:
		var a := PI * j / rings - PI * 0.5
		prof.append(Vector2(cos(a) * r, sin(a) * r))
	lathe(xf, prof, segs, col)


## Birleştirilmiş ArrayMesh üretir.
func commit(mat: Material = null) -> ArrayMesh:
	if _empty:
		return ArrayMesh.new()
	var m := _st.commit()
	if mat != null:
		m.surface_set_material(0, mat)
	return m


## Yardımcı: konum + derece cinsinden Euler (YXZ) dönüşüm.
static func T(pos: Vector3, rot_deg := Vector3.ZERO) -> Transform3D:
	var b := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	return Transform3D(b, pos)


## Yardımcı: verilen dönüşümü ölçekler.
static func S(xf: Transform3D, s: Vector3) -> Transform3D:
	return Transform3D(xf.basis * Basis.from_scale(s), xf.origin)
