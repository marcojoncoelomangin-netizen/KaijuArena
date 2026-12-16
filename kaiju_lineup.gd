extends Node3D

# Dev tool: builds kaiju side by side with the real KaijuModel and saves screenshots.
# Run: godot --path . res://kaiju_lineup.tscn -- --out=/tmp/shots
# Each entry is [species, look_seed, x offset]. Rest pose only (no animator).
const LINEUP := [
	["stalker", 303, -48.0],
	["leviathan", 404, -24.0],
	["spitter", 505, 0.0],
	["brute", 101, 24.0],
	["colossus", 202, 48.0],
]

# Camera shots: [name, eye, target]
const SHOTS := [
	["lineup", Vector3(0, 16, -128), Vector3(0, 10, 0)],
	["lineup_34", Vector3(-80, 22, -98), Vector3(0, 10, 0)],
]

var cam: Camera3D

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.2, 0.24, 0.27)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.5, 0.55, 0.6)
	e.ambient_light_energy = 0.9
	e.fog_enabled = true
	e.fog_light_color = Color(0.3, 0.34, 0.38)
	e.fog_density = 0.004
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 150, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.16, 0.18, 0.17)
	ground.material_override = gm
	add_child(ground)

	for entry in _lineup():
		_spawn(str(entry[0]), int(entry[1]), float(entry[2]))

	cam = Camera3D.new()
	cam.fov = 50
	add_child(cam)
	cam.current = true
	_capture.call_deferred()

func _lineup() -> Array:
	var only := _arg("only", "")
	if only == "":
		return LINEUP
	# --only=species:seed renders a single kaiju at the origin
	var parts := only.split(":")
	return [[parts[0], int(parts[1]) if parts.size() > 1 else 1, 0.0]]

func _spawn(species: String, lseed: int, x: float) -> void:
	var g := KaijuGenome.generate(1.15, 0, species, "")
	g.look_seed = lseed
	var root := CharacterBody3D.new()
	add_child(root)
	var sc: float = clampf(pow(1.15, 0.35) * float(g.body_size), 0.7, 2.3)
	# Feet sit at body y = -7, so lift the body until the scaled feet touch the ground.
	root.position = Vector3(x, 7.0 * sc, 0)
	var mesh := MeshInstance3D.new()
	root.add_child(mesh)
	var tail := Node3D.new()
	root.add_child(tail)
	KaijuModel.build(mesh, tail, g)
	mesh.scale = Vector3.ONE * sc
	tail.scale = Vector3.ONE * sc
	tail.position *= sc
	if _arg("anim", "") != "":      # smoke-test the procedural animator on the rig
		KaijuAnimator.attach(root, mesh, tail)

func _capture() -> void:
	var out := _arg("out", "user://shots")
	var tag := _arg("tag", "shot")
	DirAccess.make_dir_recursive_absolute(out)
	var shots: Array = SHOTS
	if _arg("only", "") != "":
		# --zoom=0.6 pulls the close-up cameras in for smaller kaiju.
		var z := float(_arg("zoom", "1.0"))
		var t := Vector3(0, 10.0 * z, 0)
		shots = [["front", t + Vector3(0, 3, -46) * z, t], ["34", t + Vector3(-34, 6, -34) * z, t],
			["side", t + Vector3(-48, 2, 3) * z, t + Vector3(0, 0, 3)]]
	for s in shots:
		cam.position = s[1]
		cam.look_at(s[2])
		for i in (90 if _arg("anim", "") != "" else 8):
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
		img.save_png("%s/%s_%s.png" % [out, tag, s[0]])
	get_tree().quit()

func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return def
