extends RefCounted
## Builds cars from primitive meshes so the project needs no external model
## files. Front of the car points to -Z. "style" (see car_defs.gd) changes the
## proportions, spoiler type and glow colour so every car looks different.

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

static func build(paint: Color, style: Dictionary = {}) -> Node3D:
	var L: float = style.get("len", 4.5)
	var W: float = style.get("wid", 1.9)
	var H: float = style.get("hh", 0.42)
	var cab: float = style.get("cab", 1.9)
	var wing: int = style.get("wing", 1)
	var glow_c: Color = style.get("glow", Color(0.1, 0.6, 1.0))
	var k := L / 4.5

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
	var glow := _mat(glow_c, 0.0, 0.2, 3.0)

	var hull_y := 0.55 + (H - 0.42) * 0.5
	var top := hull_y + H * 0.5
	var cab_y := top + 0.21
	_box(body, Vector3(W, H, L), Vector3(0, hull_y, 0), paint_m)
	_box(body, Vector3(W * 0.92, 0.2, L * 0.33), Vector3(0, hull_y - 0.09, -L * 0.567), paint_m, Vector3(-9, 0, 0))
	_box(body, Vector3(W * 0.76, 0.42, cab), Vector3(0, cab_y, 0.078 * L), glass)
	_box(body, Vector3(W * 0.68, 0.07, cab * 0.68), Vector3(0, cab_y + 0.23, 0.1 * L), paint_m)
	_box(body, Vector3(W * 0.53, 0.12, L * 0.2), Vector3(0, top + 0.06, -L * 0.29), paint_m, Vector3(-14, 0, 0))
	_box(body, Vector3(W, 0.1, L * 0.09), Vector3(0, 0.3, -L * 0.6), dark)
	_box(body, Vector3(0.5, 0.12, 0.08), Vector3(-W * 0.32, hull_y + 0.05, -L * 0.582), head)
	_box(body, Vector3(0.5, 0.12, 0.08), Vector3(W * 0.32, hull_y + 0.05, -L * 0.582), head)
	_box(body, Vector3(0.6, 0.1, 0.08), Vector3(-W * 0.29, hull_y + 0.07, L * 0.504), tail)
	_box(body, Vector3(0.6, 0.1, 0.08), Vector3(W * 0.29, hull_y + 0.07, L * 0.504), tail)
	_box(body, Vector3(W * 0.84, 0.04, L * 0.84), Vector3(0, 0.22, 0), glow)
	_box(body, Vector3(0.12, 0.05, cab * 1.6), Vector3(-W * 0.26, cab_y + 0.27, 0.1 * L), glow)
	_box(body, Vector3(0.12, 0.05, cab * 1.6), Vector3(W * 0.26, cab_y + 0.27, 0.1 * L), glow)

	match wing:
		1, 2:
			var big := wing == 2
			var wy := top + (0.55 if big else 0.36)
			var ww := W * (1.08 if big else 1.03)
			_box(body, Vector3(ww, 0.07, 0.6 if big else 0.55), Vector3(0, wy, L * 0.467), dark)
			for s in [-1.0, 1.0]:
				_box(body, Vector3(0.1, wy - top + 0.1, 0.3), Vector3(s * W * 0.31, top + (wy - top) * 0.5, L * 0.455), dark)
		3:
			_box(body, Vector3(W * 0.95, 0.1, 0.5), Vector3(0, top + 0.1, L * 0.44), paint_m, Vector3(8, 0, 0))

	var wheel_m := _mat(Color(0.02, 0.02, 0.025), 0.2, 0.7)
	var rim_m := _mat(Color(0.75, 0.8, 0.9), 1.0, 0.15)
	var wheels: Array = []
	var wx := W * 0.54
	var spots := [Vector3(-wx, 0.42, -L * 0.322), Vector3(wx, 0.42, -L * 0.322), Vector3(-wx, 0.42, L * 0.311), Vector3(wx, 0.42, L * 0.311)]
	for pos in spots:
		var pivot := Node3D.new()
		pivot.position = pos
		root.add_child(pivot)
		pivot.add_child(_cyl(0.42, 0.36, 14, wheel_m))
		pivot.add_child(_cyl(0.26, 0.38, 8, rim_m))
		wheels.append(pivot)
	root.set_meta("wheels", wheels)
	root.set_meta("length", L)
	root.set_meta("rear_z", L * 0.5)
	return root
