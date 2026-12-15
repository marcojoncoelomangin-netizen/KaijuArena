class_name KaijuAnimator
extends Node

## Procedural animation for a KaijuModel rig. Attach once after KaijuModel.build():
##     anim = KaijuAnimator.attach(kaiju, mesh, tail)
## Every frame it layers walk, breathing, head tracking, jaw and tail motion from the
## kaiju's real velocity, yaw and state. Combat code adds one-shot actions on top:
##
##   play_windup(kind, time)   telegraph an attack; holds the pose for `time` seconds
##   play_strike(kind, hold)   snap into the blow; `hold` keeps the pose (e.g. a charge run)
##   play_brace()              guard crouch
##   play_hit_react(dir, f)    flinch away from `dir` (world space, attacker -> kaiju); f ~0..1.5
##   play_roar(time)           rear up, jaw wide, arms spread, tremble
##   play_stagger(time)        slump and wobble, arms limp
##   play_fall()               collapse; stays down (death)
##   relax(time) / play_idle() ease back to neutral
##   play_get_up(time)         recover after a non-fatal play_fall() (knockdown)
##
## kinds: "slam", "sweep", "charge", "spit", "bite", "grab", "pin", "drag", "shove", "maul"; anything else gets a
## generic lunge. Only pivots move here; the kaiju_1 mesh/tail tweens stay on top as-is.

# Per body plan feel. turn = visual turn rate in deg/s (fast types also get a burst rate).
const STYLE := {
	"brute": {"stride": 1.0, "turn": 80.0, "burst": 0.0, "swing": 24.0, "knee": 34.0, "arms": 20.0,
		"sway": 4.5, "bob": 0.45, "dip": 0.9, "lean": 6.0, "twist": 7.0, "wave": 3.0, "crouch": 0.0,
		"tail_sag": 4.0, "breath": 0.22, "track": 1.6},
	"armoured": {"stride": 0.85, "turn": 65.0, "burst": 0.0, "swing": 18.0, "knee": 26.0, "arms": 12.0,
		"sway": 3.0, "bob": 0.35, "dip": 1.1, "lean": 3.0, "twist": 4.0, "wave": 2.0, "crouch": 0.0,
		"tail_sag": 5.0, "breath": 0.2, "track": 1.3},
	"aquatic": {"stride": 1.1, "turn": 90.0, "burst": 0.0, "swing": 14.0, "knee": 22.0, "arms": 8.0,
		"sway": 1.5, "bob": 0.2, "dip": 0.45, "lean": 4.0, "twist": 10.0, "wave": 11.0, "crouch": 0.2,
		"tail_sag": 1.5, "breath": 0.28, "track": 2.0},
	"fast": {"stride": 1.4, "turn": 110.0, "burst": 480.0, "swing": 32.0, "knee": 40.0, "arms": 10.0,
		"sway": 1.0, "bob": 0.15, "dip": 0.3, "lean": 8.0, "twist": 3.0, "wave": 4.0, "crouch": 0.7,
		"tail_sag": -3.0, "breath": 0.35, "track": 4.0},
	"spitter": {"stride": 0.95, "turn": 95.0, "burst": 0.0, "swing": 22.0, "knee": 30.0, "arms": 14.0,
		"sway": 3.0, "bob": 0.3, "dip": 0.6, "lean": 5.0, "twist": 5.0, "wave": 4.0, "crouch": 0.2,
		"tail_sag": 2.0, "breath": 0.3, "track": 2.2},
}
const MAX_LAG := 1.047   # 60 degrees

var k: CharacterBody3D
var body: Node3D
var tail: Node3D
var rig: Dictionary
var plan := "brute"
var st: Dictionary
var segs: Array = []
var digi := false

var t := 0.0
var steps := 0
var last_sd := 0.0
var shuffle := 0.0
var last_beat := 0
var walk_w := 0.0
var vis_yaw := 0.0
var turn_rate := 0.0
var tail_lag := 0.0
var dip := 0.0
var dip_v := 0.0
var head_yaw := 0.0
var head_pitch := 0.0
var fallen := false
var roar_in := 1.2
var was_enraged := false

# Action layer: queue of [pose, seconds]; pose = {pivot: Vector3 degrees, "lift": Vector3, "tremble": Vector3}
var act_from: Dictionary = {}
var act_to: Dictionary = {}
var act_cur: Dictionary = {}
var act_t := 0.0
var act_dur := 0.0
var act_queue: Array = []

static func attach(kaiju: CharacterBody3D, mesh: Node3D, tail_pivot: Node3D) -> KaijuAnimator:
	var a := KaijuAnimator.new()
	a.name = "Animator"
	a.k = kaiju
	a.body = mesh
	a.tail = tail_pivot
	a.rig = mesh.get_meta("rig", {})
	a.plan = mesh.get_meta("plan", "brute")
	a.st = STYLE.get(a.plan, STYLE.brute)
	a.segs = a.rig.get("tail", [])
	a.digi = a.rig.has("ankle_l")
	# Footfalls in kaiju_1 fire every `stride` metres; scale it so cadence suits the body plan.
	if "stride" in kaiju:
		kaiju.stride *= float(a.st.stride)
	a.vis_yaw = kaiju.rotation.y
	kaiju.add_child(a)
	return a

# ---------------- Public API ----------------
func play_windup(kind: String, time: float) -> void:
	var p := _windup_pose(kind)
	_play([[p, maxf(time * 0.85, 0.15)], [_with(p, "tremble", Vector3(1.6, 0, 0)), maxf(time * 0.15, 0.05)],
		[p, 0.8], [{}, 0.6]])

func play_strike(kind: String, hold := 0.0) -> void:
	var p := _strike_pose(kind)
	var snap := 0.12 if kind == "charge" else 0.09
	_play([[p, snap], [p, 0.15 + hold], [{}, 0.7]])

func play_brace() -> void:
	var p := {"lift": Vector3(0, -0.9, 0), "torso": Vector3(-14, 0, 0), "head": Vector3(-14, 0, 0), "jaw": Vector3(-10, 0, 0)}
	_sym(p, "shoulder", Vector3(70, 0, -28))
	_sym(p, "elbow", Vector3(55, 0, 0))
	_legs_crouch(p, 0.8)
	_play([[p, 0.2], [p, 1.0], [{}, 0.5]])

func play_hit_react(dir: Vector3, force := 0.5) -> void:
	if fallen or not is_instance_valid(body):
		return
	var f := clampf(force, 0.15, 1.5)
	var d: Vector3 = body.global_basis.inverse() * dir
	d.y = 0.0
	d = d.normalized() if d.length() > 0.01 else Vector3(0, 0, 1)
	var p := {
		"lift": Vector3(0, -0.4 * f, 0),
		"torso": Vector3(d.z * 12.0 * f, 0, -d.x * 12.0 * f),
		"head": Vector3(d.z * 22.0 * f, randf_range(-15, 15) * f, -d.x * 10.0 * f),
		"jaw": Vector3(-22.0 * f, 0, 0),
		"tail": Vector3(0, d.x * 6.0 * f, 0),
	}
	_sym(p, "shoulder", Vector3(-12.0 * f, 0, 14.0 * f))
	_play([[p, 0.07], [{}, 0.45 + 0.2 * f]])

func play_roar(time := 1.4) -> void:
	if fallen:
		return
	var p := {"lift": Vector3(0, 0.3, 0), "torso": Vector3(12, 0, 0), "neck": Vector3(14, 0, 0),
		"head": Vector3(32, 0, 0), "jaw": Vector3(-55, 0, 0), "tail": Vector3(-5, 0, 0), "tremble": Vector3(1.2, 0, 0)}
	_sym(p, "shoulder", Vector3(40, 0, 42))
	_sym(p, "elbow", Vector3(30, 0, 0))
	_play([[p, 0.5], [p, time], [{}, 0.7]])
	_shake(0.25, 70.0)

func play_stagger(time := 0.8) -> void:
	if fallen:
		return
	var side := [-1.0, 1.0].pick_random() as float
	var p := {"lift": Vector3(0, -0.9, 0), "torso": Vector3(-12, side * 6, side * 14), "neck": Vector3(-10, 0, 0),
		"head": Vector3(-22, side * 20, side * 10), "jaw": Vector3(-16, 0, 0), "tail": Vector3(6, 0, 0),
		"tremble": Vector3(1.0, 0, 0)}
	_sym(p, "shoulder", Vector3(-12, 0, 6))
	_legs_crouch(p, 0.7)
	_play([[p, 0.22], [p, maxf(time - 0.5, 0.2)], [{}, 0.5]])

func play_fall() -> void:
	var p := {"lift": Vector3(0, -2.0, 0), "torso": Vector3(-25, 0, 10), "neck": Vector3(-20, 0, 0),
		"head": Vector3(-30, 15, 0), "jaw": Vector3(-25, 0, 0), "tail": Vector3(8, 0, 0)}
	_sym(p, "shoulder", Vector3(-20, 0, 25))
	_sym(p, "elbow", Vector3(-10, 0, 0))
	_legs_crouch(p, 1.6)
	_play([[p, 0.7], [p, 1.0e9]])
	fallen = true

func relax(time := 0.3) -> void:
	if not fallen:
		_play([[{}, time]])

## Alias used by kaiju_grapple.gd when a grapple ends.
func play_idle(time := 0.4) -> void:
	relax(time)

## Get up after play_fall() (knockdowns, not death).
func play_get_up(time := 1.0) -> void:
	fallen = false
	var p := {"lift": Vector3(0, -0.8, 0), "torso": Vector3(30, 0, 0), "head": Vector3(-10, 0, 0)}
	_legs_crouch(p, 1.0)
	_play([[p, time * 0.6], [{}, time * 0.4]])

# ---------------- Poses ----------------
func _windup_pose(kind: String) -> Dictionary:
	var p := {}
	match kind:
		"slam", "pin":
			p = {"lift": Vector3(0, 0.6, 0), "torso": Vector3(16, 0, 0), "neck": Vector3(10, 0, 0),
				"head": Vector3(12, 0, 0), "jaw": Vector3(-40, 0, 0), "tail": Vector3(-6, 0, 0)}
			_sym(p, "shoulder", Vector3(150, 0, 14))
			_sym(p, "elbow", Vector3(35, 0, 0))
		"sweep":
			p = {"lift": Vector3(0, -0.6, 0), "torso": Vector3(-6, 24, 0), "head": Vector3(-6, -18, 0),
				"jaw": Vector3(-20, 0, 0)}
			_sym(p, "shoulder", Vector3(30, 0, 45))
			_legs_crouch(p, 0.5)
		"charge":
			p = {"lift": Vector3(0, -1.0, 0), "torso": Vector3(-16, 0, 0), "neck": Vector3(-8, 0, 0),
				"head": Vector3(-18, 0, 0), "jaw": Vector3(-14, 0, 0), "tail": Vector3(-7, 0, 0)}
			_sym(p, "shoulder", Vector3(-30, 0, 10))
			_sym(p, "elbow", Vector3(30, 0, 0))
			_legs_crouch(p, 0.9)
		"spit":
			p = {"lift": Vector3(0, 0.4, 0), "torso": Vector3(12, 0, 0), "neck": Vector3(18, 0, 0),
				"head": Vector3(26, 0, 0), "jaw": Vector3(-45, 0, 0)}
			_sym(p, "shoulder", Vector3(10, 0, 20))
		"bite":
			p = {"torso": Vector3(8, 0, 0), "neck": Vector3(16, 0, 0), "head": Vector3(22, 0, 0),
				"jaw": Vector3(-60, 0, 0)}
			_sym(p, "shoulder", Vector3(40, 0, 30))
		"grab", "drag":
			p = {"torso": Vector3(4, 0, 0), "head": Vector3(6, 0, 0), "jaw": Vector3(-30, 0, 0)}
			_sym(p, "shoulder", Vector3(70, 0, 50))
			_sym(p, "elbow", Vector3(20, 0, 0))
		"maul":
			p = {"lift": Vector3(0, 0.4, 0), "torso": Vector3(14, 0, 0), "neck": Vector3(12, 0, 0),
				"head": Vector3(16, 0, 0), "jaw": Vector3(-55, 0, 0)}
			_sym(p, "shoulder", Vector3(130, 0, 30))
			_sym(p, "elbow", Vector3(50, 0, 0))
		"shove":
			p = {"lift": Vector3(0, -0.5, 0), "torso": Vector3(-6, 0, 0), "head": Vector3(-10, 0, 0),
				"jaw": Vector3(-20, 0, 0)}
			_sym(p, "shoulder", Vector3(20, 0, 10))
			_sym(p, "elbow", Vector3(70, 0, 0))
			_legs_crouch(p, 0.6)
		_:
			p = {"lift": Vector3(0, -0.5, 0), "torso": Vector3(8, 0, 0), "jaw": Vector3(-30, 0, 0)}
			_legs_crouch(p, 0.5)
	return p

func _strike_pose(kind: String) -> Dictionary:
	var p := {}
	match kind:
		"slam", "pin":
			p = {"lift": Vector3(0, -1.2, 0), "torso": Vector3(-22, 0, 0), "neck": Vector3(-8, 0, 0),
				"head": Vector3(-14, 0, 0), "jaw": Vector3(-10, 0, 0), "tail": Vector3(-4, 0, 0)}
			_sym(p, "shoulder", Vector3(55, 0, 4))
			_sym(p, "elbow", Vector3(-5, 0, 0))
			_legs_crouch(p, 0.6)
		"sweep":
			p = {"lift": Vector3(0, -0.4, 0), "torso": Vector3(-4, -26, 0), "head": Vector3(-4, 20, 0),
				"jaw": Vector3(-30, 0, 0)}
			_sym(p, "shoulder", Vector3(20, 0, 30))
		"charge":
			p = {"lift": Vector3(0, -0.8, 0), "torso": Vector3(-20, 0, 0), "neck": Vector3(-10, 0, 0),
				"head": Vector3(-24, 0, 0), "jaw": Vector3(-35, 0, 0), "tail": Vector3(-8, 0, 0)}
			_sym(p, "shoulder", Vector3(-35, 0, 15))
			_legs_crouch(p, 0.6)
		"spit":
			p = {"torso": Vector3(-10, 0, 0), "neck": Vector3(-12, 0, 0), "head": Vector3(-18, 0, 0),
				"jaw": Vector3(-55, 0, 0)}
		"bite":
			p = {"lift": Vector3(0, -0.3, 0), "torso": Vector3(-14, 0, 0), "neck": Vector3(-18, 0, 0),
				"head": Vector3(-14, 0, 0), "jaw": Vector3(2, 0, 0)}
			_sym(p, "shoulder", Vector3(30, 0, 10))
		"grab":
			p = {"torso": Vector3(-10, 0, 0), "head": Vector3(-6, 0, 0), "jaw": Vector3(-20, 0, 0)}
			_sym(p, "shoulder", Vector3(75, 0, -18))
			_sym(p, "elbow", Vector3(55, 0, 0))
		"drag":
			p = {"lift": Vector3(0, -0.4, 0), "torso": Vector3(12, 0, 0), "head": Vector3(-8, 0, 0),
				"jaw": Vector3(-25, 0, 0)}
			_sym(p, "shoulder", Vector3(30, 0, -10))
			_sym(p, "elbow", Vector3(80, 0, 0))
			_legs_crouch(p, 0.7)
		"maul":
			p = {"lift": Vector3(0, -0.9, 0), "torso": Vector3(-20, 0, 0), "neck": Vector3(-16, 0, 0),
				"head": Vector3(-12, 0, 0), "jaw": Vector3(0, 0, 0)}
			_sym(p, "shoulder", Vector3(60, 0, -10))
			_sym(p, "elbow", Vector3(40, 0, 0))
			_legs_crouch(p, 0.5)
		"shove":
			p = {"lift": Vector3(0, -0.3, 0), "torso": Vector3(-16, 0, 0), "head": Vector3(-8, 0, 0),
				"jaw": Vector3(-25, 0, 0)}
			_sym(p, "shoulder", Vector3(85, 0, 5))
			_sym(p, "elbow", Vector3(-5, 0, 0))
		_:
			p = {"lift": Vector3(0, -0.6, 0), "torso": Vector3(-14, 0, 0), "head": Vector3(-12, 0, 0), "jaw": Vector3(-30, 0, 0)}
	return p

# v is for the right side; the left side mirrors yaw and roll.
func _sym(p: Dictionary, part: String, v: Vector3) -> void:
	p[part + "_r"] = v
	p[part + "_l"] = Vector3(v.x, -v.y, -v.z)

func _legs_crouch(p: Dictionary, amt: float) -> void:
	p["lift"] = p.get("lift", Vector3.ZERO) + Vector3(0, -0.5 * amt, 0)
	_sym(p, "hip", Vector3(18 * amt, 0, 0))
	_sym(p, "knee", Vector3((28 if digi else -30) * amt, 0, 0))
	if digi:
		_sym(p, "ankle", Vector3(-22 * amt, 0, 0))

func _with(p: Dictionary, key: String, v: Vector3) -> Dictionary:
	var q := p.duplicate()
	q[key] = v
	return q

func _play(seq: Array) -> void:
	if fallen:
		return
	act_queue = seq.duplicate()
	_next_step()

func _next_step() -> void:
	act_from = act_cur.duplicate()
	if act_queue.is_empty():
		act_to = act_cur.duplicate()
		act_dur = 0.0
		return
	var step: Array = act_queue.pop_front()
	act_to = step[0]
	act_dur = maxf(float(step[1]), 0.01)
	act_t = 0.0

func _advance_act(delta: float) -> void:
	if act_dur <= 0.0:
		return
	act_t += delta
	var e := clampf(act_t / act_dur, 0.0, 1.0)
	e = e * e * (3.0 - 2.0 * e)
	var cur := {}
	for key in act_from.keys() + act_to.keys():
		cur[key] = (act_from.get(key, Vector3.ZERO) as Vector3).lerp(act_to.get(key, Vector3.ZERO), e)
	act_cur = cur
	if act_t >= act_dur:
		if act_queue.is_empty():
			act_dur = 0.0
			if act_to.is_empty():
				act_cur = {}
		else:
			_next_step()

# ---------------- Per frame ----------------
func _process(delta: float) -> void:
	if not is_instance_valid(k) or rig.is_empty() or delta <= 0.0:
		return
	t += delta
	_advance_act(delta)
	var a := act_cur

	# Spawn and rage roars
	if roar_in > 0.0:
		roar_in -= delta
		if roar_in <= 0.0 and act_dur <= 0.0:
			play_roar(1.0)
	var enraged: bool = k.get("enraged") == true
	if enraged and not was_enraged:
		play_roar(1.2)
	was_enraged = enraged

	var dead: bool = fallen or k.get("dead") == true
	var down: bool = float(k.get("down_time") if k.get("down_time") != null else 0.0) > 0.0 or k.get("held") == true
	var acting := act_dur > 0.0

	# Visual yaw lags the physics yaw: heavy bodies come round slowly, fast types snap.
	var yaw := k.rotation.y
	var gap := wrapf(yaw - vis_yaw, -PI, PI)
	var rate := deg_to_rad(float(st.turn)) * (2.5 if acting else 1.0)
	if float(st.burst) > 0.0:
		rate = lerpf(rate, deg_to_rad(float(st.burst)), clampf(absf(gap) / deg_to_rad(35.0), 0.0, 1.0))
	var turn := clampf(gap, -rate * delta, rate * delta)
	vis_yaw += turn
	gap = wrapf(yaw - vis_yaw, -PI, PI)
	if absf(gap) > MAX_LAG:
		vis_yaw = yaw - signf(gap) * MAX_LAG
		gap = signf(gap) * MAX_LAG
	turn_rate = lerpf(turn_rate, turn / delta, clampf(delta * 6.0, 0.0, 1.0))
	var lag := -gap   # root yaw offset that keeps the body facing vis_yaw

	# Walk phase follows kaiju_1's own footstep counter so dust and shake land on footfalls.
	var hv := Vector2(k.velocity.x, k.velocity.z).length()
	var spd := maxf(float(k.get("speed") if k.get("speed") != null else 4.0), 0.5)
	var target_w := 0.0 if dead or down else clampf(hv / (spd * 0.6), 0.0, 1.0)
	walk_w = move_toward(walk_w, target_w, delta * 2.5)
	var sd := float(k.get("step_distance") if k.get("step_distance") != null else 0.0)
	var stride := maxf(float(k.get("stride") if k.get("stride") != null else 8.0), 0.1)
	if sd + 0.01 < last_sd:
		steps += 1
	last_sd = sd
	if not dead and not down:
		shuffle += absf(turn) * 2.0   # turning on the spot shuffles the feet
	var phase := (float(steps) + clampf(sd / stride, 0.0, 1.0)) * PI + shuffle
	var w := maxf(walk_w, clampf(absf(turn_rate) / 1.2, 0.0, 0.6) * (0.0 if dead or down else 1.0))
	var beat := floori(phase / PI)
	if beat != last_beat:
		last_beat = beat
		_footfall(w, beat)

	# Footfall dip spring
	dip_v += (-dip * 70.0 - dip_v * 11.0) * delta
	dip += dip_v * delta

	var breath := sin(t * TAU * float(st.breath) * (1.6 if enraged else 1.0))
	var idle := 1.0 - w
	var crouch := float(st.crouch) * (0.4 + 0.6 * w)
	var sway := float(st.sway)
	var tremble := float(a.get("tremble", Vector3.ZERO).x)
	var jit := Vector3(sin(t * 41.0), sin(t * 37.0 + 1.3), sin(t * 29.0 + 2.1)) * tremble * 1.5

	# ---- Root: bob, dip, weight shift, lean into the walk ----
	var root: Node3D = rig.root
	var rest: Vector3 = root.get_meta("rest")
	var bob := (absf(sin(phase)) - 0.6) * float(st.bob) * w
	var lift: Vector3 = a.get("lift", Vector3.ZERO)
	root.position = rest + Vector3(0, bob + dip - crouch * 0.7 + breath * 0.05, 0) + lift
	var und := sin(phase) * float(st.wave) * 0.5 * w + sin(t * 0.6) * float(st.wave) * 0.25 * idle
	root.rotation = Vector3(
		deg_to_rad(-float(st.lean) * w - dip * 3.0),
		lag + deg_to_rad(und if plan == "aquatic" else sin(phase) * float(st.twist) * 0.4 * w),
		deg_to_rad(sin(phase) * sway * w + sin(t * 0.5) * 1.2 * idle))

	# ---- Legs ----
	for side in ["_l", "_r"]:
		var off := 0.0 if side == "_l" else PI
		var swing := cos(phase + off)
		var raise := maxf(0.0, -sin(phase + off))
		var leg_w := w * (0.6 if plan == "aquatic" else 1.0)
		var hip := Vector3(swing * float(st.swing) * leg_w + crouch * 18.0, 0, 0)
		var kb := raise * float(st.knee) * leg_w + crouch * 30.0
		_side(side, "hip", hip, a)
		if digi:
			_side(side, "knee", Vector3(kb, 0, 0), a)
			_side(side, "ankle", Vector3(-kb * 0.8 - crouch * 4.0, 0, 0), a)
		else:
			_side(side, "knee", Vector3(-kb, 0, 0), a)

	# ---- Torso: counter-twist, breathing, idle sway ----
	_rot("torso", Vector3(breath * 1.6 + jit.x, -sin(phase) * float(st.twist) * w + jit.y,
		sin(t * 0.4) * 1.2 * idle + jit.z), a)

	# ---- Arms swing against the legs and hang heavy ----
	for side in ["_l", "_r"]:
		var off := PI if side == "_l" else 0.0
		var s := -1.0 if side == "_l" else 1.0
		var swing := cos(phase + off)
		var sh := Vector3(swing * float(st.arms) * w + breath * 2.0 + sin(t * 0.7 + off) * 2.0 * idle,
			0, s * (2.0 + breath * 1.0 + sway * 0.4 * w * sin(phase)))
		_side(side, "shoulder", sh, a)
		_side(side, "elbow", Vector3(6.0 + maxf(0.0, swing) * 12.0 * w, 0, 0), a)

	# ---- Head tracks the Jaeger: neck takes some, head the rest ----
	_track(delta, dead or down)
	var head_bob := -dip * 6.0 - bob * 4.0 + breath * 2.0
	if plan == "fast":
		head_bob *= 0.3   # stalkers keep their head level
	var counter := -und * 0.7 if plan == "aquatic" else 0.0
	_rot("neck", Vector3(rad_to_deg(head_pitch) * 0.35 + float(st.lean) * w * 0.5,
		rad_to_deg(head_yaw) * 0.4 + counter * 0.5, 0), a)
	_rot("head", Vector3(rad_to_deg(head_pitch) * 0.65 + head_bob + jit.x * 1.5,
		rad_to_deg(head_yaw) * 0.6 + counter * 0.5 + jit.y, jit.z), a)
	_rot("jaw", Vector3(-(3.0 + (breath * 0.5 + 0.5) * 4.0 + jit.x * 2.0), 0, 0), a)

	# ---- Tail: lags the turn, drags, sways or undulates ----
	tail_lag = lerpf(tail_lag, -turn_rate * 0.45, clampf(delta * 2.0, 0.0, 1.0))
	var n := segs.size()
	var tail_a: Vector3 = a.get("tail", Vector3.ZERO)
	for i in n:
		var seg: Node3D = segs[i]
		var f := float(i + 1) / float(n)
		var wave_amp := float(st.wave) * (0.6 + 0.4 * w) * (0.5 + f)
		var wave := sin(t * (1.3 if plan == "aquatic" else 0.8) + phase * 0.5 - float(i) * 0.9) * wave_amp
		var yaw_deg := wave + rad_to_deg(tail_lag) * f * 0.8
		var pitch := float(st.tail_sag) * (1.0 - 0.5 * w) - dip * 4.0 * f + bob * 3.0
		var r := Vector3(pitch, yaw_deg, 0) + tail_a
		seg.rotation = Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z))
		if i == 0:
			seg.rotation.y += lag

func _side(side: String, part: String, v: Vector3, a: Dictionary) -> void:
	_rot(part + side, v, a)

func _rot(pname: String, v: Vector3, a: Dictionary) -> void:
	var n: Node3D = rig.get(pname)
	if n == null:
		return
	var r: Vector3 = v + a.get(pname, Vector3.ZERO)
	n.rotation = Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z))

func _track(delta: float, off: bool) -> void:
	var want_yaw := 0.0
	var want_pitch := 0.0
	var tgt: Node3D = k.get("target") if k.get("target") is Node3D else null
	var torso: Node3D = rig.get("torso")
	var neck: Node3D = rig.get("neck")
	if not off and tgt != null and is_instance_valid(tgt) and torso != null and neck != null:
		var aim := tgt.global_position + Vector3(0, 6.0, 0)
		var d: Vector3 = torso.global_basis.inverse() * (aim - neck.global_position)
		want_yaw = clampf(atan2(-d.x, -d.z), deg_to_rad(-55.0), deg_to_rad(55.0))
		want_pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), deg_to_rad(-25.0), deg_to_rad(25.0))
	var r := clampf(float(st.track) * delta, 0.0, 1.0)
	head_yaw = lerpf(head_yaw, want_yaw, r)
	head_pitch = lerpf(head_pitch, want_pitch, r)

func _footfall(w: float, beat: int) -> void:
	if w < 0.25:
		return
	dip_v -= float(st.dip) * 9.0 * w
	var foot: Node3D = rig.get("foot_r" if beat % 2 == 0 else "foot_l")
	var player: Node3D = k.get("real_player")
	if foot == null or player == null or not is_instance_valid(player):
		return
	var dist := foot.global_position.distance_to(player.global_position)
	var fx := get_node_or_null("/root/Fx")
	if fx and dist < 50.0 and w > 0.5:
		fx.splash(foot.global_position, 0.35 * float(st.dip))

func _shake(amount: float, radius: float) -> void:
	var player: Node3D = k.get("real_player")
	if player != null and is_instance_valid(player) and player.has_method("add_trauma"):
		var dd := k.global_position.distance_to(player.global_position)
		player.add_trauma(clampf(1.0 - dd / radius, 0.0, 1.0) * amount)
