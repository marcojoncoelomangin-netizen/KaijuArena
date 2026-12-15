class_name JaegerModel
extends RefCounted

# Stand-in Jaeger built from boxes. Origin is at the feet, facing -Z.
static func build(s: float, color := Color(0.45, 0.5, 0.58)) -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.5
	mat.roughness = 0.5
	root.set_meta("mat", mat)
	_box(root, Vector3(1.7, 5.0, 1.7) * s, Vector3(-1.3, 2.5, 0.0) * s, mat)
	_box(root, Vector3(1.7, 5.0, 1.7) * s, Vector3(1.3, 2.5, 0.0) * s, mat)
	_box(root, Vector3(4.6, 4.6, 3.0) * s, Vector3(0.0, 7.3, 0.0) * s, mat)
	_box(root, Vector3(1.7, 1.4, 1.7) * s, Vector3(0.0, 10.4, -0.2) * s, mat)
	_box(root, Vector3(1.3, 4.2, 1.3) * s, Vector3(-3.3, 7.6, 0.0) * s, mat)
	_box(root, Vector3(1.3, 4.2, 1.3) * s, Vector3(3.3, 7.6, 0.0) * s, mat)
	return root

static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)

# Darken the whole model (0 = untouched, 1 = charred)
static func scorch(root: Node3D, amount: float) -> void:
	var mat: StandardMaterial3D = root.get_meta("mat")
	mat.albedo_color = mat.albedo_color.lerp(Color(0.05, 0.04, 0.04), amount)
