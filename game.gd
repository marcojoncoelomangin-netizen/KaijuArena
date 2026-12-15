extends Node

const ARENA_SCENE := "res://main.tscn"
const MENU_SCENE := "res://main_menu.tscn"
const STRATEGY_SCENE := "res://strategy_screen.tscn"

var in_fight := false
var ending := false          # true during death sequences and end screens (no pausing)
var overlay: CanvasLayer
var intro := false
var intro_look := false      # mouse look is allowed during the drop once the drift starts

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keep working while the game is paused

func _unhandled_input(event: InputEvent) -> void:
	if in_fight and not ending and not intro and event.is_action_pressed("ui_cancel"):
		if get_tree().paused:
			resume()
		else:
			pause()
			
# ---------- State ----------
func reset() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	_close_overlay()
	in_fight = false
	ending = false
	intro = false
	intro_look = false

func begin_fight() -> void:
	reset()
	in_fight = true
	intro = true                      # cleared by DeployIntro when the drop finishes
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	
func enter_menu() -> void:            # called by menus and the strategy screen
	reset()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func start_ending() -> void:          # a death sequence has begun: no pausing now
	ending = true

# ---------- Pause ----------
func pause() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if GameState.arena_active:
		_open_overlay("PAUSED", "", [["Resume", resume], ["Retreat", retreat]])
	else:
		_open_overlay("PAUSED", "", [["Resume", resume], ["Restart", restart], ["Main Menu", to_menu]])

func resume() -> void:
	_close_overlay()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---------- Win / lose ----------
# outcome: "" normally, or "escaped" when the kaiju got away
func end_fight(won: bool, outcome := "") -> void:
	ending = true
	Engine.time_scale = 1.0
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var p = get_tree().get_first_node_in_group("player")
	var scorched: bool = p != null and p.overload_used and not p.exploded
	var escaped := outcome == "escaped"
	var melted := outcome == "meltdown"
	var silent := outcome == "crew_lost"

	if GameState.arena_active:
		var scav: bool = GameState.arena_scav
		# A silent Jaeger isn't destroyed: recovery crews tow it home with whatever hull it has
		var hull: float = p.health if ((won or scav or escaped or silent) and p) else 0.0
		GameState.finish_arena(won, hull, outcome)
		# Campaign fights end on the battle recap (result, pilot stats and trait picks)
		if not GameState.last_summary.is_empty():
			_close_overlay()
			overlay = CanvasLayer.new()
			overlay.layer = 50
			add_child(overlay)
			var recap := BattleRecap.new()
			overlay.add_child(recap)
			recap.setup(GameState.last_summary, func():
				GameState.last_summary = {}
				to_command())
			return
		if scav and not silent:
			if won:
				_open_overlay("SALVAGE COMPLETE", "The crew is hauling the samples aboard.",
					[["Return to Command", to_command]])
			else:
				_open_overlay("SALVAGE FAILED", "The samples were lost.",
					[["Return to Command", to_command]])
		elif silent:
			_open_overlay("CREW LOST", "No pilot is left alive at the controls. Recovery teams are towing the Jaeger home.",
				[["Return to Command", to_command]])
		elif melted:
			_open_overlay("REACTOR MELTDOWN", "The Jaeger is lost. Both pilots died in the meltdown.",
				[["Return to Command", to_command]])
		elif escaped:
			_open_overlay("KAIJU ESCAPED", "It dove into the ocean, wounded. It is still out there.",
				[["Return to Command", to_command]])
		elif won:
			var sub := "Jaeger hull at %d%%." % int(hull)
			if scorched:
				sub = "The overload scorched the Jaeger. Expect severe, expensive repairs."
			_open_overlay("VICTORY", sub, [["Return to Command", to_command]])
		else:
			_open_overlay("JAEGER DOWN", "The Jaeger has been lost.", [["Return to Command", to_command]])
		return

	if melted:
		_open_overlay("REACTOR MELTDOWN", "The Jaeger is lost, and so are both pilots.",
			[["Fight Again", restart], ["Main Menu", to_menu]])
	elif silent:
		_open_overlay("CREW LOST", "No pilot is left alive at the controls.",
			[["Try Again", restart], ["Main Menu", to_menu]])
	elif escaped:
		_open_overlay("KAIJU ESCAPED", "It dove into the ocean. Fight again?",
			[["Fight Again", restart], ["Main Menu", to_menu]])
	elif won:
		_open_overlay("VICTORY", "The kaiju is down.", [["Fight Again", restart], ["Main Menu", to_menu]])
	else:
		_open_overlay("JAEGER DOWN", "Pilot signal lost.", [["Try Again", restart], ["Main Menu", to_menu]])


# ---------- Scene changes ----------
func start_fight() -> void:           # Quick Fight from the main menu
	GameState.arena_active = false
	GameState.arena_scav = false
	get_tree().change_scene_to_file(ARENA_SCENE)

func restart() -> void:
	reset()
	get_tree().change_scene_to_file(ARENA_SCENE)

func to_menu() -> void:
	enter_menu()
	get_tree().change_scene_to_file(MENU_SCENE)

func retreat() -> void:
	var p = get_tree().get_first_node_in_group("player")
	var hull: float = p.health if p else 0.0
	GameState.finish_arena(false, hull)
	to_command()

func to_command() -> void:
	enter_menu()
	get_tree().change_scene_to_file(STRATEGY_SCENE)

# ---------- Menu building ----------
func _open_overlay(title: String, subtitle: String, options: Array) -> void:
	_close_overlay()
	overlay = CanvasLayer.new()
	overlay.layer = 50
	add_child(overlay)
	build_menu(overlay, title, subtitle, options, 0.65)

func _close_overlay() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null

# options = [["Button text", callable], ...]
func build_menu(parent: Node, title: String, subtitle: String, options: Array, dim := 0.65) -> Control:
	var root := Control.new()
	parent.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.04, 0.07, dim)
	root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	center.add_child(box)

	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 28)
	box.add_child(t)

	if subtitle != "":
		var s := Label.new()
		s.text = subtitle
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s.custom_minimum_size = Vector2(320, 0)
		s.add_theme_font_size_override("font_size", 12)
		box.add_child(s)

	for opt in options:
		var b := Button.new()
		b.text = opt[0]
		b.custom_minimum_size = Vector2(150, 22)
		b.pressed.connect(opt[1])
		box.add_child(b)
	return root
