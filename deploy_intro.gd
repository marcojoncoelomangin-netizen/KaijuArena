class_name DeployIntro
extends Node

# First-person drop: the Jaeger is carried in by two helicopters while the drift
# initialises (black -> blue flicker -> blue -> fade to the real view), then it is
# released and slams into the sea. The helicopters stay and circle the fight.

const BLACK := 0.5
const FLICKER := 0.9
const DRIFT_FILL := 2.6
const DRIFT_HOLD := 0.6
const BLUE_FADE := 1.3
const VISION := 1.7                    # hexagon optics boot after the drift locks in
const BLUE_ALPHA := 0.88               # the approach stays faintly visible behind the drift readout
const GLIDE := 7.0                     # carried flight, overlaps the whole drift sequence
const GLIDE_DIST := 110.0
const GLIDE_START_HEIGHT := 62.0
const HANG_HEIGHT := 42.0
const SNAP := 0.22                     # cables let go: a short lurch before free fall
const GRAVITY := 62.0
const IMPACT_HOLD := 0.9
const HELI_OFFSET := Vector3(9.0, 23.0, -22.0)    # model space; ahead and above so they stay in view

var player
var rig: Node3D
var cam: Camera3D
var model: Node3D
var escort                             # heli_escort.gd
var s := 1.0
var cables: Array = []
var layer: CanvasLayer
var black: ColorRect
var tint: ColorRect
var hex: ColorRect
var hex_mat: ShaderMaterial
var drift_box: VBoxContainer
var pct_label: Label
var bar: ProgressBar
var note: Label
var target_drift := 70.0
var t := 0.0
var phase := "glide"                   # glide -> snap -> fall -> impact
var phase_t := 0.0
var ground := Vector3.ZERO
var fwd := Vector3.FORWARD
var hud: Node
var base_fov := 75.0
var trauma := 0.0
var drop_y := HANG_HEIGHT
var done := false
var drift_sfx: AudioStreamPlayer
var drift_sfx_started := false

const DRIFT_SFX := preload("res://audio/drift_intro.wav")
const HEX_BOOT := preload("res://hex_boot.gdshader")
const DRIFT_SFX_OFFSET := 0.5   # skips the near-silent lead-in so the lock-in hit lands as the bar fills
const DRIFT_SFX_FADE := 0.35

func _ready() -> void:
	player = get_tree().get_first_node_in_group("player")
	if player == null:
		Game.intro = false
		queue_free()
		return
	var jg: Jaeger = GameState.arena_jaeger if GameState.arena_active else null
	target_drift = jg.drift if jg != null else 72.0
	s = jg.height / 60.0 if jg != null else 1.0
	_anchor()
	base_fov = player.camera.fov
	hud = get_tree().get_first_node_in_group("hud")
	if hud:
		hud.visible = false
	player.head.visible = false          # hides fists and headlight during the cinematic
	_build_ui()
	_build_rig()
	_cine_step(0.0)
	cam.make_current()
	drift_sfx = AudioStreamPlayer.new()
	drift_sfx.stream = DRIFT_SFX
	drift_sfx.volume_db = -4.0
	add_child(drift_sfx)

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

	hex = ColorRect.new()
	hex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hex_mat = ShaderMaterial.new()
	hex_mat.shader = HEX_BOOT
	hex_mat.set_shader_parameter("tint", Color(0.03, 0.12, 0.38, BLUE_ALPHA))
	hex_mat.set_shader_parameter("edge", Color(1.0, 0.58, 0.18))   # orange optics lattice
	hex.material = hex_mat
	hex.visible = false
	layer.add_child(hex)
	hex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	black = ColorRect.new()
	black.color = Color(0, 0, 0, 1)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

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
	title.add_theme_color_override("font_color", UiStyle.ACCENT)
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
	note.add_theme_font_size_override("font_size", UiStyle.SIZE_BODY)
	note.add_theme_color_override("font_color", UiStyle.MUTED)
	drift_box.add_child(note)

	var hint := Label.new()
	hint.text = "Hold Enter to skip"
	hint.modulate.a = 0.6
	hint.add_theme_font_size_override("font_size", UiStyle.SIZE_SMALL + 1)
	layer.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN

# ---------- 3D rig: Jaeger, cables, camera; helicopters live in the escort ----------
func _build_rig() -> void:
	rig = Node3D.new()
	player.get_parent().add_child(rig)

	model = JaegerModel.build(s)
	rig.add_child(model)
	model.rotation.y = player.rotation.y

	escort = preload("res://heli_escort.gd").new()
	player.get_parent().add_child(escort)      # outlives the intro so it can circle the fight

	for i in 2:
		var c := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.1, 0.1, 1.0)
		c.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.08, 0.08, 0.08)
		c.material_override = m
		rig.add_child(c)
		cables.append(c)

	cam = Camera3D.new()
	cam.fov = base_fov
	rig.add_child(cam)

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
	# Started here, not in _ready, so the scene-load hitch can't push the lock-in hit off the bar.
	if not drift_sfx_started and t >= 0.1:
		drift_sfx_started = true
		drift_sfx.play(DRIFT_SFX_OFFSET + t)
	Game.intro_look = t >= BLACK
	_drift_step()
	_cine_step(delta)

func _drift_step() -> void:
	var flick_end := BLACK + FLICKER
	var fill_end := flick_end + DRIFT_FILL
	var fade_start := fill_end + DRIFT_HOLD
	if t < BLACK:
		black.color.a = 1.0
		tint.color.a = 0.0
	elif t < flick_end:
		black.color.a = 1.0 if randf() < 0.5 else 0.0     # blue stutters through the black
		tint.color.a = BLUE_ALPHA
	else:
		# The drift blue is now carried by the closed hexagons, which open as the optics boot
		black.color.a = 0.0
		tint.color.a = 0.0
		var vis := clampf((t - fade_start) / VISION, 0.0, 1.0)
		hex.visible = vis < 1.0
		hex_mat.set_shader_parameter("progress", vis)
		var vp := get_viewport().get_visible_rect().size
		hex_mat.set_shader_parameter("aspect", vp.x / maxf(vp.y, 1.0))
	drift_box.visible = t > flick_end and t < fade_start + BLUE_FADE * 0.5

	# Cockpit lights come on with the drift
	var frame := get_tree().get_first_node_in_group("cockpit_frame")
	if frame != null:
		frame.power = clampf((t - flick_end) / DRIFT_FILL, 0.0, 1.0)

	# Memories flash through each pilot's half as the two minds connect
	if t > flick_end and t < fill_end:
		var rabbit := get_tree().get_first_node_in_group("drift_rabbit")
		if rabbit != null and randf() < get_process_delta_time() * 1.6:
			rabbit.flash(randi() % 2, randf_range(0.12, 0.25), randf_range(0.35, 0.6))

	var k := clampf((t - flick_end) / DRIFT_FILL, 0.0, 1.0)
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

func _cine_step(delta: float) -> void:
	phase_t += delta
	_anchor()
	var horiz := Vector3.ZERO
	var y := HANG_HEIGHT
	var pitch := 0.0
	var dip := 0.0
	var fov := base_fov
	var sway := 0.0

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
			pitch = -0.42 * env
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
	var offset := model.position - ground + Vector3(0, -dip, 0)
	var rot := Basis.from_euler(Vector3(
		pitch + randf_range(-1, 1) * shake * 0.06,
		randf_range(-1, 1) * shake * 0.06,
		sway + randf_range(-1, 1) * shake * 0.08))
	cam.global_transform = Transform3D(rest.basis * rot, rest.origin + offset + rest.basis * jitter)
	cam.fov = fov

	if escort != null and not escort.orbiting:
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			var h: Node3D = escort.helis[i]
			h.global_position = model.to_global(Vector3(side * HELI_OFFSET.x, HELI_OFFSET.y, HELI_OFFSET.z) * s)
			h.rotation = Vector3(0.06, model.rotation.y, sway * 2.0)   # nose slightly down: pulling forward
			var shoulder: Vector3 = model.to_global(Vector3(side * 3.3 * s, 9.8 * s, 0.0))
			_cable(cables[i], h.global_position + Vector3(0, -1.5, 0), shoulder)

func _set_phase(p: String) -> void:
	phase = p
	phase_t = 0.0

## The map loader moves the Jaeger to its spawn point in a deferred call that can land after this
## node's _ready, so the drop follows the player's live position instead of a one-off snapshot.
func _anchor() -> void:
	ground = Vector3(player.global_position.x, 0.0, player.global_position.z)
	ground.y = BattleMaps.ground_y(ground)             # quays and fields are above the seabed
	fwd = -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	if model != null:
		model.rotation.y = player.rotation.y

func _release() -> void:
	for c in cables:
		c.visible = false
	if escort != null:
		escort.start_orbit()

func _impact() -> void:
	trauma = 1.0
	model.visible = false                 # the knee-buckle dip would put the camera inside its arms
	Fx.hit_stop(0.12)
	Fx.splash(ground, 1.0)
	for i in 8:
		var a := TAU * i / 8.0
		Fx.splash(ground + Vector3(cos(a), 0, sin(a)) * randf_range(6.0, 11.0) * s, 1.0)
	Fx.splash(ground + Vector3(0, 0.5, 0), 1.4)

func _finish() -> void:
	if done:
		return
	done = true
	if phase == "glide" or phase == "snap":
		_release()                        # skipped: the helicopters still go up to circle
	player.camera.make_current()
	player.head.visible = true
	if hud:
		hud.visible = true
	var frame := get_tree().get_first_node_in_group("cockpit_frame")
	if frame != null:
		frame.power = 1.0
	if rig:
		rig.queue_free()
	Game.intro = false
	Game.intro_look = false
	player.add_trauma(0.6 if phase == "impact" else 0.8)
	if phase != "impact":
		Fx.splash(ground, 1.0)
	_release_drift_sfx()
	queue_free()          # also frees the UI layer

## Hands the drift sound to the scene root so a skip fades it instead of cutting it off.
func _release_drift_sfx() -> void:
	if drift_sfx == null or not drift_sfx.playing:
		return
	var host := get_parent()
	if host == null:
		return
	var pos := drift_sfx.get_playback_position()
	drift_sfx.reparent(host)
	if not drift_sfx.playing:          # leaving the tree can stop playback
		drift_sfx.play(pos)
	var tw := drift_sfx.create_tween()
	tw.tween_property(drift_sfx, "volume_db", -60.0, DRIFT_SFX_FADE)
	tw.tween_callback(drift_sfx.queue_free)
	drift_sfx.finished.connect(drift_sfx.queue_free)
