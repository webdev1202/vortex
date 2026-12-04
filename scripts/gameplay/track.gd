extends Node3D
## Procedural race track: Catmull-Rom loop resampled into evenly spaced points,
## extruded into road, markings, barriers, neon arches, ground and a city.
## Gameplay reads pts / tangents / rights / half_width / nearest_index().

const SPACING := 4.0
const CONTROL := [
	Vector2(0, 0), Vector2(0, -140), Vector2(70, -240), Vector2(190, -270),
	Vector2(300, -210), Vector2(320, -90), Vector2(250, 10), Vector2(270, 120),
	Vector2(170, 210), Vector2(40, 190), Vector2(-70, 120), Vector2(-60, 40),
]

var half_width := 9.0
var pts := PackedVector3Array()
var tangents := PackedVector3Array()
var rights := PackedVector3Array()
var count := 0
var length := 0.0

func build() -> void:
	_sample()
	_road()
	_barriers()
	_arches()
	_start_line()
	_ground()
	_city()

func yaw_at(i: int) -> float:
	var t := tangents[i]
	return atan2(-t.x, -t.z)

func nearest_index(p: Vector3, last: int) -> int:
	var best := last
	var bd := INF
	for o in range(-20, 21):
		var i := posmod(last + o, count)
		var d := p.distance_squared_to(pts[i])
		if d < bd:
			bd = d
			best = i
	return best

func _sample() -> void:
	var cp: Array = []
	for v in CONTROL:
		cp.append(Vector3(v.x, 0.0, v.y))
	var n := cp.size()
	var dense: Array = []
	for i in n:
		var p0: Vector3 = cp[(i - 1 + n) % n]
		var p1: Vector3 = cp[i]
		var p2: Vector3 = cp[(i + 1) % n]
		var p3: Vector3 = cp[(i + 2) % n]
		for k in 24:
			dense.append(p1.cubic_interpolate(p2, p0, p3, float(k) / 24.0))
	var m := dense.size()
	var cum := PackedFloat32Array()
	cum.resize(m + 1)
	cum[0] = 0.0
	for i in m:
		cum[i + 1] = cum[i] + (dense[i] as Vector3).distance_to(dense[(i + 1) % m])
	length = cum[m]
	count = int(round(length / SPACING))
	var step := length / count
	var j := 0
	for s in count:
		var d := s * step
		while j < m - 1 and cum[j + 1] < d:
			j += 1
		var seg := cum[j + 1] - cum[j]
		var f := (d - cum[j]) / seg if seg > 0.0 else 0.0
		pts.append((dense[j] as Vector3).lerp(dense[(j + 1) % m], f))
	for i in count:
		var t := (pts[(i + 1) % count] - pts[(i - 1 + count) % count]).normalized()
		tangents.append(t)
		rights.append(t.cross(Vector3.UP).normalized())

func _m(c: Color, emis := 0.0, rough := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emis > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emis
	return m

func _strip(off_a: float, y_a: float, off_b: float, y_b: float, mat: Material, dash := 0) -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in count:
		if dash > 0 and (i % (dash * 2)) >= dash:
			continue
		var j := (i + 1) % count
		var a0 := pts[i] + rights[i] * off_a + Vector3.UP * y_a
		var b0 := pts[i] + rights[i] * off_b + Vector3.UP * y_b
		var a1 := pts[j] + rights[j] * off_a + Vector3.UP * y_a
		var b1 := pts[j] + rights[j] * off_b + Vector3.UP * y_b
		var n := (b0 - a0).cross(a1 - a0)
		if n.length() < 0.0001:
			n = Vector3.UP
		n = n.normalized()
		var base := verts.size()
		verts.append_array(PackedVector3Array([a0, b0, a1, b1]))
		norms.append_array(PackedVector3Array([n, n, n, n]))
		idx.append_array(PackedInt32Array([base, base + 1, base + 2, base + 1, base + 3, base + 2]))
	if verts.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _road() -> void:
	_strip(-half_width, 0.0, half_width, 0.0, _m(Color(0.07, 0.07, 0.09), 0.0, 0.5))
	_strip(-0.15, 0.02, 0.15, 0.02, _m(Color(1, 1, 1), 0.8), 2)
	_strip(-half_width + 0.5, 0.02, -half_width + 0.9, 0.02, _m(Color(0.1, 0.65, 1.0), 2.5))
	_strip(half_width - 0.9, 0.02, half_width - 0.5, 0.02, _m(Color(1.0, 0.2, 0.7), 2.5))

func _barriers() -> void:
	var wall := _m(Color(0.16, 0.17, 0.21), 0.0, 0.4)
	var left_glow := _m(Color(0.1, 0.65, 1.0), 3.0)
	var right_glow := _m(Color(1.0, 0.2, 0.7), 3.0)
	var o := half_width + 0.1
	_strip(-o, 0.0, -o, 1.1, wall)
	_strip(o, 0.0, o, 1.1, wall)
	_strip(-o - 0.4, 1.1, -o, 1.1, left_glow)
	_strip(o, 1.1, o + 0.4, 1.1, right_glow)

func _arch(i: int, big: bool) -> void:
	var a := Node3D.new()
	a.position = pts[i]
	a.rotation.y = yaw_at(i)
	var h := 9.0 if big else 7.0
	var col := Color(1, 1, 1) if big else Color(0.1, 0.65, 1.0)
	var mat := _m(col, 3.0)
	var dark := _m(Color(0.1, 0.1, 0.13), 0.0, 0.4)
	for s in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.7, h, 0.7)
		post.mesh = bm
		post.material_override = dark
		post.position = Vector3(s * (half_width + 1.2), h * 0.5, 0)
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		a.add_child(post)
	var beam := MeshInstance3D.new()
	var bm2 := BoxMesh.new()
	bm2.size = Vector3((half_width + 1.2) * 2.0 + 0.7, 0.6, 0.6)
	beam.mesh = bm2
	beam.material_override = mat
	beam.position = Vector3(0, h, 0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a.add_child(beam)
	add_child(a)

func _arches() -> void:
	for i in range(10, count, 22):
		_arch(i, false)

func _start_line() -> void:
	_arch(0, true)
	var img := Image.create(16, 4, false, Image.FORMAT_RGB8)
	for y in 4:
		for x in 16:
			var c := Color.WHITE if (x + y) % 2 == 0 else Color(0.05, 0.05, 0.05)
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(half_width * 2.0, 0.04, 3.0)
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pts[0] + Vector3(0, 0.03, 0)
	mi.rotation.y = yaw_at(0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _ground() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(4000, 4000)
	mi.mesh = pm
	mi.material_override = _m(Color(0.02, 0.02, 0.035), 0.0, 0.9)
	mi.position = Vector3(160, -0.05, -40)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _window_tex() -> ImageTexture:
	var img := Image.create(16, 32, false, Image.FORMAT_RGB8)
	img.fill(Color.BLACK)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for y in range(1, 30, 3):
		for x in range(1, 14, 3):
			if rng.randf() < 0.55:
				var v := rng.randf_range(0.5, 1.0)
				var c := Color(v, v, v)
				img.set_pixel(x, y, c)
				img.set_pixel(x + 1, y, c)
				img.set_pixel(x, y + 1, c)
				img.set_pixel(x + 1, y + 1, c)
	return ImageTexture.create_from_image(img)

func _min_dist(p: Vector3) -> float:
	var best := INF
	for q in pts:
		best = minf(best, p.distance_to(q))
	return best

func _city() -> void:
	var tex := _window_tex()
	var tints := [Color(0.2, 0.8, 1.0), Color(1.0, 0.3, 0.8), Color(1.0, 0.7, 0.25)]
	var mats: Array = []
	for t in tints:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.03, 0.035, 0.05)
		m.emission_enabled = true
		m.emission = t
		m.emission_texture = tex
		m.emission_energy_multiplier = 1.6
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.1, 0.1, 0.1)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mats.append(m)
	var lists: Array = [[], [], []]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	for i in range(0, count, 2):
		for side in [-1.0, 1.0]:
			if rng.randf() < 0.35:
				continue
			var off := half_width + 18.0 + rng.randf() * 45.0
			var p: Vector3 = pts[i] + rights[i] * off * side
			if _min_dist(p) < half_width + 16.0:
				continue
			var w := rng.randf_range(10.0, 26.0)
			var d := rng.randf_range(10.0, 26.0)
			var h := rng.randf_range(14.0, 85.0)
			var b := Basis(Vector3.UP, yaw_at(i)) * Basis.from_scale(Vector3(w, h, d))
			lists[rng.randi() % 3].append(Transform3D(b, Vector3(p.x, h * 0.5, p.z)))
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	for k in 3:
		var list: Array = lists[k]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = unit
		mm.instance_count = list.size()
		for n in list.size():
			mm.set_instance_transform(n, list[n])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mats[k]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
