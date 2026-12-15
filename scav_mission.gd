class_name ScavMission
extends Node

const DURATION := 45.0

var t := 0.0
var attack := false
var finished := false
var box: ScavBox
var kaiju: Node
var label: Label

func _ready() -> void:
	attack = GameState.arena_attack
	kaiju = get_tree().get_first_node_in_group("kaiju")

	box = ScavBox.new()
	get_parent().add_child(box)
	box.position = Vector3(14, 2.5, 5)
	box.destroyed.connect(_on_box_destroyed)

	if attack and kaiju != null:
		kaiju.scav_box = box
	elif kaiju != null:
		kaiju.queue_free()           # no second attack: just hold the position
		kaiju = null

	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(300, 0)
	layer.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 8)

func _process(delta: float) -> void:
	if finished or Game.ending or Game.intro:
		return
	t += delta
	var crew_hp := int(box.health / box.max_health * 100.0)
	if attack:
		label.text = "SALVAGE %d%%   CREW BOX %d%%\nProtect the crew: kill the kaiju!" % [
			int(minf(t / DURATION, 1.0) * 100.0), crew_hp]
	else:
		label.text = "SALVAGE %d%%   CREW BOX %d%%\nHold position" % [
			int(minf(t / DURATION, 1.0) * 100.0), crew_hp]
	if not attack and t >= DURATION:
		_complete()

func _complete() -> void:
	finished = true
	Game.start_ending()
	await get_tree().create_timer(1.0, true, false, true).timeout
	Game.end_fight(true)

func _on_box_destroyed() -> void:
	if finished:
		return
	finished = true
	if kaiju != null and is_instance_valid(kaiju):
		kaiju.dead = true                      # stop it, and stop punches counting
		kaiju.remove_from_group("kaiju")
	Game.start_ending()
	label.text = "CREW BOX DESTROYED"
	await get_tree().create_timer(1.5, true, false, true).timeout
	Game.end_fight(false)
	
