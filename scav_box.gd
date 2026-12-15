class_name ScavBox
extends StaticBody3D

signal destroyed

# Put your model in res://assets/ and edit these four lines
const MODEL_PATH := "res://rearocks/fisherBoat.glb"
const MODEL_SCALE := 1.0
const MODEL_Y_ROT := 0.0
const MODEL_Y_OFFSET := -2.5     # the body sits 2.5 up, so this drops a base-pivot model to the floor

var health := 120.0
var max_health := 120.0
var dead := false
var overlay := StandardMaterial3D.new()

func _ready() -> void:
	var visual := ModelLoader.load_model(MODEL_PATH, Vector3(5, 5, 5), Color(0.95, 0.75, 0.2),
		MODEL_SCALE, MODEL_Y_ROT, MODEL_Y_OFFSET)
	add_child(visual)

	# A red overlay that fades in as the crew box takes damage, so it works on any model
	overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlay.albedo_color = Color(1, 0, 0, 0)
	for m in visual.find_children("*", "MeshInstance3D", true, false):
		m.material_overlay = overlay

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(5, 5, 5)
	cs.shape = bs
	add_child(cs)

func take_damage(amount: float, _stuns := false, _kind := "") -> void:
	if dead:
		return
	health = maxf(health - amount, 0.0)
	overlay.albedo_color = Color(1, 0, 0, (1.0 - health / max_health) * 0.6)
	Fx.splash(global_position, 0.5)
	if health <= 0.0:
		dead = true
		destroyed.emit()

func add_trauma(_amount: float) -> void:
	pass
