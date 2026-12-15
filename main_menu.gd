extends CanvasLayer

const SLOTS := [
	["weapon_l", "Left weapon [Q]"], ["weapon_r", "Right weapon [E]"], ["special", "Special [F]"],
	["legs", "Legs"], ["torso", "Torso"], ["reactor", "Reactor"],
]

var menu: Control
var loadout_screen: Control
var desc: Label

func _ready() -> void:
	Game.enter_menu()
	var options := []
	if GameState.campaign_active and not GameState.game_over:
		options.append(["Continue Campaign", _open_campaign])
	if SaveGame.exists():
		options.append(["Load Saved Game", _load_game])
	options.append(["New Campaign", _new_campaign])
	options.append(["Quick Fight", _open_loadout])
	options.append(["Quit", get_tree().quit])
	menu = Game.build_menu(self, "KAIJU ARENA", "Pacific Rim-inspired prototype", options, 1.0)

func _open_campaign() -> void:
	get_tree().change_scene_to_file(Game.STRATEGY_SCENE)

func _load_game() -> void:
	if SaveGame.load_game():
		_open_campaign()

func _new_campaign() -> void:
	GameState.campaign_active = false
	_open_campaign()

# ---------- Quick Fight loadout ----------
func _choices(slot: String) -> Array:
	var out := []
	if slot.begins_with("weapon"):
		out.append(["fist", "Fist"])
	else:
		out.append(["", "None"])
	for id in Economy.ITEMS:
		var it: Dictionary = Economy.ITEMS[id]
		var ok: bool = it.kind == "weapon" if slot.begins_with("weapon") \
			else (it.kind == "special" if slot == "special" else (it.kind == "part" and it.slot == slot))
		if ok:
			out.append([id, it.name])
	return out

func _open_loadout() -> void:
	menu.visible = false
	loadout_screen = UiStyle.screen_root(self)
	UiStyle.backdrop(loadout_screen)

	var center := CenterContainer.new()
	loadout_screen.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var card := UiStyle.panel(UiStyle.PANEL, UiStyle.BORDER, 12.0)
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)

	var title := UiStyle.label("QUICK FIGHT LOADOUT", UiStyle.SIZE_TITLE + 4, UiStyle.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := UiStyle.label("Pick weapons and parts, then drop in.", UiStyle.SIZE_SMALL + 1, UiStyle.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	box.add_child(UiStyle.heading("EQUIPMENT", UiStyle.SIZE_SMALL + 1))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 4)
	box.add_child(grid)

	var first: Control = null
	for s in SLOTS:
		var slot: String = s[0]
		var l := UiStyle.label(s[1], UiStyle.SIZE_BODY, UiStyle.MUTED)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		grid.add_child(l)

		var ob := OptionButton.new()
		ob.custom_minimum_size = Vector2(190, 22)
		var choices := _choices(slot)
		var current := str(Gear.quick_loadout.get(slot, choices[0][0]))
		for i in choices.size():
			ob.add_item(choices[i][1], i)
			ob.set_item_metadata(i, choices[i][0])
			if choices[i][0] == current:
				ob.select(i)
		ob.item_selected.connect(func(i: int): _pick(slot, str(ob.get_item_metadata(i))))
		ob.focus_entered.connect(func(): _describe(str(ob.get_item_metadata(ob.selected))))
		ob.mouse_entered.connect(func(): _describe(str(ob.get_item_metadata(ob.selected))))
		grid.add_child(ob)
		if first == null:
			first = ob

	var desc_panel := UiStyle.panel(UiStyle.PANEL_DEEP, UiStyle.BORDER_DIM, 4.0)
	box.add_child(desc_panel)
	desc = UiStyle.para("", UiStyle.SIZE_BODY - 1, Color(0.7, 0.88, 1.0))
	desc.custom_minimum_size = Vector2(320, 30)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	desc_panel.add_child(desc)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	for b in [["Fight", Game.start_fight], ["Back", _close_loadout]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.custom_minimum_size = Vector2(110, 26)
		btn.add_theme_font_size_override("font_size", UiStyle.SIZE_HEADING)
		btn.pressed.connect(b[1])
		row.add_child(btn)

	first.grab_focus()

func _pick(slot: String, id: String) -> void:
	Gear.quick_loadout[slot] = id
	_describe(id)

func _describe(id: String) -> void:
	if id == "fist":
		desc.text = "Standard fist."
	elif id == "":
		desc.text = "Nothing fitted."
	else:
		desc.text = Economy.ITEMS[id].desc

func _close_loadout() -> void:
	loadout_screen.queue_free()
	menu.visible = true
