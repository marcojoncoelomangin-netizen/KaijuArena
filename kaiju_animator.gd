class_name KaijuAnimator
extends Node

## Procedural animation for a KaijuModel rig. Attach once after KaijuModel.build():
##     anim = KaijuAnimator.attach(kaiju, mesh, tail)
##
## Layers, bottom to top:
##   1. gait: walk, run, flee, limp, breathing, weight shift, level feet
##   2. state: hurt droop, dazed wobble, enrage tremble, head tracking, twitches
##   3. idle behaviours (look, sniff, growl, flex, twitch, flick), chosen by personality
##   4. one-shot actions (the pose queue): windups, strikes, hit reactions, roars, falls
##   5. springs on head / jaw / arms / torso / tail / tendrils for follow-through
##
## Combat API (unchanged):
##   play_windup(kind, time)  play_strike(kind, hold)  play_brace()  play_hit_react(dir, f)
##   play_roar(time)  play_stagger(time)  play_fall()  relax(time)
## New: play_taunt(), play_idle(kind)
## kinds: slam sweep charge spit bite grab pin shove drag maul throw (anything else gets a lunge)

const STYLE := {
	"brute": {"stride": 1.0, "turn": 80.0, "burst": 0.0, "swing": 24.0, "knee": 34.0, "arms": 20.0,
		"sway": 4.5, "bob": 0.45, "dip": 0.9, "lean": 6.0, "twist": 7.0, "wave": 3.0, "crouch": 0.0,
		"tail_sag": 4.0, "breath": 0.22, "track": 1.6, "twitch": 0.0},
	"armoured": {"stride": 0.85, "turn": 65.0, "burst": 0.0, "swing": 18.0, "knee": 26.0, "arms": 12.0,
		"sway": 3.0, "bob": 0.35, "dip": 1.1, "lean": 3.0, "twist": 4.0, "wave": 2.0, "crouch": 0.0,
		"tail_sag": 5.0, "breath": 0.2, "track": 1.3, "twitch": 0.0},
	"aquatic": {"stride": 1.1, "turn": 90.0, "burst": 0.0, "swing": 14.0, "knee": 22.0, "arms": 8.0,
		"sway": 1.5, "bob": 0.2, "dip": 0.45, "lean": 4.0, "twist": 10.0, "wave": 11.0, "crouch": 0.2,
		"tail_sag": 1.5, "breath": 0.28, "track": 2.0, "twitch": 0.25},
	"fast": {"stride": 1.4, "turn": 110.0, "burst": 480.0, "swing": 32.0, "knee": 40.0, "arms": 10.0,
		"sway": 1.0, "bob": 0.15, "dip": 0.3, "lean": 8.0, "twist": 3.0, "wave": 4.0, "crouch": 0.7,
		"tail_sag": -3.0, "breath": 0.35, "track": 4.0, "twitch": 1.0},
	"spitter": {"stride": 0.95, "turn": 95.0, "burst": 0.0, "swing": 22.0, "knee": 30.0, "arms": 14.0,
		"sway": 3.0, "bob": 0.3, "dip": 0.6, "lean": 5.0, "twist": 5.0, "wave": 4.0, "crouch": 0.2,
		"tail_sag": 2.0, "breath": 0.3, "track": 2.2, "twitch": 0.45},
}
const MAX_LAG := 1.047          # 60 degrees
const EMERGE_TIME := 2.2
const EMERGE_DEPTH := 13.0

# Spring feel for secondary motion: [stiffness, damping ratio]. Lower damping = more wobble.
# Parts not listed (legs, feet) are driven directly so footfalls stay crisp.
const SPRING := {
	"torso": [110.0, 0.55], "neck": [80.0, 0.5], "head": [120.0, 0.42], "jaw": [200.0, 0.32],
	"shoulder": [90.0, 0.5], "elbow": [110.0, 0.42], "tail": [38.0, 0.34], "tendril": [30.0, 0.26],
}

var k: CharacterBody3D
var body: Node3D
var tail: Node3D
var rig: Dictionary
var plan := "brute"
var st: Dictionary
var segs: Array = []
var digi := false
var personality := ""
var limp_side := "_r"
var mats: Array = []
var eye_mat: ShaderMaterial = null
var state_names: Array = []

var t := 0.0
var steps := 0
var last_sd := 0.0
var shuffle := 0.0
var last_beat := 0
var walk_w := 0.0
var run_s := 0.0
var vis_yaw := 0.0
var turn_rate := 0.0
var tail_lag := 0.0
var dip := 0.0
var dip_v := 0.0
var head_yaw := 0.0
var head_pitch := 0.0
var fallen := false
var was_enraged := false
var eye_boost := 0.0
var dmg_shown := 0.0
var idle_in := 3.0
var tw_in := 1.0
var tw_cur := Vector3.ZERO
var tw_tgt := Vector3.ZERO
var shudder_in := 5.0
var taunt_cd := 0.0
var pl_down_seen := false
var pl_dead_seen := false
var spr := {}

# Emergence from the sea once the Jaeger's drop has finished
var emerged := false
var emerge_started := false
var emerge_t := 0.0
var emerge_lift := 0.0
var emerge_pitch := 0.0
var em_splash_a := false
var em_splash_b := false
var tail_rest := Vector3.ZERO

# Action layer: queue of [pose, seconds, optional ease]
var act_from: Dictionary = {}
var act_to: Dictionary = {}
var act_cur: Dictionary = {}
var act_t := 0.0
var act_dur := 0.0
var act_ease := "smooth"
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
	a.mats = mesh.get_meta("mats", [])
	a.eye_mat = mesh.get_meta("eye_mat", null)
	var gd = kaiju.get("g")
	if gd is Dictionary:
		a.personality = str(gd.get("personality", ""))
		a.limp_side = "_l" if posmod(hash(str(gd.get("designation", "")) + str(gd.get("name", ""))), 2) == 0 else "_r"
	var sc = kaiju.get_script()
	if sc != null:
		var cm: Dictionary = sc.get_script_constant_map()
		if cm.has("State"):
			a.state_names = (cm["State"] as Dictionary).keys()
	if "stride" in kaiju:
		kaiju.stride *= float(a.st.stride)
	a.vis_yaw = kaiju.rotation.y
	a.tail_rest = tail_pivot.position
	kaiju.add_child(a)
	return a

# ---------------- Public API ----------------
func play_windup(kind: String, time: float) -> void:
	var p := _windup_pose(kind)
	_flare(0.9)
	_play([[p, maxf(time * 0.85, 0.15), "in"], [_with(p, "tremble", Vector3(1.6, 0, 0)), maxf(time * 0.15, 0.05)],
		[p, 0.8], [{}, 0.6]])

func play_strike(kind: String, hold := 0.0) -> void:
	_flare(0.6)
	if kind == "maul":
		var l := _rake(true)
		var r := _rake(false)
		_play([[l, 0.1, "snap"], [r, 0.1, "snap"], [l, 0.1, "snap"], [r, 0.1, "snap"], [{}, 0.7]])
		return
	var p := _strike_pose(kind)
	var snap := 0.12 if kind == "charge" else 0.08
	_play([[p, snap, "snap"], [p, 0.15 + hold], [{}, 0.7, "out"]])

func play_brace() -> void:
	var p := {"lift": Vector3(0, -0.9, 0), "torso": Vector3(-14, 0, 0), "head": Vector3(-14, 0, 0), "jaw": Vector3(-10, 0, 0)}
	_sym(p, "shoulder", Vector3(70, 0, -28))
	_sym(p, "elbow", Vector3(55, 0, 0))
	_legs_crouch(p, 0.8)
	_play([[p, 0.2, "snap"], [p, 1.0], [{}, 0.5]])

func play_hit_react(dir: Vector3, force := 0.5) -> void:
	if fallen or not is_instance_valid(body):
		return
	var f := clampf(force, 0.15, 1.5)
	var d: Vector3 = body.global_basis.inverse() * dir
	d.y = 0.0
	d = d.normalized() if d.length() > 0.01 else Vector3(0, 0, 1)
	_flare(0.5)
	var p := {
		"lift": Vector3(0, -0.4 * f, 0),
		"torso": Vector3(d.z * 12.0 * f, 0, -d.x * 12.0 * f),
		"head": Vector3(d.z * 22.0 * f, randf_range(-15, 15) * f, -d.x * 10.0 * f),
		"jaw": Vector3(-22.0 * f, 0, 0),
		"tail": Vector3(0, d.x * 6.0 * f, 0),
	}
	_sym(p, "shoulder", Vector3(-12.0 * f, 0, 14.0 * f))
	var hit_side := "shoulder_r" if d.x > 0.0 else "shoulder_l"
	p[hit_side] = (p[hit_side] as Vector3) + Vector3(-18.0 * f, 0, 0)
	_play([[p, 0.07, "snap"], [{}, 0.45 + 0.2 * f]])

func play_roar(time := 1.4) -> void:
	if fallen:
		return
	_flare(1.0)
	var p := {"lift": Vector3(0, 0.3, 0), "torso": Vector3(12, 0, 0), "neck": Vector3(14, 0, 0),
		"head": Vector3(32, 0, 0), "jaw": Vector3(-55, 0, 0), "tail": Vector3(-5, 0, 0), "tremble": Vector3(1.2, 0, 0)}
	_sym(p, "shoulder", Vector3(40, 0, 42))
	_sym(p, "elbow", Vector3(30, 0, 0))
	_play([[p, 0.5, "in"], [p, time], [{}, 0.7]])
	_shake(0.25, 70.0)

func play_taunt() -> void:
	if fallen:
		return
	_flare(1.0)
	if plan == "brute" or plan == "armoured":
		var up_p := {"lift": Vector3(0, 0.5, 0), "torso": Vector3(16, 0, 0), "head": Vector3(30, 0, 0), "jaw": Vector3(-50, 0, 0)}
		_sym(up_p, "shoulder", Vector3(70, 0, 50))
		_sym(up_p, "elbow", Vector3(80, 0, 0))
		var beat := up_p.duplicate()
		beat["torso"] = Vector3(2, 0, 0)
		beat["tremble"] = Vector3(0.8, 0, 0)
		_sym(beat, "shoulder", Vector3(60, 0, -30))
		_play([[up_p, 0.4, "in"], [beat, 0.1, "snap"], [up_p, 0.3], [beat, 0.1, "snap"], [up_p, 0.3], [{}, 0.8]])
		_shake(0.2, 60.0)
	else:
		play_roar(1.6)

func play_stagger(time := 0.8) -> void:
	if fallen:
		return
	var side := [-1.0, 1.0].pick_random() as float
	var p := {"lift": Vector3(0, -0.9, 0), "torso": Vector3(-12, side * 6, side * 14), "neck": Vector3(-10, 0, 0),
		"head": Vector3(-22, side * 20, side * 10), "jaw": Vector3(-16, 0, 0), "tail": Vector3(6, 0, 0),
		"tremble": Vector3(1.0, 0, 0)}
	_sym(p, "shoulder", Vector3(-12, 0, 6))
	_legs_crouch(p, 0.7)
	_play([[p, 0.22, "snap"], [p, maxf(time - 0.5, 0.2)], [{}, 0.5]])

func play_fall() -> void:
	if fallen:
		return
	var p := {"lift": Vector3(0, -2.0, 0), "torso": Vector3(-25, 0, 10), "neck": Vector3(-20, 0, 0),
		"head": Vector3(-30, 15, 0), "jaw": Vector3(-25, 0, 0), "tail": Vector3(8, 0, 0)}
	_sym(p, "shoulder", Vector3(-20, 0, 25))
	_sym(p, "elbow", Vector3(-10, 0, 0))
	_legs_crouch(p, 1.6)
	var seq: Array = []
	match randi() % 4:
		0:
			seq = [[p, 0.7, "in"], [p, 1.0e9]]
		1:
			var q := p.duplicate()
			_sym(q, "shoulder", Vector3(60, 0, -35))
			_sym(q, "elbow", Vector3(95, 0, 0))
			q["head"] = Vector3(-10, 0, 0)
			seq = [[q, 0.6, "in"], [q, 1.0e9]]
		2:
			var q2 := p.duplicate()
			q2["shoulder_r"] = Vector3(105, 6, -6)
			q2["elbow_r"] = Vector3(10, 0, 0)
			q2["jaw"] = Vector3(-40, 0, 0)
			seq = [[q2, 0.8, "in"], [_with(q2, "shoulder_r", Vector3(120, 6, -6)), 0.5], [q2, 1.0e9]]
		_:
			var q3 := _with(p, "tremble", Vector3(2.2, 0, 0))
			seq = [[p, 0.6, "in"], [q3, 1.4], [_with(q3, "jaw", Vector3(-45, 0, 0)), 0.3],
				[_with(p, "tremble", Vector3(0.6, 0, 0)), 0.8], [p, 1.0e9]]
	_play(seq)
	fallen = true

func play_idle(kind: String) -> void:
	_idle_play(kind)

func relax(time := 0.3) -> void:
	if not fallen:
		_play([[{}, time]])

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
			p = {"torso": Vector3(8, 0, 0), "neck": Vector3(16, 0, 0), "head": Vector3(22, 0, 0), "jaw": Vector3(-60, 0, 0)}
			_sym(p, "shoulder", Vector3(40, 0, 30))
		"grab":
			p = {"torso": Vector3(4, 0, 0), "head": Vector3(6, 0, 0), "jaw": Vector3(-30, 0, 0)}
			_sym(p, "shoulder", Vector3(70, 0, 50))
			_sym(p, "elbow", Vector3(20, 0, 0))
		"shove":
			p = {"lift": Vector3(0, -0.4, 0), "torso": Vector3(10, 0, 0), "head": Vector3(8, 0, 0), "jaw": Vector3(-20, 0, 0)}
			_sym(p, "shoulder", Vector3(-20, 0, 16))
			_sym(p, "elbow", Vector3(60, 0, 0))
			_legs_crouch(p, 0.5)
		"drag":
			p = {"torso": Vector3(6, 18, 0), "head": Vector3(6, -12, 0), "jaw": Vector3(-26, 0, 0)}
			p["shoulder_r"] = Vector3(95, 10, -8)
			p["elbow_r"] = Vector3(25, 0, 0)
			p["shoulder_l"] = Vector3(10, 0, -20)
		"maul":
			p = {"lift": Vector3(0, 0.5, 0), "torso": Vector3(18, 0, 0), "neck": Vector3(12, 0, 0),
				"head": Vector3(20, 0, 0), "jaw": Vector3(-65, 0, 0)}
			_sym(p, "shoulder", Vector3(130, 0, 40))
			_sym(p, "elbow", Vector3(40, 0, 0))
		"throw":
			p = {"lift": Vector3(0, 0.3, 0), "torso": Vector3(22, 0, 0), "head": Vector3(10, 0, 0), "jaw": Vector3(-30, 0, 0)}
			_sym(p, "shoulder", Vector3(165, 0, 18))
			_sym(p, "elbow", Vector3(50, 0, 0))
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
			p = {"lift": Vector3(0, -0.4, 0), "torso": Vector3(-4, -26, 0), "head": Vector3(-4, 20, 0), "jaw": Vector3(-30, 0, 0)}
			_sym(p, "shoulder", Vector3(20, 0, 30))
		"charge":
			p = {"lift": Vector3(0, -0.8, 0), "torso": Vector3(-20, 0, 0), "neck": Vector3(-10, 0, 0),
				"head": Vector3(-24, 0, 0), "jaw": Vector3(-35, 0, 0), "tail": Vector3(-8, 0, 0)}
			_sym(p, "shoulder", Vector3(-35, 0, 15))
			_legs_crouch(p, 0.6)
		"spit":
			p = {"torso": Vector3(-10, 0, 0), "neck": Vector3(-12, 0, 0), "head": Vector3(-18, 0, 0), "jaw": Vector3(-55, 0, 0)}
		"bite":
			p = {"lift": Vector3(0, -0.3, 0), "torso": Vector3(-14, 0, 0), "neck": Vector3(-18, 0, 0),
				"head": Vector3(-14, 0, 0), "jaw": Vector3(2, 0, 0)}
			_sym(p, "shoulder", Vector3(30, 0, 10))
		"grab":
			p = {"torso": Vector3(-10, 0, 0), "head": Vector3(-6, 0, 0), "jaw": Vector3(-20, 0, 0)}
			_sym(p, "shoulder", Vector3(75, 0, -18))
			_sym(p, "elbow", Vector3(55, 0, 0))
		"shove":
			p = {"lift": Vector3(0, -0.8, 0), "torso": Vector3(-20, 0, 0), "head": Vector3(-10, 0, 0), "jaw": Vector3(-10, 0, 0)}
			_sym(p, "shoulder", Vector3(85, 0, 6))
			_sym(p, "elbow", Vector3(4, 0, 0))
			_legs_crouch(p, 0.6)
		"drag":
			p = {"torso": Vector3(-6, -20, 0), "head": Vector3(-6, 14, 0), "jaw": Vector3(-14, 0, 0)}
			p["shoulder_r"] = Vector3(25, -10, 10)
			p["elbow_r"] = Vector3(80, 0, 0)
			p["shoulder_l"] = Vector3(10, 0, -16)
		"throw":
			p = {"lift": Vector3(0, -1.3, 0), "torso": Vector3(-30, 0, 0), "head": Vector3(-16, 0, 0), "jaw": Vector3(-40, 0, 0)}
			_sym(p, "shoulder", Vector3(35, 0, 10))
			_sym(p, "elbow", Vector3(10, 0, 0))
			_legs_crouch(p, 0.7)
		_:
			p = {"lift": Vector3(0, -0.6, 0), "torso": Vector3(-14, 0, 0), "head": Vector3(-12, 0, 0), "jaw": Vector3(-30, 0, 0)}
	return p

func _rake(left: bool) -> Dictionary:
	var p := {"lift": Vector3(0, -0.6, 0), "torso": Vector3(-14, 14.0 if left else -14.0, 0),
		"head": Vector3(-12, 0, 0), "jaw": Vector3(-45, 0, 0)}
	var swing := Vector3(75, 8, -10)
	var guard := Vector3(120, 0, 30)
	if left:
		p["shoulder_l"] = Vector3(swing.x, -swing.y, swing.z)
		p["shoulder_r"] = guard
	else:
		p["shoulder_r"] = swing
		p["shoulder_l"] = Vector3(guard.x, 0, -guard.z)
	return p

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

func _av(a: Dictionary, key: String) -> Vector3:
	return a.get(key, Vector3.ZERO)

# ---------------- Action queue ----------------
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
	act_ease = str(step[2]) if step.size() > 2 else "smooth"
	act_t = 0.0

func _ease(e: float, kind: String) -> float:
	match kind:
		"in": return e * e
		"out": return 1.0 - (1.0 - e) * (1.0 - e)
		"snap": return 1.0 - pow(1.0 - e, 4.0)
	return e * e * (3.0 - 2.0 * e)

func _advance_act(delta: float) -> void:
	if act_dur <= 0.0:
		return
	act_t += delta
	var e := _ease(clampf(act_t / act_dur, 0.0, 1.0), act_ease)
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

# ---------------- Helpers ----------------
func _num(prop: String, fallback: float) -> float:
	var v = k.get(prop)
	return float(v) if v != null else fallback

func _flare(amount: float) -> void:
	eye_boost = maxf(eye_boost, amount)

func _state_name() -> String:
	var v = k.get("state")
	if v != null and int(v) >= 0 and int(v) < state_names.size():
		return str(state_names[int(v)])
	return ""

func _health_frac() -> float:
	var mh := _num("max_health", 0.0)
	return clampf(_num("health", mh) / mh, 0.0, 1.0) if mh > 0.0 else 1.0

func _drive(key: String, node: Node3D, target: Vector3, delta: float) -> void:
	if node == null:
		return
	var base := key.get_slice("_", 0)
	if SPRING.has(base):
		var cfg: Array = SPRING[base]
		var s: Dictionary = spr.get(key, {})
		if s.is_empty():
			s = {"p": target, "v": Vector3.ZERO}
		var stiff: float = cfg[0]
		var damp: float = 2.0 * float(cfg[1]) * sqrt(stiff)
		var n := clampi(int(ceil(delta / 0.012)), 1, 6)
		var h := delta / float(n)
		var pp: Vector3 = s.p
		var vv: Vector3 = s.v
		for i in n:
			vv += ((target - pp) * stiff - vv * damp) * h
			pp += vv * h
		s.p = pp
		s.v = vv
		spr[key] = s
		target = pp
	node.rotation = Vector3(deg_to_rad(target.x), deg_to_rad(target.y), deg_to_rad(target.z))

func _pose(pname: String, v: Vector3, a: Dictionary, delta: float) -> void:
	_drive(pname, rig.get(pname), v + _av(a, pname), delta)

func _weighted(w: Dictionary) -> String:
	var total := 0.0
	for key in w:
		total += float(w[key])
	var r := randf() * total
	for key in w:
		r -= float(w[key])
		if r <= 0.0:
			return str(key)
	return str(w.keys()[0])

# ---------------- Emergence ----------------
func _emergence(delta: float) -> bool:
	if emerged:
		return true
	var gm := get_node_or_null("/root/Game")
	if not emerge_started:
		if gm != null and gm.get("intro") == true:
			body.visible = false
			tail.visible = false
			return false
		emerge_started = true
		body.visible = true
		tail.visible = true
		emerge_t = 0.0
	emerge_t += delta
	var u := clampf(emerge_t / EMERGE_TIME, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - u, 3.0)
	emerge_lift = -EMERGE_DEPTH * (1.0 - e)
	emerge_pitch = 14.0 * (1.0 - e)
	tail.position = tail_rest + Vector3(0, emerge_lift, 0)
	if emerge_t > 0.3 and not em_splash_a:
		em_splash_a = true
		_surf(1.0)
		_shake(0.6, 90.0)
	if emerge_t > 1.1 and not em_splash_b:
		em_splash_b = true
		_surf(0.8)
		_shake(0.4, 90.0)
	if u >= 1.0:
		emerged = true
		emerge_lift = 0.0
		emerge_pitch = 0.0
		tail.position = tail_rest
		play_roar(1.1)
	return true

func _surf(amount: float) -> void:
	var fx := get_node_or_null("/root/Fx")
	if fx == null:
		return
	for i in 4:
		fx.splash(k.global_position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)), amount)

# ---------------- Idle behaviours ----------------
func _idle(delta: float, free: bool) -> void:
	if not free:
		idle_in = maxf(idle_in, 2.0)
		return
	idle_in -= delta
	if idle_in > 0.0:
		return
	idle_in = randf_range(3.5, 8.0)
	var w := {"look": 1.0, "sniff": 0.7, "growl": 0.6, "flex": 0.6, "twitch": 0.5, "flick": 0.7}
	match personality:
		"aggressive": w.growl = 1.8; w.flex = 1.6
		"cautious": w.look = 2.2; w.twitch = 1.2
		"erratic": w.twitch = 2.5; w.flick = 1.5
		"territorial": w.look = 1.5; w.growl = 1.4
		"defensive": w.look = 1.5; w.sniff = 1.2
	if plan == "fast":
		w.twitch = float(w.twitch) * 1.6
	_idle_play(_weighted(w))

func _idle_play(kind: String) -> void:
	match kind:
		"look":
			var s := [-1.0, 1.0].pick_random() as float
			_play([[{"head": Vector3(-4, 38.0 * s, 4.0 * s), "neck": Vector3(0, 18.0 * s, 0),
					"torso": Vector3(0, 8.0 * s, 0)}, 0.8],
				[{"head": Vector3(-6, -30.0 * s, -3.0 * s), "neck": Vector3(0, -14.0 * s, 0)}, 1.1], [{}, 0.7]])
		"sniff":
			var sp := {"neck": Vector3(22, 0, 0), "head": Vector3(26, 0, 0), "jaw": Vector3(-6, 0, 0), "lift": Vector3(0, -0.3, 0)}
			var sp2 := _with(sp, "head", Vector3(32, 0, 0))
			_play([[sp, 0.6, "in"], [sp2, 0.14], [sp, 0.14], [sp2, 0.14], [sp, 0.5], [{}, 0.8]])
		"growl":
			var gp := {"neck": Vector3(10, 0, 0), "head": Vector3(14, 0, 0), "jaw": Vector3(-26, 0, 0),
				"torso": Vector3(6, 0, 0), "tremble": Vector3(0.7, 0, 0)}
			_sym(gp, "shoulder", Vector3(14, 0, 14))
			_play([[gp, 0.5], [gp, 1.4], [{}, 0.7]])
		"flex":
			var fp := {"torso": Vector3(4, 0, 0), "head": Vector3(8, 0, 0)}
			_sym(fp, "shoulder", Vector3(36, 0, 28))
			_sym(fp, "elbow", Vector3(70, 0, 0))
			_play([[fp, 0.5], [fp, 0.5], [{}, 0.7]])
		"twitch":
			_play([[{"head": Vector3(0, 26, 6)}, 0.07, "snap"],
				[{"head": Vector3(-6, -22, -5), "jaw": Vector3(-16, 0, 0)}, 0.07, "snap"],
				[{"head": Vector3(4, 12, 0)}, 0.08], [{}, 0.4]])
		"flick":
			_play([[{"tail": Vector3(0, 28, 0)}, 0.18], [{"tail": Vector3(0, -30, 0)}, 0.22], [{}, 0.6]])

func _twitch(delta: float, off: bool) -> Vector3:
	var amt := float(st.twitch)
	if amt <= 0.0 or off:
		tw_cur = tw_cur.lerp(Vector3.ZERO, clampf(delta * 8.0, 0.0, 1.0))
		return tw_cur
	tw_in -= delta
	if tw_in <= 0.0:
		tw_in = randf_range(0.4, 2.2) / (0.5 + amt)
		tw_tgt = Vector3(randf_range(-8, 8), randf_range(-22, 22), randf_range(-6, 6)) * amt if randf() < 0.6 else Vector3.ZERO
	tw_cur = tw_cur.lerp(tw_tgt, clampf(delta * 14.0, 0.0, 1.0))
	return tw_cur

func _watch_player(delta: float) -> void:
	taunt_cd = maxf(taunt_cd - delta, 0.0)
	var pl = k.get("real_player")
	if pl == null or not is_instance_valid(pl):
		return
	if pl.get("dead") == true and not pl_dead_seen:
		pl_dead_seen = true
		play_roar(2.0)
		return
	var dn = pl.get("dyn")
	var is_down := false
	if dn != null:
		var dv = dn.get("down")
		is_down = dv != null and float(dv) > 0.0
	if is_down and not pl_down_seen and taunt_cd <= 0.0 and act_dur <= 0.0:
		play_taunt()
		taunt_cd = 10.0
	pl_down_seen = is_down

# ---------------- Per frame ----------------
func _process(delta: float) -> void:
	if not is_instance_valid(k) or rig.is_empty() or delta <= 0.0:
		return
	delta = minf(delta, 0.05)
	if not _emergence(delta):
		return
	t += delta
	_advance_act(delta)
	var a := act_cur

	var enraged: bool = k.get("enraged") == true
	if enraged and not was_enraged:
		play_roar(1.2)
	was_enraged = enraged
	_watch_player(delta)

	var dead: bool = fallen or k.get("dead") == true
	var down: bool = _num("down_time", 0.0) > 0.0 or k.get("held") == true
	var stunned := _num("stun_time", 0.0) > 0.0
	var acting := act_dur > 0.0
	var sname := _state_name()
	var fleeing := sname == "FLEE" or sname == "RETREAT"
	var hp := _health_frac()
	var hurt := clampf((0.45 - hp) / 0.45, 0.0, 1.0)
	var gd = k.get("g")
	var limp := gd is Dictionary and (gd.get("injuries", {}) as Dictionary).has("limp")
	var limp_amt := 1.0 if limp else hurt * 0.7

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
	var lag := -gap

	var hv := Vector2(k.velocity.x, k.velocity.z).length()
	var spd := maxf(_num("speed", 4.0), 0.5)
	var target_w := 0.0 if dead or down else clampf(hv / (spd * 0.6), 0.0, 1.0)
	walk_w = move_toward(walk_w, target_w, delta * 2.5)
	var run_t := 0.0 if dead or down else clampf((hv - spd * 1.5) / maxf(spd * 1.6, 1.0), 0.0, 1.0)
	run_s = move_toward(run_s, run_t, delta * 3.0)
	var sd := _num("step_distance", 0.0)
	var stride := maxf(_num("stride", 8.0), 0.1)
	if sd + 0.01 < last_sd:
		steps += 1
	last_sd = sd
	if not dead and not down:
		shuffle += absf(turn) * 2.0
	var phase := (float(steps) + clampf(sd / stride, 0.0, 1.0)) * PI + shuffle
	var w := maxf(walk_w, clampf(absf(turn_rate) / 1.2, 0.0, 0.6) * (0.0 if dead or down else 1.0))
	var beat := floori(phase / PI)
	if beat != last_beat:
		last_beat = beat
		_footfall(w, beat)

	dip_v += (-dip * 70.0 - dip_v * 11.0) * delta
	dip += dip_v * delta

	_idle(delta, not dead and not down and not stunned and not acting and w < 0.2 and not fleeing
		and not (k.has_method("is_winding_up") and k.is_winding_up()))

	eye_boost = move_toward(eye_boost, 0.8 if enraged else 0.0, delta * 1.2)
	var breath := sin(t * TAU * float(st.breath) * (1.6 if enraged else 1.0) * (1.0 + hurt * 0.6))
	var idle := 1.0 - w
	var crouch := float(st.crouch) * (0.4 + 0.6 * w) + run_s * 0.5 + (0.35 if fleeing else 0.0) + hurt * 0.3
	var sway := float(st.sway)
	var tremble := float(_av(a, "tremble").x) + (0.35 if enraged else 0.0)
	var jit := Vector3(sin(t * 41.0), sin(t * 37.0 + 1.3), sin(t * 29.0 + 2.1)) * tremble * 1.5
	var dazed := Vector3.ZERO
	if stunned and not dead:
		dazed = Vector3(sin(t * 3.0) * 4.0, sin(t * 2.3) * 8.0, sin(t * 3.7) * 6.0)

	if hurt > 0.4 and not dead and not acting:
		shudder_in -= delta
		if shudder_in <= 0.0:
			shudder_in = randf_range(4.0, 9.0)
			_play([[{"tremble": Vector3(1.4, 0, 0), "torso": Vector3(-6, 0, 0), "jaw": Vector3(-14, 0, 0)}, 0.2],
				[{"tremble": Vector3(1.0, 0, 0)}, 0.6], [{}, 0.5]])

	var root: Node3D = rig.root
	var rest: Vector3 = root.get_meta("rest")
	var bob := (absf(sin(phase)) - 0.6) * float(st.bob) * w
	var lift: Vector3 = _av(a, "lift")
	lift.y += emerge_lift
	var shift := sin(phase) * sway * 0.05 * w
	root.position = rest + Vector3(shift, bob + dip - crouch * 0.7 + breath * 0.05 * (1.0 + hurt), 0) + lift
	var und := sin(phase) * float(st.wave) * 0.5 * w + sin(t * 0.6) * float(st.wave) * 0.25 * idle
	var limp_roll := (5.0 if limp_side == "_l" else -5.0) * limp_amt * w * (0.5 + 0.5 * sin(phase))
	root.rotation = Vector3(
		deg_to_rad(-float(st.lean) * w - dip * 3.0 - run_s * 12.0 + emerge_pitch),
		lag + deg_to_rad(und if plan == "aquatic" else sin(phase) * float(st.twist) * 0.4 * w),
		deg_to_rad(sin(phase) * sway * w + sin(t * 0.5) * 1.2 * idle + limp_roll))

	for side in ["_l", "_r"]:
		var off := 0.0 if side == "_l" else PI
		var swing := cos(phase + off)
		var raise := maxf(0.0, -sin(phase + off))
		var leg_w := w * (0.6 if plan == "aquatic" else 1.0)
		var weak: bool = str(side) == limp_side and limp_amt > 0.0
		var side_mul: float = 1.0 - (0.45 * limp_amt if weak else 0.0)
		var hx := swing * float(st.swing) * (1.0 + 0.45 * run_s) * leg_w * side_mul + crouch * 18.0
		var kb := raise * float(st.knee) * (1.0 + 0.3 * run_s) * leg_w * side_mul + crouch * 30.0
		var kx := kb if digi else -kb
		var ax := (-kb * 0.8 - crouch * 4.0) if digi else 0.0
		_pose("hip" + side, Vector3(hx, 0, 0), a, delta)
		_pose("knee" + side, Vector3(kx, 0, 0), a, delta)
		var total := hx + kx + ax + _av(a, "hip" + side).x + _av(a, "knee" + side).x
		if digi:
			_pose("ankle" + side, Vector3(ax, 0, 0), a, delta)
			total += _av(a, "ankle" + side).x
		_pose("foot" + side, Vector3(-total * 0.85, 0, 0), a, delta)

	_pose("torso", Vector3(breath * 1.6 * (1.0 + hurt) + jit.x - hurt * 8.0 + dazed.x * 0.5,
		-sin(phase) * float(st.twist) * w + jit.y + dazed.y * 0.6,
		sin(t * 0.4) * 1.2 * idle + jit.z + dazed.z * 0.5), a, delta)

	for side in ["_l", "_r"]:
		var off2 := PI if side == "_l" else 0.0
		var s2 := -1.0 if side == "_l" else 1.0
		var swing2 := cos(phase + off2)
		var sh := Vector3(swing2 * float(st.arms) * w - run_s * 30.0 + breath * 2.0 + sin(t * 0.7 + off2) * 2.0 * idle,
			0, s2 * (2.0 + breath * 1.0 + sway * 0.4 * w * sin(phase) + hurt * 5.0))
		_pose("shoulder" + side, sh, a, delta)
		_pose("elbow" + side, Vector3(6.0 + maxf(0.0, swing2) * 12.0 * w + run_s * 25.0, 0, 0), a, delta)

	_track(delta, dead or down or stunned)
	var head_bob := -dip * 6.0 - bob * 4.0 + breath * 2.0
	if plan == "fast":
		head_bob *= 0.3
	var counter := -und * 0.7 if plan == "aquatic" else 0.0
	var tw := _twitch(delta, dead or acting or stunned)
	var jaw_open := 3.0 + (breath * 0.5 + 0.5) * 4.0 + hurt * 10.0 + run_s * 16.0 + (6.0 if enraged else 0.0)
	_pose("neck", Vector3(rad_to_deg(head_pitch) * 0.35 + float(st.lean) * w * 0.5 - hurt * 6.0 + run_s * 8.0,
		rad_to_deg(head_yaw) * 0.4 + counter * 0.5 + dazed.y * 0.4, dazed.z * 0.3), a, delta)
	_pose("head", Vector3(rad_to_deg(head_pitch) * 0.65 + head_bob - hurt * 10.0 - run_s * 10.0 + tw.x + jit.x * 1.5 + dazed.x,
		rad_to_deg(head_yaw) * 0.6 + counter * 0.5 + tw.y + jit.y + dazed.y, tw.z + jit.z + dazed.z), a, delta)
	_pose("jaw", Vector3(-(jaw_open + jit.x * 2.0), 0, 0), a, delta)

	var tends: Array = rig.get("tendrils", [])
	var drag := clampf(hv * 1.2, 0.0, 30.0)
	for i in tends.size():
		var pair: Array = tends[i]
		var ph := t * 1.9 + float(i) * 0.9
		_drive("tendril_%d_a" % i, pair[0],
			Vector3(sin(ph) * 9.0 + drag + jaw_open * 0.6, -turn_rate * 10.0, sin(ph * 0.6) * 6.0), delta)
		_drive("tendril_%d_b" % i, pair[1],
			Vector3(sin(ph - 0.8) * 14.0 + drag * 0.7, -turn_rate * 8.0, sin(ph * 0.7) * 8.0), delta)

	tail_lag = lerpf(tail_lag, -turn_rate * 0.45, clampf(delta * 2.0, 0.0, 1.0))
	var n := segs.size()
	var tail_a: Vector3 = _av(a, "tail")
	for i in n:
		var seg: Node3D = segs[i]
		var f := float(i + 1) / float(n)
		var wave_amp := float(st.wave) * (0.6 + 0.4 * w) * (0.5 + f)
		var wave := sin(t * (1.3 if plan == "aquatic" else 0.8) + phase * 0.5 - float(i) * 0.9) * wave_amp
		var yaw_deg := wave + rad_to_deg(tail_lag) * f * 0.8
		var pitch := float(st.tail_sag) * (1.0 - 0.5 * w) * (1.0 + hurt * 0.6) - dip * 4.0 * f + bob * 3.0 - run_s * 10.0 * f
		var r := Vector3(pitch, yaw_deg, 0) + tail_a
		if i == 0:
			r.y += rad_to_deg(lag)
		_drive("tail_%d" % i, seg, r, delta)

	_update_looks(delta, dead, hp)

func _update_looks(delta: float, dead: bool, hp: float) -> void:
	if eye_mat != null:
		var flick := 1.0 + sin(t * 23.0) * 0.08
		var energy := 0.0 if dead else (1.2 + 2.6 * eye_boost + (1.0 - hp) * 0.6) * flick
		eye_mat.set_shader_parameter("emission_energy", energy)
	var dmg := 1.0 - hp
	if absf(dmg - dmg_shown) > 0.02:
		dmg_shown = dmg
		for m in mats:
			if m is ShaderMaterial:
				m.set_shader_parameter("damage", dmg)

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
