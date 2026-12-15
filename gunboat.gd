class_name GunBoat
extends Boat

const ATTACK_TIME := 15.0
const COOLDOWN := 30.0
const SHELL_DAMAGE := 6.0
const SHELL_INTERVAL := 1.3
const ORBIT_RADIUS := 36.0
const STRIKE_DISTANCE := 34.0

var attacking := false
var attack_t := 0.0
var cd := 0.0
var fire_t := 0.0
var bait_t := 0.0
var angle := randf() * TAU
var strafe := 1.0

func _init() -> void:
	kind = "navy"

func hud_state() -> String:
	if dead:
		return "SUNK"
	if attacking:
		return "ATTACK RUN %ds" % ceili(attack_t)
	if cd > 0.0:
		return "reloading %ds" % ceili(cd)
	return "ready"

func order_attack() -> String:
	if dead:
		return "The gunboat has been sunk."
	if attacking:
		return "The gunboat is already attacking."
	if cd > 0.0:
		return "Gunboat reloading (%ds)." % ceili(cd)
	attacking = true
	attack_t = ATTACK_TIME
	fire_t = 0.6
	bait_t = 0.0
	strafe = [-1.0, 1.0].pick_random()
	return ""

func _move(delta: float) -> void:
	cd = maxf(cd - delta, 0.0)
	var k := get_tree().get_first_node_in_group("kaiju") as Node3D
	if attacking:
		attack_t -= delta
		if attack_t <= 0.0 or k == null:
			attacking = false
			cd = COOLDOWN
		else:
			_attack_run(delta, k)
			return
	_roam(delta)

func _roam(delta: float) -> void:
	angle += delta * speed / ORBIT_RADIUS * 0.6
	var goal := Vector3(cos(angle) * ORBIT_RADIUS, 0.0, sin(angle) * ORBIT_RADIUS)
	var flat := Vector3(global_position.x, 0.0, global_position.z)
	heading = (goal - flat).normalized()
	global_position += heading * speed * 0.6 * delta
	_face(delta)

func _attack_run(delta: float, k: Node3D) -> void:
	var to_k := k.global_position - global_position
	to_k.y = 0.0
	var d := to_k.length()
	var dir := to_k.normalized()
	var v := speed
	var winding: bool = k.has_method("is_winding_up") and k.is_winding_up()
	if winding and d < 48.0:
		heading = dir.cross(Vector3.UP) * strafe       # sidestep the attack
		v = speed * 1.9
	elif d > STRIKE_DISTANCE + 4.0:
		heading = dir
	elif d < STRIKE_DISTANCE - 6.0:
		heading = -dir
	else:
		heading = dir.cross(Vector3.UP) * strafe
		v = speed * 0.6
	_keep_in_bounds()
	global_position += heading * v * delta
	_face(delta)

	fire_t -= delta
	bait_t -= delta
	if fire_t <= 0.0 and d < 55.0:
		fire_t = SHELL_INTERVAL
		_fire(k)
	if bait_t <= 0.0:
		bait_t = 3.0
		if k.has_method("distract"):
			k.distract(self)

func _fire(k: Node3D) -> void:
	var shell := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.6
	s.height = 1.2
	s.radial_segments = 6
	s.rings = 3
	shell.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.7, 0.2)
	shell.material_override = m
	get_tree().current_scene.add_child(shell)
	shell.global_position = global_position + Vector3(0, 3, 0)
	# Fire is directed by spotter helicopters: bad flying weather means wider, weaker shelling
	var air := CombatWeather.air_support()
	var scatter := 2.0 + (1.0 - air) * 7.0
	var dest := k.global_position + Vector3(randf_range(-scatter, scatter), 5.0, randf_range(-scatter, scatter))
	var shell_dmg := SHELL_DAMAGE * lerpf(0.6, 1.0, air)
	var tw := shell.create_tween()
	tw.tween_property(shell, "global_position", dest, 0.4)
	tw.tween_callback(func():
		if is_instance_valid(k) and k.has_method("take_damage") \
				and Vector2(dest.x - k.global_position.x, dest.z - k.global_position.z).length() < 3.4 * k.mesh.scale.y + 1.5:
			k.take_damage(shell_dmg, false, "naval", dest)
		Fx.splash(dest, 0.6)
		shell.queue_free())
