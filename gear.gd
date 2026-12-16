class_name Gear
extends Node

const QUICK_LOADOUT := {
	"weapon_l": "plasma", "weapon_r": "sword", "special": "dragon",
	"legs": "thrusters", "torso": "plating", "reactor": "reactor2",
}
static var quick_loadout: Dictionary = QUICK_LOADOUT.duplicate()

const SPECIAL_NAMES := {"laser": "REACTOR BEAM", "dragon": "DRAGON'S BREATH", "warmachine": "WAR MACHINE",
	"winch": "GRAPPLE WINCH", "cryo": "CRYO MIST", "rocketpod": "ROCKET POD", "silo": "MISSILE SILO",
	"pulse": "SHOCK PULSE", "barrier": "AEGIS BARRIER"}

const PLASMA_COST := 10.0
const PLASMA_DAMAGE := 0.75
const PLASMA_COOLDOWN := 0.8
const PLASMA_SPEED := 85.0
const SWORD_COST := 14.0
const SWORD_DAMAGE := 1.8
const SWORD_COOLDOWN := 1.5
const SWORD_REACH := 20.0
const SWORD_ARC := 55.0

const BEAM_MIN_STAMINA := 70.0
const BEAM_CHARGE := 1.2
const BEAM_FIRE := 2.0
const BEAM_CHARGE_DRAIN := 18.0
const BEAM_FIRE_DRAIN := 30.0
const BEAM_TICK := 0.2
const BEAM_DAMAGE := 0.7
const BEAM_COOLDOWN := 14.0
const BEAM_STUN_HOLD := 0.45

const FLAME_TIME := 3.0
const FLAME_COOLDOWN := 9.0
const FLAME_RANGE := 24.0
const FLAME_ARC := 28.0
const FLAME_TICK := 0.25
const FLAME_DAMAGE := 0.2
const BURN_DPS := 0.3
const BURN_TIME := 6.0

const CANNON_DAMAGE := 3.0
const CANNON_COOLDOWN := 7.0
const CANNON_STUN := 1.6
const CANNON_SPEED := 90.0
const CANNON_MIN_SPREAD := 1.5
const CANNON_MAX_SPREAD := 16.0

const TESLA_RANGE := 26.0
const TESLA_INTERVAL := 0.7
const TESLA_DAMAGE := 0.28
const TESLA_STUN_EVERY := 5
const TESLA_STUN := 0.4
const TESLA_ACTIVE_TIME := 3.5
const TESLA_RELOAD_TIME := 4.0
const TESLA_SIDE_X := 1.85

const GUN_MIN_RANGE := 8.0
const GUN_MAX_RANGE := 62.0
const GUN_ARC := 36.0
const GUN_INTERVAL := 0.18
const GUN_DAMAGE := 0.12
const GUN_ACTIVE_TIME := 2.4
const GUN_RELOAD_TIME := 3.2
const GUN_BASE_SPREAD := 0.8
const GUN_MOVE_SPREAD := 3.0
const GUN_MISS_SPREAD := 6.0
const GUN_MUZZLE_LOCAL := Vector3(2.05, 0.55, -2.4)

var player
var jaeger: Jaeger
var wl := "fist"
var wr := "fist"
var special_id := ""
var mods := {}
var thrusters := false

var spec_cd := 0.0
var spec_state := "idle"
var spec_t := 0.0
var tick_t := 0.0
var beam_stunned := false
var bloom := 0.0
var punch_bloom := 0.0
var projectiles: Array = []
var beam: MeshInstance3D
var beam_sheath: MeshInstance3D
var orb: MeshInstance3D
var torso_t := 0.0
var torso_active_t := 0.0
var torso_reload_t := 0.0
var tesla_arcs := 0
var tesla_side := -1.0
var flames: Array = []
var extra: GearExtra
var absorb_left := 0

func setup(p, jg: Jaeger) -> void:
	player = p
	jaeger = jg
	extra = GearExtra.new()
	add_child(extra)
	extra.setup(self, player)
	var src := {}
	if jg != null:
		src = {"weapon_l": jg.weapon_l, "weapon_r": jg.weapon_r, "special": jg.special,
			"legs": jg.mods.get("legs", ""), "torso": jg.mods.get("torso", ""),
			"reactor": jg.mods.get("reactor", "")}
	else:
		src = quick_loadout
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
	absorb_left = 1 if str(mods.torso) == "ablative" else 0
	_build_torso()
	extra.build()

func damage_taken_mult() -> float:
	return (0.88 if mods.torso == "plating" else 1.0) * extra.barrier_mult()

func stamina_mult() -> float:
	return 1.25 if mods.reactor == "reactor2" else 1.0

func regen_mult() -> float:
	var m := 1.3 if mods.reactor == "reactor2" else 1.0
	return m * (0.9 if mods.reactor == "capacitor" else 1.0)

func rooted() -> bool:
	return spec_state == "charging" or spec_state == "firing" or (extra != null and extra.pile_busy())

func _weapon(side: String) -> String:
	return wl if side == "left" else wr

func weapon_cost(side: String) -> float:
	match _weapon(side):
		"plasma": return PLASMA_COST
		"sword": return SWORD_COST
	return extra.weapon_cost(_weapon(side))

func weapon_cd_mult(side: String) -> float:
	match _weapon(side):
		"plasma": return PLASMA_COOLDOWN
		"sword": return SWORD_COOLDOWN
	return extra.weapon_cd_mult(_weapon(side))

func can_use_weapon(side: String) -> bool:
	if rooted() or extra.rf_out[side]:
		return false
	return float(player.stamina) >= weapon_cost(side)

func _wname(id: String) -> String:
	match id:
		"plasma": return "Plasma"
		"sword": return "Blade"
	return extra.weapon_name(id)

func hud_text() -> String:
	var t := "Q: %s    E: %s" % [_wname(wl), _wname(wr)]
	if special_id != "":
		var st := ""
		match spec_state:
			"charging": st = "CHARGING"
			"firing": st = "FIRING"
			"flaming": st = "BURNING %.1fs" % spec_t
			_: st = extra.status_text(spec_cd)
		t += "\n[F] %s: %s" % [SPECIAL_NAMES[special_id], st]
		if special_id == "warmachine":
			t += "   bloom %d%%" % int(bloom * 100.0)
	return t

func use_weapon(side: String) -> void:
	var cost := weapon_cost(side)
	if cost > 0.0:
		player._spend(cost)
	player.crew.record_use(side, _weapon(side))
	punch_bloom = 1.0
	match _weapon(side):
		"plasma": _fire_plasma(side)
		"sword": _swing(side)
		"chainfist", "arcwhip", "rocketfist", "harpoon", "shield", "piledriver", "drill":
			extra.use_weapon(side, _weapon(side))
		_: player._punch(side)

func side_mult(side: String) -> float:
	var w := _weapon(side)
	var p: Pilot = player.crew.pilot_for_side(side)
	var m := 1.0
	if p != null:
		m = 0.95 + 0.2 * p.weapon_skill(w) / 100.0
	if w != "fist":
		m *= 1.0 + float(player.trait_bonus("weapon_damage"))
	return m

func special_mult() -> float:
	var skill := 0.0
	var active: Array = player.crew.active_pilots()
	for p in active:
		skill += p.weapon_skill(special_id)
	skill /= maxf(float(active.size()), 1.0)
	return (0.95 + 0.2 * skill / 100.0) * (1.0 + float(player.trait_bonus("weapon_damage")))

func _spec_cd_mult() -> float:
	var cap := 0.25 if mods.reactor == "capacitor" else 0.0
	return maxf(1.0 + float(player.trait_bonus("special_cooldown")) - cap, 0.3)

func _fire_plasma(side: String) -> void:
	var fist: Node3D = player.fists[side]
	var aim := _aim()
	var origin: Vector3 = fist.global_position + aim * 2.5
	var target: Vector3 = player.head.global_position + aim * 40.0
	var dir := _spread((target - origin).normalized(), float(player.miss_chance()) * 25.0 + CombatWeather.aim_error_deg())
	var dmg: float = float(player.punch_damage) * PLASMA_DAMAGE * float(player.arm_damage_mult(side)) * side_mult(side)
	_spawn_projectile(origin, dir * PLASMA_SPEED, Color(0.15, 0.92, 1.0), 0.72, dmg, 0.0, 2.0, "plasma", side)
	player.add_trauma(0.12)
	var rest: Vector3 = player.fist_rest[side]
	var tw := create_tween()
	tw.tween_property(fist, "position", rest + Vector3(0, 0.45, 1.4), 0.04) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(fist, "position", rest, 0.18) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _swing(side: String) -> void:
	var fist: Node3D = player.fists[side]
	var rest: Vector3 = player.fist_rest[side]
	var inward := 1.0 if side == "left" else -1.0
	var tw := create_tween()
	tw.tween_property(fist, "position", rest + Vector3(-inward * 2.2, 1.1, -2.0), 0.09) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(fist, "position", rest + Vector3(inward * 4.5, 0.6, -5.5), 0.09) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	# The blade points down local -Z, so negative yaw leads a rightward left-arm cut.
	tw.parallel().tween_property(fist, "rotation:y", -inward * 1.15, 0.09) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_sword_hit.bind(side))
	tw.tween_property(fist, "position", rest, 0.26) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(fist, "rotation:y", 0.0, 0.26) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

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
				player.crew.record_hit(side, dmg)
				var hit_pt := k.global_position + Vector3(0.0, 3.5 * s, 0.0)
				ImpactFx.sparks(hit_pt, 1.35)
				Fx.splash(k.global_position, 0.9)
				hit = true
	if hit:
		player.crew.on_punch_landed()
		Fx.hit_stop(0.08)
		player.add_trauma(0.5)
	else:
		player.add_trauma(0.08)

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
		_:
			if not extra.use_special(special_id):
				return
	player.crew.record_use("special", special_id)

func _say(text: String) -> void:
	player.crew.chatter.emit("SYSTEM", text, Color(0.85, 0.85, 0.85))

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
	player.crew.chatter.emit("REACTOR", "BEAM CHARGING: hold position", Color(0.45, 0.95, 1.0))

func _end_laser() -> void:
	spec_state = "idle"
	spec_cd = BEAM_COOLDOWN
	if beam:
		beam.visible = false
	if beam_sheath:
		beam_sheath.visible = false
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
			var bdmg: float = float(player.punch_damage) * BEAM_DAMAGE * special_mult()
			k.take_damage(bdmg, true, "beam")
			player.crew.record_hit("special", bdmg)
			k.apply_stun(BEAM_STUN_HOLD)
			if not beam_stunned:
				beam_stunned = true
				player.crew.chatter.emit("REACTOR", "BEAM ON TARGET: KAIJU STUNNED", Color(0.45, 0.95, 1.0))
			ImpactFx.sparks(k.global_position + Vector3(0.0, 4.0 * _ksize(k), 0.0), 0.9)
			Fx.splash(k.global_position, 0.55)
			return

func _build_beam() -> void:
	var shell := _industrial_material(Color(0.15, 0.72, 0.88), 0.08, Color(0.1, 0.8, 1.0))
	shell.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shell.albedo_color = Color(0.15, 0.72, 0.88, 0.12)
	shell.emission_energy_multiplier = 0.55

	beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.58
	cyl.bottom_radius = 0.58
	cyl.height = 62.0
	cyl.radial_segments = 12
	beam.mesh = cyl
	beam.material_override = shell
	beam.rotation_degrees = Vector3(90, 0, 0)
	beam.position = Vector3(0, -1.4, -39)
	beam.visible = false
	player.camera.add_child(beam)
	var core := MeshInstance3D.new()
	var core_mesh := CylinderMesh.new()
	core_mesh.top_radius = 0.19
	core_mesh.bottom_radius = 0.19
	core_mesh.height = 62.0
	core_mesh.radial_segments = 8
	core.mesh = core_mesh
	core.material_override = _industrial_material(Color(0.75, 0.98, 1.0), 0.0, Color(0.55, 0.95, 1.0))
	(core.material_override as StandardMaterial3D).emission_energy_multiplier = 0.9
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
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.75, 1.0])
	g.colors = PackedColorArray([
		Color(1.0, 0.96, 0.65, 1.0),
		Color(1.0, 0.52, 0.08, 0.92),
		Color(0.85, 0.14, 0.02, 0.6),
		Color(0.18, 0.12, 0.12, 0.0),
	])
	return g

func _flame_mesh(radius: float) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	sm.material = m
	return sm

func _fire_cannon() -> void:
	var aim := _aim()
	var deg := lerpf(CANNON_MIN_SPREAD, CANNON_MAX_SPREAD, bloom) + float(player.miss_chance()) * 20.0
	var dir := _spread(aim, deg)
	var origin: Vector3 = player.camera.to_global(Vector3(4.3, 2.2, -6.5))
	var dmg: float = float(player.punch_damage) * CANNON_DAMAGE * special_mult()
	_spawn_projectile(origin, dir * CANNON_SPEED, Color(1.0, 0.5, 0.1), 1.25, dmg, CANNON_STUN, 1.2, "cannon")
	spec_cd = CANNON_COOLDOWN * _spec_cd_mult()
	punch_bloom = 1.0
	player.add_trauma(0.75)
	Fx.splash(player.global_position, 0.65)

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

func _build_torso() -> void:
	torso_t = 0.25
	torso_reload_t = 0.0
	torso_active_t = TESLA_ACTIVE_TIME if mods.torso == "tesla" else GUN_ACTIVE_TIME
	tesla_arcs = 0
	tesla_side = -1.0

func _torso_damage(mult: float) -> float:
	return float(player.punch_damage) * mult * (1.0 + float(player.trait_bonus("weapon_damage")))

func _tick_torso(delta: float) -> void:
	if mods.torso != "tesla" and mods.torso != "chestgun":
		return
	if player.dead or Game.ending or Game.intro:
		return

	var is_tesla: bool = mods.torso == "tesla"
	var active_max := TESLA_ACTIVE_TIME if is_tesla else GUN_ACTIVE_TIME
	var reload_max := TESLA_RELOAD_TIME if is_tesla else GUN_RELOAD_TIME

	if torso_reload_t > 0.0:
		torso_reload_t = maxf(torso_reload_t - delta, 0.0)
		if torso_reload_t <= 0.0:
			torso_active_t = active_max
			torso_t = 0.0
		return

	if torso_active_t <= 0.0:
		torso_reload_t = reload_max
		return

	torso_active_t = maxf(torso_active_t - delta, 0.0)
	torso_t -= delta
	if torso_t <= 0.0:
		if is_tesla:
			torso_t = TESLA_INTERVAL
			_tesla_arc()
		else:
			torso_t = GUN_INTERVAL
			_chest_shot()
	if torso_active_t <= 0.0:
		torso_reload_t = reload_max

func _tesla_arc() -> void:
	var k := _kaiju()
	if k == null:
		return
	var flat: Vector3 = k.global_position - player.global_position
	flat.y = 0.0
	if flat.length() - 3.4 * _ksize(k) > TESLA_RANGE:
		return
	var s := _ksize(k)
	var from: Vector3 = player.camera.to_global(Vector3(tesla_side * TESLA_SIDE_X, -0.35, -1.2))
	tesla_side = -tesla_side
	var to := k.global_position + Vector3(randf_range(-1.6, 1.6), 2.2 + randf() * 3.5 * s, randf_range(-1.6, 1.6))
	extra._flash_line(from, to, Color(0.85, 0.98, 1.0, 1.0), 0.36, 0.12)
	extra._flash_line(from, to + Vector3(randf_range(-2.2, 2.2), randf_range(-1.2, 2.2), randf_range(-2.2, 2.2)),
		Color(0.25, 0.8, 1.0, 0.82), 0.16, 0.09)
	var dmg := _torso_damage(TESLA_DAMAGE)
	k.take_damage(dmg, true, "electric")
	player.crew.record_hit("special", dmg)
	ImpactFx.sparks(to, 0.65)
	player.add_trauma(0.08)
	tesla_arcs += 1
	if tesla_arcs % TESLA_STUN_EVERY == 0:
		k.apply_stun(TESLA_STUN)
		extra._say("TESLA", "Coil overload. Kaiju locked up.", Color(0.55, 0.85, 1.0))

func _chest_shot() -> void:
	var k := _kaiju()
	if k == null:
		return
	var s := _ksize(k)
	var flat: Vector3 = k.global_position - player.global_position
	flat.y = 0.0
	var dist := flat.length() - 3.4 * s
	if dist < GUN_MIN_RANGE or dist > GUN_MAX_RANGE:
		return
	if not extra._in_reach(k, GUN_MAX_RANGE, GUN_ARC):
		return

	var muzzle: Vector3 = player.camera.to_global(GUN_MUZZLE_LOCAL)
	var aim_dir := _aim()
	var right_axis: Vector3 = player.head.global_transform.basis.x.normalized()
	var target_center := k.global_position + Vector3(0.0, 5.2 * s, 0.0) + right_axis * (1.4 * s)
	var to_target := (target_center - muzzle).normalized()
	var base_dir := aim_dir.lerp(to_target, 0.3).normalized()

	var move_ratio := clampf(Vector2(player.velocity.x, player.velocity.z).length() / maxf(float(player.speed), 0.1), 0.0, 1.5)
	var missed := randf() < float(player.miss_chance())
	var spread_deg := GUN_BASE_SPREAD + move_ratio * GUN_MOVE_SPREAD
	if missed:
		spread_deg += GUN_MISS_SPREAD

	var dir := _spread(base_dir, spread_deg)

	var max_dist := clampf(dist + 3.4 * s + 4.0, GUN_MIN_RANGE, GUN_MAX_RANGE + 3.4 * s)
	var step := 1.5
	var hit_pos := muzzle + dir * max_dist
	var hit_target := false

	var traveled := 0.0
	while traveled <= max_dist:
		var p := muzzle + dir * traveled
		if p.y <= 0.5:
			hit_pos = Vector3(p.x, 0.5, p.z)
			break
		if not missed and _kaiju_hit(p, k, 0.8):
			hit_pos = p
			hit_target = true
			break
		traveled += step

	var streak_end := muzzle + dir * minf(12.0, muzzle.distance_to(hit_pos))
	extra._flash_line(muzzle, streak_end, Color(1.0, 0.92, 0.55, 1.0), 0.24, 0.06)
	extra._flash_line(muzzle, hit_pos, Color(1.0, 0.45, 0.08, 0.65), 0.09, 0.09)

	if hit_target:
		var dmg := _torso_damage(GUN_DAMAGE)
		k.take_damage(dmg, false, "cannon", hit_pos)
		player.crew.record_hit("special", dmg)
		ImpactFx.sparks(hit_pos, 0.45, -dir)

	player.add_trauma(0.03)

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


func _style_weapon(side: String, id: String) -> void:
	if extra != null and extra.style_weapon(side, id):
		return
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

func _spawn_projectile(origin: Vector3, vel: Vector3, color: Color, radius: float,
		damage: float, stun := 0.0, extra := 1.5, kind := "plasma", side := "") -> void:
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

	var core := MeshInstance3D.new()
	var cs := SphereMesh.new()
	cs.radius = radius * 0.5
	cs.height = radius
	cs.radial_segments = 6
	cs.rings = 4
	core.mesh = cs
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.albedo_color = Color(1.0, 0.98, 0.92, 1.0)
	core.material_override = cmat
	m.add_child(core)

	get_tree().current_scene.add_child(m)
	m.global_position = origin
	projectiles.append({"node": m, "vel": vel, "life": 3.0, "damage": damage,
			"stun": stun, "extra": extra, "kind": kind, "side": side})

func _update_projectiles(delta: float) -> void:
	var k := _kaiju()
	for p in projectiles.duplicate():
		var node: Node3D = p["node"]
		p["life"] -= delta
		p["vel"] += CombatWeather.drift(delta)
		node.global_position += p["vel"] * delta
		var hit := false
		if k != null and _kaiju_hit(node.global_position, k, p["extra"]):
			hit = true
			k.take_damage(p["damage"], false, p["kind"], node.global_position)
			if p["stun"] > 0.0:
				k.apply_stun(p["stun"])
				Fx.hit_stop(0.08)
				player.add_trauma(0.55)
				ExplosionEffect.spawn(get_tree().current_scene, node.global_position, 5.5, true)
			else:
				ImpactFx.sparks(node.global_position, 0.9)
				Fx.splash(node.global_position, 0.75)
		if hit or p["life"] <= 0.0 or node.global_position.y < 0.5:
			node.queue_free()
			projectiles.erase(p)

func _stop_all() -> void:
	extra.stop_all()
	if spec_state == "idle":
		return
	spec_state = "idle"
	if beam:
		beam.visible = false
	if beam_sheath:
		beam_sheath.visible = false
	if orb:
		orb.visible = false
	for f in flames:
		f.emitting = false

func block_mult() -> float:
	var n := (1 if wl == "shield" else 0) + (1 if wr == "shield" else 0)
	return 1.0 - 0.2 * n

func force_mult() -> float:
	return 0.6 if mods.legs == "hydraulic" else 1.0

func speed_mult() -> float:
	var m := 1.12 if mods.legs == "servos" else 1.0
	if extra != null and extra.drilling():
		m *= 0.72
	return m

func dash_cost_mult() -> float:
	return 0.85 if mods.legs == "servos" else 1.0

func has_sensor() -> bool:
	return mods.torso == "sensor"

func overload_stability() -> float:
	return 0.3 if mods.reactor == "cooler" else 0.0

func fist_hidden(side: String) -> bool:
	return extra.rf_out[side]

func absorb_mult(kind: String) -> float:
	if absorb_left > 0 and kind != "spine":
		absorb_left -= 1
		player.crew.chatter.emit("PLATING", "Ablative plating shed: first hit absorbed.", Color(0.8, 0.85, 1.0))
		return 0.3
	return 1.0

func _physics_process(delta: float) -> void:
	if player == null:
		return
	spec_cd = maxf(spec_cd - delta, 0.0)
	punch_bloom = maxf(punch_bloom - delta * 1.5, 0.0)
	var moving := Vector2(player.velocity.x, player.velocity.z).length() / maxf(float(player.speed), 0.1)
	bloom = clampf(moving * 0.8 + punch_bloom * 0.6, 0.0, 1.0)

	_update_projectiles(delta)
	_tick_torso(delta)

	if player.dead or Game.ending:
		_stop_all()
		return

	match spec_state:
		"charging":
			spec_t -= delta
			player._spend(BEAM_CHARGE_DRAIN * delta, true)
			var pulse := 1.0 + 0.15 * sin(Time.get_ticks_msec() * 0.03)
			orb.scale = Vector3.ONE * lerpf(0.3, 2.35, 1.0 - spec_t / BEAM_CHARGE) * pulse
			player.add_trauma(delta * 0.35)
			if float(player.stun_timer) > 0.0:
				_end_laser()
			elif spec_t <= 0.0:
				spec_state = "firing"
				spec_t = BEAM_FIRE
				tick_t = 0.0
				orb.visible = false
				beam.visible = true
				if beam_sheath:
					beam_sheath.visible = true
				player.add_trauma(0.3)
		"firing":
			spec_t -= delta
			tick_t -= delta
			player._spend(BEAM_FIRE_DRAIN * delta, true)
			player.add_trauma(delta * 0.5)
			var w := 0.94 + randf() * 0.12
			beam.scale = Vector3(w, 1.0, w)
			if beam_sheath:
				var sw := 1.0 + randf() * 0.5
				beam_sheath.scale = Vector3(sw, 1.0, sw)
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
