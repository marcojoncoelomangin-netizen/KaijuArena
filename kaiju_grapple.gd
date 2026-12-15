class_name KaijuGrapple
extends Node

## Kaiju physical combat: grabs, bites, drags, shoves and attacks on a fallen Jaeger.
## Anatomy (from the genome's species) decides what each kaiju can do. Every hold is short and
## escapable, so the player is never locked in a long unavoidable sequence.
## Visuals go through _anim(): it uses the rigged animator when the model provides one.

# What each body plan is good at (0 = can't). arms: grab/pin/shove, jaws: bite/drag/maul.
const ANATOMY := {
	"brute":     {"arms": 1.0, "jaws": 0.5, "pounce": 0.0},
	"stalker":   {"arms": 0.4, "jaws": 1.0, "pounce": 1.0},
	"spitter":   {"arms": 0.3, "jaws": 0.7, "pounce": 0.0},
	"leviathan": {"arms": 0.2, "jaws": 0.9, "pounce": 0.0},
	"wraith":    {"arms": 0.4, "jaws": 0.9, "pounce": 1.0},
	"colossus":  {"arms": 1.0, "jaws": 0.6, "pounce": 0.0},
}
# windup, reach (x slam range), damage (x slam damage), force (x mass), hold seconds
const MOVES := {
	"grab":  {"windup": 0.7, "reach": 0.9, "dmg": 0.35, "force": 0.2, "hold": 3.0},
	"bite":  {"windup": 0.55, "reach": 0.8, "dmg": 0.9, "force": 0.3, "hold": 0.0},
	"drag":  {"windup": 0.6, "reach": 0.8, "dmg": 0.5, "force": 0.3, "hold": 1.8},
	"shove": {"windup": 0.4, "reach": 1.0, "dmg": 0.3, "force": 0.85, "hold": 0.0},
	"pin":   {"windup": 0.5, "reach": 1.1, "dmg": 0.3, "force": 0.4, "hold": 2.2},
	"maul":  {"windup": 0.45, "reach": 1.1, "dmg": 1.1, "force": 0.3, "hold": 0.0},
}
const COOLDOWN := 5.0
const IMMUNE_AFTER := 1.8        # the Jaeger can't be re-grabbed straight after escaping
const TICK := 0.5
const ESCAPE_NEED := 1.0

var k: CharacterBody3D
var anat := {}
var kind := ""
var phase := ""                  # "windup", "hold", ""
var t := 0.0
var hold_left := 0.0
var tick_t := 0.0
var escape := 0.0
var last_dir := 0.0
var cd := 2.0
var immune := 0.0
var drag_dir := Vector3.ZERO

func setup(kaiju: CharacterBody3D) -> void:
	k = kaiju
	var sp: String = kaiju.g.get("species", "brute")
	anat = ANATOMY.get(sp, ANATOMY.brute).duplicate()
	# A rigged model may describe its own anatomy
	var plan = kaiju.g.get("anatomy", null)
	if plan is Dictionary:
		anat.merge(plan, true)

func active() -> bool:
	return phase != ""

func holding() -> bool:
	return phase == "hold"

func winding_up() -> bool:
	return phase == "windup"

func _player() -> Node:
	return k.real_player

func tick_timers(delta: float) -> void:
	cd = maxf(cd - delta, 0.0)
	immune = maxf(immune - delta, 0.0)

# ---------- Choice ----------
## Called from the kaiju's attack selection. Returns true if a physical move started.
func choose(distance: float) -> bool:
	if cd > 0.0 or active():
		return false
	var p: Node = _player()
	if p == null or p.dead or k.target != p:
		return false
	var down: bool = p.dyn.down > 0.0
	var opts := {}
	var close: bool = distance <= k.attack_range * 1.1
	if down and distance <= k.attack_range * 1.3:
		# A fallen Jaeger is the moment every kaiju waits for
		if anat.arms >= 0.6:
			opts["pin"] = anat.arms * 2.0
		if anat.jaws >= 0.5:
			opts["maul"] = anat.jaws * 2.0
	elif close and immune <= 0.0:
		if anat.arms >= 0.6:
			opts["grab"] = anat.arms * 0.6
		if anat.arms >= 0.3:
			opts["shove"] = anat.arms * 0.5
		if anat.jaws >= 0.5:
			opts["bite"] = anat.jaws * 0.7
		if anat.jaws >= 0.85:
			opts["drag"] = anat.jaws * 0.35
		# Off-balance Jaegers invite a shove to finish the job
		if p.dyn.bal >= JaegerDynamics.Bal.UNSTEADY and opts.has("shove"):
			opts["shove"] *= 2.5
	if opts.is_empty():
		return false
	# Physical moves compete with the normal attacks rather than replacing them
	var total := 0.0
	for o in opts:
		total += float(opts[o])
	if not down and randf() > clampf(total / 2.0, 0.15, 0.55):
		return false
	var r := randf() * total
	for o in opts:
		r -= float(opts[o])
		if r <= 0.0:
			_start(o)
			return true
	return false

func _start(m: String) -> void:
	kind = m
	phase = "windup"
	t = float(MOVES[m].windup)
	escape = 0.0
	k.enter_grapple()
	_anim("windup", m, t)

# ---------- Per frame (kaiju State.GRAPPLE) ----------
## Returns the kaiju's desired velocity.
func tick(delta: float, dir: Vector3, distance: float) -> Vector3:
	var p: Node = _player()
	if p == null or p.dead:
		_finish(false)
		return Vector3.ZERO
	t -= delta
	if phase == "windup":
		if kind == "shove" or kind == "bite":
			return dir * k.speed * 0.6           # stepping in
		if t <= 0.0:
			_strike(p, distance)
		return Vector3.ZERO
	if phase == "hold":
		return _tick_hold(p, delta)
	return Vector3.ZERO

func _strike(p: Node, distance: float) -> void:
	var mv: Dictionary = MOVES[kind]
	var dmg: float = k.attack_damage * float(mv.dmg)
	_anim("strike", kind, 0.0)
	var needs_down := kind == "pin" or kind == "maul"
	if distance > k.attack_range * float(mv.reach) * 1.25 or (needs_down and p.dyn.down <= 0.0):
		_finish(true)                           # whiffed; it's left exposed
		return
	var res: String = k._hurt(p, dmg, false, kind)
	if res == "parry" or (p.evade_timer > 0.0 and not needs_down):
		_finish(true)
		return
	ImpactFx.sound("crunch" if kind in ["bite", "maul", "drag"] else "thud", p.global_position, 1.0)
	if float(mv.hold) > 0.0 and not p.dead:
		phase = "hold"
		hold_left = float(mv.hold)
		tick_t = TICK
		p.dyn.held = true
		drag_dir = (k.global_position - p.global_position).normalized()
		drag_dir.y = 0.0
		var msg := {
			"grab": "GRABBED! Alternate A/D and hammer Q/E to break free",
			"drag": "JAWS LOCKED! It's dragging us: alternate A/D, hammer Q/E",
			"pin": "PINNED DOWN! Mash SPACE, hammer Q/E to throw it off",
		}
		p.crew.chatter.emit("DANGER", msg.get(kind, "HELD!"), Color(1.0, 0.35, 0.25))
	else:
		_finish(false)

func _tick_hold(p: Node, delta: float) -> Vector3:
	hold_left -= delta
	tick_t -= delta
	if kind == "pin":
		p.dyn.down = maxf(p.dyn.down, 0.3)          # stays down until the pin ends
	var strength: float = clampf(p.melee.ratio(k), 0.3, 2.0)
	# Escape inputs: alternating A/D, punches, and (when pinned) SPACE
	var dir := Input.get_axis("move_left", "move_right")
	if dir != 0.0 and signf(dir) != signf(last_dir):
		escape += 0.11 * strength
		last_dir = dir
	for side in ["left", "right"]:
		if Input.is_action_just_pressed("punch_" + side) and p.arm_factor(side) > 0.0:
			escape += 0.16 * strength * p.arm_factor(side)
			k.take_damage(p.punch_damage * 0.4, false, "punch")
			ImpactFx.fluid(k.global_position + Vector3(0, 5.0 * k.mesh.scale.y, 0), 0.5)
	if kind == "pin" and Input.is_action_just_pressed("dash"):
		escape += 0.14 * strength
	if p.dyn.bracing:
		escape += 0.1 * delta

	if tick_t <= 0.0:
		tick_t = TICK
		var mv: Dictionary = MOVES[kind]
		p.take_damage(k.attack_damage * float(mv.dmg) * 0.35, false, kind)
		p.dyn.lose_balance(6.0)
		p.crew.on_hit(2.0)
	var out := Vector3.ZERO
	if kind == "drag":
		# Backs off, hauling the Jaeger through the water
		out = -drag_dir * k.speed * 0.7
		p.global_position += Vector3(out.x, 0.0, out.z) * delta
	if p.dead or p.crew_lost:
		_finish(false)
	elif escape >= ESCAPE_NEED:
		_escaped(p)
	elif hold_left <= 0.0:
		_release(p)
	return out

func _escaped(p: Node) -> void:
	p.crew.chatter.emit("COMBAT", "BROKE FREE!", Color(0.6, 1.0, 0.6))
	p.dyn.gain_balance(25.0)
	k.apply_stun(0.6)
	_finish(true)

## The hold ran its course: the kaiju flings the Jaeger away (grab/drag) or lets up (pin)
func _release(p: Node) -> void:
	if kind == "grab" or kind == "drag":
		p.dyn.held = false
		p.dyn.take_impact(k.mass * 0.9, k.global_position, "throw")
		p.crew.chatter.emit("DANGER", "THROWN!", Color(1.0, 0.4, 0.25))
	_finish(false)

func abort() -> void:
	if active():
		_finish(true)

func _finish(exposed: bool) -> void:
	var p: Node = _player()
	if phase == "hold" and p != null:
		p.dyn.held = false
		immune = IMMUNE_AFTER
	phase = ""
	kind = ""
	cd = COOLDOWN * float(k.mood_cd)
	_anim("reset", "", 0.0)
	k.exit_grapple(exposed)

## Abort if the kaiju is staggered/knocked about mid-move
func on_kaiju_hit(heavy: bool) -> void:
	if phase == "hold" and heavy:
		var p: Node = _player()
		if p != null:
			p.crew.chatter.emit("COMBAT", "It let go!", Color(0.6, 1.0, 0.6))
		_finish(true)

# ---------- HUD ----------
func hud_prompt() -> Array:
	if phase == "windup":
		return ["INCOMING %s: tap RMB to parry, SPACE to evade" % kind.to_upper(), -1.0]
	if phase == "hold":
		var how := "mash SPACE / hammer Q/E" if kind == "pin" else "alternate A/D, hammer Q/E"
		return ["%s! %s" % [{"grab": "GRABBED", "drag": "DRAGGED", "pin": "PINNED"}.get(kind, "HELD"), how],
			clampf(escape / ESCAPE_NEED, 0.0, 1.0)]
	return ["", -1.0]

# ---------- Visuals ----------
## Prefers the rigged animator; otherwise a minimal whole-body pose so moves still read.
func _anim(what: String, move: String, time: float) -> void:
	var anim := k.get_node_or_null("Animator")
	match what:
		"windup":
			if anim != null and anim.has_method("play_windup"):
				anim.play_windup(move, time)
				return
			var tw: Tween = k._new_pose_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
			tw.tween_property(k.mesh, "rotation:x", deg_to_rad(-18.0 if move != "pin" else -35.0), time)
			tw.tween_property(k.mesh, "position:y", k.mesh_rest.y - 1.0, time)
			k.flash_mat.albedo_color = Color(1.0, 0.3, 0.0, 0.35)
		"strike":
			if anim != null and anim.has_method("play_strike"):
				anim.play_strike(move)
				return
			var tw2: Tween = k._new_pose_tween()
			tw2.tween_property(k.mesh, "rotation:x", deg_to_rad(-30.0), 0.08)
		_:
			k.flash_mat.albedo_color = Color(1, 0, 0, 0)
			if anim != null and anim.has_method("play_idle"):
				anim.play_idle()
				return
			k._reset_pose()
