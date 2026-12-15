class_name Boat
extends Node3D

signal destroyed(boat: Boat)

# Change the paths to your own GLB files. scale / rot fix model size and facing.
const TYPES := {
	"fishing": {"label": "Fishing boat", "path": "res://searocks/fisherBoat.glb",
		"size": Vector3(4, 3, 9), "color": Color(0.3, 0.5, 0.8), "scale": 1.0, "rot": 0.0,
		"health": 40.0, "speed": 5.0, "flee": true, "penalty": 2.0},
	"shipping": {"label": "Cargo ship", "path": "res://searocks/ShipperBoat.glb",
		"size": Vector3(8, 7, 26), "color": Color(0.6, 0.3, 0.2), "scale": 1.0, "rot": 0.0,
		"health": 120.0, "speed": 3.0, "flee": false, "penalty": 5.0},
	"navy": {"label": "Navy gunboat", "path": "res://searocks/Navyboat.glb",
		"size": Vector3(5, 4, 16), "color": Color(0.4, 0.45, 0.5), "scale": 1.0, "rot": 0.0,
		"health": 160.0, "speed": 11.0, "flee": false, "penalty": 4.0},
}

var kind := "fishing"
var cfg := {}
var health := 50.0
var max_health := 50.0
var speed := 5.0
var penalty := 2.0
var dead := false
var heading := Vector3.FORWARD
var wander_t := 0.0
var phase := randf() * TAU
var visual: Node3D

func _ready() -> void:
	cfg = TYPES[kind]
	add_to_group("boats")
	health = cfg.health
	max_health = health
	speed = cfg.speed
	penalty = cfg.penalty
	visual = ModelLoader.load_model(cfg.path, cfg.size, cfg.color, cfg.scale, cfg.rot)
	add_child(visual)
	heading = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	global_position.y = Fx.WATER_LEVEL

func _physics_process(delta: float) -> void:
	if dead:
		return
	_move(delta)
	var t := Time.get_ticks_msec() * 0.001
	var w = get_node_or_null("/root/Weather")               # by path: Boat is a global class
	var rough: float = 0.5 + 2.0 * (float(w.water_roughness()) if w != null else 0.0)   # storms toss boats harder
	global_position.y = Fx.WATER_LEVEL + sin(t * 1.6 + phase) * 0.3 * rough
	visual.rotation.z = sin(t * 1.3 + phase) * 0.05 * rough
	visual.rotation.x = cos(t * 1.1 + phase) * 0.03

# Civilians wander, and small boats flee the kaiju. The gunboat overrides this.
func _move(delta: float) -> void:
	wander_t -= delta
	var v := speed
	var k := get_tree().get_first_node_in_group("kaiju") as Node3D
	if cfg.flee and k != null and _flat_dist(k.global_position) < 35.0:
		var away := global_position - k.global_position
		away.y = 0.0
		heading = away.normalized()
		v = speed * 1.7
	elif wander_t <= 0.0:
		wander_t = randf_range(5.0, 9.0)
		if cfg.flee:
			heading = heading.rotated(Vector3.UP, randf_range(-1.0, 1.0))
	_keep_in_bounds()
	global_position += heading * v * delta
	_face(delta)

func _keep_in_bounds() -> void:
	var p := global_position
	var sea := BattleMaps.boat_rect()
	if not sea.has_point(Vector2(p.x, p.z)):
		var c := sea.get_center()
		heading = Vector3(c.x - p.x, 0.0, c.y - p.z).normalized()

func _face(delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, atan2(-heading.x, -heading.z), 3.0 * delta)

func _flat_dist(p: Vector3) -> float:
	return Vector2(global_position.x - p.x, global_position.z - p.z).length()

func take_damage(amount: float, _stuns := false, _kind := "") -> void:
	if dead:
		return
	health -= amount
	Fx.splash(global_position, 0.5)
	if health <= 0.0:
		_sink()

func _sink() -> void:
	dead = true
	destroyed.emit(self)
	Fx.splash(global_position, 1.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position:y", Fx.WATER_LEVEL - 7.0, 2.5).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(visual, "rotation:z", 0.9, 2.5)
	tw.chain().tween_callback(queue_free)
