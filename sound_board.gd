extends Control

# Sound Board: audition the candidate sound directions side by side.
# Run this scene directly (F6 on sound_board.tscn). Not wired into gameplay.

const DIR := "res://audio/candidates/"
const SOUNDS := ["drift", "punch", "roar"]
const SOUND_TITLES := ["DRIFT SEQUENCE", "JAEGER PUNCH", "KAIJU ROAR"]
const DIRECTIONS := [
	["A", "crushed", "A  COMPRESSED / CRUSHED", "lo-fi, bit-crushed, slammed, retro cartridge"],
	["B", "cinematic", "B  BIG CINEMATIC", "deep sub-bass, huge reverb, film trailer"],
	["C", "industrial", "C  INDUSTRIAL / MECHANICAL", "servos, hydraulics, dry steel clank"],
	["D", "eerie", "D  EERIE / ANALOG", "detuned drones, tape warble, spooky"],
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
	col.add_child(UiStyle.label("SOUND BOARD  -  pick a direction", UiStyle.SIZE_TITLE, UiStyle.ACCENT))
	col.add_child(UiStyle.label("Rows are sonic directions, columns are the same three moments. Click to play.",
			UiStyle.SIZE_SMALL, UiStyle.MUTED))

	var grid := GridContainer.new()
	grid.columns = 1 + SOUNDS.size()
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	col.add_child(grid)

	grid.add_child(Control.new())
	for title in SOUND_TITLES:
		var h := UiStyle.label(title, UiStyle.SIZE_BODY, UiStyle.HEADING)
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(h)

	for d in DIRECTIONS:
		var info := VBoxContainer.new()
		info.custom_minimum_size.x = 190
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		info.add_child(UiStyle.label(d[2], UiStyle.SIZE_BODY, UiStyle.GOLD))
		info.add_child(UiStyle.label(d[3], UiStyle.SIZE_SMALL, UiStyle.DIM))
		grid.add_child(info)
		for s in SOUNDS:
			var file: String = "%s_%s_%s.wav" % [d[0], d[1], s]
			var stream: AudioStream = load(DIR + file)
			var b := Button.new()
			b.text = "%s  %s" % [d[0], s.to_upper()]
			b.tooltip_text = file
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.size_flags_vertical = Control.SIZE_EXPAND_FILL
			b.disabled = stream == null
			b.pressed.connect(_play.bind(b, stream, file))
			grid.add_child(b)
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
