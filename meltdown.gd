class_name Meltdown
extends Node

const COCKPIT_TIME := 2.2
const BURN_TIME := 6.5
const HOLD_TIME := 2.2
const KAIJU_BLAST_FRACTION := 0.4     # share of its max health the blast removes (it can't kill)
const BLAST_RADIUS := 60.0

var player
var s := 1.0
var ground := Vector3.ZERO
var rig: Node3D
var model: Node3D
var cam: Camera3D
var light: OmniLight3D
var core: MeshInstance3D
var core_mat := StandardMaterial3D.new()
var layer: CanvasLayer
var alarm: ColorRect
var flash_rect: ColorRect
var title: Label
var sub: Label
var bar_top: ColorRect
var bar_bottom: ColorRect
var hud: Node
var phase := 0
var t := 0.0
var orbit := 0.0
var next_boom := 0.0
var kick := 0.0
var texted := false
var ended := false

func start(p) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS      # keeps burning under the end screen
	player = p
	var jg: Jaeger = GameState.arena_jaeger if GameState.arena_active else null
	s = jg.height / 60.0 if jg != null else 1.0
	ground = Vector3(p.global_position.x, 0.0, p.global_position.z)
	hud = get_tree().get_first_node_in_group("hud")
	_build_ui()
	title.text = "REACTOR CRITICAL FAILURE"
	sub.text = "CONTAINMENT LOST"

func _rect(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return r

func _build_ui() -> void:
	layer = CanvasLayer.new()
	layer.layer = 25
	add_child(layer)
	alarm = _rect(Color(1.0, 0.05, 0.0, 0.0))
	bar_top = _rect(Color.BLACK)
	bar_top.anchor_bottom = 0.0
	bar_top.offset_bottom = 0.0
	bar_bottom = _rect(Color.BLACK)
	bar_bottom.anchor_top = 1.0
	bar_bottom.offset_top = 0.0

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title = Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.2, 0.15))
	box.add_child(title)
	sub = Label.new()
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(1.0, 0.7, 0.5))
	box.add_child(sub)
	flash_rect = _rect(Color(1, 1, 1, 0))

func _flash(a: float, time: float) -> void:
	flash_rect.color.a = a
	create_tween().tween_property(flash_rect, "color:a", 0.0, time)

func _process(delta: float) -> void:
	if player == null:
		return
	t += delta
	match phase:
		0: _cockpit(delta)
		1: _burning(delta)
		2: _aftermath(delta)

# ---------- Phase 0: inside the cockpit ----------
func _cockpit(delta: float) -> void:
	alarm.color.a = 0.12 + 0.22 * absf(sin(t * 9.0))
	title.modulate.a = 0.5 + 0.5 * absf(sin(t * 7.0))
	player.add_trauma(delta * 5.0)
	player.head.rotation.z = sin(t * 14.0) * 0.04
	if player.headlight:
		player.headlight.light_energy = randf() * player.headlight_energy * 1.5
	if t >= COCKPIT_TIME:
		_cut_external()

# ---------- Phase 1: the burning Jaeger ----------
func _cut_external() -> void:
	phase = 1
	t = 0.0
	player.head.visible = false
	if hud:
		hud.visible = false
	alarm.color.a = 0.0
	title.modulate.a = 0.0
	sub.modulate.a = 0.0
	_flash(1.0, 0.7)

	rig = Node3D.new()
	rig.process_mode = Node.PROCESS_MODE_ALWAYS
	player.get_parent().add_child(rig)
	model = JaegerModel.build(s)
	rig.add_child(model)
	model.global_position = ground
	model.rotation.y = player.rotation.y
	cam = Camera3D.new()
	rig.add_child(cam)
	cam.make_current()
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.2)
	light.omni_range = 70.0
	rig.add_child(light)
	light.global_position = ground + Vector3(0, 9.0 * s, 0)

	# The reactor core bulging out through the chest
	core = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 2.6 * s
	sm.height = 5.2 * s
	sm.radial_segments = 12
	sm.rings = 6
	core.mesh = sm
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.albedo_color = Color(1.0, 0.4, 0.1, 0.85)
	core.material_override = core_mat
	core.position = Vector3(0, 7.3 * s, 0)
	model.add_child(core)

	for p in [Vector3(0, 8.0, 0), Vector3(0, 10.8, 0), Vector3(-3.3, 8.5, 0),
			Vector3(3.3, 6.5, 0), Vector3(-1.3, 4.0, 0), Vector3(1.3, 3.0, 0)]:
		model.add_child(_emitter(p * s, "flame"))
	model.add_child(_emitter(Vector3(0, 9.0, 0) * s, "smoke"))
	model.add_child(_emitter(Vector3(0, 7.0, 0) * s, "smoke"))
	model.add_child(_emitter(Vector3(0, 8.0, 0) * s, "spark"))

	var tw := create_tween().set_parallel(true)
	tw.tween_property(bar_top, "offset_bottom", 34.0, 0.8)
	tw.tween_property(bar_bottom, "offset_top", -34.0, 0.8)
	next_boom = 0.3

func _emitter(pos: Vector3, kind: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.emitting = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.2 * s
	p.direction = Vector3.UP
	var g := Gradient.new()
	var radius := 0.5
	match kind:
		"flame":
			p.amount = 26
			p.lifetime = 0.9
			p.spread = 22.0
			p.initial_velocity_min = 5.0
			p.initial_velocity_max = 11.0
			p.gravity = Vector3(0, 2, 0)
			p.scale_amount_min = 0.8 * s
			p.scale_amount_max = 1.8 * s
			g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
			g.colors = PackedColorArray([Color(1.0, 0.85, 0.3, 0.95), Color(0.9, 0.2, 0.05, 0.8), Color(0.2, 0.05, 0.0, 0.0)])
		"smoke":
			p.amount = 16
			p.lifetime = 3.2
			p.spread = 14.0
			p.initial_velocity_min = 6.0
			p.initial_velocity_max = 12.0
			p.gravity = Vector3(0, 1, 0)
			p.scale_amount_min = 2.5 * s
			p.scale_amount_max = 5.0 * s
			g.offsets = PackedFloat32Array([0.0, 1.0])
			g.colors = PackedColorArray([Color(0.15, 0.15, 0.15, 0.7), Color(0.05, 0.05, 0.05, 0.0)])
		_:
			p.amount = 20
			p.lifetime = 1.1
			p.spread = 70.0
			p.initial_velocity_min = 12.0
			p.initial_velocity_max = 26.0
			p.gravity = Vector3(0, -18, 0)
			p.scale_amount_min = 0.3
			p.scale_amount_max = 0.6
			g.offsets = PackedFloat32Array([0.0, 1.0])
			g.colors = PackedColorArray([Color(1.0, 0.9, 0.4, 1.0), Color(1.0, 0.4, 0.1, 0.0)])
	p.color_ramp = g
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 6
	sm.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	sm.material = m
	p.mesh = sm
	return p

func _burning(delta: float) -> void:
	orbit += delta * 0.2
	var k := clampf(t / BURN_TIME, 0.0, 1.0)
	kick = maxf(kick - delta * 2.5, 0.0)
	var shake := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * (0.15 + 0.5 * k + kick)
	var dist := lerpf(50.0, 34.0, k) * maxf(s, 0.8)
	var ang := 0.6 + orbit
	cam.look_at_from_position(
		ground + Vector3(cos(ang) * dist, lerpf(16.0, 10.0, k) * s, sin(ang) * dist) + shake,
		ground + Vector3(0, 6.5 * s, 0))

	# The wreck slumps and sinks while the core swells and whitens
	model.rotation.x = lerpf(0.0, 0.3, k * k)
	model.position.y = -k * 1.6
	model.rotation.z = sin(t * 5.0) * 0.012 * k
	light.light_energy = randf_range(5.0, 11.0) * (0.6 + k)
	core.scale = Vector3.ONE * (0.6 + 0.9 * k) * (1.0 + 0.2 * sin(t * (6.0 + 22.0 * k)))
	core_mat.albedo_color = Color(1.0, 0.4, 0.1, 0.85).lerp(Color(1.0, 0.95, 0.8, 0.95), k)

	next_boom -= delta
	if next_boom <= 0.0:
		next_boom = lerpf(0.9, 0.22, k)
		_small_boom()

	if t >= 1.0 and not texted:
		texted = true
		title.text = "JAEGER LOST"
		var names := "The pilots"
		if player.crew != null and player.crew.pilots.size() == 2:
			names = "%s and %s" % [player.crew.pilots[0].name, player.crew.pilots[1].name]
		sub.text = "REACTOR MELTDOWN  |  %s did not survive" % names
		var tw := create_tween().set_parallel(true)
		tw.tween_property(title, "modulate:a", 1.0, 0.5)
		tw.tween_property(sub, "modulate:a", 1.0, 0.9)

	if t >= BURN_TIME:
		_final_blast()

func _small_boom() -> void:
	kick = 0.6
	var pos := model.to_global(Vector3(randf_range(-3, 3), randf_range(1.0, 11.0), randf_range(-2, 2)) * s)
	_blast_sphere(pos, randf_range(3.0, 6.0) * s, 0.5, Color(1.0, 0.6, 0.15, 0.9))
	Fx.splash(Vector3(pos.x, 0.0, pos.z), 0.7)

func _blast_sphere(pos: Vector3, radius: float, time: float, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	mi.material_override = m
	rig.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * 0.5
	var tw := create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius, time)
	tw.tween_property(m, "albedo_color:a", 0.0, time)
	tw.chain().tween_callback(mi.queue_free)

# ---------- Phase 2: the final detonation, then the wreck keeps burning ----------
func _final_blast() -> void:
	phase = 2
	t = 0.0
	kick = 2.5
	_flash(1.0, 1.1)
	_blast_sphere(ground + Vector3(0, 8.0 * s, 0), 55.0, 1.5, Color(1.0, 0.75, 0.3, 0.9))

	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 0.5
	cyl.radial_segments = 32
	ring.mesh = cyl
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	rm.albedo_color = Color(1.0, 0.8, 0.5, 0.7)
	ring.material_override = rm
	rig.add_child(ring)
	ring.global_position = Vector3(ground.x, Fx.WATER_LEVEL + 0.3, ground.z)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(70.0, 1.0, 70.0), 1.4)
	tw.tween_property(rm, "albedo_color:a", 0.0, 1.4)
	tw.chain().tween_callback(ring.queue_free)

	for i in 10:
		Fx.splash(ground + Vector3(randf_range(-20, 20), 0, randf_range(-20, 20)), 1.0)

	# The blast wounds the kaiju (it cannot be killed by it) and sinks nearby boats
	var k = get_tree().get_first_node_in_group("kaiju")
	if k != null and k.global_position.distance_to(ground) < BLAST_RADIUS:
		var dmg := minf(float(k.max_health) * KAIJU_BLAST_FRACTION, float(k.health) - 1.0)
		if dmg > 0.0:
			k.take_damage(dmg, true, "blast")
	for b in get_tree().get_nodes_in_group("boats"):
		if is_instance_valid(b) and b.global_position.distance_to(ground) < 40.0:
			b.take_damage(9999.0)

	JaegerModel.scorch(model, 0.92)
	core.visible = false
	light.light_energy = 14.0

func _aftermath(delta: float) -> void:
	orbit += delta * 0.12
	kick = maxf(kick - delta, 0.0)
	var shake := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * kick
	var ang := 0.6 + orbit
	cam.look_at_from_position(
		ground + Vector3(cos(ang) * 34.0 * maxf(s, 0.8), 10.0 * s, sin(ang) * 34.0 * maxf(s, 0.8)) + shake,
		ground + Vector3(0, 6.0 * s, 0))
	light.light_energy = randf_range(5.0, 9.0)
	if not ended and t >= HOLD_TIME:
		ended = true
		Game.end_fight(false, "meltdown")
