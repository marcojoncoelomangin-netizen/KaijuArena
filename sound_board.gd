extends Control

# Sound Board: audition candidate sounds before they're wired into gameplay.
# Run this scene directly (F6 on sound_board.tscn).

const DIR := "res://audio/candidates/"
# [section title, [[file stem, button label, one-line description], ...]]
const SECTIONS := [
	["JAEGER PUNCH / IMPACT", [
		["punch_B_cinematic", "B  CINEMATIC", "sub thump + steel ring, big hall (kept)"],
		["punch_C_industrial", "C  INDUSTRIAL", "hiss wind-up, dry steel clank (kept)"],
		["punch_D_steel_slam", "D  STEEL SLAM", "thick plate-on-plate slam, new"],
		["punch_E_sub_crunch", "E  SUB CRUNCH", "deep sub, distorted crunch, new"],
		["punch_F_clank_ring_off", "F  CLANK RING-OFF", "hard clank, metal ring tail, new"],
	]],
	["KAIJU ROAR", [
		["roar_A_rex_bellow", "A  REX BELLOW", "rattle into chesty bellow"],
		["roar_B_hybrid_shriek", "B  HYBRID SHRIEK", "low snarl + piercing shriek"],
		["roar_C_stalker_rattle", "C  STALKER", "creepy purr, sudden snarl"],
		["roar_D_titan_layered", "D  TITAN", "everything stacked, falls away"],
	]],
]

var _player := AudioStreamPlayer.new()
var _now: Label
var _buttons: Array[Button] = []


func _ready() -> void:
	theme = UiStyle.theme()
	set_anchors_preset(PRESET_FULL_RECT)
	add_child(_player)
	_player.finished.connect(_on_finished)

	var bg := ColorRect.new()
	bg.color = UiStyle.BG
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	margin.add_child(col)
	col.add_child(UiStyle.label("SOUND BOARD", UiStyle.SIZE_TITLE, UiStyle.ACCENT))
	col.add_child(UiStyle.label("Click to play. Pick the punch and roar that fit.", UiStyle.SIZE_SMALL, UiStyle.MUTED))

	for section in SECTIONS:
		col.add_child(UiStyle.label(section[0], UiStyle.SIZE_HEADING, UiStyle.GOLD))
		var row := HBoxContainer.new()
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 6)
		col.add_child(row)
		for entry in section[1]:
			var file: String = entry[0] + ".wav"
			var stream: AudioStream = load(DIR + file)
			var b := Button.new()
			b.text = "%s\n%s" % [entry[1], entry[2]]
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.tooltip_text = file
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.size_flags_vertical = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size.x = 60
			b.disabled = stream == null
			b.pressed.connect(_play.bind(b, stream, file))
			row.add_child(b)
			_buttons.append(b)

	var bar := HBoxContainer.new()
	col.add_child(bar)
	_now = UiStyle.label("Nothing playing", UiStyle.SIZE_SMALL, UiStyle.MUTED)
	_now.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_now)
	var stop := Button.new()
	stop.text = "STOP"
	stop.pressed.connect(func() -> void:
		_player.stop()
		_on_finished())
	bar.add_child(stop)


func _play(button: Button, stream: AudioStream, file: String) -> void:
	_player.stop()
	_player.stream = stream
	_player.play()
	for b in _buttons:
		b.modulate = Color.WHITE
	button.modulate = UiStyle.ACCENT
	_now.text = "Playing: %s  (%.1f s)" % [file, stream.get_length()]


func _on_finished() -> void:
	for b in _buttons:
		b.modulate = Color.WHITE
	_now.text = "Nothing playing"
