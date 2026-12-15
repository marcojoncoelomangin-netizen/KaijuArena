extends CanvasLayer

const PART_SHORT := {"head": "HD", "torso": "RX", "arm_l": "LA", "arm_r": "RA",
	"leg_l": "LL", "leg_r": "RL"}

# ---------- Scene nodes (each needs "Access as Unique Name") ----------
@onready var bar: ProgressBar = %HealthBar
@onready var label: Label = %HealthLabel
@onready var stamina_bar: ProgressBar = %StaminaBar
@onready var flash: ColorRect = %DamageFlash

# ---------- Styles ----------
var fill := StyleBoxFlat.new()
var back := StyleBoxFlat.new()
var stamina_fill := StyleBoxFlat.new()
var flash_tween: Tween
var spine_tween: Tween

# ---------- Jaeger / kaiju ----------
var player_ref: Node
var jaeger_name := "JAEGER"
var kaiju: Node
var k_name: Label
var k_bar: ProgressBar
var k_status: Label
var k_fill := StyleBoxFlat.new()
var k_cur := 0.0
var k_max := 0.0

# ---------- Crew and gear ----------
var crew: Crew
var crew_head: Label
var crew_labels: Array[Label] = []
var strain_label: Label
var strain_bar: ProgressBar
var strain_fill := StyleBoxFlat.new()
var chatter_label: Label
var chatter_tween: Tween
var gear_label: Label

# ---------- Components, overload, overlays ----------
var part_labels := {}
var head_cond := 1.0
var ov_box: Control
var ov_label: Label
var ov_bar: ProgressBar
var ov_fill := StyleBoxFlat.new()
var ov_tint: ColorRect
var static_rect: ColorRect
var blast_flash: ColorRect
var drift_flash: ColorRect
var drift_next := 0.0
var drift_pulses: Array = []          # [start, length, alpha] relative to drift_flicker_t
var drift_flicker_t := 0.0
var black_rects: Array = []
var black_a: Array = [0.0, 0.0]

func _ready() -> void:
	add_to_group("hud")
	flash.color = Color(1, 0, 0, 0)          # keep this first so the screen never starts red
	flash.visible = false

	fill.bg_color = Color.LIME_GREEN
	back.bg_color = Color(0.1, 0.1, 0.12, 0.85)
	back.set_border_width_all(1)
	back.border_color = Color(0.7, 0.8, 0.85)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)

	stamina_fill.bg_color = Color.GOLD
	stamina_bar.add_theme_stylebox_override("fill", stamina_fill)
	stamina_bar.add_theme_stylebox_override("background", back)

	if GameState.arena_active and GameState.arena_jaeger:
		jaeger_name = GameState.arena_jaeger.name.to_upper()
	label.text = jaeger_name

	# Full-screen effects sit behind the text panels
	black_rects = [_make_blackout(true), _make_blackout(false)]
	static_rect = _make_overlay(Color.BLACK)
	ov_tint = _make_overlay(Color(1.0, 0.1, 0.0))

	# These reuse `back`, so they must be built after it is configured
	_build_kaiju_panel()
	_build_crew_panel()
	_build_parts_panel()
	_build_overload_panel()

	# Aiming reticle for critical points
	var reticle := Label.new()
	reticle.text = "+"
	reticle.modulate.a = 0.65
	add_child(reticle)
	reticle.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	reticle.grow_horizontal = Control.GROW_DIRECTION_BOTH
	reticle.grow_vertical = Control.GROW_DIRECTION_BOTH

	# Low-drift neural flicker, under the reactor-blast flash
	drift_flash = ColorRect.new()
	drift_flash.color = Color(0.1, 0.35, 1.0, 0.0)
	drift_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(drift_flash)
	drift_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	drift_next = randf_range(6.0, 12.0)

	# The reactor-blast flash goes last so it draws on top of everything
	blast_flash = ColorRect.new()
	blast_flash.color = Color.WHITE
	blast_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blast_flash.modulate.a = 0.0
	add_child(blast_flash)
	blast_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	await get_tree().process_frame            # make sure the player and kaiju exist

	var player := get_tree().get_first_node_in_group("player")
	if player:
		player_ref = player
		var ch := CombatHud.new()
		add_child(ch)
		ch.setup(player, back)
		player.health_changed.connect(_on_health_changed)
		player.hit_taken.connect(_on_hit_taken)
		player.stamina_changed.connect(_on_stamina_changed)
		player.parts_changed.connect(_on_parts_changed)
		player.overload_warning.connect(_on_overload_warning)
		player.reactor_blast.connect(_on_blast)
		bar.max_value = player.max_health
		bar.value = player.health
		_on_health_changed(player.health, player.max_health)
		_on_stamina_changed(player.stamina, player.max_stamina, false)
		_on_parts_changed(player.parts)
		if player.get("crew") != null:
			crew = player.crew
			crew.chatter.connect(_on_chatter)

	kaiju = get_tree().get_first_node_in_group("kaiju")
	if kaiju:
		k_name.text = kaiju.display_name
		k_bar.max_value = kaiju.max_health
		k_bar.value = kaiju.health
		kaiju.health_changed.connect(_on_kaiju_health)
		_on_kaiju_health(kaiju.health, kaiju.max_health)

# ---------- Overlay helpers ----------
func _make_overlay(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.modulate.a = 0.0
	add_child(r)
	move_child(r, 0)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return r

# Half the screen goes dark when that seat's pilot ejects
func _make_blackout(is_left: bool) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color.BLACK
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_left = 0.0 if is_left else 0.5
	r.anchor_right = 0.5 if is_left else 1.0
	r.anchor_top = 0.0
	r.anchor_bottom = 1.0
	r.modulate.a = 0.0
	add_child(r)
	move_child(r, 0)
	return r

# ---------- Jaeger health ----------
func _on_health_changed(current: float, maximum: float) -> void:
	bar.max_value = maximum
	create_tween().tween_property(bar, "value", current, 0.25)

	var pct := current / maximum
	if pct > 0.5:
		fill.bg_color = Color.LIME_GREEN
	elif pct > 0.25:
		fill.bg_color = Color.ORANGE
	else:
		fill.bg_color = Color.RED
	label.text = "%s  %d / %d" % [jaeger_name, current, maximum]

func _on_hit_taken(softened: bool, kind := "") -> void:
	if kind == "spine":
		# No screen overlay: just a red blink on the hull readout, so it reads without the noise
		if spine_tween:
			spine_tween.kill()
		label.modulate = Color(1.0, 0.35, 0.3)
		spine_tween = create_tween()
		spine_tween.tween_property(label, "modulate", Color.WHITE, 0.3)
		return
	if flash_tween:
		flash_tween.kill()
	flash.visible = true
	var fade := 0.35
	if kind == "spit":
		# Acid: a green wash that lingers, much weaker when it splashes off the guard
		flash.color = Color(0.35, 1.0, 0.2, 0.12 if softened else 0.42)
		fade = 0.45 if softened else 1.1
	else:
		flash.color = Color(0.5, 0.7, 1.0, 0.15) if softened else Color(1.0, 0.0, 0.0, 0.45)
	flash_tween = create_tween()
	flash_tween.tween_property(flash, "color:a", 0.0, fade).set_ease(Tween.EASE_IN)
	flash_tween.tween_callback(func(): flash.visible = false)

func _on_stamina_changed(current: float, maximum: float, stunned: bool) -> void:
	stamina_bar.max_value = maximum
	stamina_bar.value = current
	if stunned:
		stamina_fill.bg_color = Color(0.55, 0.1, 0.1)
	elif current < maximum * 0.25:
		stamina_fill.bg_color = Color.ORANGE_RED
	else:
		stamina_fill.bg_color = Color.GOLD

# ---------- Kaiju panel (top right) ----------
func _build_kaiju_panel() -> void:
	var margin := MarginContainer.new()
	add_child(margin)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 8)

	var box := VBoxContainer.new()
	margin.add_child(box)

	k_name = Label.new()
	k_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(k_name)

	k_bar = ProgressBar.new()
	k_bar.custom_minimum_size = Vector2(160, 12)
	k_bar.show_percentage = false
	k_fill.bg_color = Color.CRIMSON
	k_bar.add_theme_stylebox_override("fill", k_fill)
	k_bar.add_theme_stylebox_override("background", back)
	box.add_child(k_bar)

	k_status = Label.new()
	k_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(k_status)

	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	margin.grow_horizontal = Control.GROW_DIRECTION_BEGIN

func _on_kaiju_health(current: float, maximum: float) -> void:
	k_cur = current
	k_max = maximum
	k_bar.max_value = maximum
	var pct := current / maximum
	var degraded := head_cond < 0.35 and current > 0.0

	# A damaged head means coarse sensor readings
	var shown := ceilf(pct * 4.0) / 4.0 * maximum if degraded else current
	create_tween().tween_property(k_bar, "value", shown, 0.25)

	if degraded:
		k_status.text = "Sensors degraded"
		k_fill.bg_color = Color.GRAY
	elif current <= 0.0:
		k_status.text = "Defeated"
	elif pct > 0.75:
		k_status.text = "Healthy"
		k_fill.bg_color = Color.CRIMSON
	elif pct > 0.4:
		k_status.text = "Wounded"
		k_fill.bg_color = Color.ORANGE_RED
	elif pct > 0.15:
		k_status.text = "Badly hurt"
		k_fill.bg_color = Color.ORANGE
	else:
		k_status.text = "Near death"
		k_fill.bg_color = Color.GOLD

# ---------- Crew panel (bottom left), gear line and radio chatter (bottom centre) ----------
func _build_crew_panel() -> void:
	var margin := MarginContainer.new()
	add_child(margin)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	var box := VBoxContainer.new()
	margin.add_child(box)

	crew_head = Label.new()
	crew_head.text = "CREW   [Z] eject L   [C] eject R"
	box.add_child(crew_head)
	for i in 2:
		var l := Label.new()
		box.add_child(l)
		crew_labels.append(l)

	strain_label = Label.new()
	strain_label.visible = false
	box.add_child(strain_label)
	strain_bar = ProgressBar.new()
	strain_bar.custom_minimum_size = Vector2(160, 8)
	strain_bar.show_percentage = false
	strain_bar.visible = false
	strain_bar.add_theme_stylebox_override("fill", strain_fill)
	strain_bar.add_theme_stylebox_override("background", back)
	box.add_child(strain_bar)

	margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	margin.grow_vertical = Control.GROW_DIRECTION_BEGIN

	chatter_label = Label.new()
	chatter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chatter_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	chatter_label.custom_minimum_size = Vector2(300, 0)
	chatter_label.modulate.a = 0.0
	add_child(chatter_label)
	chatter_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 40)
	chatter_label.grow_vertical = Control.GROW_DIRECTION_BEGIN

	gear_label = Label.new()
	gear_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gear_label.custom_minimum_size = Vector2(300, 0)
	add_child(gear_label)
	gear_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 78)
	gear_label.grow_vertical = Control.GROW_DIRECTION_BEGIN

func _on_chatter(who: String, text: String, color: Color) -> void:
	chatter_label.text = "%s: %s" % [who, text]
	chatter_label.add_theme_color_override("font_color", color)
	if chatter_tween:
		chatter_tween.kill()
	chatter_label.modulate.a = 1.0
	chatter_tween = create_tween()
	chatter_tween.tween_interval(3.0)
	chatter_tween.tween_property(chatter_label, "modulate:a", 0.0, 0.6)

# ---------- Component panel (bottom right) ----------
func _build_parts_panel() -> void:
	var margin := MarginContainer.new()
	add_child(margin)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	var grid := GridContainer.new()
	grid.columns = 3
	margin.add_child(grid)
	var layout := ["", "head", "", "arm_l", "torso", "arm_r", "leg_l", "", "leg_r"]
	for id in layout:
		var l := Label.new()
		l.custom_minimum_size = Vector2(44, 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(l)
		if id != "":
			part_labels[id] = l
	margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	margin.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	margin.grow_vertical = Control.GROW_DIRECTION_BEGIN

func _on_parts_changed(parts: Dictionary) -> void:
	for id in part_labels:
		var v: float = parts[id]
		var l: Label = part_labels[id]
		if v <= 0.0:
			l.text = "%s X" % PART_SHORT[id]
			l.modulate = Color(0.6, 0.1, 0.1)
		else:
			l.text = "%s %d" % [PART_SHORT[id], int(v)]
			l.modulate = Color.WHITE if v > 66.0 else (Color.ORANGE if v > 33.0 else Color.RED)
	head_cond = float(parts["head"]) / 100.0
	if k_max > 0.0:
		_on_kaiju_health(k_cur, k_max)         # refresh the kaiju readout quality

# ---------- Overload panel (top centre) ----------
func _build_overload_panel() -> void:
	var margin := MarginContainer.new()
	add_child(margin)
	margin.add_theme_constant_override("margin_top", 40)
	var box := VBoxContainer.new()
	margin.add_child(box)

	ov_label = Label.new()
	ov_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov_label.custom_minimum_size = Vector2(300, 0)
	ov_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(ov_label)

	ov_bar = ProgressBar.new()
	ov_bar.custom_minimum_size = Vector2(220, 10)
	ov_bar.show_percentage = false
	ov_bar.max_value = 100.0
	ov_fill.bg_color = Color.ORANGE
	ov_bar.add_theme_stylebox_override("fill", ov_fill)
	ov_bar.add_theme_stylebox_override("background", back)
	box.add_child(ov_bar)

	ov_box = margin
	margin.visible = false
	margin.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	margin.grow_horizontal = Control.GROW_DIRECTION_BOTH

func _on_overload_warning(text: String, level: int) -> void:
	var colors := [Color.WHITE, Color.GOLD, Color.ORANGE, Color.RED, Color(1.0, 0.2, 0.2)]
	ov_label.text = text
	ov_label.add_theme_color_override("font_color", colors[clampi(level, 0, 4)])

func _on_blast() -> void:
	blast_flash.modulate.a = 1.0
	create_tween().tween_property(blast_flash, "modulate:a", 0.0, 0.6).set_delay(0.15)

# ---------- Per-frame updates ----------
func _process(delta: float) -> void:
	if player_ref == null:
		return
	var t := Time.get_ticks_msec() * 0.001
	_update_drift_flicker(delta)

	# Kaiju name plus its current behaviour (personality, mood, bracing, fleeing)
	if kaiju != null and is_instance_valid(kaiju) and kaiju.is_inside_tree():
		k_name.text = "%s\n%s" % [kaiju.display_name, kaiju.behaviour_text()]

	# Weapons, special status and the navy gunboat
	if gear_label != null and player_ref.get("gear") != null:
		var gt: String = player_ref.gear.hud_text()
		var bm := get_tree().get_first_node_in_group("boat_manager")
		if bm != null:
			var bt: String = bm.hud_text()
			if bt != "":
				gt += "\n" + bt
		gear_label.text = gt

	# Crew seats and the half-screen blackout
	if crew != null and crew_labels.size() >= 2:
		for i in 2:
			var p: Pilot = crew.pilots[i]
			var side := "L" if i == 0 else "R"
			var l := crew_labels[i]
			var seat_empty: bool = crew.both_ejected or crew.ejected_idx == i or crew.killed[i] or crew.crew_lost

			if crew.ejecting_idx == i and not crew.both_ejected:
				l.text = "%s  %s  EJECTING %.1fs" % [side, p.name, crew.eject_timer]
				l.modulate = Color(1.0, 0.6, 0.1)
				# The feed flickers out as the seat fires
				var progress := 1.0 - crew.eject_timer / Crew.EJECT_TIME
				black_a[i] = randf_range(0.0, 0.5) * (0.3 + progress)
			elif seat_empty:
				if crew.killed[i]:
					l.text = "%s  %s  -- KIA --" % [side, p.name]
				elif crew.crew_lost:
					l.text = "%s  -- NO PILOT --" % side
				elif crew.both_ejected:
					l.text = "%s  -- EJECTED --" % side
				elif crew.lock_timer > 0.0:
					l.text = "%s  -- SEAT EMPTY --  side offline %.1fs" % [side, crew.lock_timer]
				else:
					l.text = "%s  -- SEAT EMPTY --  (%s ejected)" % [side, p.name]
				l.modulate = Color(1.0, 0.25, 0.25)
				black_a[i] = move_toward(black_a[i], 1.0, delta * 8.0)
			else:
				var tag := "  SOLO" if crew.solo() else ""
				l.text = "%s  %s  Lv%d  [%s]%s" % [side, p.name, p.level, p.personality_name(), tag]
				l.modulate = Color.WHITE
				black_a[i] = move_toward(black_a[i], 0.0, delta * 8.0)
			black_rects[i].modulate.a = black_a[i]

		var hint := ""
		if player_ref.overload_available():
			hint = "   [R] OVERLOAD"
		crew_head.text = "CREW   [Z] eject L   [C] eject R" + hint
		crew_head.modulate = Color(1.0, 0.4, 0.3).lerp(Color.WHITE, 0.5 + 0.5 * sin(t * 8.0)) \
			if hint != "" else Color.WHITE

		var ov: bool = player_ref.overload_active
		var show_strain := crew.solo() or ov
		strain_label.visible = show_strain
		strain_bar.visible = show_strain
		if show_strain:
			if ov:
				strain_label.text = "NEURAL STRAIN  (overload)"
			else:
				strain_label.text = "NEURAL STRAIN  (proficiency %d)" % int(crew.solo_pilot().proficiency)
			strain_bar.value = crew.strain
			if crew.strain < 60.0:
				strain_fill.bg_color = Color.GOLD
			elif crew.strain < 85.0:
				strain_fill.bg_color = Color.ORANGE_RED
			else:
				strain_fill.bg_color = Color.RED

	# Reactor instability: urgent, pulsing, and faster as it climbs
	if player_ref.overload_active and not player_ref.exploded:
		var inst: float = player_ref.instability
		ov_box.visible = true
		ov_bar.value = inst
		if inst < 50.0:
			ov_fill.bg_color = Color.ORANGE
		elif inst < 75.0:
			ov_fill.bg_color = Color.ORANGE_RED
		else:
			ov_fill.bg_color = Color.RED
		var pulse := 0.5 + 0.5 * sin(t * (6.0 + inst * 0.15))
		ov_label.modulate.a = 0.55 + 0.45 * pulse
		ov_tint.modulate.a = inst / 100.0 * (0.1 + 0.25 * pulse)
	else:
		ov_box.visible = false
		ov_tint.modulate.a = 0.0

	# Damaged head: the view dims and flickers
	var flick := 1.0
	if head_cond < 0.4 and randf() < 0.08:
		flick = randf_range(1.5, 2.5)
	static_rect.modulate.a = clampf((1.0 - head_cond) * 0.35 * flick, 0.0, 0.7)

# ---------- Low drift: the neural handshake slips now and then ----------
# Stable sync (drift >= Jaeger.DRIFT_FULL) never flickers; the worse the drift,
# the more often and the stronger the blue flicker.
func _update_drift_flicker(delta: float) -> void:
	if drift_flash == null:
		return
	if drift_pulses.size() > 0:
		drift_flicker_t += delta
		var a := 0.0
		var finished := true
		for p in drift_pulses:
			var local: float = drift_flicker_t - float(p[0])
			if local < float(p[1]):
				finished = false
				if local >= 0.0:
					a = maxf(a, float(p[2]))
		drift_flash.color.a = a
		if finished:
			drift_pulses.clear()
		return

	var badness := _drift_badness()
	if badness <= 0.0:
		drift_flash.color.a = 0.0
		return
	drift_next -= delta
	if drift_next > 0.0:
		return
	drift_next = lerpf(26.0, 3.5, badness) * randf_range(0.7, 1.3)
	drift_flicker_t = 0.0
	var start := 0.0
	for _i in 2 + int(round(badness * 3.0)):
		var length := randf_range(0.04, 0.09)
		drift_pulses.append([start, length, lerpf(0.12, 0.5, badness) * randf_range(0.6, 1.0)])
		start += length + randf_range(0.03, 0.12)

func _drift_badness() -> float:
	if Game.intro or Game.ending or crew == null or crew.solo() or crew.both_ejected:
		return 0.0                       # no handshake to slip without two pilots in the drift
	if player_ref.get("dead") == true:
		return 0.0
	var d: float = crew.jaeger.drift if crew.jaeger != null else 72.0
	return clampf((Jaeger.DRIFT_FULL - d) / Jaeger.DRIFT_FULL, 0.0, 1.0)
