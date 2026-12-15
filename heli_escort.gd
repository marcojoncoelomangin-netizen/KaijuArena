extends Node3D

# The two drop helicopters. DeployIntro steers them while they carry the Jaeger;
# after the drop they climb away and circle above the fight with blinking lights.

const ORBIT_HEIGHT := 28.0
const ORBIT_MIN_RADIUS := 26.0
const ORBIT_SPEED := 0.22            # radians per second
const CATCH_UP := 0.9                # how quickly they ease onto the orbit after release
const STROBE_PERIOD := 1.3
const STROBE_ON := 0.07

var helis: Array[Node3D] = []
var strobes: Array[Node3D] = []
var orbiting := false
var orbit_angle := 0.0
var t := 0.0

func _ready() -> void:
	for i in 2:
		var h := _make_heli()
		add_child(h)
		helis.append(h)

func start_orbit() -> void:
	if orbiting:
		return
	orbiting = true
	var c := _orbit_center()
	var d := helis[0].global_position - c
	orbit_angle = atan2(d.z, d.x)    # start the circle where the first helicopter already is

func _process(delta: float) -> void:
	t += delta
	for i in helis.size():
		var h := helis[i]
		(h.get_node("Rotor") as Node3D).rotation.y += delta * 40.0
		# Strobes are offset so the two helicopters never blink together
		var ph := fmod(t + i * STROBE_PERIOD * 0.5, STROBE_PERIOD)
		strobes[i].visible = ph < STROBE_ON or (ph > STROBE_ON * 2.5 and ph < STROBE_ON * 3.5)
		(h.get_node("Beacon") as Node3D).visible = fmod(t + i * 0.4, 1.0) < 0.5

	if not orbiting:
		return
	orbit_angle += ORBIT_SPEED * delta
	var c := _orbit_center()
	var r := maxf(_fight_span() * 0.5 + 12.0, ORBIT_MIN_RADIUS)
	var k := 1.0 - exp(-CATCH_UP * delta)
	for i in helis.size():
		var h := helis[i]
		var a := orbit_angle + PI * i
		var target := c + Vector3(cos(a) * r, ORBIT_HEIGHT + sin(t * 0.7 + i) * 1.5, sin(a) * r)
		var prev := h.global_position
		h.global_position = prev.lerp(target, k)
		var vel := h.global_position - prev
		vel.y = 0.0
		if vel.length() > 0.001:
			# Nose along the flight path, banked into the turn
			var want := Basis.looking_at(vel.normalized(), Vector3.UP).rotated(vel.normalized(), -0.18).orthonormalized()
			h.basis = h.basis.orthonormalized().slerp(want, 1.0 - exp(-3.0 * delta)).orthonormalized()

func _orbit_center() -> Vector3:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var kj := get_tree().get_first_node_in_group("kaiju") as Node3D
	if p == null:
		return Vector3.ZERO
	var c := p.global_position
	if kj != null and is_instance_valid(kj):
		c = (c + kj.global_position) * 0.5
	return Vector3(c.x, 0.0, c.z)

func _fight_span() -> float:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var kj := get_tree().get_first_node_in_group("kaiju") as Node3D
	if p == null or kj == null or not is_instance_valid(kj):
		return 0.0
	return Vector2(p.global_position.x - kj.global_position.x, p.global_position.z - kj.global_position.z).length()

# ---------- Model ----------
func _make_heli() -> Node3D:
	var h := Node3D.new()
	var body := Color(0.18, 0.22, 0.2)
	_part(h, Vector3(3.0, 2.6, 9.0), Vector3.ZERO, body)
	_part(h, Vector3(0.8, 0.8, 7.0), Vector3(0, 0.4, 7.5), body)
	var rotor := Node3D.new()
	rotor.name = "Rotor"
	rotor.position = Vector3(0, 1.9, 0)
	_part(rotor, Vector3(16.0, 0.15, 0.7), Vector3.ZERO, Color(0.08, 0.08, 0.08))
	_part(rotor, Vector3(0.7, 0.15, 16.0), Vector3.ZERO, Color(0.08, 0.08, 0.08))
	h.add_child(rotor)

	# Navigation lights: red port, green starboard, blinking red beacon, white strobe
	_lamp(h, Vector3(-1.6, 0.0, -1.0), Color(1.0, 0.1, 0.05))
	_lamp(h, Vector3(1.6, 0.0, -1.0), Color(0.1, 1.0, 0.25))
	var beacon := _lamp(h, Vector3(0, 1.4, 1.5), Color(1.0, 0.15, 0.1))
	beacon.name = "Beacon"
	var strobe_mesh := _lamp(h, Vector3(0, -1.4, 0), Color(1, 1, 1))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 1.0, 1.0)
	light.light_energy = 4.0
	light.omni_range = 9.0
	strobe_mesh.add_child(light)
	strobes.append(strobe_mesh)        # hiding the lamp also switches its light off
	return h

func _lamp(parent: Node3D, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 3.0
	m.disable_fog = true             # lets the lights read through the arena fog
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

func _part(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
