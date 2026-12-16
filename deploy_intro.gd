class_name DeployIntro
extends Node

const DRIFT_FLICKER := 0.9
const DRIFT_FILL := 3.2
const DRIFT_HOLD := 1.0
const FLY_IN := 1.6
const LOWER := 5.0
const RELEASE := 1.4
const HANG_HEIGHT := 42.0

var player
var rig: Node3D
var cam: Camera3D
var model: Node3D
var s := 1.0
var helis: Array = []
var cables: Array = []
var layer: CanvasLayer
var tint: ColorRect
var drift_box: VBoxContainer
var pct_label: Label
var bar: ProgressBar
var note: Label
var target_drift := 70.0
var t := 0.0
var cine_t := 0.0
var phase := "drift"
var ground := Vector3.ZERO
var hud: Node
var splashed := false
var landed := false
var done := false

func _ready() -> void:
	player = get_tree().get_first_node_in_group("player")
	if player == null:
		Game.intro = false
		queue_free()
		return
	var jg: Jaeger = GameState.arena_jaeger if GameState.arena_active else null
	target_drift = jg.drift if jg != null else 72.0
	s = jg.height / 60.0 if jg != null else 1.0
	ground = Vector3(player.global_position.x, 0.0, player.global_position.z)
	hud = get_tree().get_first_node_in_group("hud")
	if hud:
		hud.visible = false
	player.head.visible = false          # hides fists and headlight during the cinematic
	_build_ui()
	_build_rig()

# ---------- UI ----------
func _build_ui() -> void:
	layer = CanvasLayer.new()
	layer.layer = 30
	add_child(layer)

	tint = ColorRect.new()
	tint.color = Color(0.03, 0.12, 0.38, 0.0)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(tint)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	drift_box = VBoxContainer.new()
	drift_box.alignment = BoxContainer.ALIGNMENT_CENTER
	drift_box.add_theme_constant_override("separation", 6)
	drift_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drift_box.visible = false
	layer.add_child(drift_box)
	drift_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var title := Label.new()
	title.text = "INITIALIZING DRIFT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0))
	drift_box.add_child(title)

	pct_label = Label.new()
	pct_label.text = "0%"
	pct_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pct_label.add_theme_font_size_override("font_size", 16)
	drift_box.add_child(pct_label)

	bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(240, 12)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.max_value = 100.0
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.3, 0.85, 1.0)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.02, 0.05, 0.12, 0.9)
	back.set_border_width_all(1)
	back.border_color = Color(0.4, 0.7, 0.9)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)
	drift_box.add_child(bar)

	note = Label.new()
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 10)
	drift_box.add_child(note)

	var hint := Label.new()
	hint.text = "Hold Enter to skip"
	hint.modulate.a = 0.5
	layer.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN

# ---------- 3D rig: Jaeger, two helicopters, cables, camera ----------
func _build_rig() -> void:
	rig = Node3D.new()
	player.get_parent().add_child(rig)

	model = JaegerModel.build(s)
	rig.add_child(model)
	model.position = ground + Vector3(0, HANG_HEIGHT, 0)
	model.rotation.y = player.rotation.y
	model.visible = false # The player is inside the Jaeger; the exterior mesh must not clip through the view.

	for i in 2:
		var h := _make_heli()
		rig.add_child(h)
		helis.append(h)
		var c := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.25, 0.25, 1.0)
		c.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.08, 0.08, 0.08)
		c.material_override = m
		rig.add_child(c)
		cables.append(c)

	cam = Camera3D.new()
	rig.add_child(cam)

func _make_heli() -> Node3D:
	var h := Node3D.new()
	var body := Color(0.18, 0.22, 0.2)
	_part(h, Vector3(3.0, 2.6, 9.0), Vector3.ZERO, body)
	_part(h, Vector3(0.8, 0.8, 7.0), Vector3(0, 0.4, 7.5), body)
	var rotor := Node3D.new()
	rotor.name = "Rotor"
	rotor.position = Vector3(0, 1.9, 0)
	_part(rotor, Vector3(16.0, 0.15, 0.7), Vector3.ZERO, Color(0.08, 0.08, 0.08))
	_part(rotor, Vector3(0.7, 0.15, 16.0), Vector3.ZERO, Color(0.08, 0.08, 0.08))
	h.add_child(rotor)
	return h

func _part(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)

func _cable(node: Node3D, a: Vector3, b: Vector3) -> void:
	node.global_position = (a + b) * 0.5
	node.look_at(b, Vector3.RIGHT)
	node.scale = Vector3(1.0, 1.0, a.distance_to(b))

# ---------- Timeline ----------
func _process(delta: float) -> void:
	if done:
		return
	if Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER):
		_finish()
		return
	t += delta
	if phase == "drift":
		_drift_step()
	else:
		cine_t += delta
		_cine_step()

func _drift_step() -> void:
	if t < DRIFT_FLICKER:
		tint.color.a = 0.95 if randf() < 0.45 else randf_range(0.0, 0.3)   # blue flicker
	else:
		tint.color.a = 0.82
	drift_box.visible = t > 0.5

	var k := clampf((t - DRIFT_FLICKER) / DRIFT_FILL, 0.0, 1.0)
	k = 1.0 - pow(1.0 - k, 2.0)
	var shown := target_drift * k          # stops at the real drift value, not 100%
	if k < 1.0:
		shown = clampf(shown + randf_range(-1.5, 1.5) * (1.0 - k), 0.0, target_drift)
	bar.value = shown
	pct_label.text = "%d%%" % int(shown)

	if k >= 1.0:
		if target_drift < 40.0:
			note.text = "SYNC UNSTABLE"
			note.modulate = Color(1.0, 0.4, 0.3)
		elif target_drift < Jaeger.DRIFT_FULL:
			note.text = "PARTIAL SYNC: shared traits at reduced strength"
			note.modulate = Color(1.0, 0.8, 0.3)
		else:
			note.text = "NEURAL HANDSHAKE STABLE"
			note.modulate = Color(0.5, 1.0, 0.7)
	if t >= DRIFT_FLICKER + DRIFT_FILL + DRIFT_HOLD:
		_begin_cine()

func _begin_cine() -> void:
	phase = "cine"
	cine_t = 0.0
	drift_box.visible = false
	cam.make_current()
	create_tween().tween_property(tint, "color:a", 0.0, 0.4)

func _cine_step() -> void:
	var y := HANG_HEIGHT
	var u := 0.0
	if cine_t > FLY_IN:
		u = clampf((cine_t - FLY_IN) / LOWER, 0.0, 1.0)
		y = lerpf(HANG_HEIGHT, 0.0, u * u * (3.0 - 2.0 * u))
	model.position = ground + Vector3(0, y, 0)
	model.rotation.z = sin(cine_t * 1.7) * 0.05 * (1.0 - u)

<<<<<<< Updated upstream
	var rel := maxf(cine_t - (FLY_IN + LOWER), 0.0)               # after the drop: helicopters leave
	var approach := 1.0 - clampf(cine_t / FLY_IN, 0.0, 1.0)       # fly in from far away
	for i in helis.size():
		var side := -1.0 if i == 0 else 1.0
		var h: Node3D = helis[i]
		h.position = model.position + Vector3(side * (9.0 + rel * 14.0) * s, 30.0 * s + rel * 16.0, -90.0 * approach)
		(h.get_node("Rotor") as Node3D).rotation.y += 0.9
		var cable: Node3D = cables[i]
		cable.visible = rel < 0.35
		if cable.visible:
=======
	match phase:
		"glide":
			var u := clampf(t / GLIDE, 0.0, 1.0)
			var e := 1.0 - pow(1.0 - u, 3.0)                     # decelerate into the hover
			horiz = -fwd * GLIDE_DIST * (1.0 - e)
			y = lerpf(GLIDE_START_HEIGHT, HANG_HEIGHT, e)
			sway = sin(t * 1.3) * 0.035 + sin(t * 3.1) * 0.01
			pitch = 0.1 * (1.0 - u)                              # glance up at the helicopters
			trauma = maxf(trauma, 0.08)                          # rotor buffeting
			if t >= GLIDE:
				_set_phase("snap")
				trauma = 0.45
				_release()
		"snap":
			y = HANG_HEIGHT - 0.8 * s * (phase_t / SNAP)         # the lurch as the hooks open
			pitch = 0.06 * (phase_t / SNAP)
			if phase_t >= SNAP:
				_set_phase("fall")
				drop_y = y
		"fall":
			y = drop_y - 0.5 * GRAVITY * phase_t * phase_t
			var speed := GRAVITY * phase_t
			fov = base_fov + clampf(speed / 50.0, 0.0, 1.0) * 14.0
			pitch = 0.06
			trauma = maxf(trauma, clampf(speed / 60.0, 0.0, 1.0) * 0.5)
			if y <= 0.0:
				y = 0.0
				_set_phase("impact")
				_impact()
		"impact":
			y = 0.0
			# Legs buckle under the weight, then the frame pushes back up
			var env := phase_t / 0.08 if phase_t < 0.08 else exp(-(phase_t - 0.08) * 5.0)
			dip = 2.6 * s * env
			pitch = -0.28 * env
			fov = base_fov - 6.0 * env
			if phase_t >= IMPACT_HOLD:
				_finish()
				return

	model.position = ground + horiz + Vector3(0, y, 0)
	model.rotation.z = sway

	var shake := trauma * trauma
	trauma = maxf(trauma - 1.4 * delta, 0.0)
	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * shake * 1.2
	var rest: Transform3D = player.camera.global_transform
	var cockpit_position := model.to_global(Vector3(0.0, 10.72 * s - dip, -0.18 * s))
	var rot := Basis.from_euler(Vector3(
		pitch + randf_range(-1, 1) * shake * 0.06,
		randf_range(-1, 1) * shake * 0.06,
		sway + randf_range(-1, 1) * shake * 0.08))
	cam.global_transform = Transform3D(rest.basis * rot, cockpit_position + rest.basis * jitter)
	cam.fov = fov

	if escort != null and not escort.orbiting:
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			var h: Node3D = escort.helis[i]
			h.global_position = model.to_global(Vector3(side * HELI_OFFSET.x, HELI_OFFSET.y, HELI_OFFSET.z) * s)
			h.rotation = Vector3(0.06, model.rotation.y, sway * 2.0)   # nose slightly down: pulling forward
>>>>>>> Stashed changes
			var shoulder: Vector3 = model.to_global(Vector3(side * 3.3 * s, 9.8 * s, 0.0))
			_cable(cable, h.position + Vector3(0, -1.5, 0), shoulder)

	if y < 8.0 and not splashed:
		splashed = true
		Fx.splash(ground, 0.8)
	if u >= 1.0 and not landed:
		landed = true
		for i in 4:
			Fx.splash(ground + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), 1.0)

	var ang := 0.9 + cine_t * 0.12
	var dist := 46.0 * s
	cam.look_at_from_position(
		ground + Vector3(cos(ang) * dist, clampf(y * 0.5 + 12.0, 10.0, 40.0), sin(ang) * dist),
		ground + Vector3(0, y + 6.0 * s, 0))

	if cine_t >= FLY_IN + LOWER + RELEASE:
		_finish()

func _finish() -> void:
	if done:
		return
	done = true
	player.camera.make_current()
	player.head.visible = true
	if hud:
		hud.visible = true
	if rig:
		rig.queue_free()
	Game.intro = false
	player.add_trauma(0.8)
	Fx.splash(ground, 1.0)
	queue_free()          # also frees the UI layer
