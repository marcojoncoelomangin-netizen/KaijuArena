class_name Gear
extends Node

# Quick Fight has no campaign Jaeger, so it uses this loadout for testing.
# Weapons: "fist" / "plasma" / "sword".  Specials: "" / "laser" / "dragon" / "warmachine".
const QUICK_LOADOUT := {
	"weapon_l": "plasma", "weapon_r": "sword", "special": "dragon",
	"legs": "thrusters", "torso": "plating", "reactor": "reactor2",
}

const SPECIAL_NAMES := {"laser": "REACTOR BEAM", "dragon": "DRAGON'S BREATH", "warmachine": "WAR MACHINE"}

# ---------- Weapons ----------
const PLASMA_COST := 10.0
const PLASMA_DAMAGE := 0.75        # x punch damage
const PLASMA_COOLDOWN := 0.8       # x punch cooldown
const PLASMA_SPEED := 85.0
const SWORD_COST := 14.0
const SWORD_DAMAGE := 1.8
const SWORD_COOLDOWN := 1.5
const SWORD_REACH := 20.0
const SWORD_ARC := 55.0            # half-angle in degrees

# ---------- Reactor Beam ----------
const BEAM_MIN_STAMINA := 70.0
const BEAM_CHARGE := 1.2
const BEAM_FIRE := 2.0
const BEAM_CHARGE_DRAIN := 18.0    # stamina per second
const BEAM_FIRE_DRAIN := 30.0
const BEAM_TICK := 0.2
const BEAM_DAMAGE := 0.7           # x punch damage per tick (10 ticks)
const BEAM_COOLDOWN := 14.0

# ---------- Dragon's Breath ----------
const FLAME_TIME := 3.0
const FLAME_COOLDOWN := 9.0
const FLAME_RANGE := 24.0
const FLAME_ARC := 28.0
const FLAME_TICK := 0.25
const FLAME_DAMAGE := 0.2          # x punch damage per tick
const BURN_DPS := 0.3              # x punch damage per second
const BURN_TIME := 6.0

# ---------- War Machine ----------
const CANNON_DAMAGE := 3.0         # x punch damage
const CANNON_COOLDOWN := 7.0
const CANNON_STUN := 1.6
const CANNON_SPEED := 90.0
const CANNON_MIN_SPREAD := 1.5     # degrees, standing still
const CANNON_MAX_SPREAD := 16.0    # degrees, full bloom

var player
var jaeger: Jaeger
var wl := "fist"
var wr := "fist"
var special_id := ""
var mods := {}
var thrusters := false

var spec_cd := 0.0
var spec_state := "idle"           # idle, charging, firing, flaming
var spec_t := 0.0
var tick_t := 0.0
var bloom := 0.0
var punch_bloom := 0.0
var projectiles: Array = []
var beam: MeshInstance3D
var orb: MeshInstance3D
var flames: Array = []

func setup(p, jg: Jaeger) -> void:
	player = p
	jaeger = jg
	var src := {}
	if jg != null:
		src = {"weapon_l": jg.weapon_l, "weapon_r": jg.weapon_r, "special": jg.special,
			"legs": jg.mods.get("legs", ""), "torso": jg.mods.get("torso", ""),
			"reactor": jg.mods.get("reactor", "")}
	else:
		src = QUICK_LOADOUT
	wl = str(src.get("weapon_l", "fist"))
	wr = str(src.get("weapon_r", "fist"))
	special_id = str(src.get("special", ""))
	mods = {"legs": str(src.get("legs", "")), "torso": str(src.get("torso", "")),
		"reactor": str(src.get("reactor", ""))}
	thrusters = mods.legs == "thrusters"

	_style_weapon("left", wl)
	_style_weapon("right", wr)
	match special_id:
		"laser": _build_beam()
		"dragon": _build_flames()
		"warmachine": _build_cannon_rig()

# ---------- Stat modifiers used by apply_loadout() ----------
func damage_taken_mult() -> float:
	return 0.88 if mods.torso == "plating" else 1.0

func stamina_mult() -> float:
	return 1.25 if mods.reactor == "reactor2" else 1.0

func regen_mult() -> float:
	return 1.3 if mods.reactor == "reactor2" else 1.0

# ---------- Queries ----------
func rooted() -> bool:
	return spec_state == "charging" or spec_state == "firing"

func _weapon(side: String) -> String:
	return wl if side == "left" else wr

func weapon_cost(side: String) -> float:
	match _weapon(side):
		"plasma": return PLASMA_COST
		"sword": return SWORD_COST
	return 0.0

func weapon_cd_mult(side: String) -> float:
	match _weapon(side):
		"plasma": return PLASMA_COOLDOWN
		"sword": return SWORD_COOLDOWN
	return 1.0

func can_use_weapon(side: String) -> bool:
	if rooted():
		return false
	return float(player.stamina) >= weapon_cost(side)

func hud_text() -> String:
	var t := "Q: %s    E: %s" % [_wname(wl), _wname(wr)]
	if special_id != "":
		var st := ""
		match spec_state:
			"charging": st = "CHARGING"
			"firing": st = "FIRING"
			"flaming": st = "BURNING %.1fs" % spec_t
			_: st = "READY" if spec_cd <= 0.0 else "recharging %ds" % ceili(spec_cd)
		t += "\n[F] %s: %s" % [SPECIAL_NAMES[special_id], st]
		if special_id == "warmachine":
			t += "   bloom %d%%" % int(bloom * 100.0)
	return t

func _wname(id: String) -> String:
	match id:
		"plasma": return "Plasma"
		"sword": return "Blade"
	return "Fist"

# ---------- Weapons ----------
func use_weapon(side: String) -> void:
	var cost := weapon_cost(side)
	if cost > 0.0:
		player._spend(cost)
	punch_bloom = 1.0
	match _weapon(side):
		"plasma": _fire_plasma(side)
		"sword": _swing(side)
		_: player._punch(side)

func _fire_plasma(side: String) -> void:
	var fist: Node3D = player.fists[side]
	var aim := _aim()
	var origin: Vector3 = fist.global_position + aim * 2.5
	var target: Vector3 = player.head.global_position + aim * 40.0
	var dir := _spread((target - origin).normalized(), float(player.miss_chance()) * 25.0)
	var dmg: float = float(player.punch_damage) * PLASMA_DAMAGE * float(player.arm_damage_mult(side))
	_spawn_projectile(origin, dir * PLASMA_SPEED, Color(0.3, 0.9, 1.0), 0.6, dmg, 0.0, 2.0)
	player.add_trauma(0.08)
	var rest: Vector3 = player.fist_rest[side]
	var tw := create_tween()
	tw.tween_property(fist, "position", rest + Vector3(0, 0.4, 1.2), 0.05)
	tw.tween_property(fist, "position", rest, 0.2)

func _swing(side: String) -> void:
	var fist: Node3D = player.fists[side]
	var rest: Vector3 = player.fist_rest[side]
	var inward := 1.0 if side == "left" else -1.0
	var tw := create_tween()
	tw.tween_property(fist, "position", rest + Vector3(-inward * 2.0, 1.0, -2.0), 0.12)
	tw.tween_property(fist, "position", rest + Vector3(inward * 4.0, 0.5, -5.0), 0.12)
	tw.parallel().tween_property(fist, "rotation:y", inward * 1.0, 0.12)
	tw.tween_callback(_sword_hit.bind(side))
	tw.tween_property(fist, "position", rest, 0.3)
	tw.parallel().tween_property(fist, "rotation:y", 0.0, 0.3)

func _sword_hit(side: String) -> void:
	var k := _kaiju()
	var hit := false
	if k != null and randf() >= float(player.miss_chance()):
		var s := _ksize(k)
		var flat: Vector3 = k.global_position - player.global_position
		flat.y = 0.0
		var fwd := _aim()
		fwd.y = 0.0
		if flat.length() > 0.1 and fwd.length() > 0.1:
			var reach := flat.length() - 3.4 * s
			var ang := rad_to_deg(fwd.normalized().angle_to(flat.normalized()))
			if reach <= SWORD_REACH and ang <= SWORD_ARC:
				var dmg: float = float(player.punch_damage) * SWORD_DAMAGE * float(player.arm_damage_mult(side))
				k.take_damage(dmg, false, "blade")
				Fx.splash(k.global_position, 0.8)
				hit = true
	if hit:
		player.crew.on_punch_landed()
		Fx.hit_stop(0.08)
		player.add_trauma(0.45)
	else:
		player.add_trauma(0.08)

# ---------- Specials ----------
func use_special() -> void:
	if special_id == "" or player.dead or Game.ending:
		return
	if float(player.stun_timer) > 0.0 or spec_state != "idle":
		return
	if spec_cd > 0.0:
		_say("%s recharging (%ds)" % [SPECIAL_NAMES[special_id], ceili(spec_cd)])
		return
	match special_id:
		"laser": _start_laser()
		"dragon": _start_flames()
		"warmachine": _fire_cannon()

func _say(text: String) -> void:
	player.crew.chatter.emit("SYSTEM", text, Color(0.85, 0.85, 0.85))

# --- Reactor Beam ---
func _start_laser() -> void:
	if float(player.part("torso")) <= 0.0:
		_say("Reactor too damaged to fire the beam.")
		return
	if float(player.stamina) < BEAM_MIN_STAMINA:
		_say("Beam needs %d stamina." % int(BEAM_MIN_STAMINA))
		return
	spec_state = "charging"
	spec_t = BEAM_CHARGE
	player._set_block(false)
	orb.visible = true
	player.crew.chatter.emit("REACTOR", "BEAM CHARGING: hold position", Color(0.5, 0.9, 1.0))

func _end_laser() -> void:
	spec_state = "idle"
	spec_cd = BEAM_COOLDOWN
	if beam:
		beam.visible = false
	if orb:
		orb.visible = false

func _beam_damage() -> void:
	var k := _kaiju()
	if k == null:
		return
	var origin: Vector3 = player.head.global_position
	var dir := _aim()
	for i in 25:
		if _kaiju_hit(origin + dir * (2.0 + 2.5 * i), k, 1.2):
			k.take_damage(float(player.punch_damage) * BEAM_DAMAGE, true, "beam")
			Fx.splash(k.global_position, 0.5)
			return

func _build_beam() -> void:
	var shell := _industrial_material(Color(0.15, 0.72, 0.88), 0.15, Color(0.1, 0.8, 1.0))
	shell.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shell.albedo_color = Color(0.15, 0.72, 0.88, 0.34)

	beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.15
	cyl.bottom_radius = 1.15
	cyl.height = 62.0
	cyl.radial_segments = 12
	beam.mesh = cyl
	beam.material_override = shell
	beam.rotation_degrees = Vector3(90, 0, 0)
	beam.position = Vector3(0, -1.4, -32)
	beam.visible = false
	player.camera.add_child(beam)
	var core := MeshInstance3D.new()
	var core_mesh := CylinderMesh.new()
	core_mesh.top_radius = 0.46
	core_mesh.bottom_radius = 0.46
	core_mesh.height = 62.0
	core_mesh.radial_segments = 8
	core.mesh = core_mesh
	core.material_override = _industrial_material(Color(0.75, 0.98, 1.0), 0.0, Color(0.55, 0.95, 1.0))
	core.rotation_degrees = Vector3(90, 0, 0)
	beam.add_child(core)
	_add_box(Vector3(-0.8, -1.5, -5.0), Vector3(1.1, 1.0, 4.2), Color(0.12, 0.16, 0.19))
	_add_box(Vector3(0.8, -1.5, -5.0), Vector3(1.1, 1.0, 4.2), Color(0.12, 0.16, 0.19))
	_add_box(Vector3(-0.8, -0.88, -4.4), Vector3(1.12, 0.16, 2.2), Color(0.92, 0.55, 0.12))
	_add_box(Vector3(0.8, -0.88, -4.4), Vector3(1.12, 0.16, 2.2), Color(0.92, 0.55, 0.12))

	orb = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.8
	s.height = 1.6
	s.radial_segments = 12
	s.rings = 6
	orb.mesh = s
	orb.material_override = _industrial_material(Color(0.4, 0.92, 1.0), 0.0, Color(0.4, 0.85, 1.0))
	orb.position = Vector3(0, -1.4, -4)
	orb.visible = false
	player.camera.add_child(orb)
	for x in [-0.8, 0.8]:
		_add_box(Vector3(x, -1.5, -3.0), Vector3(0.22, 0.22, 2.0), Color(0.25, 0.31, 0.34), Color(0.2, 0.8, 1.0))

# --- Dragon's Breath ---
func _start_flames() -> void:
	spec_state = "flaming"
	spec_t = FLAME_TIME
	tick_t = 0.0
	for f in flames:
		f.emitting = true

func _end_flames() -> void:
	spec_state = "idle"
	spec_cd = FLAME_COOLDOWN
	for f in flames:
		f.emitting = false

func _flame_damage() -> void:
	var k := _kaiju()
	if k == null:
		return
	var s := _ksize(k)
	var flat: Vector3 = k.global_position - player.global_position
	flat.y = 0.0
	var fwd := _aim()
	fwd.y = 0.0
	if flat.length() < 0.1 or fwd.length() < 0.1:
		return
	var dist := flat.length() - 3.4 * s
	var arc := FLAME_ARC + rad_to_deg(atan2(3.4 * s, maxf(flat.length(), 1.0)))
	if dist <= FLAME_RANGE and rad_to_deg(fwd.normalized().angle_to(flat.normalized())) <= arc:
		var base: float = float(player.punch_damage)
		k.take_damage(base * FLAME_DAMAGE, true, "fire")
		k.apply_burn(base * BURN_DPS, BURN_TIME)

func _build_flames() -> void:
	for x in [-3.6, 3.6]:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.amount = 52
		p.lifetime = 0.55
		p.direction = Vector3(0, 0, -1)
		p.spread = 14.0
		p.initial_velocity_min = 25.0
		p.initial_velocity_max = 36.0
		p.gravity = Vector3(0, 2, 0)
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.8
		p.color_ramp = _flame_gradient()
		p.mesh = _flame_mesh(0.5)
		p.position = Vector3(x, 2.0, -4.0)
		player.camera.add_child(p)
		flames.append(p)
	for x in [-3.6, 3.6]:
		_add_box(Vector3(x, 1.6, -4.0), Vector3(1.25, 1.2, 3.2), Color(0.16, 0.18, 0.19))
		_add_box(Vector3(x, 1.6, -5.82), Vector3(1.38, 1.3, 0.42), Color(0.72, 0.28, 0.12), Color(1.0, 0.22, 0.04))
		_add_box(Vector3(x, 2.26, -4.0), Vector3(1.28, 0.18, 1.5), Color(0.96, 0.58, 0.12))
		_add_box(Vector3(x, 1.6, -2.35), Vector3(1.4, 1.35, 0.48), Color(0.3, 0.34, 0.35))
		_add_box(Vector3(x, 1.6, -6.12), Vector3(0.92, 0.88, 0.12), Color(0.11, 0.13, 0.12))
		_add_box(Vector3(x - 0.52, 1.62, -4.15), Vector3(0.13, 0.78, 2.3), Color(0.56, 0.35, 0.12))
		_add_box(Vector3(x + 0.52, 1.62, -4.15), Vector3(0.13, 0.78, 2.3), Color(0.42, 0.44, 0.39))
		for y in [1.2, 1.42, 1.64, 1.86, 2.08]:
			_add_box(Vector3(x + 0.61, y, -4.0), Vector3(0.06, 0.08, 1.05), Color(0.08, 0.1, 0.09))
		for z in [-3.0, -3.65, -4.3, -4.95]:
			_add_box(Vector3(x - 0.45, 2.29, z), Vector3(0.11, 0.08, 0.3), Color(0.1, 0.11, 0.1))

func _flame_gradient() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.8, 0.2, 0.9), Color(0.8, 0.1, 0.0, 0.0)])
	return g

func _flame_mesh(radius: float) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 6
	sm.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	sm.material = m
	return sm

# --- War Machine ---
func _fire_cannon() -> void:
	var aim := _aim()
	var deg := lerpf(CANNON_MIN_SPREAD, CANNON_MAX_SPREAD, bloom) + float(player.miss_chance()) * 20.0
	var dir := _spread(aim, deg)
	var origin: Vector3 = player.camera.to_global(Vector3(3.6, 2.2, -6.5))
	var dmg: float = float(player.punch_damage) * CANNON_DAMAGE
	_spawn_projectile(origin, dir * CANNON_SPEED, Color(1.0, 0.6, 0.2), 1.1, dmg, CANNON_STUN, 1.2, "cannon")
	spec_cd = CANNON_COOLDOWN
	punch_bloom = 1.0                       # the recoil itself spoils follow-up shots
	player.add_trauma(0.7)
	Fx.splash(player.global_position, 0.6)

# ---------- Shared helpers ----------
func _kaiju() -> Node3D:
	return get_tree().get_first_node_in_group("kaiju") as Node3D

func _ksize(k: Node) -> float:
	var m = k.get("mesh")
	return float(m.scale.y) if m != null else 1.0

func _kaiju_hit(p: Vector3, k: Node3D, extra := 0.0) -> bool:
	var s := _ksize(k)
	var d: Vector3 = p - k.global_position
	return Vector2(d.x, d.z).length() < 3.4 * s + extra and absf(d.y) < 7.5 * s + extra

func _aim() -> Vector3:
	return -player.head.global_transform.basis.z

func _spread(dir: Vector3, deg: float) -> Vector3:
	if deg <= 0.01:
		return dir
	var b := dir.cross(Vector3.UP)
	if b.length() < 0.01:
		b = Vector3.RIGHT
	b = b.normalized()
	var u := b.cross(dir).normalized()
	var a := randf() * TAU
	var r := sqrt(randf()) * tan(deg_to_rad(deg))
	return (dir + (b * cos(a) + u * sin(a)) * r).normalized()

func _add_box(pos: Vector3, size: Vector3, color: Color, glow: Color = Color.TRANSPARENT) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _industrial_material(color, 0.62, glow)
	mi.position = pos
	player.camera.add_child(mi)

func _industrial_material(color: Color, metallic := 0.62, glow: Color = Color.TRANSPARENT) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = 0.84
	if glow != Color.TRANSPARENT:
		mat.emission_enabled = true
		mat.emission = glow
		mat.emission_energy_multiplier = 1.8
	return mat

func _weapon_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, glow: Color = Color.TRANSPARENT) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.material_override = _industrial_material(color, 0.32, glow)
	part.position = pos
	parent.add_child(part)
	return part

func _weapon_rivet(parent: Node3D, pos: Vector3, radius := 0.12) -> void:
	var rivet := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	rivet.mesh = sphere
	rivet.material_override = _industrial_material(Color(0.55, 0.48, 0.34), 0.72)
	rivet.position = pos
	parent.add_child(rivet)

func _weapon_bore(parent: Node3D, pos: Vector3, radius: float, depth: float, color: Color) -> MeshInstance3D:
	var bore := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = depth
	cylinder.radial_segments = 12
	bore.mesh = cylinder
	bore.material_override = _industrial_material(color, 0.55)
	bore.rotation_degrees.x = 90.0
	bore.position = pos
	parent.add_child(bore)
	return bore

func _style_weapon(side: String, id: String) -> void:
	var fist: MeshInstance3D = player.fists[side]
	var bm := BoxMesh.new()
	bm.size = Vector3(1.6, 1.5, 3.2)
	var mat := _industrial_material(Color(0.19, 0.2, 0.19), 0.28)
	if id == "plasma":
		bm.size = Vector3(2.0, 1.9, 4.8)
		mat = _industrial_material(Color(0.16, 0.18, 0.17), 0.28)
		_weapon_box(fist, Vector3(0, 0.94, -0.8), Vector3(2.2, 0.32, 3.4), Color(0.44, 0.29, 0.12))
		_weapon_box(fist, Vector3(-0.93, 0.22, -1.8), Vector3(0.3, 1.2, 3.5), Color(0.32, 0.34, 0.31))
		_weapon_box(fist, Vector3(0.93, 0.22, -1.8), Vector3(0.3, 1.2, 3.5), Color(0.32, 0.34, 0.31))
		_weapon_box(fist, Vector3(0, 0.18, -2.0), Vector3(0.72, 0.3, 3.8), Color(0.13, 0.31, 0.33), Color(0.12, 0.48, 0.52))
		_weapon_box(fist, Vector3(0, 0.3, -4.52), Vector3(1.72, 1.48, 0.55), Color(0.32, 0.34, 0.32))
		_weapon_box(fist, Vector3(0, -0.88, -0.55), Vector3(1.8, 0.22, 3.2), Color(0.39, 0.21, 0.1))
		_weapon_box(fist, Vector3(0, 1.16, -0.85), Vector3(1.25, 0.12, 2.55), Color(0.72, 0.47, 0.16))
		_weapon_box(fist, Vector3(0, 0.32, -4.83), Vector3(0.92, 0.78, 0.12), Color(0.12, 0.14, 0.13))
		_weapon_bore(fist, Vector3(0, 0.32, -4.94), 0.43, 0.3, Color(0.07, 0.09, 0.09))
		for z in [-1.0, -1.5, -2.0, -2.5]:
			_weapon_box(fist, Vector3(-0.42, 0.62, z), Vector3(0.32, 0.08, 0.2), Color(0.07, 0.09, 0.08))
			_weapon_box(fist, Vector3(0.42, 0.62, z), Vector3(0.32, 0.08, 0.2), Color(0.07, 0.09, 0.08))
		for x in [-0.78, 0.78]:
			for z in [-0.5, -2.8, -4.12]:
				_weapon_rivet(fist, Vector3(x, 0.79, z), 0.1)
	elif id == "sword":
		bm.size = Vector3(1.75, 1.6, 3.5)
		_weapon_box(fist, Vector3(0, 0.4, -0.7), Vector3(3.0, 0.42, 1.35), Color(0.57, 0.35, 0.12))
		_weapon_box(fist, Vector3(0, 0.23, -4.0), Vector3(1.05, 0.8, 6.7), Color(0.34, 0.37, 0.35))
		_weapon_box(fist, Vector3(-0.12, 0.66, -4.0), Vector3(0.58, 0.15, 5.85), Color(0.53, 0.55, 0.5))
		_weapon_box(fist, Vector3(0.53, 0.23, -4.0), Vector3(0.14, 0.84, 6.15), Color(0.7, 0.37, 0.12))
		_weapon_box(fist, Vector3(0, -0.3, -4.0), Vector3(1.16, 0.18, 5.9), Color(0.16, 0.18, 0.17))
		_weapon_box(fist, Vector3(0, 0.23, -7.62), Vector3(0.16, 0.66, 0.76), Color(0.61, 0.63, 0.57))
		_weapon_box(fist, Vector3(0, 0.32, -0.18), Vector3(0.48, 0.95, 1.7), Color(0.25, 0.27, 0.25))
		_weapon_box(fist, Vector3(0, 0.88, -0.7), Vector3(2.5, 0.12, 0.18), Color(0.87, 0.55, 0.14))
		for z in [-1.5, -2.2, -2.9, -3.6, -4.3, -5.0, -5.7, -6.4]:
			_weapon_box(fist, Vector3(-0.57, 0.23, z), Vector3(0.28, 0.1, 0.26), Color(0.68, 0.55, 0.32))
		for z in [-0.55, -1.0, -1.45]:
			_weapon_box(fist, Vector3(0, 0.34, z), Vector3(0.18, 0.12, 0.16), Color(0.12, 0.13, 0.12))
		for x in [-0.34, 0.34]:
			_weapon_rivet(fist, Vector3(x, 0.86, -0.68), 0.12)
	else:
		_weapon_box(fist, Vector3(0, 0.94, -0.25), Vector3(2.1, 0.3, 1.8), Color(0.61, 0.39, 0.13))
		_weapon_box(fist, Vector3(0, -0.94, -0.25), Vector3(1.9, 0.22, 1.9), Color(0.14, 0.16, 0.15))
		for x in [-0.55, 0.55]:
			_weapon_rivet(fist, Vector3(x, 0.82, -0.8), 0.12)
	fist.mesh = bm
	fist.material_override = mat

func _build_cannon_rig() -> void:
	_add_box(Vector3(3.6, 2.2, -5.0), Vector3(2.2, 2.0, 5.2), Color(0.15, 0.17, 0.16))
	_add_box(Vector3(3.6, 3.25, -4.8), Vector3(2.4, 0.3, 2.8), Color(0.55, 0.34, 0.12))
	_add_box(Vector3(3.6, 2.2, -7.5), Vector3(2.5, 2.3, 0.75), Color(0.32, 0.34, 0.31), Color(0.8, 0.23, 0.04))
	_add_box(Vector3(3.6, 2.2, -8.0), Vector3(1.8, 1.62, 0.34), Color(0.09, 0.11, 0.1))
	_add_box(Vector3(3.6, 1.08, -4.7), Vector3(1.85, 0.25, 2.5), Color(0.39, 0.22, 0.1))
	for x in [2.7, 4.5]:
		for y in [1.45, 2.95]:
			_add_box(Vector3(x, y, -7.92), Vector3(0.13, 0.13, 0.08), Color(0.75, 0.57, 0.3))
			_add_box(Vector3(x, y, -5.4), Vector3(0.14, 0.14, 0.14), Color(0.5, 0.46, 0.35))
	for y in [1.7, 2.0, 2.3, 2.6, 2.9]:
		_add_box(Vector3(3.6, y, -8.22), Vector3(0.85, 0.08, 0.05), Color(0.35, 0.39, 0.36))

func _spawn_projectile(origin: Vector3, vel: Vector3, color: Color, radius: float,
		damage: float, stun := 0.0, extra := 1.5, kind := "plasma") -> void:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 8
	s.rings = 4
	m.mesh = s
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	m.material_override = mat
	get_tree().current_scene.add_child(m)
	m.global_position = origin
	projectiles.append({"node": m, "vel": vel, "life": 3.0, "damage": damage,
		"stun": stun, "extra": extra, "kind": kind})

func _update_projectiles(delta: float) -> void:
	var k := _kaiju()
	for p in projectiles.duplicate():
		var node: Node3D = p["node"]
		p["life"] -= delta
		node.global_position += p["vel"] * delta
		var hit := false
		if k != null and _kaiju_hit(node.global_position, k, p["extra"]):
			hit = true
			k.take_damage(p["damage"], false, p["kind"], node.global_position)
			if p["stun"] > 0.0:
				k.apply_stun(p["stun"])
				Fx.hit_stop(0.08)
				player.add_trauma(0.5)
			Fx.splash(node.global_position, 0.7)
		if hit or p["life"] <= 0.0 or node.global_position.y < 0.5:
			node.queue_free()
			projectiles.erase(p)

func _stop_all() -> void:
	if spec_state == "idle":
		return
	spec_state = "idle"
	if beam:
		beam.visible = false
	if orb:
		orb.visible = false
	for f in flames:
		f.emitting = false

# ---------- Per-frame ----------
func _physics_process(delta: float) -> void:
	if player == null:
		return
	spec_cd = maxf(spec_cd - delta, 0.0)
	punch_bloom = maxf(punch_bloom - delta * 1.5, 0.0)
	var moving := Vector2(player.velocity.x, player.velocity.z).length() / maxf(float(player.speed), 0.1)
	bloom = clampf(moving * 0.8 + punch_bloom * 0.6, 0.0, 1.0)

	_update_projectiles(delta)

	if player.dead or Game.ending:
		_stop_all()
		return

	match spec_state:
		"charging":
			spec_t -= delta
			player._spend(BEAM_CHARGE_DRAIN * delta, true)
			orb.scale = Vector3.ONE * lerpf(0.3, 2.2, 1.0 - spec_t / BEAM_CHARGE)
			player.add_trauma(delta * 0.6)
			if float(player.stun_timer) > 0.0:
				_end_laser()
			elif spec_t <= 0.0:
				spec_state = "firing"
				spec_t = BEAM_FIRE
				tick_t = 0.0
				orb.visible = false
				beam.visible = true
				player.add_trauma(0.8)
		"firing":
			spec_t -= delta
			tick_t -= delta
			player._spend(BEAM_FIRE_DRAIN * delta, true)
			player.add_trauma(delta * 1.8)
			var w := 1.0 + randf() * 0.35
			beam.scale = Vector3(w, 1.0, w)
			if tick_t <= 0.0:
				tick_t = BEAM_TICK
				_beam_damage()
			if spec_t <= 0.0 or float(player.stun_timer) > 0.0 or float(player.stamina) <= 0.0:
				_end_laser()
		"flaming":
			spec_t -= delta
			tick_t -= delta
			player.add_trauma(delta * 0.35)
			if tick_t <= 0.0:
				tick_t = FLAME_TICK
				_flame_damage()
			if spec_t <= 0.0:
				_end_flames()
