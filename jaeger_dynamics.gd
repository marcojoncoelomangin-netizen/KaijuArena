class_name JaegerDynamics
extends Node

## Weight, momentum, impacts and balance for the player Jaeger.
## jaeger_1.gd asks this node for its horizontal velocity each frame and routes kaiju impacts here.

signal balance_changed(state: int)
signal impact(result: String, kind: String)       # "shove", "stagger", "knockdown"

enum Bal { STABLE, UNSTEADY, OFF_BALANCE, DOWN }
const BAL_NAMES := ["STABLE", "UNSTEADY", "OFF-BALANCE", "DOWN"]

# ---------- Momentum ----------
const ACCEL := 15.0               # m/s² for a baseline-weight Jaeger
const DECEL := 13.0
const BRAKE := 20.0               # pushing against your own momentum
const KNOCK_DRAG := 9.0           # how quickly an imposed shove bleeds off
const TURN_RATE_LIGHT := 9.5      # rad/s yaw cap for the lightest frames
const TURN_RATE_HEAVY := 5.0

# ---------- Balance ----------
const UNSTEADY_AT := 60.0
const OFF_AT := 28.0
const REGEN := 14.0               # stability per second when standing steady
const DOWN_TIME := 1.8
const GETUP_MASH := 0.22          # seconds shaved off per SPACE press while down
const ROLL_COST := 25.0

# ---------- Bracing ----------
const BRACE_FRONT := 2.3          # knockback resistance multiplier when braced, hit from the front
const BRACE_SIDE := 1.35
const BRACE_SPEED := 0.35
const BRACE_DRAIN := 5.0          # stamina per second
const BRACE_DIP := 0.9            # head drop while braced

var p: CharacterBody3D
var mass := 1.0
var hvel := Vector3.ZERO          # driven velocity (momentum)
var knock := Vector3.ZERO         # imposed velocity from impacts
var stagger := 0.0                # no control while > 0
var down := 0.0                   # knocked down while > 0
var stability := 100.0
var bal: int = Bal.STABLE
var bracing := false
var brace_k := 0.0                # 0..1 eased stance
var yaw_buffer := 0.0
var yaw_rate := 0.0
var recoil := Vector3.ZERO        # camera recoil rotation (pitch, yaw, roll)
var recoil_vel := Vector3.ZERO
var lean := 0.0
var pitch_lag := 0.0
var head_base_y := 0.0
var down_k := 0.0
var down_roll := 0.0
var held := false                 # set by grapples: no locomotion
var chatter_cd := 0.0
var last_hit_from := Vector3.ZERO
var gust_cd := 8.0

func setup(player: CharacterBody3D, jg) -> void:
	p = player
	mass = jg.weight() if jg != null else 1.0
	head_base_y = p.head.position.y

func max_speed() -> float:
	return p.speed * p.speed_mult

func can_control() -> bool:
	return stagger <= 0.0 and down <= 0.0 and not held

## Forward momentum as a fraction of top speed (-1..1); used to scale strikes.
func momentum() -> float:
	var fwd := -p.global_transform.basis.z
	return clampf(hvel.dot(fwd) / maxf(max_speed(), 0.1), -1.0, 1.0)

func turn_cap() -> float:
	var t := clampf((mass - 0.7) / 0.8, 0.0, 1.0)
	var r := lerpf(TURN_RATE_LIGHT, TURN_RATE_HEAVY, t) * lerpf(0.6, 1.0, p.legs_factor())
	if bracing:
		r *= 0.55
	if bal == Bal.OFF_BALANCE:
		r *= 0.7
	if held or down > 0.0:
		r *= 0.25
	return r

func add_yaw(amount: float) -> void:
	yaw_buffer += amount

# ---------- Per-frame ----------
func tick(delta: float, want_brace: bool) -> void:
	chatter_cd -= delta
	stagger = maxf(stagger - delta, 0.0)
	_tick_yaw(delta)

	bracing = want_brace and can_control() and p.stamina > 1.0
	brace_k = move_toward(brace_k, 1.0 if bracing else 0.0, delta * 5.0)
	if bracing:
		p._spend(BRACE_DRAIN * delta)

	if down > 0.0:
		down -= delta
		if Input.is_action_just_pressed("dash"):
			var side := Input.get_axis("move_left", "move_right")
			if side != 0.0 and p.stamina >= ROLL_COST and not held:
				_roll(side)
			else:
				down -= GETUP_MASH
		if down <= 0.0:
			_get_up()
	down_k = move_toward(down_k, 1.0 if down > 0.0 else 0.0, delta * (4.0 if down > 0.0 else 2.2))

	_tick_balance(delta)
	knock = knock.move_toward(Vector3.ZERO, KNOCK_DRAG * delta * (1.0 + brace_k))
	_tick_camera(delta)

func _tick_yaw(delta: float) -> void:
	var cap := turn_cap() * delta
	var step := clampf(yaw_buffer, -cap, cap)
	yaw_buffer -= step
	yaw_buffer = clampf(yaw_buffer, -1.2, 1.2)      # never queue more than a flick
	p.rotate_y(step)
	yaw_rate = step / maxf(delta, 0.0001)
	# Whipping round at speed throws your weight about
	var spd := Vector2(hvel.x, hvel.z).length()
	if absf(yaw_rate) > 3.0 and spd > max_speed() * 0.5:
		lose_balance((absf(yaw_rate) - 3.0) * spd / max_speed() * 9.0 * mass * delta, "turn")

## Steer the momentum toward the desired velocity. Heavier frames take longer to get going and stop.
func drive(desired: Vector3, delta: float) -> Vector3:
	if not can_control():
		desired = Vector3.ZERO
	desired *= lerpf(1.0, BRACE_SPEED, brace_k)
	var torso: float = lerpf(0.65, 1.0, p.part("torso"))
	var legs: float = lerpf(0.55, 1.0, p.legs_factor())
	var k := torso * legs / mass
	var rate: float
	if desired.length() < 0.1:
		rate = DECEL * k * (1.6 if bracing else 1.0)
	elif hvel.dot(desired) < 0.0:
		rate = BRAKE * k
	else:
		rate = ACCEL * k
	if down > 0.0:
		rate = DECEL * 2.0
	elif hvel.length() > desired.length() * 1.1 + 0.5:
		rate = maxf(rate, DECEL * 2.5 * k)          # overspeed (after a dash) bleeds off quickly
	hvel = hvel.move_toward(desired, rate * delta)

	# Uneven legs make the frame pull to one side when walking
	var imbalance: float = p.part("leg_r") - p.part("leg_l")
	if absf(imbalance) > 0.15 and desired.length() > 0.1:
		var right := p.global_transform.basis.x
		hvel += right * imbalance * 1.6 * delta * hvel.length()
	return hvel + knock

func set_dash(v: Vector3) -> void:
	hvel = v

## Running into rocks, wrecks or the kaiju itself: momentum is lost and footing with it.
func on_collide(speed: float, normal: Vector3) -> void:
	var nh := Vector3(normal.x, 0.0, normal.z)
	if nh.length() < 0.2:
		return
	nh = nh.normalized()
	var into := -hvel.dot(nh)
	if into < max_speed() * 0.45:
		return
	hvel += nh * into
	knock = knock.slide(nh)
	var k := into / maxf(max_speed(), 0.1)
	lose_balance(k * 14.0)
	kick(-0.05 * k, 0.0)
	if speed > max_speed() * 1.5:
		ImpactFx.sound("crunch", p.global_position, 0.6)

# ---------- Balance ----------
func lose_balance(amount: float, _cause := "") -> void:
	if amount <= 0.0 or down > 0.0:
		return
	stability = maxf(stability - amount, 0.0)
	if stability <= 0.0:
		knockdown(Vector3.ZERO)

func gain_balance(amount: float) -> void:
	stability = minf(stability + amount, 100.0)

## Balance hit that can never knock the Jaeger down or stagger it (weather)
func sway(amount: float) -> void:
	if amount <= 0.0 or down > 0.0:
		return
	stability = maxf(stability - amount, minf(stability, 5.0))

# ---------- Weather ----------
func _tick_weather(delta: float) -> void:
	if held or Game.intro:
		return
	var k := 0.35 if bracing else 1.0
	sway(CombatWeather.ambient_balance_loss(p.global_position) * k * delta / sqrt(maxf(mass, 0.3)))
	# Strong gusts now and then: a visible shove the pilot can brace against
	var wind := Weather.wind_vector()
	var w := wind.length()
	gust_cd -= delta
	if w >= CombatWeather.GUST_MIN_WIND and gust_cd <= 0.0:
		gust_cd = randf_range(6.0, 12.0)
		var push := w / 60.0 * k / maxf(mass, 0.3)
		knock += wind.normalized() * clampf(push * 7.0, 0.5, 4.0)
		sway(push * 32.0)
		kick(0.0, -(p.global_transform.basis.inverse() * wind.normalized()).x * 0.05)
		if push > 0.2 and chatter_cd <= 0.0:
			chatter_cd = 6.0
			p.crew.chatter.emit("WEATHER", "Gust! Brace (SHIFT) to hold your footing.", Color(0.7, 0.85, 1.0))

func on_lightning(pos: Vector3, radius: float) -> void:
	var d := Vector2(p.global_position.x - pos.x, p.global_position.z - pos.z).length()
	if d > radius * 3.0:
		return
	var f := 1.0 - d / (radius * 3.0)
	sway(CombatWeather.LIGHTNING_BALANCE * f * (0.5 if bracing else 1.0))
	kick(-0.08 * f, randf_range(-0.06, 0.06) * f)

func _tick_balance(delta: float) -> void:
	if down <= 0.0:
		var spd := Vector2(hvel.x, hvel.z).length() / maxf(max_speed(), 0.1)
		var legs: float = p.legs_factor()
		var rate := REGEN * lerpf(0.35, 1.0, legs)
		rate *= lerpf(1.4, 0.55, clampf(spd, 0.0, 1.0))       # slowing down steadies you
		if bracing:
			rate *= 2.6
		if held:
			rate *= 0.2
		if stagger > 0.0:
			rate = 0.0
		rate *= lerpf(1.0, CombatWeather.footing(p.global_position), 0.5)
		stability = minf(stability + rate * delta, 100.0 * lerpf(0.75, 1.0, legs))
		_tick_weather(delta)
	var nb: int = Bal.DOWN if down > 0.0 else (Bal.STABLE if stability >= UNSTEADY_AT \
		else (Bal.UNSTEADY if stability >= OFF_AT else Bal.OFF_BALANCE))
	if nb != bal:
		var worse := nb > bal
		bal = nb
		balance_changed.emit(bal)
		if worse and nb == Bal.OFF_BALANCE and chatter_cd <= 0.0:
			chatter_cd = 4.0
			p.crew.chatter.emit("BALANCE", "Off balance! Brace (SHIFT) or ease off.", Color(1.0, 0.75, 0.3))

# ---------- Impacts ----------
## force: attacker push in "baseline Jaeger" units; from: attacker position.
## Returns the reaction so the caller can scale damage or chain follow-ups.
func take_impact(force: float, from: Vector3, kind: String, can_knockdown := true) -> String:
	if force <= 0.0:
		return ""
	var dir := p.global_position - from
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else p.global_transform.basis.z
	last_hit_from = from
	var fwd := -p.global_transform.basis.z
	var facing := fwd.dot(-dir)                 # 1 = hit square on the front
	var brace_mult := 1.0
	if brace_k > 0.0:
		var m := BRACE_SIDE if facing > -0.2 else 1.0
		if facing > 0.5:
			m = BRACE_FRONT
		brace_mult = lerpf(1.0, m, brace_k)
	var exposure := 1.0 if facing > 0.5 else (1.35 if facing > -0.5 else 1.75)
	var legs: float = lerpf(0.6, 1.0, p.legs_factor())
	var steadiness := lerpf(0.55, 1.0, stability / 100.0)
	var resist := mass * brace_mult * legs * steadiness * lerpf(0.75, 1.0, p.part("torso")) \
		* lerpf(1.0, CombatWeather.footing(p.global_position), 0.7)
	var r := force * exposure / maxf(resist, 0.05)

	# Shove scales with the ratio; imposed velocity interrupts your own movement
	knock += dir * clampf(r * 7.0, 1.5, 22.0)
	hvel *= clampf(1.0 - r * 0.6, 0.0, 1.0)
	_kick_camera(dir, r)
	lose_balance(r * 32.0)
	var result := "shove"
	if down > 0.0:
		result = "knockdown"
	elif can_knockdown and (r > 1.15 or stability <= 0.0):
		knockdown(dir * clampf(r * 4.0, 2.0, 10.0))
		result = "knockdown"
	elif r > 0.55:
		stagger = maxf(stagger, clampf(r * 0.5, 0.25, 0.7))
		result = "stagger"
	impact.emit(result, kind)
	return result

func knockdown(slide: Vector3) -> void:
	if down > 0.0:
		return
	down = DOWN_TIME * lerpf(1.3, 1.0, p.legs_factor())
	down_roll = [-1.0, 1.0].pick_random()
	knock += slide
	stability = 0.0
	brace_k = 0.0
	p._set_block(false)
	p.crew.chatter.emit("BALANCE", "WE'RE DOWN! Mash SPACE to rise, A/D + SPACE to roll.", Color(1.0, 0.4, 0.25))
	Fx.splash(p.global_position, 1.0)
	ImpactFx.water_burst(p.global_position, 1.4)
	ImpactFx.sound("thud", p.global_position, 1.0)

func _get_up() -> void:
	down = 0.0
	stability = 45.0
	stagger = 0.25

func _roll(side: float) -> void:
	p._spend(ROLL_COST)
	down = minf(down, 0.15)
	knock += p.global_transform.basis.x * side * 16.0
	Fx.splash(p.global_position, 0.8)

# ---------- Camera ----------
func _kick_camera(dir: Vector3, r: float) -> void:
	var local := p.global_transform.basis.inverse() * dir
	var s := clampf(r, 0.2, 1.6)
	# Pushed from the front: head snaps back (pitch up); from the side: roll away
	recoil_vel += Vector3(-local.z * 2.2, 0.0, -local.x * 2.0) * s

func kick(pitch: float, roll := 0.0) -> void:
	recoil_vel += Vector3(pitch, 0.0, roll)

func _tick_camera(delta: float) -> void:
	# Damped spring back to rest
	recoil_vel += (-recoil * 60.0 - recoil_vel * 11.0) * delta
	recoil += recoil_vel * delta
	lean = lerpf(lean, clampf(-yaw_rate * 0.012, -0.05, 0.05), delta * 6.0)
	var fwd_acc := momentum()
	pitch_lag = lerpf(pitch_lag, fwd_acc * -0.015, delta * 3.0)
	p.head.position.y = head_base_y - BRACE_DIP * brace_k - head_base_y * 0.6 * down_k

func camera_rotation() -> Vector3:
	return recoil + Vector3(pitch_lag - 0.35 * down_k, 0.0, lean + down_roll * 0.45 * down_k)
