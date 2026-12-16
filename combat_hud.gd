class_name CombatHud
extends MarginContainer

## Bottom-centre combat readout: balance state and stability bar, stance, and contextual prompts
## (counter window, grapples, get-up). Reads the player each frame; no signals needed.

const BAL_COLORS := [Color(0.55, 0.9, 0.6), Color(1.0, 0.85, 0.3), Color(1.0, 0.45, 0.2), Color(1.0, 0.2, 0.2)]

var player: Node
var state_label: Label
var bar: ProgressBar
var fill := StyleBoxFlat.new()
var prompt: Label
var meter: ProgressBar
var meter_fill := StyleBoxFlat.new()
var static_rect: ColorRect

func setup(p: Node, back: StyleBox) -> void:
	player = p
	static_rect = ColorRect.new()
	static_rect.color = Color(0.75, 0.8, 0.9, 0.0)
	static_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_parent().add_child.call_deferred(static_rect)
	static_rect.set_anchors_and_offsets_preset.call_deferred(Control.PRESET_FULL_RECT)
	add_theme_constant_override("margin_bottom", 34)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_END
	add_child(box)

	prompt = Label.new()
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.custom_minimum_size = Vector2(260, 0)
	prompt.add_theme_font_size_override("font_size", 11)
	box.add_child(prompt)

	meter = ProgressBar.new()
	meter.custom_minimum_size = Vector2(160, 7)
	meter.show_percentage = false
	meter_fill.bg_color = Color(0.4, 0.8, 1.0)
	meter.add_theme_stylebox_override("fill", meter_fill)
	meter.add_theme_stylebox_override("background", back)
	meter.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	meter.visible = false
	box.add_child(meter)

	state_label = Label.new()
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state_label.add_theme_font_size_override("font_size", 10)
	box.add_child(state_label)

	bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(120, 5)
	bar.show_percentage = false
	bar.max_value = 100.0
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(bar)

	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player) or player.get("dyn") == null:
		visible = false
		return
	var dyn: JaegerDynamics = player.dyn
	visible = not player.dead and not Game.intro
	var bal: int = dyn.bal
	var col: Color = BAL_COLORS[bal]
	var t: String = JaegerDynamics.BAL_NAMES[bal]
	if dyn.brace_k > 0.5:
		t += "  |  BRACED"
	var head: float = player.part("head")
	if head <= 0.7:
		t += "  |  COCKPIT %d%%" % int(head * 100.0)
		if head <= 0.35:
			col = Color(1.0, 0.25, 0.2) if fmod(Time.get_ticks_msec() * 0.0033, 2.0) < 1.0 else col
	if player.brownout > 0.0:
		t += "  |  POWER LOW"
	var stat := CombatWeather.interference()
	if stat > 0.05:
		t += "  |  SENSOR STATIC"
	static_rect.color.a = stat * randf_range(0.08, 0.22)
	state_label.text = t
	state_label.add_theme_color_override("font_color", col)
	fill.bg_color = col
	bar.value = dyn.stability

	# Contextual prompt: arena prop interaction first (pickup / throw / topple / climb),
	# then the existing grapple / down / melee chain.
	var p_text := ""
	var m := -1.0
	var env = player.get("arena_env")
	if env != null and env.has_method("hud_prompt"):
		var ep: Array = env.hud_prompt()
		if ep.size() >= 2 and str(ep[0]) != "":
			p_text = str(ep[0])
			m = float(ep[1])
	var melee = player.get("melee")
	var k := get_tree().get_first_node_in_group("kaiju")
	var gr = k.get("grapple") if k != null else null
	if p_text == "":
		if gr != null and gr.active():
			var gp: Array = gr.hud_prompt()
			p_text = gp[0]
			m = gp[1]
		elif dyn.down > 0.0:
			p_text = "DOWN: mash SPACE to rise  |  A/D + SPACE to roll clear"
			m = 1.0 - dyn.down / JaegerDynamics.DOWN_TIME
		elif melee != null:
			var mp: Array = melee.hud_prompt()
			p_text = mp[0]
			m = mp[1]
	prompt.text = p_text
	var blink := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.012)
	prompt.modulate.a = blink if p_text != "" else 0.0
	meter.visible = m >= 0.0
	if m >= 0.0:
		meter.value = m * 100.0
