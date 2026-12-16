class_name GearExtra
extends Node

const WEAPON_LABELS := {"chainfist": "Chain Fist", "arcwhip": "Arc Whip", "rocketfist": "Rocket Fist",
	"harpoon": "Harpoon", "shield": "Shield", "piledriver": "Pile Driver", "drill": "Bore Drill"}

const CHAIN_COST := 8.0
const CHAIN_CD_MULT := 0.7
const CHAIN_BLEED := 0.12
const CHAIN_BLEED_TIME := 5.0
const CHAIN_MAX_STACKS := 4

const ARC_COST := 9.0
const ARC_CD_MULT := 1.3
const ARC_DAMAGE := 0.9
const ARC_REACH := 22.0
const ARC_ARC := 40.0
const ARC_STUN_HITS := 3
const ARC_STUN := 0.8

const RF_COST := 6.0
const RF_CD_MULT := 3.0
const RF_DAMAGE := 3.2
const RF_SPEED := 85.0
const RF_LIFE := 0.8
const RF_RETURN := 0.6
const RF_KNOCK := 20.0
const RF_CHARGE_TIME := 1.5

const HARPOON_COST := 12.0
const HARPOON_CD_MULT := 10.0
const HARPOON_DAMAGE := 0.8
const HARPOON_SPEED := 130.0
const HARPOON_LIFE := 0.6
const HARPOON_TETHER := 3.5
const HARPOON_SLOW := 0.55
const HARPOON_PULL := 7.0
const HARPOON_MAX_DIST := 90.0

const SHIELD_COST := 10.0
const SHIELD_CD_MULT := 2.0
const SHIELD_DAMAGE := 0.6
const SHIELD_REACH := 14.0
const SHIELD_ARC := 60.0
const SHIELD_STAGGER := 0.6
const SHIELD_GUARD := 0.5

const PD_COST := 28.0
const PD_CD_MULT := 2.6
const PD_DAMAGE := 5.0
const PD_REACH := 15.0
const PD_ARC := 26.0
const PD_WINDUP := 0.7
const PD_STUN := 1.2
const PD_KNOCK := 36.0

const DRILL_COST := 6.0
const DRILL_CD_MULT := 0.25
const DRILL_DRAIN := 18.0
const DRILL_DPS := 1.15
const DRILL_TICK := 0.2
const DRILL_REACH := 11.0
const DRILL_ARC := 30.0
const DRILL_RECOVER := 0.9

const WINCH_RANGE := 65.0
const WINCH_ARC := 30.0
const WINCH_PULL := 28.0
const WINCH_STUN := 1.0
const WINCH_CD := 15.0

const CRYO_TIME := 3.0
const CRYO_CD := 10.0
const CRYO_RANGE := 22.0
const CRYO_ARC := 30.0
const CRYO_TICK := 0.25
const CRYO_DAMAGE := 0.1
const CRYO_SLOW := 0.5

const POD_CD := 10.0
const POD_DAMAGE := 3.5
const POD_RADIUS := 8.0
const POD_RISE_SPEED := 90.0
const POD_RISE_TIME := 0.7
const POD_MARK_TIME := 1.1
const POD_DIVE_SPEED := 130.0

const SILO_CD := 16.0
const SILO_COUNT := 8
const SILO_INTERVAL := 0.1
const SILO_SPEED := 58.0
const SILO_BOOST := 0.35
const SILO_TURN := 5.0
const SILO_LIFE := 4.0
const SILO_DAMAGE := 0.5

const PULSE_CD := 13.0
const PULSE_RANGE := 46.0
const PULSE_DAMAGE := 0.9
const PULSE_STUN := 0.5
const PULSE_STUN_WINDUP := 1.0

const BARRIER_TIME := 4.0
const BARRIER_CD := 24.0
const BARRIER_COST := 25.0
const BARRIER_TAKEN := 0.25

var gear: Gear
var player
var rf_out := {"left": false, "right": false}
var shots: Array = []
var bleed_t := 0.0
var bleed_stacks := 0
var bleed_tick := 0.0
var arc_stacks := 0
var arc_t := 0.0
var tether_t := 0.0
var tether_side := "left"
var tether_line: MeshInstance3D = null
var state := "idle"
var state_t := 0.0
var tick_t := 0.0
var silo_left := 0
var silo_t := 0.0
var cryo_fx: Array = []
var barrier_mesh: MeshInstance3D = null
var pd_side := ""
var pd_t := 0.0
var drill_side := ""
var drill_tick := 0.0
var drill_spin := 0.0

func setup(g: Gear, p) -> void:
	gear = g
	player = p

func build() -> void:
	match gear.special_id:
		"cryo":
			_build_cryo()
			_build_special_mount("cryo")
		"winch", "pulse", "barrier", "rocketpod", "silo": _build_special_mount(gear.special_id)

func weapon_name(id: String) -> String:
	return WEAPON_LABELS.get(id, "Fist")

func weapon_cost(id: String) -> float:
	match id:
		"chainfist": return CHAIN_COST
		"arcwhip": return ARC_COST
		"rocketfist": return RF_COST
		"harpoon": return HARPOON_COST
		"shield": return SHIELD_COST
		"piledriver": return PD_COST
		"drill": return DRILL_COST
	return 0.0

func weapon_cd_mult(id: String) -> float:
	match id:
		"chainfist": return CHAIN_CD_MULT
		"arcwhip": return ARC_CD_MULT
		"rocketfist": return RF_CD_MULT
		"harpoon": return HARPOON_CD_MULT
		"shield": return SHIELD_CD_MULT
		"piledriver": return PD_CD_MULT
		"drill": return DRILL_CD_MULT
	return 1.0

func barrier_mult() -> float:
	return BARRIER_TAKEN if state == "barrier" else 1.0

func pile_busy() -> bool:
	return pd_side != ""

func drilling() -> bool:
	return drill_side != ""

func status_text(cd: float) -> String:
	match state:
		"cryo": return "FROST %.1fs" % state_t
		"barrier": return "BARRIER %.1fs" % state_t
		"silo": return "LAUNCHING"
	return "READY" if cd <= 0.0 else "recharging %ds" % ceili(cd)

func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _sphere(radius: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	mi.material_override = _mat(color)
	get_tree().current_scene.add_child(mi)
	return mi

func _box_node(size: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(color)
	get_tree().current_scene.add_child(mi)
	return mi

func _detail_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.38
	material.roughness = 0.86
	part.material_override = material
	part.position = pos
	parent.add_child(part)
	return part

func _industrial_material(color: Color, metallic := 0.55) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = 0.82
	return material

func _rivet(parent: Node3D, pos: Vector3, radius := 0.11) -> void:
	var bolt := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	bolt.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.57, 0.48, 0.32)
	material.metallic = 0.68
	material.roughness = 0.7
	bolt.material_override = material
	bolt.position = pos
	parent.add_child(bolt)

func _detail_cylinder(parent: Node3D, pos: Vector3, top_radius: float, bottom_radius: float,
		height: float, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top_radius
	cylinder.bottom_radius = bottom_radius
	cylinder.height = height
	cylinder.radial_segments = 10
	part.mesh = cylinder
	part.material_override = _industrial_material(color, 0.58)
	part.rotation_degrees.x = 90.0
	part.position = pos
	parent.add_child(part)
	return part

func _dress_weapon(parent: Node3D, id: String, size: Vector3) -> void:
	var width: float = maxf(size.x, 0.8)
	var height: float = maxf(size.y, 0.65)
	var length: float = maxf(size.z, 2.4)
	var armor := Color(0.43, 0.32, 0.2) if id in ["chainfist", "piledriver", "drill"] else Color(0.32, 0.37, 0.37)
	_detail_box(parent, Vector3(0, height * 0.5 + 0.12, -length * 0.34),
		Vector3(width * 0.76, 0.2, length * 0.38), armor)
	_detail_box(parent, Vector3(-width * 0.53, 0, -length * 0.38),
		Vector3(0.13, height * 0.78, length * 0.72), Color(0.18, 0.2, 0.19))
	_detail_box(parent, Vector3(width * 0.53, 0, -length * 0.38),
		Vector3(0.13, height * 0.78, length * 0.72), Color(0.2, 0.22, 0.21))
	var band_y := height * 0.5 + 0.24
	for i in range(5):
		var x := -width * 0.3 + float(i) * width * 0.15
		var stripe := _detail_box(parent, Vector3(x, band_y, -length * 0.34),
			Vector3(maxf(width * 0.065, 0.09), 0.035, length * 0.32),
			Color(0.1, 0.11, 0.1) if i % 2 == 0 else Color(0.88, 0.55, 0.16))
		stripe.rotation_degrees.y = -24.0
	for x in [-width * 0.42, width * 0.42]:
		for z in [-length * 0.08, -length * 0.62]:
			_rivet(parent, Vector3(x, height * 0.5 + 0.23, z), 0.1)
	for i in range(4):
		_detail_box(parent, Vector3(width * 0.2, -height * 0.5 - 0.08, -length * 0.25 - i * 0.18),
			Vector3(width * 0.32, 0.07, 0.09), Color(0.09, 0.1, 0.09))
	match id:
		"chainfist":
			for i in range(4):
				var z := -length * 0.18 - i * 0.34
				_detail_box(parent, Vector3(0, height * 0.1, z), Vector3(width * 0.88, 0.36, 0.24), Color(0.72, 0.47, 0.16))
				_rivet(parent, Vector3(-width * 0.43, height * 0.1, z), 0.1)
				_rivet(parent, Vector3(width * 0.43, height * 0.1, z), 0.1)
			for x in [-width * 0.46, width * 0.46]:
				_detail_cylinder(parent, Vector3(x, 0, length * 0.25), 0.31, 0.31, 0.48, Color(0.12, 0.14, 0.14))
		"arcwhip":
			_detail_box(parent, Vector3(-width * 0.72, 0, -length * 0.08), Vector3(0.64, 0.9, 1.35), Color(0.38, 0.32, 0.23))
			_detail_cylinder(parent, Vector3(0, 0.5, -length * 0.12), 0.52, 0.52, 0.62, Color(0.62, 0.48, 0.24))
			_detail_cylinder(parent, Vector3(0, 0.5, -length * 0.12), 0.3, 0.3, 0.7, Color(0.1, 0.12, 0.12))
			for z in [-length * 0.42, -length * 0.56, -length * 0.7, -length * 0.84]:
				_detail_box(parent, Vector3(0, 0.48, z), Vector3(width * 1.05, 0.18, 0.18), Color(0.7, 0.52, 0.23))
				_rivet(parent, Vector3(width * 0.52, 0.48, z), 0.08)
		"rocketfist":
			for x in [-width * 0.32, width * 0.32]:
				_detail_cylinder(parent, Vector3(x, -height * 0.16, length * 0.64), 0.24, 0.38, 1.35, Color(0.1, 0.12, 0.12))
				_detail_cylinder(parent, Vector3(x, -height * 0.16, length * 0.7), 0.16, 0.27, 0.22, Color(0.88, 0.45, 0.12))
				_detail_box(parent, Vector3(x * 1.6, 0, length * 0.2), Vector3(0.3, height * 0.8, 1.0), Color(0.76, 0.4, 0.13))
			_detail_box(parent, Vector3(0, height * 0.48, -length * 0.43), Vector3(width * 0.86, 0.16, 0.32), Color(0.88, 0.56, 0.17))
		"harpoon":
			_detail_cylinder(parent, Vector3(0, 0.18, -length * 0.65), 0.04, 0.62, 1.9, Color(0.7, 0.67, 0.55))
			_detail_cylinder(parent, Vector3(0, 0.18, 0.5), 0.62, 0.62, 0.55, Color(0.15, 0.17, 0.16))
			_detail_box(parent, Vector3(0, 0.64, 0.1), Vector3(width * 1.3, 0.16, 1.5), Color(0.7, 0.4, 0.13))
			for z in [-0.5, -1.2, -1.9, -2.6]:
				_detail_box(parent, Vector3(0.46, 0.24, z), Vector3(0.18, 0.12, 0.42), Color(0.82, 0.52, 0.16))
		"shield":
			_detail_box(parent, Vector3(0, 0, -size.z * 0.58), Vector3(size.x * 0.76, size.y * 0.65, 0.16), Color(0.16, 0.19, 0.19))
			_detail_box(parent, Vector3(-size.x * 0.42, 0, -size.z * 0.55), Vector3(0.16, size.y * 0.88, 0.26), Color(0.7, 0.4, 0.13))
			_detail_box(parent, Vector3(size.x * 0.42, 0, -size.z * 0.55), Vector3(0.16, size.y * 0.88, 0.26), Color(0.68, 0.62, 0.43))
		"piledriver":
			for x in [-width * 0.34, width * 0.34]:
				_detail_cylinder(parent, Vector3(x, -0.15, -length * 0.18), 0.2, 0.2, length * 0.72, Color(0.72, 0.58, 0.34))
				_detail_box(parent, Vector3(x, 0.2, -length * 0.55), Vector3(0.3, height * 0.7, 0.18), Color(0.16, 0.18, 0.17))
			_detail_box(parent, Vector3(0, -height * 0.49, -length * 0.58), Vector3(width * 0.9, 0.2, 0.7), Color(0.68, 0.4, 0.12))
		"drill":
			_detail_cylinder(parent, Vector3(0, 0, -length * 0.66), 0.08, width * 0.44, 1.9, Color(0.72, 0.62, 0.42))
			for z in [-length * 0.25, -length * 0.38, -length * 0.51]:
				_detail_box(parent, Vector3(0, 0, z), Vector3(width * 1.12, height * 0.1, 0.1), Color(0.09, 0.11, 0.1))

func _build_special_mount(id: String) -> void:
	var colors := {"winch": Color(0.54, 0.35, 0.12), "pulse": Color(0.2, 0.35, 0.4),
		"barrier": Color(0.3, 0.39, 0.4), "rocketpod": Color(0.48, 0.29, 0.14),
		"silo": Color(0.4, 0.31, 0.17), "cryo": Color(0.32, 0.42, 0.44)}
	var base_color: Color = colors.get(id, Color(0.3, 0.32, 0.31))
	for x in [-3.6, 3.6]:
		var pod := _detail_box(player.camera, Vector3(x, 2.0, -4.1), Vector3(1.55, 1.5, 3.2), base_color)
		_detail_box(pod, Vector3(0, 0.82, 0), Vector3(1.25, 0.14, 2.6), Color(0.16, 0.18, 0.18))
		_detail_box(pod, Vector3(0, 0.92, -0.55), Vector3(0.84, 0.08, 1.15), Color(0.83, 0.51, 0.14))
		for z in [-1.15, -0.75, -0.35, 0.05, 0.45]:
			_detail_box(pod, Vector3(0.68, 0.05, z), Vector3(0.12, 0.78, 0.18), Color(0.09, 0.1, 0.09))
		for y in [0.48, -0.48]:
			_rivet(pod, Vector3(-0.73, y, -0.9), 0.1)
			_rivet(pod, Vector3(0.73, y, -0.9), 0.1)
		if id == "winch":
			var spool := MeshInstance3D.new()
			var drum := CylinderMesh.new()
			drum.top_radius = 0.52
			drum.bottom_radius = 0.52
			drum.height = 0.56
			spool.mesh = drum
			spool.material_override = _industrial_material(Color(0.16, 0.18, 0.18), 0.6)
			spool.rotation_degrees.z = 90.0
			spool.position = Vector3(0, -0.05, -0.9)
			pod.add_child(spool)
		elif id in ["rocketpod", "silo"]:
			for row in range(2):
				for col in range(3):
					var port := _detail_box(pod, Vector3(-0.4 + col * 0.4, -0.3 + row * 0.4, -1.72),
						Vector3(0.22, 0.22, 0.12), Color(0.08, 0.1, 0.1))
					port.material_override = _industrial_material(Color(0.08, 0.1, 0.1), 0.42)
		elif id == "cryo":
			var tank := MeshInstance3D.new()
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = 0.45
			cylinder.bottom_radius = 0.45
			cylinder.height = 1.25
			tank.mesh = cylinder
			tank.material_override = _industrial_material(Color(0.22, 0.34, 0.37))
			tank.position = Vector3(0, -0.05, -0.95)
			pod.add_child(tank)
			for y in [-0.52, -0.2, 0.12, 0.44]:
				_detail_box(pod, Vector3(0.51, y, -0.95), Vector3(0.18, 0.1, 0.15), Color(0.68, 0.59, 0.36))

func _cyl_node(radius: float, height: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 16
	mi.mesh = cm
	mi.material_override = _mat(color)
	get_tree().current_scene.add_child(mi)
	return mi

func _make_line(color: Color, w: float) -> MeshInstance3D:
	var ln := _box_node(Vector3(w, w, 1.0), color)
	ln.visible = false
	return ln

func _orient(n: Node3D, dir: Vector3) -> void:
	if dir.length() < 0.01:
		return
	var d := dir.normalized()
	var up := Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT
	n.look_at(n.global_position + d, up)

func _place_line(n: Node3D, a: Vector3, b: Vector3) -> void:
	var dist := a.distance_to(b)
	if dist < 0.1:
		n.visible = false
		return
	n.visible = true
	n.global_position = (a + b) * 0.5
	_orient(n, b - a)
	n.scale = Vector3(1.0, 1.0, dist)

func _flash_line(a: Vector3, b: Vector3, color: Color, w: float, time: float) -> void:
	var ln := _make_line(color, w)
	_place_line(ln, a, b)
	var tw: Tween = ln.create_tween()
	tw.tween_property(ln, "scale:x", 0.0, time) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_callback(ln.queue_free)

func _blast_visual(pos: Vector3, radius: float, explosive := false) -> void:
	ExplosionEffect.spawn(get_tree().current_scene, pos, radius, explosive)

func _say(who: String, text: String, color := Color(0.8, 0.9, 1.0)) -> void:
	player.crew.chatter.emit(who, text, color)

func _in_reach(k: Node3D, reach: float, arc_deg: float) -> bool:
	var s := gear._ksize(k)
	var flat: Vector3 = k.global_position - player.global_position
	flat.y = 0.0
	var fwd := gear._aim()
	fwd.y = 0.0
	if flat.length() < 0.1 or fwd.length() < 0.1:
		return false
	var dist := flat.length() - 3.4 * s
	var arc := arc_deg + rad_to_deg(atan2(3.4 * s, maxf(flat.length(), 1.0)))
	return dist <= reach and rad_to_deg(fwd.normalized().angle_to(flat.normalized())) <= arc

func _arm_dmg(side: String, mult: float) -> float:
	return float(player.punch_damage) * mult * float(player.arm_damage_mult(side)) * gear.side_mult(side)

func style_weapon(side: String, id: String) -> bool:
	if not WEAPON_LABELS.has(id):
		return false
	var fist: MeshInstance3D = player.fists[side]
	var bm := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	match id:
		"chainfist":
			bm.size = Vector3(1.95, 1.95, 3.3)
			mat.albedo_color = Color(0.22, 0.23, 0.27)
			mat.metallic = 0.62
			mat.roughness = 0.82
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.42, 0.1)
			mat.emission_energy_multiplier = 0.35
		"arcwhip":
			bm.size = Vector3(0.65, 0.65, 5.2)
			mat.albedo_color = Color(0.12, 0.18, 0.28)
			mat.metallic = 0.5
			mat.roughness = 0.78
			mat.emission_enabled = true
			mat.emission = Color(0.25, 0.85, 1.0)
			mat.emission_energy_multiplier = 0.7
		"rocketfist":
			bm.size = Vector3(2.25, 2.25, 3.1)
			mat.albedo_color = Color(0.55, 0.24, 0.14)
			mat.metallic = 0.5
			mat.roughness = 0.8
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.45, 0.08)
			mat.emission_energy_multiplier = 0.65
		"harpoon":
			bm.size = Vector3(0.75, 0.75, 6.4)
			mat.albedo_color = Color(0.78, 0.62, 0.22)
			mat.metallic = 0.62
			mat.roughness = 0.78
		"shield":
			bm.size = Vector3(4.2, 5.2, 0.75)
			mat.albedo_color = Color(0.24, 0.42, 0.64)
			mat.metallic = 0.62
			mat.roughness = 0.8
			mat.emission_enabled = true
			mat.emission = Color(0.2, 0.65, 1.0)
			mat.emission_energy_multiplier = 0.25
		"piledriver":
			bm.size = Vector3(2.7, 2.7, 5.6)
			mat.albedo_color = Color(0.35, 0.26, 0.18)
			mat.metallic = 0.62
			mat.roughness = 0.82
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.55, 0.1)
			mat.emission_energy_multiplier = 0.6
		"drill":
			bm.size = Vector3(1.6, 0.46, 7.6)
			mat.albedo_color = Color(0.72, 0.48, 0.16)
			mat.metallic = 0.68
			mat.roughness = 0.8
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.5, 0.08)
			mat.emission_energy_multiplier = 0.6
	fist.mesh = bm
	fist.material_override = mat
	_dress_weapon(fist, id, bm.size)
	return true

func use_weapon(side: String, id: String) -> void:
	match id:
		"chainfist": _chain(side)
		"arcwhip": _arc(side)
		"rocketfist": _rocket_fist(side)
		"harpoon": _harpoon(side)
		"shield": _shield(side)
		"piledriver": _pile(side)
		"drill": _drill_start(side)

func _chain(side: String) -> void:
	player._punch(side)
	await get_tree().create_timer(0.12).timeout
	var k := gear._kaiju()
	if k == null:
		return
	if player.punch_areas[side].get_overlapping_bodies().has(k):
		bleed_stacks = mini(bleed_stacks + 1, CHAIN_MAX_STACKS)
		bleed_t = CHAIN_BLEED_TIME
		ImpactFx.sparks(k.global_position + Vector3(0.0, 3.0 * gear._ksize(k), 0.0), 0.8)

func _arc(side: String) -> void:
	var fist: Node3D = player.fists[side]
	var rest: Vector3 = player.fist_rest[side]
	var tw: Tween = create_tween()
	tw.tween_property(fist, "position", rest + Vector3(0, 0.65, -3.8), 0.05) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(fist, "position", rest, 0.18) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var from: Vector3 = fist.global_position
	var to := from + gear._aim() * ARC_REACH
	var k := gear._kaiju()
	if k != null and randf() >= float(player.miss_chance()) and _in_reach(k, ARC_REACH, ARC_ARC):
		to = k.global_position + Vector3(0, 4.0 * gear._ksize(k), 0)
		var dmg := _arm_dmg(side, ARC_DAMAGE)
		k.take_damage(dmg, false, "electric")
		player.crew.record_hit(side, dmg)
		player.crew.on_punch_landed()
		ImpactFx.sparks(to, 1.1)
		ImpactFx.sound("clang", to, 0.6)
		player.add_trauma(0.28)
		arc_t = 4.0
		arc_stacks += 1
		if arc_stacks >= ARC_STUN_HITS:
			arc_stacks = 0
			k.apply_stun(ARC_STUN)
			_say("ARC WHIP", "Kaiju convulsing!", Color(0.5, 0.85, 1.0))
	_flash_line(from, to, Color(0.85, 0.98, 1.0, 1.0), 0.38, 0.14)
	_flash_line(from, to + Vector3(randf_range(-1.2, 1.2), randf_range(-0.8, 0.8), 0.0),
		Color(0.2, 0.8, 1.0, 0.75), 0.16, 0.12)

func _rocket_fist(side: String) -> void:
	var fist: Node3D = player.fists[side]
	var rest: Vector3 = player.fist_rest[side]
	var aim := gear._aim()

	var tw: Tween = create_tween()
	tw.tween_property(fist, "position", rest + Vector3(0, 0.8, 2.5), 0.25)

	await get_tree().create_timer(RF_CHARGE_TIME).timeout

	var return_tween: Tween = create_tween()
	return_tween.tween_property(fist, "position", rest, 0.2)

	var node := _sphere(1.25, Color(1.0, 0.52, 0.1))
	node.global_position = fist.global_position + aim * 2.0

	rf_out[side] = true
	shots.append({
		"t": "rocketfist",
		"node": node,
		"vel": aim * RF_SPEED,
		"life": RF_LIFE,
		"side": side
	})

	player.add_trauma(0.28)
	ImpactFx.sparks(node.global_position, 1.15)

func _harpoon(side: String) -> void:
	var fist: Node3D = player.fists[side]
	var aim := gear._aim()
	var node := _sphere(0.55, Color(1.0, 0.82, 0.25))
	node.global_position = fist.global_position + aim * 2.0
	shots.append({"t": "harpoon", "node": node, "vel": aim * HARPOON_SPEED, "life": HARPOON_LIFE,
		"side": side, "line": _make_line(Color(1.0, 0.85, 0.35, 0.95), 0.2)})
	player.add_trauma(0.15)

func _shield(side: String) -> void:
	var fist: Node3D = player.fists[side]
	var rest: Vector3 = player.fist_rest[side]
	var tw: Tween = create_tween()
	tw.tween_property(fist, "position", rest + Vector3(0, 0.0, -4.8), 0.07) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(fist, "position", rest, 0.22) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	player.evade_timer = maxf(float(player.evade_timer), SHIELD_GUARD)
	var k := gear._kaiju()
	if k != null and _in_reach(k, SHIELD_REACH, SHIELD_ARC):
		var dmg := _arm_dmg(side, SHIELD_DAMAGE)
		k.take_damage(dmg, false, "punch")
		player.crew.record_hit(side, dmg)
		var away: Vector3 = k.global_position - player.global_position
		away.y = 0.0
		if k.has_method("shove"):
			k.shove(away.normalized() * 10.0, SHIELD_STAGGER)
		ImpactFx.sparks(k.global_position + Vector3(0.0, 3.0 * gear._ksize(k), 0.0), 1.0)
		ImpactFx.sound("clang", k.global_position, 0.9)
		Fx.hit_stop(0.07)
		player.add_trauma(0.45)

func _pile(side: String) -> void:
	if pd_side != "":
		return
	_end_drill()
	pd_side = side
	pd_t = PD_WINDUP
	_say("PILE DRIVER", "Ram charging.", Color(1.0, 0.65, 0.25))

func _tick_pile(delta: float) -> void:
	if pd_side == "":
		return
	if player.dead or Game.ending or float(player.stun_timer) > 0.0:
		_end_pile(true)
		return
	pd_t -= delta
	var fist: Node3D = player.fists[pd_side]
	var rest: Vector3 = player.fist_rest[pd_side]
	var slam_at := PD_WINDUP * 0.22
	if pd_t > slam_at:
		var pull := 1.0 - (pd_t - slam_at) / (PD_WINDUP - slam_at)
		fist.position = rest + Vector3(0, 0.7, 3.2 * pull)
		player.add_trauma(delta * 0.9)
	else:
		var slam := 1.0 - pd_t / slam_at
		fist.position = rest.lerp(rest + Vector3(0, -0.5, -9.2), clampf(slam, 0.0, 1.0))
		player.add_trauma(delta * 2.2)
	if pd_t <= 0.0:
		_pile_impact()
		_end_pile(false)

func _pile_impact() -> void:
	var side := pd_side
	var fist: Node3D = player.fists[side]
	var k := gear._kaiju()
	player.add_trauma(0.95)
	Fx.hit_stop(0.12)
	ImpactFx.sound("crunch", fist.global_position, 1.0)
	var pos: Vector3 = fist.global_position + gear._aim() * 5.0
	if k != null and randf() >= float(player.miss_chance()) and _in_reach(k, PD_REACH, PD_ARC):
		var dmg := _arm_dmg(side, PD_DAMAGE)
		pos = k.global_position + Vector3(0, 3.2 * gear._ksize(k), 0)
		k.take_damage(dmg, false, "punch", pos)
		player.crew.record_hit(side, dmg)
		player.crew.on_punch_landed()
		var away: Vector3 = k.global_position - player.global_position
		away.y = 0.0
		if away.length() > 0.1 and k.has_method("shove"):
			k.shove(away.normalized() * PD_KNOCK, PD_STUN)
		_say("PILE DRIVER", "Clean hit. Kaiju staggered.", Color(1.0, 0.72, 0.25))
	else:
		_say("PILE DRIVER", "The ram hit nothing but ground/water.", Color(0.7, 0.75, 0.8))
	_shockwave(pos)
	ImpactFx.sparks(pos, 1.65)
	Fx.splash(pos, 1.3)
	var tw: Tween = player.create_tween()
	tw.tween_property(player.camera, "fov", float(player.base_fov) + 10.0, 0.04) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(player.camera, "fov", float(player.base_fov), 0.28) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	player.cooldowns[side] = float(player.punch_cooldown) * PD_CD_MULT

func _end_pile(stalled: bool) -> void:
	if pd_side == "":
		return
	var side := pd_side
	pd_side = ""
	pd_t = 0.0
	if stalled:
		_say("PILE DRIVER", "Ram stalled.", Color(1.0, 0.55, 0.3))
		player.cooldowns[side] = maxf(float(player.cooldowns[side]), float(player.punch_cooldown) * PD_CD_MULT)
	var fist: Node3D = player.fists[side]
	var tw: Tween = create_tween()
	tw.tween_property(fist, "position", player.fist_rest[side], 0.28)

func _shockwave(pos: Vector3) -> void:
	var ring := _cyl_node(1.0, 0.38, Color(1.0, 0.78, 0.25, 0.9))
	ring.global_position = pos
	var mat: StandardMaterial3D = ring.material_override
	var tw: Tween = ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(17.0, 1.0, 17.0), 0.28) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.28)
	tw.chain().tween_callback(ring.queue_free)

func _drill_start(side: String) -> void:
	if drill_side == side or pd_side != "":
		return
	_end_drill()
	drill_side = side
	drill_tick = 0.0
	drill_spin = 0.0
	_say("DRILL", "Bit spinning. Hold to grind.", Color(1.0, 0.6, 0.25))

func _tick_drill(delta: float) -> void:
	if drill_side == "":
		return
	var side := drill_side
	var held := Input.is_action_pressed("punch_" + side)
	var stalled: bool = player.dead or Game.ending or player.blocking or gear.rooted() \
	or float(player.stun_timer) > 0.0 or player.crew.side_locked(side) or player.arm_factor(side) <= 0.0
	var dry := float(player.stamina) < 1.0
	if not held or stalled or dry:
		if dry and held and not stalled:
			_say("DRILL", "Motor stalled. Stamina empty.", Color(1.0, 0.55, 0.25))
		_end_drill()
		return
	player._spend(DRILL_DRAIN * delta)
	var fist: Node3D = player.fists[side]
	var rest: Vector3 = player.fist_rest[side]
	fist.position = rest + Vector3(0, 0.15, -5.8)
	drill_spin += delta * 26.0
	fist.rotation = Vector3(0.0, 0.0, drill_spin)
	drill_tick += delta
	if drill_tick < DRILL_TICK:
		return
	drill_tick -= DRILL_TICK
	var tip: Vector3 = fist.global_position + gear._aim() * 3.4
	var k := gear._kaiju()
	if k != null and _in_reach(k, DRILL_REACH, DRILL_ARC):
		var dmg := _arm_dmg(side, DRILL_DPS * DRILL_TICK)
		k.take_damage(dmg, true, "blade", tip)
		player.crew.record_hit(side, dmg)
		ImpactFx.sparks(tip, 0.65)
		ImpactFx.sound("clang", tip, 0.25)
		player.add_trauma(0.05)
	else:
		ImpactFx.sparks(tip, 0.25)

func _end_drill() -> void:
	if drill_side == "":
		return
	var side := drill_side
	drill_side = ""
	drill_tick = 0.0
	var fist: Node3D = player.fists[side]
	fist.rotation = Vector3.ZERO
	player.cooldowns[side] = maxf(float(player.cooldowns[side]), float(player.punch_cooldown) * DRILL_RECOVER)
	var tw: Tween = create_tween()
	tw.tween_property(fist, "position", player.fist_rest[side], 0.18)

func use_special(id: String) -> bool:
	if state != "idle":
		return false
	match id:
		"winch": return _winch()
		"cryo": return _start_cryo()
		"rocketpod": return _rocket_pod()
		"silo": return _start_silo()
		"pulse": return _pulse()
		"barrier": return _start_barrier()
	return false

func _winch() -> bool:
	var k := gear._kaiju()
	if k == null or not _in_reach(k, WINCH_RANGE, WINCH_ARC):
		gear._say("Winch: no kaiju in line (range %d)." % int(WINCH_RANGE))
		return false
	var s := gear._ksize(k)
	var from: Vector3 = player.head.global_position + gear._aim() * 2.0 - Vector3(0, 1.5, 0)
	_flash_line(from, k.global_position + Vector3(0, 4.0 * s, 0), Color(1.0, 0.88, 0.35, 0.95), 0.52, 0.5)
	var toward: Vector3 = player.global_position - k.global_position
	toward.y = 0.0
	if k.has_method("shove"):
		k.shove(toward.normalized() * WINCH_PULL, WINCH_STUN)
	_say("WINCH", "Kaiju hauled off balance!", Color(0.95, 0.85, 0.4))
	ImpactFx.sound("crunch", k.global_position, 1.0)
	Fx.hit_stop(0.1)
	player.add_trauma(0.5)
	gear.spec_cd = WINCH_CD * gear._spec_cd_mult()
	return true

func _start_cryo() -> bool:
	state = "cryo"
	state_t = CRYO_TIME
	tick_t = 0.0
	for f in cryo_fx:
		f.emitting = true
	return true

func _end_cryo() -> void:
	state = "idle"
	for f in cryo_fx:
		f.emitting = false
	gear.spec_cd = CRYO_CD * gear._spec_cd_mult()

func _cryo_damage(k: Node3D) -> void:
	if k == null or not _in_reach(k, CRYO_RANGE, CRYO_ARC):
		return
	var base: float = float(player.punch_damage) * gear.special_mult()
	k.take_damage(base * CRYO_DAMAGE, true, "cold")
	player.crew.record_hit("special", base * CRYO_DAMAGE)
	k.apply_slow(CRYO_SLOW, 1.5, true)

func _build_cryo() -> void:
	for x in [-3.6, 3.6]:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.amount = 42
		p.lifetime = 0.65
		p.direction = Vector3(0, 0, -1)
		p.spread = 18.0
		p.initial_velocity_min = 20.0
		p.initial_velocity_max = 28.0
		p.gravity = Vector3(0, -1, 0)
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.65
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([
			Color(0.95, 1.0, 1.0, 1.0),
			Color(0.35, 0.82, 1.0, 0.8),
			Color(0.15, 0.45, 0.95, 0.0),
		])
		p.color_ramp = g
		p.mesh = gear._flame_mesh(0.58)
		p.position = Vector3(x, 2.0, -4.0)
		player.camera.add_child(p)
		cryo_fx.append(p)
	gear._add_box(Vector3(-3.6, 1.6, -4.0), Vector3(0.95, 0.95, 2.6), Color(0.24, 0.44, 0.62))
	gear._add_box(Vector3(3.6, 1.6, -4.0), Vector3(0.95, 0.95, 2.6), Color(0.24, 0.44, 0.62))

func _rocket_pod() -> bool:
	if gear._kaiju() == null:
		gear._say("Rocket pod needs a target.")
		return false
	var node := _box_node(Vector3(0.75, 0.75, 3.2), Color(1.0, 0.55, 0.12))
	node.global_position = player.camera.to_global(Vector3(-3.6, 2.6, -3.0))
	_orient(node, Vector3.UP)
	var marker := _cyl_node(2.4, 0.18, Color(1.0, 0.12, 0.08, 0.72))
	marker.visible = false
	var laser := _make_line(Color(1.0, 0.15, 0.1, 0.9), 0.16)
	shots.append({"t": "pod", "node": node, "phase": "rise", "tp": 0.0,
		"marker": marker, "laser": laser, "target": Vector3.ZERO})
	gear.spec_cd = POD_CD * gear._spec_cd_mult()
	player.add_trauma(0.55)
	Fx.splash(player.global_position, 0.65)
	_say("ROCKET POD", "Rocket away. Painting target.", Color(1.0, 0.5, 0.3))
	return true

func _start_silo() -> bool:
	state = "silo"
	silo_left = SILO_COUNT
	silo_t = 0.0
	gear.spec_cd = SILO_CD * gear._spec_cd_mult()
	_say("MISSILE SILO", "Volley away!", Color(1.0, 0.6, 0.3))
	return true

func _launch_missile(left: bool) -> void:
	var side := -1.0 if left else 1.0
	var node := _box_node(Vector3(0.55, 0.55, 2.4), Color(1.0, 0.55, 0.12))
	node.global_position = player.camera.to_global(Vector3(3.6 * side, 2.6, -3.0))
	var right: Vector3 = player.head.global_transform.basis.x
	var vel := (Vector3.UP + gear._aim() * 0.35 + right * side * randf_range(0.2, 0.8)).normalized() * SILO_SPEED
	shots.append({"t": "missile", "node": node, "vel": vel, "life": SILO_LIFE, "boost": SILO_BOOST})
	player.add_trauma(0.14)
	ImpactFx.sparks(node.global_position, 0.55)

func _pulse() -> bool:
	var ring := _cyl_node(1.0, 0.42, Color(0.45, 0.92, 1.0, 0.82))
	var rm: StandardMaterial3D = ring.material_override
	ring.global_position = Vector3(player.global_position.x, Fx.WATER_LEVEL + 0.5, player.global_position.z)
	var tw: Tween = ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(PULSE_RANGE, 1.0, PULSE_RANGE), 0.38) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(rm, "albedo_color:a", 0.0, 0.38)
	tw.chain().tween_callback(ring.queue_free)
	player.add_trauma(0.65)

	var k := gear._kaiju()
	if k != null:
		var props = k.get("projectiles")
		if props is Array:
			for p in props:
				if is_instance_valid(p["node"]):
					p["node"].queue_free()
			props.clear()
		var d := Vector2(k.global_position.x - player.global_position.x,
			k.global_position.z - player.global_position.z).length()
		if d <= PULSE_RANGE + 3.4 * gear._ksize(k):
			var dmg: float = float(player.punch_damage) * PULSE_DAMAGE * gear.special_mult()
			k.take_damage(dmg, false, "electric")
			player.crew.record_hit("special", dmg)
			var winding: bool = k.has_method("is_winding_up") and k.is_winding_up()
			k.apply_stun(PULSE_STUN_WINDUP if winding else PULSE_STUN)
			ImpactFx.sparks(k.global_position + Vector3(0, 4.0, 0), 1.6)
			_say("SHOCK PULSE", "Kaiju disrupted!" if winding else "Pulse hit.", Color(0.5, 0.85, 1.0))
	gear.spec_cd = PULSE_CD * gear._spec_cd_mult()
	return true

func _start_barrier() -> bool:
	if float(player.stamina) < BARRIER_COST:
		gear._say("Barrier needs %d stamina." % int(BARRIER_COST))
		return false
	player._spend(BARRIER_COST)
	state = "barrier"
	state_t = BARRIER_TIME
	barrier_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 7.0
	sm.height = 14.0
	sm.radial_segments = 14
	sm.rings = 8
	barrier_mesh.mesh = sm
	barrier_mesh.material_override = _mat(Color(0.3, 0.88, 1.0, 0.18))
	player.head.add_child(barrier_mesh)
	player.apply_loadout()
	_say("BARRIER", "Aegis barrier up.", Color(0.5, 0.85, 1.0))
	return true

func _end_barrier(set_cooldown: bool) -> void:
	if barrier_mesh != null and is_instance_valid(barrier_mesh):
		barrier_mesh.queue_free()
	barrier_mesh = null
	state = "idle"
	if set_cooldown:
		gear.spec_cd = BARRIER_CD * gear._spec_cd_mult()
		player.apply_loadout()

func stop_all() -> void:
	_end_drill()
	_end_pile(false)
	if state == "idle":
		return
	if state == "cryo":
		for f in cryo_fx:
			f.emitting = false
	if state == "barrier":
		_end_barrier(false)
	state = "idle"

func _explode(pos: Vector3, dmg: float, radius: float) -> void:
	_blast_visual(pos, radius, true)
	Fx.splash(pos, 1.1)
	ImpactFx.sound("crunch", pos, 1.0)
	player.add_trauma(clampf(1.0 - pos.distance_to(player.global_position) / 90.0, 0.25, 0.85))
	var k := gear._kaiju()
	if k == null:
		return
	var s := gear._ksize(k)
	var d := Vector2(k.global_position.x - pos.x, k.global_position.z - pos.z).length()
	if d > radius + 3.4 * s:
		return
	var falloff := clampf(1.0 - maxf(d - 3.4 * s, 0.0) / radius * 0.5, 0.5, 1.0)
	k.take_damage(dmg * falloff, false, "explosive", pos)
	player.crew.record_hit("special", dmg * falloff)
	if k.has_method("shove"):
		k.shove((k.global_position - pos).normalized() * 10.0, 0.0)
	Fx.hit_stop(0.08)

func _physics_process(delta: float) -> void:
	if player == null or gear == null:
		return
	var k := gear._kaiju()
	_update_shots(delta, k)
	_tick_state(delta)
	_tick_bleed(delta, k)
	_tick_tether(delta, k)
	_tick_pile(delta)
	_tick_drill(delta)
	if arc_t > 0.0:
		arc_t -= delta
		if arc_t <= 0.0:
			arc_stacks = 0

func _tick_state(delta: float) -> void:
	match state:
		"cryo":
			state_t -= delta
			tick_t -= delta
			player.add_trauma(delta * 0.25)
			if tick_t <= 0.0:
				tick_t = CRYO_TICK
				_cryo_damage(gear._kaiju())
			if state_t <= 0.0:
				_end_cryo()
		"barrier":
			state_t -= delta
			if barrier_mesh != null:
				var m: StandardMaterial3D = barrier_mesh.material_override
				m.albedo_color.a = 0.14 + 0.08 * sin(Time.get_ticks_msec() * 0.018)
			if state_t <= 0.0:
				_end_barrier(true)
		"silo":
			silo_t -= delta
			if silo_t <= 0.0:
				_launch_missile(silo_left % 2 == 0)
				silo_left -= 1
				silo_t = SILO_INTERVAL
				if silo_left <= 0:
					state = "idle"

func _tick_bleed(delta: float, k: Node3D) -> void:
	if bleed_t <= 0.0:
		return
	if k == null:
		bleed_t = 0.0
		bleed_stacks = 0
		return
	bleed_t -= delta
	bleed_tick += delta
	if bleed_tick >= 0.5:
		bleed_tick = 0.0
		k.take_damage(float(player.punch_damage) * CHAIN_BLEED * float(bleed_stacks) * 0.5, true, "bleed")
	if bleed_t <= 0.0:
		bleed_stacks = 0

func _set_tether(line: MeshInstance3D, side: String) -> void:
	if tether_line != null and is_instance_valid(tether_line) and tether_line != line:
		tether_line.queue_free()
	tether_line = line
	tether_side = side
	tether_t = HARPOON_TETHER

func _end_tether() -> void:
	if tether_line != null and is_instance_valid(tether_line):
		tether_line.queue_free()
	tether_line = null
	tether_t = 0.0

func _tick_tether(delta: float, k: Node3D) -> void:
	if tether_t <= 0.0:
		return
	if k == null or player.dead:
		_end_tether()
		return
	tether_t -= delta
	var a: Vector3 = player.fists[tether_side].global_position
	var b: Vector3 = k.global_position + Vector3(0, 4.0 * gear._ksize(k), 0)
	_place_line(tether_line, a, b)
	if k.has_method("apply_slow"):
		k.apply_slow(HARPOON_SLOW, 0.3)
	var to: Vector3 = k.global_position - player.global_position
	to.y = 0.0
	var d := to.length() - 3.4 * gear._ksize(k)
	if d > HARPOON_MAX_DIST or float(player.stun_timer) > 0.0 or tether_t <= 0.0:
		_end_tether()
	elif d > 12.0:
		player.global_position += to.normalized() * HARPOON_PULL * delta

func _update_shots(delta: float, k: Node3D) -> void:
	for sh in shots.duplicate():
		var node: Node3D = sh["node"]
		if not is_instance_valid(node):
			shots.erase(sh)
			continue
		var done := false
		match sh["t"]:
			"rocketfist": done = _step_fist(sh, node, k, delta)
			"harpoon": done = _step_harpoon(sh, node, k, delta)
			"pod": done = _step_pod(sh, node, k, delta)
			"missile": done = _step_missile(sh, node, k, delta)
		if done:
			shots.erase(sh)

func _retract(side: String) -> void:
	await get_tree().create_timer(RF_RETURN).timeout
	rf_out[side] = false

func _step_fist(sh: Dictionary, node: Node3D, k: Node3D, delta: float) -> bool:
	sh["life"] -= delta
	node.global_position += sh["vel"] * delta
	var hit := k != null and gear._kaiju_hit(node.global_position, k, 1.6)
	if hit:
		var side: String = sh["side"]
		var dmg := _arm_dmg(side, RF_DAMAGE)
		k.take_damage(dmg, false, "punch", node.global_position)
		var dir: Vector3 = k.global_position - player.global_position
		dir.y = 0.0
		if k.has_method("shove"):
			k.shove(dir.normalized() * RF_KNOCK, 0.5)
		player.crew.record_hit(side, dmg)
		player.crew.on_punch_landed()
		ImpactFx.sound("crunch", node.global_position, 1.0)
		ImpactFx.fluid(node.global_position, 1.2)
		ImpactFx.sparks(node.global_position, 1.4)
		Fx.splash(node.global_position, 0.85)
		Fx.hit_stop(0.09)
		player.add_trauma(0.55)
	if hit or sh["life"] <= 0.0 or node.global_position.y < 0.5:
		node.queue_free()
		_retract(sh["side"])
		return true
	return false

func _step_harpoon(sh: Dictionary, node: Node3D, k: Node3D, delta: float) -> bool:
	sh["life"] -= delta
	node.global_position += sh["vel"] * delta
	var line: MeshInstance3D = sh["line"]
	var side: String = sh["side"]
	_place_line(line, player.fists[side].global_position, node.global_position)
	if k != null and gear._kaiju_hit(node.global_position, k, 1.4):
		var dmg := _arm_dmg(side, HARPOON_DAMAGE)
		k.take_damage(dmg, false, "blade", node.global_position)
		player.crew.record_hit(side, dmg)
		_set_tether(line, side)
		ImpactFx.sparks(node.global_position, 0.9)
		ImpactFx.sound("crunch", node.global_position, 0.8)
		_say("HARPOON", "Locked on. Kaiju slowed.", Color(0.85, 0.85, 0.9))
		node.queue_free()
		return true
	if sh["life"] <= 0.0 or node.global_position.y < 0.5:
		node.queue_free()
		line.queue_free()
		return true
	return false

func _free_pod(sh: Dictionary) -> void:
	for key in ["node", "marker", "laser"]:
		if is_instance_valid(sh[key]):
			sh[key].queue_free()

func _step_pod(sh: Dictionary, node: Node3D, k: Node3D, delta: float) -> bool:
	sh["tp"] += delta
	var marker: Node3D = sh["marker"]
	var laser: Node3D = sh["laser"]
	match sh["phase"]:
		"rise":
			node.global_position += Vector3(0, POD_RISE_SPEED, 0) * delta
			if sh["tp"] >= POD_RISE_TIME:
				sh["phase"] = "mark"
				sh["tp"] = 0.0
		"mark":
			if k == null:
				_free_pod(sh)
				return true
			var kp := Vector3(k.global_position.x, Fx.WATER_LEVEL + 0.4, k.global_position.z)
			if not marker.visible:
				marker.global_position = kp
				marker.visible = true
			marker.global_position = marker.global_position.lerp(kp, clampf(5.0 * delta, 0.0, 1.0))
			marker.scale = Vector3.ONE * (1.0 + 0.25 * sin(Time.get_ticks_msec() * 0.025))
			_place_line(laser, node.global_position, marker.global_position)
			if sh["tp"] >= POD_MARK_TIME:
				sh["target"] = marker.global_position
				sh["phase"] = "dive"
				sh["tp"] = 0.0
		"dive":
			var tgt: Vector3 = sh["target"]
			_orient(node, tgt - node.global_position)
			node.global_position = node.global_position.move_toward(tgt, POD_DIVE_SPEED * delta)
			_place_line(laser, node.global_position, tgt)
			if node.global_position.distance_to(tgt) < 1.0:
				_explode(tgt, float(player.punch_damage) * POD_DAMAGE * gear.special_mult(), POD_RADIUS)
				_free_pod(sh)
				return true
	return false

func _step_missile(sh: Dictionary, node: Node3D, k: Node3D, delta: float) -> bool:
	sh["life"] -= delta
	sh["boost"] -= delta
	var vel: Vector3 = sh["vel"]
	if sh["boost"] <= 0.0 and k != null:
		var goal := (k.global_position + Vector3(0, 4.0 * gear._ksize(k), 0)
			- node.global_position).normalized() * SILO_SPEED
		vel = vel.lerp(goal, clampf(SILO_TURN * delta, 0.0, 1.0)).normalized() * SILO_SPEED
	sh["vel"] = vel
	node.global_position += vel * delta
	_orient(node, vel)
	if k != null and gear._kaiju_hit(node.global_position, k, 1.5):
		var dmg: float = float(player.punch_damage) * SILO_DAMAGE * gear.special_mult()
		k.take_damage(dmg, false, "explosive", node.global_position)
		player.crew.record_hit("special", dmg)
		_blast_visual(node.global_position, 4.2, false)
		ImpactFx.sound("thud", node.global_position, 0.6)
		Fx.splash(node.global_position, 0.55)
		node.queue_free()
		return true
	if sh["life"] <= 0.0 or node.global_position.y < 0.5:
		_blast_visual(node.global_position, 3.2, false)
		Fx.splash(node.global_position, 0.45)
		node.queue_free()
		return true
	return false
