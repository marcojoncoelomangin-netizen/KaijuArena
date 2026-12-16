class_name Gear
extends Node

const QUICK_LOADOUT := {
	"weapon_l": "plasma", "weapon_r": "sword", "special": "dragon",
	"legs": "thrusters", "torso": "plating", "reactor": "reactor2",
}
<<<<<<< Updated upstream
=======
static var quick_loadout: Dictionary = QUICK_LOADOUT.duplicate()
>>>>>>> Stashed changes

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
<<<<<<< Updated upstream
=======
const BEAM_STUN_HOLD := 0.45
>>>>>>> Stashed changes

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
<<<<<<< Updated upstream
=======
var beam_stunned := false
>>>>>>> Stashed changes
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
		"warmachine": _add_box(Vector3(4.3, 2.2, -5.0), Vector3(1.3, 1.3, 5.0), Color(0.24, 0.26, 0.3))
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
	punch_bloom = 1.0
	match _weapon(side):
		"plasma": _fire_plasma(side)
		"sword": _swing(side)
		"chainfist", "arcwhip", "rocketfist", "harpoon", "shield", "piledriver", "drill":
			extra.use_weapon(side, _weapon(side))
		_: player._punch(side)

<<<<<<< Updated upstream
=======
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

>>>>>>> Stashed changes
func _fire_plasma(side: String) -> void:
	var fist: Node3D = player.fists[side]
	var aim := _aim()
	var origin: Vector3 = fist.global_position + aim * 2.5
	var target: Vector3 = player.head.global_position + aim * 40.0
<<<<<<< Updated upstream
	var dir := _spread((target - origin).normalized(), float(player.miss_chance()) * 25.0)
	var dmg: float = float(player.punch_damage) * PLASMA_DAMAGE * float(player.arm_damage_mult(side))
	_spawn_projectile(origin, dir * PLASMA_SPEED, Color(0.3, 0.9, 1.0), 0.6, dmg, 0.0, 2.0)
	player.add_trauma(0.08)
=======
	var dir := _spread((target - origin).normalized(), float(player.miss_chance()) * 25.0 + CombatWeather.aim_error_deg())
	var dmg: float = float(player.punch_damage) * PLASMA_DAMAGE * float(player.arm_damage_mult(side)) * side_mult(side)
	_spawn_projectile(origin, dir * PLASMA_SPEED, Color(0.15, 0.92, 1.0), 0.72, dmg, 0.0, 2.0, "plasma", side)
	player.add_trauma(0.12)
>>>>>>> Stashed changes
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
	tw.parallel().tween_property(fist, "rotation:y", inward * 1.15, 0.09) \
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
<<<<<<< Updated upstream
				Fx.splash(k.global_position, 0.8)
=======
				player.crew.record_hit(side, dmg)
				var hit_pt := k.global_position + Vector3(0.0, 3.5 * s, 0.0)
				ImpactFx.sparks(hit_pt, 1.35)
				Fx.splash(k.global_position, 0.9)
>>>>>>> Stashed changes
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
<<<<<<< Updated upstream
=======
		_:
			if not extra.use_special(special_id):
				return
	player.crew.record_use("special", special_id)
>>>>>>> Stashed changes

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
<<<<<<< Updated upstream
			k.take_damage(float(player.punch_damage) * BEAM_DAMAGE, true, "beam")
			Fx.splash(k.global_position, 0.5)
=======
			var bdmg: float = float(player.punch_damage) * BEAM_DAMAGE * special_mult()
			k.take_damage(bdmg, true, "beam")
			player.crew.record_hit("special", bdmg)
			k.apply_stun(BEAM_STUN_HOLD)
			if not beam_stunned:
				beam_stunned = true
				player.crew.chatter.emit("REACTOR", "BEAM ON TARGET: KAIJU STUNNED", Color(0.45, 0.95, 1.0))
			ImpactFx.sparks(k.global_position + Vector3(0.0, 4.0 * _ksize(k), 0.0), 0.9)
			Fx.splash(k.global_position, 0.55)
>>>>>>> Stashed changes
			return

func _build_beam() -> void:
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(0.92, 1.0, 1.0, 1.0)

	beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.55
	cyl.bottom_radius = 0.55
	cyl.height = 64.0
	cyl.radial_segments = 8
	beam.mesh = cyl
	beam.material_override = core_mat
	beam.rotation_degrees = Vector3(90, 0, 0)
	beam.position = Vector3(0, -1.4, -33)
	beam.visible = false
	player.camera.add_child(beam)

	var sheath_mat := StandardMaterial3D.new()
	sheath_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sheath_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sheath_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sheath_mat.albedo_color = Color(0.15, 0.85, 1.0, 0.42)

	beam_sheath = MeshInstance3D.new()
	var scyl := CylinderMesh.new()
	scyl.top_radius = 1.35
	scyl.bottom_radius = 1.35
	scyl.height = 64.0
	scyl.radial_segments = 10
	beam_sheath.mesh = scyl
	beam_sheath.material_override = sheath_mat
	beam_sheath.rotation_degrees = Vector3(90, 0, 0)
	beam_sheath.position = Vector3(0, -1.4, -33)
	beam_sheath.visible = false
	player.camera.add_child(beam_sheath)

	var orb_mat := StandardMaterial3D.new()
	orb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	orb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	orb_mat.albedo_color = Color(0.55, 0.98, 1.0, 0.92)

	orb = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.85
	s.height = 1.7
	s.radial_segments = 10
	s.rings = 6
	orb.mesh = s
	orb.material_override = orb_mat
	orb.position = Vector3(0, -1.4, -4)
	orb.visible = false
	player.camera.add_child(orb)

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
	for x in [-4.3, 4.3]:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.amount = 44
		p.lifetime = 0.52
		p.direction = Vector3(0, 0, -1)
		p.spread = 15.0
		p.initial_velocity_min = 24.0
		p.initial_velocity_max = 32.0
		p.gravity = Vector3(0, 2.5, 0)
		p.scale_amount_min = 0.75
		p.scale_amount_max = 1.75
		p.color_ramp = _flame_gradient()
		p.mesh = _flame_mesh(0.58)
		p.position = Vector3(x, 2.0, -4.0)
		player.camera.add_child(p)
		flames.append(p)
	_add_box(Vector3(-4.3, 1.6, -4.0), Vector3(1.0, 1.0, 2.7), Color(0.28, 0.2, 0.18))
	_add_box(Vector3(4.3, 1.6, -4.0), Vector3(1.0, 1.0, 2.7), Color(0.28, 0.2, 0.18))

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
<<<<<<< Updated upstream
	var origin: Vector3 = player.camera.to_global(Vector3(3.6, 2.2, -6.5))
	var dmg: float = float(player.punch_damage) * CANNON_DAMAGE
	_spawn_projectile(origin, dir * CANNON_SPEED, Color(1.0, 0.6, 0.2), 1.1, dmg, CANNON_STUN, 1.2, "cannon")
	spec_cd = CANNON_COOLDOWN
	punch_bloom = 1.0                       # the recoil itself spoils follow-up shots
	player.add_trauma(0.7)
	Fx.splash(player.global_position, 0.6)
=======
	var origin: Vector3 = player.camera.to_global(Vector3(4.3, 2.2, -6.5))
	var dmg: float = float(player.punch_damage) * CANNON_DAMAGE * special_mult()
	_spawn_projectile(origin, dir * CANNON_SPEED, Color(1.0, 0.5, 0.1), 1.25, dmg, CANNON_STUN, 1.2, "cannon")
	spec_cd = CANNON_COOLDOWN * _spec_cd_mult()
	punch_bloom = 1.0
	player.add_trauma(0.75)
	Fx.splash(player.global_position, 0.65)
>>>>>>> Stashed changes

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

func _add_box(pos: Vector3, size: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.65
	mat.roughness = 0.35
	mi.material_override = mat
	mi.position = pos
	player.camera.add_child(mi)

func _style_weapon(side: String, id: String) -> void:
	if extra.style_weapon(side, id):
		return
	if id == "fist":
		return
	var fist: MeshInstance3D = player.fists[side]
	var bm := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	if id == "plasma":
		bm.size = Vector3(1.15, 1.15, 4.8)
		mat.albedo_color = Color(0.14, 0.26, 0.34)
		mat.metallic = 0.7
		mat.roughness = 0.25
		mat.emission_enabled = true
		mat.emission = Color(0.15, 0.95, 1.0)
		mat.emission_energy_multiplier = 2.2
	else:
		bm.size = Vector3(0.42, 0.65, 8.6)
		mat.albedo_color = Color(0.88, 0.92, 0.98)
		mat.metallic = 0.92
		mat.roughness = 0.16
		mat.emission_enabled = true
		mat.emission = Color(0.65, 0.85, 1.0)
		mat.emission_energy_multiplier = 0.45
	fist.mesh = bm
	fist.material_override = mat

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
		"stun": stun, "extra": extra, "kind": kind})

func _update_projectiles(delta: float) -> void:
	var k := _kaiju()
	for p in projectiles.duplicate():
		var node: Node3D = p["node"]
		p["life"] -= delta
<<<<<<< Updated upstream
=======
		p["vel"] += CombatWeather.drift(delta)
>>>>>>> Stashed changes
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
			player.add_trauma(delta * 0.6)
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
				player.add_trauma(0.85)
		"firing":
			spec_t -= delta
			tick_t -= delta
			player._spend(BEAM_FIRE_DRAIN * delta, true)
			player.add_trauma(delta * 1.8)
			var w := 1.0 + randf() * 0.35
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
