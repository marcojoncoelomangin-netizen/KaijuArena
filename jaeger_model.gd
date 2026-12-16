class_name JaegerModel
extends RefCounted

# Industrial, heavily armoured Jaeger. Origin is at the feet; the front faces -Z.
# The model is assembled from low-poly primitive meshes so it can be generated at runtime.
static func build(s: float, color := Color(0.45, 0.5, 0.58)) -> Node3D:
	var root := Node3D.new()

	var main := _material(color, 0.72, 0.34)
	var armour := _material(color.lightened(0.13), 0.78, 0.3)
	var dark := _material(color.darkened(0.58), 0.62, 0.48)
	var edge := _material(color.darkened(0.28), 0.82, 0.3)
	var joint := _material(Color(0.055, 0.065, 0.075), 0.85, 0.42)
	var glass := _material(Color(0.025, 0.16, 0.21), 0.45, 0.16)
	var glow := _material(Color(0.12, 0.82, 1.0), 0.35, 0.2)
	var warning := _material(Color(1.0, 0.42, 0.08), 0.35, 0.3)

	root.set_meta("mat", main)

	# Feet and lower legs: broad, planted feet with layered shin armour.
	for side: float in [-1.0, 1.0]:
		var x: float = side
		_box(root, Vector3(2.15, 0.72, 3.0) * s, Vector3(x * 1.28, 0.42, -0.48) * s, dark)
		_box(root, Vector3(1.82, 0.34, 2.5) * s, Vector3(x * 1.28, 0.78, -0.55) * s, armour)
		_box(root, Vector3(0.34, 0.2, 1.65) * s, Vector3(x * 1.28, 0.88, -0.88) * s, edge)
		_box(root, Vector3(1.58, 2.15, 1.72) * s, Vector3(x * 1.28, 1.95, 0.05) * s, main)
		_box(root, Vector3(1.78, 1.22, 0.5) * s, Vector3(x * 1.28, 2.12, -0.91) * s, armour)
		_box(root, Vector3(1.15, 0.68, 0.22) * s, Vector3(x * 1.28, 2.1, -1.2) * s, edge)
		_sphere(root, 0.76 * s, Vector3(x * 1.28, 3.18, 0.02) * s, joint)
		_cylinder(root, 0.28 * s, 1.15 * s, Vector3(x * 1.28, 3.18, 0.02) * s, edge)
		_box(root, Vector3(1.88, 2.65, 1.92) * s, Vector3(x * 1.28, 4.55, 0.0) * s, main)
		_box(root, Vector3(1.98, 1.15, 0.48) * s, Vector3(x * 1.28, 4.82, -1.02) * s, armour)
		_box(root, Vector3(1.35, 0.28, 0.18) * s, Vector3(x * 1.28, 4.82, -1.29) * s, warning)
		# Side-mounted piston and exposed hydraulic lines.
		_cylinder(root, 0.13 * s, 1.65 * s, Vector3(x * 2.05, 4.35, 0.35) * s, joint)
		_cylinder(root, 0.075 * s, 1.35 * s, Vector3(x * 2.05, 4.4, 0.35) * s, warning)

	# Pelvis and waist assembly.
	_box(root, Vector3(3.25, 1.35, 2.15) * s, Vector3(0, 6.05, 0.0) * s, dark)
	_box(root, Vector3(3.65, 1.05, 2.2) * s, Vector3(0, 6.42, -0.05) * s, main)
	_box(root, Vector3(1.5, 0.78, 0.3) * s, Vector3(0, 6.35, -1.18) * s, armour)
	for side: float in [-1.0, 1.0]:
		_box(root, Vector3(1.1, 0.95, 0.38) * s, Vector3(side * 1.42, 6.15, -1.12) * s, edge)

	# Main torso, with a deep chest, overlapping breast plates and a visible reactor.
	_box(root, Vector3(4.5, 3.45, 2.45) * s, Vector3(0, 8.0, 0.0) * s, main)
	_box(root, Vector3(4.25, 1.15, 0.48) * s, Vector3(0, 9.05, -1.18) * s, armour)
	_box(root, Vector3(1.68, 1.45, 0.34) * s, Vector3(-1.12, 8.12, -1.34) * s, armour)
	_box(root, Vector3(1.68, 1.45, 0.34) * s, Vector3(1.12, 8.12, -1.34) * s, armour)
	_box(root, Vector3(0.28, 2.25, 0.25) * s, Vector3(0, 8.05, -1.52) * s, edge)
	# Reactor housing and luminous core.
	_cylinder(root, 0.76 * s, 0.28 * s, Vector3(0, 8.28, -1.57) * s, dark, Vector3(deg_to_rad(90), 0, 0))
	_cylinder(root, 0.53 * s, 0.18 * s, Vector3(0, 8.28, -1.76) * s, glow, Vector3(deg_to_rad(90), 0, 0))
	_sphere(root, 0.34 * s, Vector3(0, 8.28, -1.88) * s, glass)
	# Ribbed vents and warning marks on the chest.
	for side: float in [-1.0, 1.0]:
		for i in 4:
			_box(root, Vector3(0.12, 0.62, 0.12) * s,
				Vector3(side * (1.72 + float(i) * 0.17), 8.05, -1.45) * s, dark)
		_box(root, Vector3(0.72, 0.16, 0.14) * s, Vector3(side * 1.48, 9.0, -1.48) * s, warning)
	# Abdominal segmented armour.
	for i in 3:
		_box(root, Vector3(2.2 - float(i) * 0.18, 0.34, 1.65) * s,
			Vector3(0, 7.05 - float(i) * 0.35, -0.05) * s, edge if i % 2 == 0 else dark)

	# Shoulder yoke, shoulder bells, arms, elbows, forearms and articulated hands.
	_box(root, Vector3(5.5, 0.72, 2.25) * s, Vector3(0, 9.48, 0.05) * s, dark)
	for side: float in [-1.0, 1.0]:
		var sx := side
		_sphere(root, 0.78 * s, Vector3(sx * 2.75, 9.1, 0.0) * s, joint)
		_box(root, Vector3(2.05, 1.72, 2.25) * s, Vector3(sx * 3.0, 9.22, 0.0) * s, main)
		_box(root, Vector3(1.78, 0.48, 1.98) * s, Vector3(sx * 3.0, 10.02, -0.02) * s, armour)
		_box(root, Vector3(1.35, 0.22, 1.5) * s, Vector3(sx * 3.0, 10.28, -0.05) * s, edge)
		# Shoulder insignia / luminous identification strip.
		_box(root, Vector3(0.95, 0.12, 0.1) * s, Vector3(sx * 3.0, 9.25, -1.16) * s, glow)
		# Upper arm and elbow.
		_box(root, Vector3(1.38, 2.25, 1.55) * s, Vector3(sx * 3.35, 7.55, 0.0) * s, main)
		_box(root, Vector3(1.48, 1.1, 0.34) * s, Vector3(sx * 3.35, 7.7, -0.86) * s, armour)
		_sphere(root, 0.64 * s, Vector3(sx * 3.42, 6.35, 0.0) * s, joint)
		_cylinder(root, 0.3 * s, 0.8 * s, Vector3(sx * 3.42, 6.35, 0.0) * s, edge)
		# Large forearm gauntlet with a reinforced leading edge.
		_box(root, Vector3(1.62, 2.0, 1.78) * s, Vector3(sx * 3.48, 5.25, -0.02) * s, main)
		_box(root, Vector3(1.5, 1.22, 0.42) * s, Vector3(sx * 3.48, 5.32, -0.96) * s, armour)
		_box(root, Vector3(1.68, 0.28, 1.86) * s, Vector3(sx * 3.48, 4.35, 0.0) * s, dark)
		# Knuckle block and four separate fingers.
		_box(root, Vector3(1.3, 0.78, 1.25) * s, Vector3(sx * 3.48, 4.0, -0.08) * s, edge)
		for finger in 4:
			var fx := (float(finger) - 1.5) * 0.29
			_box(root, Vector3(0.23, 0.72, 0.42) * s,
				Vector3((sx * 3.48 + fx) * s, 3.52 * s, -0.34 * s), joint)
		_box(root, Vector3(0.32, 0.78, 0.4) * s, Vector3(sx * 2.78, 3.9, -0.1) * s, joint)
		# Rear shoulder actuator and backpack cable bundle.
		_cylinder(root, 0.18 * s, 1.9 * s, Vector3(sx * 2.35, 8.0, 0.85) * s, joint)

	# Heavy back-mounted reactor exhaust / cooling pack.
	_box(root, Vector3(2.75, 2.8, 1.25) * s, Vector3(0, 8.15, 1.62) * s, dark)
	for side: float in [-1.0, 1.0]:
		_box(root, Vector3(0.85, 2.25, 0.55) * s, Vector3(side * 0.82, 8.18, 2.25) * s, edge)
		_cylinder(root, 0.38 * s, 1.0 * s, Vector3(side * 0.82, 9.42, 2.2) * s, warning)
		_cylinder(root, 0.25 * s, 0.65 * s, Vector3(side * 0.82, 9.48, 2.2) * s, dark)
	# Central spine and cable conduits on the back.
	_box(root, Vector3(0.72, 2.8, 0.24) * s, Vector3(0, 8.0, 2.31) * s, armour)
	for side: float in [-1.0, 1.0]:
		_cylinder(root, 0.11 * s, 2.4 * s, Vector3(side * 0.48, 8.0, 2.48) * s, warning)

	# Neck and angular sensor head.
	_cylinder(root, 0.58 * s, 0.72 * s, Vector3(0, 9.95, 0.0) * s, joint)
	_box(root, Vector3(1.55, 1.35, 1.35) * s, Vector3(0, 10.72, -0.08) * s, main)
	_box(root, Vector3(1.72, 0.38, 1.42) * s, Vector3(0, 11.28, -0.05) * s, armour)
	_box(root, Vector3(1.22, 0.34, 0.22) * s, Vector3(0, 10.82, -0.78) * s, glass)
	_box(root, Vector3(0.88, 0.1, 0.12) * s, Vector3(0, 10.82, -0.92) * s, glow)
	_box(root, Vector3(0.65, 0.32, 0.62) * s, Vector3(0, 10.15, -0.12) * s, dark)
	for side: float in [-1.0, 1.0]:
		_box(root, Vector3(0.32, 0.75, 0.48) * s, Vector3(side * 0.86, 10.62, 0.0) * s, edge)
		_cylinder(root, 0.12 * s, 0.8 * s, Vector3(side * 0.72, 11.55, 0.12) * s, warning)

	# Small armour bolts and panel seams add scale and mechanical detail.
	for side: float in [-1.0, 1.0]:
		for y in [7.55, 8.0, 8.45]:
			_sphere(root, 0.075 * s, Vector3(side * 2.05, y, -1.28) * s, dark)
		for y in [1.55, 2.0, 2.45]:
			_sphere(root, 0.07 * s, Vector3(side * 1.28, y, -1.23) * s, edge)

	root.scale = Vector3.ONE
	return root


static func _material(col: Color, metal: float, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.metallic = metal
	mat.roughness = rough
	return mat


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


static func _sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


static func _cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)


# Darken the primary armour (0 = untouched, 1 = charred).
static func scorch(root: Node3D, amount: float) -> void:
	if not root.has_meta("mat"):
		return
	var mat = root.get_meta("mat") as StandardMaterial3D
	if mat:
		mat.albedo_color = mat.albedo_color.lerp(Color(0.05, 0.04, 0.04), clampf(amount, 0.0, 1.0))
