extends RefCounted
## Builds the Phase 1 car ("VX-1 Apex") from primitive meshes so the project
## needs no external model files. Front of the car points to -Z.

static func _mat(c: Color, metal := 0.6, rough := 0.3, emis := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if emis > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emis
	return m

static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _cyl(r: float, h: float, seg: int, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = seg
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.rotation_degrees = Vector3(0, 0, 90)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func build(paint: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "CarVisual"
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)

	var paint_m := _mat(paint, 0.75, 0.22)
	var dark := _mat(Color(0.03, 0.03, 0.04), 0.4, 0.5)
	var glass := _mat(Color(0.02, 0.05, 0.09), 0.9, 0.08)
	var head := _mat(Color(0.8, 0.95, 1.0), 0.0, 0.2, 4.0)
	var tail := _mat(Color(1.0, 0.05, 0.05), 0.0, 0.2, 3.5)
	var glow := _mat(Color(0.1, 0.6, 1.0), 0.0, 0.2, 3.0)

	_box(body, Vector3(1.9, 0.42, 4.5), Vector3(0, 0.55, 0), paint_m)
	_box(body, Vector3(1.75, 0.2, 1.5), Vector3(0, 0.46, -2.55), paint_m, Vector3(-9, 0, 0))
	_box(body, Vector3(1.45, 0.42, 1.9), Vector3(0, 0.98, 0.35), glass)
	_box(body, Vector3(1.3, 0.07, 1.3), Vector3(0, 1.21, 0.45), paint_m)
	_box(body, Vector3(1.0, 0.12, 0.9), Vector3(0, 0.82, -1.3), paint_m, Vector3(-14, 0, 0))
	_box(body, Vector3(1.95, 0.07, 0.55), Vector3(0, 1.12, 2.1), dark)
	_box(body, Vector3(0.1, 0.35, 0.3), Vector3(-0.6, 0.93, 2.05), dark)
	_box(body, Vector3(0.1, 0.35, 0.3), Vector3(0.6, 0.93, 2.05), dark)
	_box(body, Vector3(1.9, 0.1, 0.4), Vector3(0, 0.3, -2.7), dark)
	_box(body, Vector3(0.5, 0.12, 0.08), Vector3(-0.6, 0.6, -2.62), head)
	_box(body, Vector3(0.5, 0.12, 0.08), Vector3(0.6, 0.6, -2.62), head)
	_box(body, Vector3(0.6, 0.1, 0.08), Vector3(-0.55, 0.62, 2.27), tail)
	_box(body, Vector3(0.6, 0.1, 0.08), Vector3(0.55, 0.62, 2.27), tail)
	_box(body, Vector3(1.6, 0.04, 3.8), Vector3(0, 0.22, 0), glow)
	_box(body, Vector3(0.12, 0.05, 3.2), Vector3(-0.5, 1.25, 0.4), glow)
	_box(body, Vector3(0.12, 0.05, 3.2), Vector3(0.5, 1.25, 0.4), glow)

	var wheel_m := _mat(Color(0.02, 0.02, 0.025), 0.2, 0.7)
	var rim_m := _mat(Color(0.75, 0.8, 0.9), 1.0, 0.15)
	var wheels: Array = []
	var spots := [Vector3(-1.02, 0.42, -1.45), Vector3(1.02, 0.42, -1.45), Vector3(-1.02, 0.42, 1.4), Vector3(1.02, 0.42, 1.4)]
	for pos in spots:
		var pivot := Node3D.new()
		pivot.position = pos
		root.add_child(pivot)
		pivot.add_child(_cyl(0.42, 0.36, 14, wheel_m))
		pivot.add_child(_cyl(0.26, 0.38, 8, rim_m))
		wheels.append(pivot)
	root.set_meta("wheels", wheels)
	return root
