class_name ModelLoader
extends RefCounted

# Loads a .glb (or any scene) as a node. If the file is missing it builds a coloured box instead.
# Convention: the model's pivot sits at its base, and its front points toward -Z.
static func load_model(path: String, fallback_size: Vector3, fallback_color: Color,
		model_scale := 1.0, y_rot_deg := 0.0, y_offset := 0.0) -> Node3D:
	var root := Node3D.new()
	if ResourceLoader.exists(path):
		var scene := load(path) as PackedScene
		if scene != null:
			var inst := scene.instantiate() as Node3D
			if inst != null:
				inst.scale = Vector3.ONE * model_scale
				inst.rotation_degrees.y = y_rot_deg
				inst.position.y = y_offset
				root.add_child(inst)
				return root
		push_warning("Could not load model: " + path)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = fallback_size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = fallback_color
	mi.material_override = mat
	mi.position.y = fallback_size.y * 0.5 + y_offset
	root.add_child(mi)
	return root
