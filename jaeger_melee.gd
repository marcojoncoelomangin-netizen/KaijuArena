class_name JaegerMelee
extends Node

## Close-quarters moves for the player Jaeger: heavy overhead punch, timed parry with a counter window,
## running shoulder charge, and a contextual grab (push / clinch / throw / pin).
## Lives as a child of jaeger_1.gd and leans on its JaegerDynamics for momentum and balance.

# Heavy overhead
const HEAVY_WINDUP := 0.55
const HEAVY_COST := 22.0
const HEAVY_MULT := 2.6
const HEAVY_REACH := 13.0
const HEAVY_MISS_RECOVER := 0.75

# Parry: seconds between tapping block and the hit landing. Smaller = harder.
const PARRY_WINDOWS := {"slam": 0.28, "bite": 0.3, "shove": 0.3, "grab": 0.26, "pin": 0.22,
	"charge": 0.2, "sweep": 0.14}
const PARRY_LOCKOUT := 0.6        # tapping block again this soon doesn't re-arm the parry
const COUNTER_TIME := 1.4
const COUNTER_MULT := 1.8

# Shoulder charge
const CHARGE_COST := 30.0
const CHARGE_MIN_MOMENTUM := 0.55
const CHARGE_TIME := 0.6
const CHARGE_SPEED := 1.8         # x top speed
const CHARGE_MISS_RECOVER := 0.6

# Grab
const GRAB_REACH := 12.0
const PUSH_COST := 15.0
const HOLD_MAX := 2.6
const HOLD_DRAIN := 8.0
const THROW_COST := 30.0

var p: CharacterBody3D
var strength := 1.0
var now := 0.0
var heavy_t := -1.0               # >= 0 while winding up the overhead
var recover := 0.0                # whiff recovery: no attacks
var block_tap := -10.0
var counter := 0.0
var charging := 0.0
var charge_speed := 0.0
var charge_hit := false
var hold := 0.0
var hold_max := 1.0
var hold_kind := ""               # "clinch" or "pin"
var held_k: Node3D = null

func setup(player: CharacterBody3D, jg) -> void:
	p = player
	strength = (jg.strength / 100.0) if jg != null else 1.0

func busy() -> bool:
	return heavy_t >= 0.0 or recover > 0.0 or charging > 0.0 or hold > 0.0

func move_mult() -> float:
	if hold > 0.0:
		return 0.35 if hold_kind == "clinch" else 0.0
	if heavy_t >= 0.0:
		return 0.5
	if recover > 0.0:
		return 0.4
	return 1.0

func charging_now() -> bool:
	return charging > 0.0

## Multiplier for a regular punch landing now (counter window, holding the kaiju)
func punch_mult() -> float:
	var m := 1.0
	if hold > 0.0:
		m *= 1.5 if hold_kind == "pin" else 1.3
	if counter > 0.0:
		m *= COUNTER_MULT
		counter = 0.0
		ImpactFx.sound("clang", p.global_position, 0.8)
	return m

func _kaiju() -> Node3D:
	var k := p.get_tree().get_first_node_in_group("kaiju")
	return k if k != null and not k.dead and not k.escaping else null

func _radius(k: Node3D) -> float:
	return 3.0 * k.mesh.scale.y

func _in_reach(k: Node3D, reach: float, cone := 0.45) -> bool:
	if k == null:
		return false
	var to := k.global_position - p.global_position
	to.y = 0.0
	if to.length() - _radius(k) > reach:
		return false
	return (-p.global_transform.basis.z).dot(to.normalized()) > cone

## Size/strength ratio: >1 means the Jaeger can manhandle this kaiju
func ratio(k: Node3D) -> float:
	var arms: float = (p.part("arm_l") + p.part("arm_r")) * 0.5
	return p.dyn.mass * strength * lerpf(0.5, 1.0, arms) * lerpf(0.8, 1.0, p.part("torso")) / maxf(k.mass, 0.2)

func _arms_ok() -> bool:
	return p.part("arm_l") > 0.0 or p.part("arm_r") > 0.0

# ---------- Per frame ----------
func tick(delta: float) -> void:
	now += delta
	recover = maxf(recover - delta, 0.0)
	counter = maxf(counter - delta, 0.0)
	if Input.is_action_just_pressed("block") and now - block_tap > PARRY_LOCKOUT:
		block_tap = now

	var can: bool = p.dyn.can_control() and p.stun_timer <= 0.0 and not p.gear.rooted()
	if heavy_t >= 0.0:
		if not can:
			_cancel_heavy()
		else:
			heavy_t += delta
			if heavy_t >= HEAVY_WINDUP:
				heavy_t = -1.0
				_land_heavy()
	if charging > 0.0:
		_tick_charge(delta)
	if hold > 0.0:
		_tick_hold(delta, can)
		return
	if not can or busy() or p.blocking:
		return
	if Input.is_action_just_pressed("heavy"):
		_start_heavy()
	elif Input.is_action_just_pressed("shoulder"):
		_start_charge()
	elif Input.is_action_just_pressed("grab"):
		_grab()

# ---------- Heavy overhead ----------
func _start_heavy() -> void:
	if not _arms_ok():
		return
	if p.dyn.bal >= JaegerDynamics.Bal.OFF_BALANCE:
		p.crew.chatter.emit("BALANCE", "Can't wind up a heavy off balance!", Color(1.0, 0.7, 0.3))
		return
	if p.stamina < HEAVY_COST:
		return
	p._spend(HEAVY_COST)
	heavy_t = 0.0
	p.punch_lock = HEAVY_WINDUP + 0.3
	ImpactFx.sound("whoosh", p.global_position, 0.7)
	for side in ["left", "right"]:
		var inward := 1.0 if side == "left" else -1.0
		var tw := p.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(p.fists[side], "position", p.fist_rest[side] + Vector3(inward * 0.8, 3.2, 1.2), HEAVY_WINDUP)
	p.dyn.kick(0.06)           # rear back

func _cancel_heavy() -> void:
	heavy_t = -1.0
	_fists_home(0.2)

func _fists_home(t: float) -> void:
	for side in ["left", "right"]:
		p.create_tween().tween_property(p.fists[side], "position", p.fist_rest[side], t)

func _land_heavy() -> void:
	for side in ["left", "right"]:
		var inward := 1.0 if side == "left" else -1.0
		var tw := p.create_tween()
		tw.tween_property(p.fists[side], "position", p.fist_rest[side] + Vector3(inward * 1.2, -1.2, -7.0), 0.08) \
			.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		tw.tween_property(p.fists[side], "position", p.fist_rest[side], 0.4).set_trans(Tween.TRANS_QUAD)
	var k := _kaiju()
	var mom := maxf(p.dyn.momentum(), 0.0)
	p.dyn.kick(-0.16)          # follow-through drags the view down
	if not _in_reach(k, HEAVY_REACH) or randf() < p.miss_chance():
		recover = HEAVY_MISS_RECOVER
		p.dyn.lose_balance(25.0 + 15.0 * mom)
		p.dyn.hvel += -p.global_transform.basis.z * 3.0 + Weather.wind_vector() * 0.15   # the swing carries you
		ImpactFx.water_burst(p.global_position - p.global_transform.basis.z * 9.0, 0.8)
		p.crew.chatter.emit("COMBAT", "Heavy swing missed: recovering", Color(1.0, 0.7, 0.3))
		return
	var arms: float = (p.arm_damage_mult("left") + p.arm_damage_mult("right")) * 0.5
	var dmg: float = p.punch_damage * HEAVY_MULT * arms * (1.0 + 0.35 * mom) * punch_mult()
	var hit_pos: Vector3 = k.global_position + Vector3(0, 5.0 * k.mesh.scale.y, 0)
	k.take_damage(dmg, false, "punch")
	var r := ratio(k) * (1.0 + 0.5 * mom)
	if k.is_vulnerable() and r > 0.8 or r > 1.4:
		k.knockdown(1.6)
	else:
		k.apply_stun(0.45)
		k.shove(-p.global_transform.basis.z * 6.0 * p.dyn.mass)
	p.crew.record_hit("left", dmg * 0.5)
	p.crew.record_hit("right", dmg * 0.5)
	p.crew.on_punch_landed()
	ImpactFx.fluid(hit_pos, 1.6)
	ImpactFx.wound(k, hit_pos)
	ImpactFx.sound("thud", k.global_position, 1.4)
	Fx.hit_stop(0.1)
	p.add_trauma(0.3)

# ---------- Parry ----------
## Called by the Jaeger as a kaiju hit arrives. Returns true when the hit was parried.
func try_parry(kind: String, from: Vector3) -> bool:
	var window: float = PARRY_WINDOWS.get(kind, 0.0)
	if window <= 0.0 or not _arms_ok() or not p.dyn.can_control() or hold > 0.0:
		return false
	window *= lerpf(0.7, 1.0, p.part("head"))        # damaged sensors make timing harder
	if now - block_tap > window:
		return false
	block_tap = -10.0
	counter = COUNTER_TIME
	recover = 0.0
	p.dyn.gain_balance(30.0)
	p.dyn.kick(-0.05, randf_range(-0.05, 0.05))
	var k := _kaiju()
	if k != null:
		k.on_parried(clampf(ratio(k), 0.5, 1.5))
	var at: Vector3 = p.camera.global_position - p.camera.global_transform.basis.z * 5.0
	ImpactFx.sparks(at, 2.0, p.camera.global_transform.basis.z)
	ImpactFx.sound("clang", from, 1.3)
	Fx.hit_stop(0.08)
	p.crew.chatter.emit("COMBAT", "PARRIED! Counter now!", Color(0.5, 0.9, 1.0))
	return true

# ---------- Shoulder charge ----------
func _start_charge() -> void:
	if p.dyn.momentum() < CHARGE_MIN_MOMENTUM:
		p.crew.chatter.emit("COMBAT", "Need a running start to shoulder-charge", Color(0.8, 0.8, 0.8))
		return
	if p.legs_factor() < 0.3:
		p.crew.chatter.emit("DAMAGE", "Legs too damaged to charge", Color(1.0, 0.6, 0.3))
		return
	if p.stamina < CHARGE_COST or p.dyn.bal >= JaegerDynamics.Bal.OFF_BALANCE:
		return
	p._spend(CHARGE_COST)
	charging = CHARGE_TIME
	charge_hit = false
	charge_speed = p.dyn.max_speed() * CHARGE_SPEED * lerpf(0.6, 1.0, p.legs_factor())
	ImpactFx.sound("whoosh", p.global_position, 1.0)
	p.create_tween().tween_property(p.camera, "fov", p.base_fov + 8.0, 0.15)

func _tick_charge(delta: float) -> void:
	charging -= delta
	var fwd := -p.global_transform.basis.z
	if not p.dyn.can_control():
		_end_charge()
		return
	p.dyn.hvel = fwd * charge_speed + Weather.wind_vector() * 0.12      # crosswind nudges the charge
	var k := _kaiju()
	if not charge_hit and _in_reach(k, 4.0, 0.3):
		charge_hit = true
		_charge_impact(k)
		_end_charge()
		return
	if charging <= 0.0:
		_end_charge()
		if not charge_hit:
			recover = CHARGE_MISS_RECOVER
			p.dyn.lose_balance(30.0)
			p.crew.chatter.emit("COMBAT", "Charge missed: steadying", Color(1.0, 0.7, 0.3))

func _end_charge() -> void:
	charging = 0.0
	p.create_tween().tween_property(p.camera, "fov", p.base_fov, 0.3)

func _charge_impact(k: Node3D) -> void:
	var fwd := -p.global_transform.basis.z
	var s := charge_speed / maxf(p.dyn.max_speed(), 0.1)
	var force: float = p.dyn.mass * strength * s
	var r: float = force / maxf(k.mass, 0.2)
	var dmg: float = p.punch_damage * 1.4 * s * lerpf(0.6, 1.0, p.part("torso")) * punch_mult()
	k.take_damage(dmg, false, "punch")
	k.shove(fwd * 9.0 * force)
	if r >= 1.4:
		k.knockdown(1.5)
		p.crew.chatter.emit("COMBAT", "Kaiju bowled over!", Color(0.6, 1.0, 0.6))
	elif r >= 0.7:
		k.apply_stun(0.6)
	p.dyn.hvel *= 0.15
	# Hitting something heavier bounces you back
	if r < 1.0:
		p.dyn.take_impact(k.mass * 0.35 * (1.0 - r), k.global_position, "recoil", false)
	p.dyn.kick(0.12)
	ImpactFx.fluid(k.global_position + Vector3(0, 4.0 * k.mesh.scale.y, 0), 1.2)
	ImpactFx.water_burst(k.global_position, 1.2)
	ImpactFx.sound("thud", k.global_position, 1.5)
	Fx.hit_stop(0.09)
	p.add_trauma(0.4)

# ---------- Grab / push / throw / pin ----------
func _grab() -> void:
	var env = p.get("arena_env")
	if env != null and env.try_pick_up(p):
		return
	var k := _kaiju()
	if not _in_reach(k, GRAB_REACH, 0.3) or not _arms_ok():
		p.crew.chatter.emit("COMBAT", "Nothing in reach to grab", Color(0.8, 0.8, 0.8))
		return
	var r := ratio(k)
	if k.is_down() and r >= 0.4:
		_start_hold(k, "pin", HOLD_MAX * clampf(r, 0.6, 1.3))
		k.knockdown(hold + 0.3)
		p.crew.chatter.emit("COMBAT", "PINNED! Q/E to pound, G to slam and release", Color(0.6, 1.0, 0.6))
	elif k.is_vulnerable() and r >= 0.55:
		_start_hold(k, "clinch", HOLD_MAX * clampf(r, 0.4, 1.2))
		p.crew.chatter.emit("COMBAT", "CLINCHED! G throw, W drive, SPACE shove off", Color(0.6, 1.0, 0.6))
	else:
		_push(k, r)

func _push(k: Node3D, r: float) -> void:
	if p.stamina < PUSH_COST:
		return
	p._spend(PUSH_COST)
	var fwd := -p.global_transform.basis.z
	k.shove(fwd * 8.0 * p.dyn.mass * strength)
	p.dyn.kick(0.08)
	ImpactFx.sound("thud", k.global_position, 0.7)
	if r >= 0.8 and k.is_winding_up():
		k.apply_stun(0.5)
		p.crew.chatter.emit("COMBAT", "Shoved it off its attack!", Color(0.6, 1.0, 0.6))
	elif r < 0.5:
		p.dyn.take_impact(k.mass * 0.25, k.global_position, "recoil", false)
		p.crew.chatter.emit("COMBAT", "Too heavy to shift!", Color(1.0, 0.7, 0.3))

func _start_hold(k: Node3D, kind: String, t: float) -> void:
	held_k = k
	hold_kind = kind
	hold = t
	hold_max = t
	k.set_held(true)
	ImpactFx.sound("clang", k.global_position, 0.9)

func _tick_hold(delta: float, can: bool) -> void:
	var k := held_k
	if k == null or not is_instance_valid(k) or k.dead or k.escaping or not can:
		_release(false)
		return
	hold -= delta
	p._spend(HOLD_DRAIN * delta)
	# Drag the kaiju along with you while clinched
	if hold_kind == "clinch":
		var mv := Vector3(p.velocity.x, 0.0, p.velocity.z) * delta
		k.global_position += mv
		if Input.is_action_pressed("move_forward"):
			k.shove(-p.global_transform.basis.z * 6.0 * delta * p.dyn.mass)
	if Input.is_action_just_pressed("grab"):
		if hold_kind == "clinch":
			_throw(k)
		else:
			_slam_release(k)
		return
	if Input.is_action_just_pressed("dash"):
		_release(false)
		k.shove(-p.global_transform.basis.z * 10.0 * p.dyn.mass)
		return
	if hold <= 0.0 or p.stamina <= 0.0:
		_release(true)

func _release(broke_free: bool) -> void:
	if held_k != null and is_instance_valid(held_k):
		held_k.set_held(false)
		if broke_free and hold_kind == "clinch":
			p.dyn.take_impact(held_k.mass * 0.4, held_k.global_position, "shove", false)
			p.crew.chatter.emit("COMBAT", "It broke free!", Color(1.0, 0.7, 0.3))
	held_k = null
	hold = 0.0
	hold_kind = ""

func _throw(k: Node3D) -> void:
	var r := ratio(k)
	if r < 0.9 or p.stamina < THROW_COST:
		# Too big to lift: drive a knee in and let go
		var d: float = p.punch_damage * 1.3 * punch_mult()
		k.take_damage(d, false, "punch")
		k.apply_stun(0.4)
		ImpactFx.sound("thud", k.global_position, 0.9)
		_release(false)
		return
	p._spend(THROW_COST)
	var side: Vector3 = p.global_transform.basis.x * ([-1.0, 1.0].pick_random())
	var dmg: float = p.punch_damage * 2.0 * punch_mult()
	_release(false)
	k.take_damage(dmg, false, "punch")
	k.shove((side - p.global_transform.basis.z) * 12.0 * p.dyn.mass * strength)
	k.knockdown(2.0)
	p.dyn.lose_balance(15.0)
	p.dyn.kick(0.0, 0.15)
	p.crew.chatter.emit("COMBAT", "THROWN!", Color(0.6, 1.0, 0.6))
	Fx.hit_stop(0.1)

func _slam_release(k: Node3D) -> void:
	var dmg: float = p.punch_damage * 1.6 * punch_mult()
	k.take_damage(dmg, false, "punch")
	k.knockdown(1.0)
	ImpactFx.water_burst(k.global_position, 1.3)
	ImpactFx.fluid(k.global_position + Vector3(0, 2.0, 0), 1.4)
	ImpactFx.sound("thud", k.global_position, 1.4)
	_release(false)
	Fx.hit_stop(0.08)

# ---------- HUD ----------
## [prompt text, meter 0..1 or -1 for none]
func hud_prompt() -> Array:
	if hold > 0.0:
		var t := "CLINCH: G throw  |  W drive  |  SPACE shove off" if hold_kind == "clinch" \
			else "PINNED: Q/E pound  |  G slam and release"
		return [t, hold / maxf(hold_max, 0.01)]
	if counter > 0.0:
		return ["COUNTER WINDOW: strike now!", counter / COUNTER_TIME]
	if heavy_t >= 0.0:
		return ["HEAVY OVERHEAD", heavy_t / HEAVY_WINDUP]
	if charging > 0.0:
		return ["SHOULDER CHARGE", charging / CHARGE_TIME]
	if recover > 0.0:
		return ["RECOVERING", -1.0]
	var k := _kaiju()
	if k != null and k.is_winding_up():
		var kind: String = k.incoming_kind()
		if PARRY_WINDOWS.has(kind):
			return ["INCOMING %s: tap RMB to parry" % kind.to_upper(), -1.0]
		return ["INCOMING %s" % kind.to_upper(), -1.0]
	if k != null and k.is_down() and _in_reach(k, GRAB_REACH, 0.3):
		return ["KAIJU DOWN: G to pin", -1.0]
	return ["", -1.0]
