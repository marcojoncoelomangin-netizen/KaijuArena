class_name ImpactFx
extends RefCounted

## Impact presentation: sparks, debris, fluids, armour shards, water bursts and synthesized impact sounds.
## Everything is procedural so no assets are needed.

const MAX_LIVE := 24
static var _sounds := {}

static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

static func _root() -> Node:
	var t := _tree()
	return t.current_scene if t != null else null

static func _busy() -> bool:
	var t := _tree()
	return t == null or t.current_scene == null or t.get_nodes_in_group("impact_fx").size() >= MAX_LIVE

static func _mat(color: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

static func _burst(pos: Vector3, amount: int, color: Color, size: float, speed: Vector2,
		spread: float, grav: float, life: float, glow := false, box := false, dir := Vector3.UP) -> void:
	if _busy():
		return
	var ps := CPUParticles3D.new()
	ps.add_to_group("impact_fx")
	ps.one_shot = true
	ps.explosiveness = 0.95
	ps.amount = maxi(amount, 1)
	ps.lifetime = life
	ps.direction = dir
	ps.spread = spread
	ps.initial_velocity_min = speed.x
	ps.initial_velocity_max = speed.y
	ps.gravity = Vector3(0, -grav, 0)
	ps.scale_amount_min = 0.6
	ps.scale_amount_max = 1.3
	var mesh: Mesh
	if box:
		var b := BoxMesh.new()
		b.size = Vector3.ONE * size
		mesh = b
	else:
		var s := SphereMesh.new()
		s.radius = size * 0.5
		s.height = size
		s.radial_segments = 6
		s.rings = 3
		mesh = s
	ps.mesh = mesh
	ps.material_override = _mat(color, glow)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	grad.colors = PackedColorArray([color, color, Color(color, 0.0)])
	ps.color_ramp = grad
	_root().add_child(ps)
	ps.global_position = pos
	ps.emitting = true
	ps.finished.connect(ps.queue_free)

## Metal on metal or claw on armour
static func sparks(pos: Vector3, strength := 1.0, dir := Vector3.UP) -> void:
	_burst(pos, int(14 * strength) + 4, Color(1.0, 0.8, 0.35), 0.25, Vector2(8, 20) * strength,
		60.0, 18.0, 0.45, true, false, dir)

## Plates and chunks shed from the Jaeger's armour
static func armour(pos: Vector3, strength := 1.0) -> void:
	_burst(pos, int(6 * strength) + 2, Color(0.45, 0.48, 0.5), 0.7, Vector2(5, 12), 70.0, 22.0, 1.4,
		false, true)

## Kaiju blood / ichor
static func fluid(pos: Vector3, strength := 1.0, color := Color(0.35, 0.9, 0.55)) -> void:
	_burst(pos, int(18 * strength) + 4, color, 0.5, Vector2(4, 11) * strength, 55.0, 16.0, 0.9, true)

## Rock, concrete and wreckage
static func debris(pos: Vector3, strength := 1.0) -> void:
	_burst(pos, int(10 * strength) + 3, Color(0.42, 0.38, 0.33), 0.9, Vector2(6, 14), 50.0, 20.0, 1.6,
		false, true)
	_burst(pos, int(8 * strength), Color(0.6, 0.58, 0.55, 0.55), 2.2, Vector2(1, 3), 80.0, -1.0, 1.8)

## Column of spray where something heavy hits the sea
static func water_burst(pos: Vector3, strength := 1.0) -> void:
	var at := Vector3(pos.x, Fx.WATER_LEVEL, pos.z)
	_burst(at, int(26 * strength), Color(0.75, 0.88, 0.95, 0.8), 0.8, Vector2(6, 16) * strength,
		25.0, 20.0, 1.2, true)
	Fx.splash(at, clampf(strength, 0.2, 1.0))

## A lasting wound on the kaiju: a glowing gash parented to it
static func wound(target: Node3D, world_pos: Vector3, color := Color(0.4, 1.0, 0.5)) -> void:
	if target == null or not is_instance_valid(target):
		return
	var w := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(randf_range(1.2, 2.4), 0.25, 0.25)
	w.mesh = b
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	w.material_override = m
	target.add_child(w)
	w.global_position = world_pos
	w.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	var tw := w.create_tween()
	tw.tween_property(m, "albedo_color", color.darkened(0.6), 6.0)

# ---------- Sound ----------
## kinds: "thud" (heavy body impact), "clang" (metal), "crunch" (structure), "whoosh" (wind-up)
static func sound(kind: String, pos: Vector3, volume := 1.0) -> void:
	var root := _root()
	if root == null or DisplayServer.get_name() == "headless":
		return
	var stream: AudioStreamWAV = _sounds.get(kind)
	if stream == null:
		stream = _synth(kind)
		_sounds[kind] = stream
	var pl := AudioStreamPlayer3D.new()
	pl.stream = stream
	pl.unit_size = 40.0
	pl.max_db = 6.0
	pl.volume_db = linear_to_db(clampf(volume, 0.05, 1.5))
	pl.pitch_scale = randf_range(0.85, 1.1)
	root.add_child(pl)
	pl.global_position = pos
	pl.play()
	pl.finished.connect(pl.queue_free)

static func _synth(kind: String) -> AudioStreamWAV:
	var rate := 22050
	var dur := {"thud": 0.6, "clang": 0.7, "crunch": 0.9, "whoosh": 0.45}.get(kind, 0.5) as float
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / rate
		var env := exp(-t * 7.0)
		var s := 0.0
		match kind:
			"thud":
				phase += TAU * lerpf(70.0, 35.0, t / dur) / rate
				lp = lerpf(lp, randf_range(-1, 1), 0.05)
				s = (sin(phase) * 0.8 + lp * 0.9) * env
			"clang":
				s = (sin(TAU * 410.0 * t) * 0.4 + sin(TAU * 1130.0 * t) * 0.3 + sin(TAU * 2270.0 * t) * 0.15) \
					* exp(-t * 5.0) + randf_range(-1, 1) * exp(-t * 40.0) * 0.5
			"crunch":
				lp = lerpf(lp, randf_range(-1, 1), 0.25)
				s = lp * (0.6 + 0.4 * sin(t * 90.0)) * exp(-t * 3.5)
			_:
				lp = lerpf(lp, randf_range(-1, 1), 0.08)
				s = lp * sin(PI * t / dur) * 1.6
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w
