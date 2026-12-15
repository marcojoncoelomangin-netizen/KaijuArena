class_name BattleRecap
extends Control

# Full-screen battle recap: mission result in the middle, each pilot's stats on their own
# side with three trait boxes under them. Level-up offers appear in those boxes to pick from.

const SIDE_W := 236.0
const BOX_H := 58.0

var s := {}
var on_continue: Callable
var detail: Label

func setup(summary: Dictionary, done: Callable) -> void:
	s = summary
	on_continue = done
	theme = UiStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()

func _build() -> void:
	for c in get_children():
		c.queue_free()
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.04, 0.07, 1.0)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	margin.add_child(col)

	# Header
	var won: bool = s.won
	var title := _label(s.title, 22, Color(0.5, 1.0, 0.7) if won else Color(1.0, 0.45, 0.35))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var sub := "%s vs %s" % [s.jaeger, s.kaiju]
	if s.where != "":
		sub += " at %s" % s.where
	sub += "    Hull %d%% > %d%%" % [int(s.hull_before), int(s.hull_after)]
	if s.rows.size() == 2 and float(s.drift_after) > 0.0:
		sub += "    Drift %d%% > %d%%" % [int(s.drift_before), int(s.drift_after)]
	var subl := _label(sub, 10, Color(0.75, 0.85, 0.95))
	subl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(subl)

	# Body: left pilot | what happened | right pilot
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	var rows: Array = s.rows
	row.add_child(_pilot_panel(rows[0]) if rows.size() > 0 else _spacer())
	row.add_child(_middle())
	row.add_child(_pilot_panel(rows[1]) if rows.size() > 1 else _spacer())

	# Footer: hover text, then continue
	detail = _label("Hover a box to read it.", 9, Color(0.7, 0.8, 0.9))
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size = Vector2(0, 24)
	col.add_child(detail)
	var cont := Button.new()
	cont.text = "Continue" if not _choices_left() else "Continue (choices can wait in the Pilots screen)"
	cont.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cont.custom_minimum_size = Vector2(160, 22)
	cont.pressed.connect(func(): on_continue.call())
	col.add_child(cont)

func _spacer() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(SIDE_W, 0)
	return c

func _choices_left() -> bool:
	for r in s.rows:
		var p: Pilot = r.pilot
		if not p.kia and (p.pending_picks > 0 or (p.prestige_unlocked and p.prestige == "")):
			return true
	return not _veteran_offer().is_empty()

# ---------- Pilot side ----------
func _pilot_panel(r: Dictionary) -> Control:
	var p: Pilot = r.pilot
	var dead: bool = p.kia or str(r.status).begins_with("Killed")
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(SIDE_W, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.09, 0.14)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.25, 0.45, 0.6) if not dead else Color(0.5, 0.15, 0.12)
	sb.set_content_margin_all(5)
	panel.add_theme_stylebox_override("panel", sb)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	panel.add_child(v)
	v.add_child(_label("%s SEAT" % str(r.seat).to_upper(), 8, Color(0.5, 0.65, 0.8)))
	v.add_child(_label(p.name, 13, Color.WHITE if not dead else Color(1.0, 0.5, 0.45)))
	v.add_child(_label("Lv%d %s   %s" % [p.level, p.personality_name(), r.status], 9,
		Color(1.0, 0.45, 0.4) if dead else Color(0.8, 0.85, 0.9)))

	if not dead:
		# XP bar
		var xb := ProgressBar.new()
		xb.custom_minimum_size = Vector2(0, 8)
		xb.show_percentage = false
		xb.max_value = p.xp_needed() if p.level < Pilot.MAX_LEVEL else 1.0
		xb.value = p.xp if p.level < Pilot.MAX_LEVEL else 1.0
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(0.35, 0.8, 1.0)
		xb.add_theme_stylebox_override("fill", fill)
		v.add_child(xb)
		var xp_text := "+%d XP" % int(r.xp)
		if int(r.levels) > 0:
			xp_text += "   LEVEL UP! > Lv%d" % p.level
		v.add_child(_label(xp_text, 10, Color(1.0, 0.9, 0.4) if int(r.levels) > 0 else Color(0.6, 0.9, 1.0)))

	if s.played:
		var acc := 0 if int(r.swings) == 0 else roundi(100.0 * float(r.hits) / float(r.swings))
		v.add_child(_label("Hits %d/%d (%d%%)   Damage %d" % [r.hits, r.swings, acc, int(r.damage)], 9, Color(0.85, 0.9, 0.95)))
		v.add_child(_label("Weak points %d   Peak fear %d%%" % [r.crits, int(r.peak_fear)], 9, Color(0.85, 0.9, 0.95)))
	if not dead:
		v.add_child(_label("Mood: %s   Fatigue %d%%" % [p.emotional_state(), int(p.fatigue)], 9, Color(0.7, 0.8, 0.9)))
	for n in r.notes:
		if not str(n).begins_with("Reached level") and str(n) != "Trait choice ready":
			v.add_child(_label("* " + str(n), 9, Color(1.0, 0.85, 0.4)))

	if dead:
		return panel

	# Three boxes: the level-up offer if there is one, otherwise their trait slots
	var picking := p.pending_picks > 0 and not p.pick_offer.is_empty()
	v.add_child(_label("CHOOSE A TRAIT" if picking else "TRAITS", 9,
		Color(1.0, 0.9, 0.4) if picking else Color(0.5, 0.65, 0.8)))
	var boxes := HBoxContainer.new()
	boxes.add_theme_constant_override("separation", 3)
	v.add_child(boxes)
	for i in 3:
		if picking:
			var id: String = p.pick_offer[i] if i < p.pick_offer.size() else ""
			boxes.add_child(_trait_box(id, "pick", p) if id != "" else _empty_box("-"))
		elif i < p.traits.size():
			boxes.add_child(_trait_box(p.traits[i], "owned", p))
		else:
			boxes.add_child(_empty_box("Empty slot"))

	# Fourth (Prestige) slot
	if p.prestige_unlocked and p.prestige == "":
		v.add_child(_label("PRESTIGE UNLOCKED: CHOOSE ONE", 9, Color(1.0, 0.75, 0.3)))
		var pb := HBoxContainer.new()
		pb.add_theme_constant_override("separation", 3)
		v.add_child(pb)
		for id in p.prestige_offer:
			pb.add_child(_trait_box(id, "prestige", p))
	elif p.prestige != "":
		v.add_child(_label("PRESTIGE: " + Pilot.trait_info(p.prestige).name, 9, Color(1.0, 0.75, 0.3)))
	return panel

func _trait_box(id: String, mode: String, p: Pilot) -> Control:
	var info := Pilot.trait_info(id)
	var b := Button.new()
	b.custom_minimum_size = Vector2((SIDE_W - 16.0) / 3.0, BOX_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = false
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 8)
	b.text = "%s\n%s" % [info.name, Pilot.describe(id)]
	var tip := "%s: %s (%s)" % [info.name, info.desc, Pilot.describe(id)]
	var sb := StyleBoxFlat.new()
	sb.set_border_width_all(1)
	sb.set_content_margin_all(3)
	match mode:
		"pick":
			sb.bg_color = Color(0.12, 0.16, 0.08)
			sb.border_color = Color(1.0, 0.85, 0.35)
			tip += "  Click to learn it."
		"prestige", "veteran":
			sb.bg_color = Color(0.16, 0.11, 0.05)
			sb.border_color = Color(1.0, 0.6, 0.2)
			tip += "  Click to take it." if mode == "veteran" else "  Prestige: always full strength. Click to take it."
		_:
			sb.bg_color = Color(0.06, 0.12, 0.18)
			sb.border_color = Color(0.3, 0.5, 0.65)
	b.add_theme_stylebox_override("normal", sb)
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = sb.bg_color.lightened(0.15)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("focus", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.mouse_entered.connect(func(): detail.text = tip)
	b.focus_entered.connect(func(): detail.text = tip)
	match mode:
		"pick":
			b.pressed.connect(func():
				GameState.pick_trait(p, id)
				_build())
		"prestige":
			b.pressed.connect(func():
				GameState.pick_prestige(p, id)
				_build())
	return b

func _empty_box(text: String) -> Control:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2((SIDE_W - 16.0) / 3.0, BOX_H)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 8)
	l.modulate = Color(0.45, 0.5, 0.55)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.09)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.18, 0.25, 0.32)
	l.add_theme_stylebox_override("normal", sb)
	return l

# ---------- Middle: what happened ----------
func _middle() -> Control:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 3)
	scroll.add_child(v)
	v.add_child(_label("MISSION REPORT", 9, Color(0.5, 0.65, 0.8)))
	if s.played:
		v.add_child(_wrap("Damage taken: %d" % int(s.damage_taken), Color(0.85, 0.9, 0.95)))
	if s.rows.size() == 2:
		v.add_child(_wrap("Kills together: %d" % int(s.kills_together), Color(0.85, 0.9, 0.95)))
	for line in s.lines.slice(0, 7):
		v.add_child(_wrap("- " + str(line), Color(0.8, 0.85, 0.9)))
	for u in s.unlocks:
		v.add_child(_wrap(str(u), Color(1.0, 0.8, 0.35)))
	var offer := _veteran_offer()
	if not offer.is_empty():
		v.add_child(_label("VETERAN TRAIT (this pair only)", 9, Color(1.0, 0.75, 0.3)))
		var j := _jaeger()
		for id in offer:
			var b := _trait_box(id, "veteran", null)
			b.custom_minimum_size = Vector2(0, 34)
			b.pressed.connect(func():
				GameState.life.choose_veteran(j, id)
				_build())
			v.add_child(b)
	return scroll

func _jaeger() -> Jaeger:
	for j in GameState.living_jaegers():
		if j.name == s.jaeger:
			return j
	return null

func _veteran_offer() -> Array:
	var j := _jaeger()
	return GameState.life.pending_veteran(j) if j != null else []

# ---------- Helpers ----------
func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _wrap(text: String, color: Color) -> Label:
	var l := _label(text, 9, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
