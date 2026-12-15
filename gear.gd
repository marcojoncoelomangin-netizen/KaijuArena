class_name Gear
extends Node

# Quick Fight has no campaign Jaeger, so it uses this loadout for testing.
# Weapons: "fist" / "plasma" / "sword".  Specials: "" / "laser" / "dragon" / "warmachine".
const QUICK_LOADOUT := {
	"weapon_l": "plasma", "weapon_r": "sword", "special": "dragon",
	"legs": "thrusters", "torso": "plating", "reactor": "reactor2",
}
# What the Quick Fight loadout screen picked; survives restarts until changed
static var quick_loadout: Dictionary = QUICK_LOADOUT.duplicate()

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
const BEAM_STUN_HOLD := 0.45       # seconds of stun refreshed by every tick that hits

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
var beam_stunned := false          # announced the stun for this firing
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
		"warmachine": _add_box(Vector3(3.6, 2.2, -5.0), Vector3(1.3, 1.3, 5.0), Color(0.3, 0.3, 0.35))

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
	player.crew.record_use(side, _weapon(side))
	match _weapon(side):
		"plasma": _fire_plasma(side)
		"sword": _swing(side)
		_: player._punch(side)

# The pilot on that side (or the solo pilot) brings their weapon skill; Marksman-type traits add on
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
	return maxf(1.0 + float(player.trait_bonus("special_cooldown")), 0.3)

func _fire_plasma(side: String) -> void:
	var fist: Node3D = player.fists[side]
	var aim := _aim()
	var origin: Vector3 = fist.global_position + aim * 2.5
	var target: Vector3 = player.head.global_position + aim * 40.0
	var dir := _spread((target - origin).normalized(), float(player.miss_chance()) * 25.0 + CombatWeather.aim_error_deg())
	var dmg: float = float(player.punch_damage) * PLASMA_DAMAGE * float(player.arm_damage_mult(side)) * side_mult(side)
	_spawn_projectile(origin, dir * PLASMA_SPEED, Color(0.3, 0.9, 1.0), 0.6, dmg, 0.0, 2.0, "plasma", side)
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
				var dmg: float = float(player.punch_damage) * SWORD_DAMAGE * float(player.arm_damage_mult(side)) * side_mult(side)
				k.take_damage(dmg, false, "blade")
				player.crew.record_hit(side, dmg)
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
	player.crew.record_use("special", special_id)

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
	spec_cd = BEAM_COOLDOWN * _spec_cd_mult()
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
			var bdmg: float = float(player.punch_damage) * BEAM_DAMAGE * special_mult()
			k.take_damage(bdmg, true, "beam")
			player.crew.record_hit("special", bdmg)
			# Pinned while the beam is on it; the stun lingers a moment after the beam stops
			k.apply_stun(BEAM_STUN_HOLD)
			if not beam_stunned:
				beam_stunned = true
				player.crew.chatter.emit("REACTOR", "BEAM ON TARGET: KAIJU STUNNED", Color(0.5, 0.9, 1.0))
			Fx.splash(k.global_position, 0.5)
			return

func _build_beam() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.6, 0.95, 1.0, 0.8)

	beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.8
	cyl.bottom_radius = 0.8
	cyl.height = 62.0
	cyl.radial_segments = 8
	beam.mesh = cyl
	beam.material_override = m
	beam.rotation_degrees = Vector3(90, 0, 0)
	beam.position = Vector3(0, -1.4, -32)
	beam.visible = false
	player.camera.add_child(beam)

	orb = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.8
	s.height = 1.6
	s.radial_segments = 8
	s.rings = 4
	orb.mesh = s
	orb.material_override = m
	orb.position = Vector3(0, -1.4, -4)
	orb.visible = false
	player.camera.add_child(orb)

# --- Dragon's Breath ---
func _start_flames() -> void:
	spec_state = "flaming"
	spec_t = FLAME_TIME
	tick_t = 0.0
	for f in flames:
		f.emitting = true

func _end_flames() -> void:
	spec_state = "idle"
	spec_cd = FLAME_COOLDOWN * _spec_cd_mult()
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
		var base: float = float(player.punch_damage) * special_mult()
		k.take_damage(base * FLAME_DAMAGE, true, "fire")
		player.crew.record_hit("special", base * FLAME_DAMAGE)
		k.apply_burn(base * BURN_DPS, BURN_TIME)

func _build_flames() -> void:
	for x in [-3.6, 3.6]:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.amount = 36
		p.lifetime = 0.55
		p.direction = Vector3(0, 0, -1)
		p.spread = 14.0
		p.initial_velocity_min = 22.0
		p.initial_velocity_max = 30.0
		p.gravity = Vector3(0, 2, 0)
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.4
		p.color_ramp = _flame_gradient()
		p.mesh = _flame_mesh(0.5)
		p.position = Vector3(x, 2.0, -4.0)
		player.camera.add_child(p)
		flames.append(p)
	_add_box(Vector3(-3.6, 1.6, -4.0), Vector3(0.9, 0.9, 2.5), Color(0.35, 0.25, 0.2))
	_add_box(Vector3(3.6, 1.6, -4.0), Vector3(0.9, 0.9, 2.5), Color(0.35, 0.25, 0.2))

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
	var deg := lerpf(CANNON_MIN_SPREAD, CANNON_MAX_SPREAD, bloom) + float(player.miss_chance()) * 20.0 \
		+ CombatWeather.aim_error_deg()
	var dir := _spread(aim, deg)
	var origin: Vector3 = player.camera.to_global(Vector3(3.6, 2.2, -6.5))
	var dmg: float = float(player.punch_damage) * CANNON_DAMAGE * special_mult()
	_spawn_projectile(origin, dir * CANNON_SPEED, Color(1.0, 0.6, 0.2), 1.1, dmg, CANNON_STUN, 1.2, "cannon")
	spec_cd = CANNON_COOLDOWN * _spec_cd_mult()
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

func _add_box(pos: Vector3, size: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	mi.position = pos
	player.camera.add_child(mi)

func _style_weapon(side: String, id: String) -> void:
	if id == "fist":
		return
	var fist: MeshInstance3D = player.fists[side]
	var bm := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	if id == "plasma":
		bm.size = Vector3(1.1, 1.1, 4.5)
		mat.albedo_color = Color(0.2, 0.35, 0.4)
		mat.emission_enabled = true
		mat.emission = Color(0.2, 0.9, 1.0)
		mat.emission_energy_multiplier = 1.5
	else:
		bm.size = Vector3(0.5, 0.5, 8.0)
		mat.albedo_color = Color(0.8, 0.85, 0.9)
		mat.metallic = 0.8
		mat.roughness = 0.3
	fist.mesh = bm
	fist.material_override = mat

func _spawn_projectile(origin: Vector3, vel: Vector3, color: Color, radius: float,
		damage: float, stun := 0.0, extra := 1.5, kind := "plasma", side := "special") -> void:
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
		"stun": stun, "extra": extra, "kind": kind, "side": side})

func _update_projectiles(delta: float) -> void:
	var k := _kaiju()
	for p in projectiles.duplicate():
		var node: Node3D = p["node"]
		p["life"] -= delta
		p["vel"] += CombatWeather.drift(delta)       # crosswind pushes shots off line
		node.global_position += p["vel"] * delta
		var hit := false
		if k != null and _kaiju_hit(node.global_position, k, p["extra"]):
			hit = true
			k.take_damage(p["damage"], false, p["kind"], node.global_position)
			player.crew.record_hit(p["side"], p["damage"])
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
				beam_stunned = false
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
