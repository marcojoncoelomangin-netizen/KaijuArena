extends CanvasLayer

<<<<<<< Updated upstream
=======
const WeatherScript = preload("res://weather.gd")

const SLOTS := [
	["weapon_l", "Left [Q]"], ["weapon_r", "Right [E]"], ["special", "Special [F]"],
	["legs", "Legs"], ["torso", "Torso"], ["reactor", "Reactor"],
]

const KAIJU_CATEGORIES := [
	["Cat I (0.85x)", 0.85],
	["Cat II (1.15x)", 1.15],
	["Cat III (1.50x)", 1.50],
	["Cat IV (1.90x)", 1.90],
	["Cat V (2.35x)", 2.35],
]

# Persists Quick Fight arena & kaiju settings across restarts until changed
static var quick_arena := {
	"map": "",          # "" = random, or key in BattleMaps.MAPS
	"weather": "",      # "" = random, or key in Weather.TYPES
	"time": "",         # "" = random, or key in Weather.TIMES
	"power": 1.15,      # Cat II default
	"species": "",      # "" = random, or key in KaijuGenome.SPECIES
	"personality": "",  # "" = random, or key in KaijuGenome.PERSONALITIES
}

var menu: Control
var loadout_screen: Control
var desc: Label

>>>>>>> Stashed changes
func _ready() -> void:
	Game.enter_menu()
	var options := []
	if GameState.campaign_active and not GameState.game_over:
		options.append(["Continue Campaign", _open_campaign])
	if SaveGame.exists():
		options.append(["Load Saved Game", _load_game])
	options.append(["New Campaign", _new_campaign])
	options.append(["Quick Fight", Game.start_fight])
	options.append(["Quit", get_tree().quit])
	Game.build_menu(self, "KAIJU ARENA", "Pacific Rim-inspired prototype", options, 1.0)

func _open_campaign() -> void:
	get_tree().change_scene_to_file(Game.STRATEGY_SCENE)

func _load_game() -> void:
	if SaveGame.load_game():
		_open_campaign()

func _new_campaign() -> void:
	GameState.campaign_active = false
	_open_campaign()
<<<<<<< Updated upstream
=======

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

	var card := UiStyle.panel(UiStyle.PANEL, UiStyle.BORDER, 8.0)
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)

	var title := UiStyle.label("QUICK FIGHT LOADOUT", UiStyle.SIZE_TITLE + 2, UiStyle.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	box.add_child(UiStyle.heading("EQUIPMENT", UiStyle.SIZE_SMALL))

	# 2 pairs per row: [Label, Dropdown, Label, Dropdown]
	var eq_grid := GridContainer.new()
	eq_grid.columns = 4
	eq_grid.add_theme_constant_override("h_separation", 8)
	eq_grid.add_theme_constant_override("v_separation", 3)
	box.add_child(eq_grid)

	var first: Control = null
	for s in SLOTS:
		var slot: String = s[0]
		var l := UiStyle.label(s[1], UiStyle.SIZE_BODY - 1, UiStyle.MUTED)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		eq_grid.add_child(l)

		var ob := OptionButton.new()
		ob.custom_minimum_size = Vector2(148, 20)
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
		eq_grid.add_child(ob)
		if first == null:
			first = ob

	box.add_child(UiStyle.heading("ARENA & KAIJU", UiStyle.SIZE_SMALL))
	var arena_grid := GridContainer.new()
	arena_grid.columns = 4
	arena_grid.add_theme_constant_override("h_separation", 8)
	arena_grid.add_theme_constant_override("v_separation", 3)
	box.add_child(arena_grid)

	var map_choices := [["", "Random Map"]]
	for mid in BattleMaps.MAPS:
		map_choices.append([mid, BattleMaps.MAPS[mid].name])
	_add_arena_option(arena_grid, "Map", "map", map_choices, "Choose battlefield: Port City, Rural, or Open Sea.")

	var wx_choices := [["", "Random Wx"]]
	for wid in WeatherScript.TYPES:
		wx_choices.append([wid, WeatherScript.TYPES[wid].label])
	_add_arena_option(arena_grid, "Weather", "weather", wx_choices, "Affects visibility, footing, wind, and lightning.")

	var time_choices := [["", "Random Time"]]
	for tid in WeatherScript.TIMES:
		time_choices.append([tid, WeatherScript.TIMES[tid].label])
	_add_arena_option(arena_grid, "Time", "time", time_choices, "Time of day: lighting, sky, and visibility.")

	var cat_choices := []
	for c in KAIJU_CATEGORIES:
		cat_choices.append([c[1], c[0]])
	_add_arena_option(arena_grid, "Kaiju Lvl", "power", cat_choices, "Scales kaiju size, health, and damage.")

	var sp_choices := [["", "Random Sp."]]
	for sid in KaijuGenome.SPECIES:
		sp_choices.append([sid, KaijuGenome.SPECIES[sid].label])
	_add_arena_option(arena_grid, "Species", "species", sp_choices, "Controls kaiju build, resistances, and traits.")

	var pers_choices := [["", "Random Mood"]]
	for pid in KaijuGenome.PERSONALITIES:
		pers_choices.append([pid, KaijuGenome.PERSONALITIES[pid].label])
	_add_arena_option(arena_grid, "AI Mood", "personality", pers_choices, "Controls aggression, spacing, and attacks.")

	var desc_panel := UiStyle.panel(UiStyle.PANEL_DEEP, UiStyle.BORDER_DIM, 3.0)
	box.add_child(desc_panel)
	desc = UiStyle.para("", UiStyle.SIZE_BODY - 1, Color(0.7, 0.88, 1.0))
	desc.custom_minimum_size = Vector2(460, 24)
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
		btn.custom_minimum_size = Vector2(105, 24)
		btn.add_theme_font_size_override("font_size", UiStyle.SIZE_BODY)
		btn.pressed.connect(b[1])
		row.add_child(btn)

	first.grab_focus()

func _add_arena_option(grid: GridContainer, label_text: String, key: String, choices: Array, hint: String) -> void:
	var l := UiStyle.label(label_text, UiStyle.SIZE_BODY - 1, UiStyle.MUTED)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	grid.add_child(l)

	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(148, 20)
	var current = quick_arena.get(key)
	for i in choices.size():
		ob.add_item(str(choices[i][1]), i)
		ob.set_item_metadata(i, choices[i][0])
		if typeof(choices[i][0]) == typeof(current) and choices[i][0] == current:
			ob.select(i)
	ob.item_selected.connect(func(i: int):
		quick_arena[key] = ob.get_item_metadata(i)
		_describe_arena(key, ob.get_item_metadata(i), hint))
	ob.focus_entered.connect(func(): _describe_arena(key, ob.get_item_metadata(ob.selected), hint))
	ob.mouse_entered.connect(func(): _describe_arena(key, ob.get_item_metadata(ob.selected), hint))
	grid.add_child(ob)

func _describe_arena(key: String, val, fallback: String) -> void:
	if key == "weather" and str(val) != "":
		desc.text = WeatherScript.forecast_text(str(val), str(quick_arena.get("time", "")))
	elif key == "time" and str(val) != "":
		desc.text = WeatherScript.time_forecast_text(str(val))
	elif key == "power":
		desc.text = "Category %s threat: %.2fx kaiju strength." % [GameState.category_text(float(val)), float(val)]
	else:
		desc.text = fallback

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
>>>>>>> Stashed changes
