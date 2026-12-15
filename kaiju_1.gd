extends CharacterBody3D

signal health_changed(current: float, maximum: float)

enum State { CHASE, WINDUP, CHARGE, RECOVER, RETREAT, BRACE, FLEE, GRAPPLE }
enum Attack { SLAM, SWEEP, CHARGE, SPIT }

# Quick Fight testing: force a species or personality ("" = random)
const QUICK_FIGHT_SPECIES := ""
const QUICK_FIGHT_PERSONALITY := ""

const ATTACK_NAMES := ["slam", "sweep", "charge", "spit"]
# Push behind each attack per unit of kaiju mass (1.0 mass = a baseline Jaeger)
const ATTACK_FORCE := {"slam": 0.55, "sweep": 0.75, "charge": 0.95, "spit": 0.08,
	"grab": 0.2, "bite": 0.3, "drag": 0.3, "shove": 0.85, "pin": 0.4, "maul": 0.3}
const CRIT_RADIUS := 1.7
const CRIT_LIFE := 5.0
const MAX_CRITS := 2
# Spots on the body, in the mesh's local space (the kaiju faces -Z)
const CRIT_SPOTS := [
	Vector3(0, 2.0, -3.1), Vector3(0, 6.2, -1.6), Vector3(3.1, 0.0, -0.5),
	Vector3(-3.1, 0.0, -0.5), Vector3(0, 1.0, 3.1), Vector3(0, -3.0, -2.9),
]

@export_group("Movement")
@export var speed := 4.0
@export var run_speed := 9.0
@export var acceleration := 6.0
@export var turn_speed := 5.0
@export var gravity := 20.0
@export var stride := 8.0

@export_group("Slam Attack")
@export var attack_range := 9.0
@export var attack_damage := 15.0
@export var windup_time := 0.8
@export var recover_time := 0.7

@export_group("Tail Sweep")
@export var sweep_range := 16.0
@export var sweep_damage := 25.0
@export var sweep_windup_time := 1.1
@export var sweep_recover_time := 1.2

@export_group("Charge")
@export var charge_min := 14.0
@export var charge_max := 45.0
@export var charge_speed := 22.0
@export var charge_damage := 20.0
@export var charge_windup := 0.9
@export var charge_recover := 1.5
@export var charge_hit_range := 7.0

@export_group("Acid Spit")
@export var spit_min := 15.0
@export var spit_max := 60.0
@export var spit_damage := 12.0
@export var spit_speed := 30.0
@export var spit_windup := 0.9
@export var spit_recover := 0.9
@export var spit_hit_radius := 4.5

@export_group("Behaviour")
@export var attack_cooldown := 2.0
@export var retreat_time := 1.5
@export var retreat_cooldown := 4.0
@export var boat_notice_range := 40.0
@export var territory_radius := 38.0
@export var show_name_tag := false

# ---------- Identity ----------
var g := {}
var display_name := "Kaiju"
var health := 200.0
var max_health := 200.0
var retreat_chance := 0.4
var escape_chance := 0.3
var flee_threshold := 0.2
var can_escape := true
var damage_by_kind := {}          # raw damage taken per damage type (used for adaptation in 13B)
var crit_hits := 0
var mass := 1.0                   # relative to a baseline Jaeger; drives knockback both ways

# ---------- State ----------
var state := State.CHASE
var attack_kind: int = Attack.SLAM
var last_attack := -1
var attack_counts := {Attack.SLAM: 0, Attack.SWEEP: 0, Attack.CHARGE: 0, Attack.SPIT: 0}
var state_timer := 0.0
var attack_timer := 0.0
var retreat_timer := 0.0
var flee_cd := 0.0
var flee_tries := 0
var brace_cd := 0.0
var hit_timer := 0.0
var since_hit := 99.0
var provoked_time := 0.0
var recent_damage := 0.0
var regen_acc := 0.0
var strafe_dir := 1.0
var strafe_timer := 0.0
var step_distance := 0.0
var last_pos := Vector3.ZERO
var home_pos := Vector3.ZERO
var dead := false
var escaping := false
var enraged := false
var has_regen := false
var mood := "steady"
var mood_timer := 0.0
var mood_speed := 1.0
var mood_cd := 1.0
var spines_seen := false
var regen_seen := false

var real_player: Node3D
var target: Node3D
var scav_box: Node3D = null
var aggro_player := false
var boat_target: Node3D = null
var boat_time := 0.0
var decide_timer := 1.0
var distraction: Node3D = null
var distraction_time := 0.0

var flash_mat := StandardMaterial3D.new()
var pose_tween: Tween
var mesh_rest := Vector3.ZERO
var charge_dir := Vector3.ZERO
var charge_time := 0.0
var charge_hit := false
var projectiles: Array = []
var crits: Array = []
var crit_spots: Array = []         # anchor nodes on the model's moving parts
var anim: KaijuAnimator
var crit_timer := 4.0

var burn_time := 0.0
var burn_dps := 0.0
var burn_tick := 0.0
var stun_time := 0.0
var down_time := 0.0              # knocked off its feet by the Jaeger
var down_side := 1.0
var held := false                 # in the Jaeger's grip
var grapple: KaijuGrapple         # grabs, bites, pins (kaiju_grapple.gd)
var fire: CPUParticles3D

@onready var mesh: MeshInstance3D = $MeshInstance3D
@onready var tail: Node3D = $TailPivot

func _ready() -> void:
	add_to_group("kaiju")
	GameState.arena_kaiju = self
	real_player = get_tree().get_first_node_in_group("player")
	target = real_player
	can_escape = not GameState.arena_scav

	var power := 1.0
	if GameState.arena_active:
		power = GameState.arena_power
		g = GameState.arena_genome.duplicate(true)
		if g.is_empty():
			g = KaijuGenome.generate(power)
		display_name = "%s  [CAT %s]" % [g.name, GameState.category_text(power)]
	else:
		g = KaijuGenome.generate(1.0, 0, QUICK_FIGHT_SPECIES, QUICK_FIGHT_PERSONALITY)
		display_name = "%s  [%s]" % [g.name, g.designation]

	_apply_genome(power)
	grapple = KaijuGrapple.new()
	add_child(grapple)
	grapple.setup(self)
	max_health = health
	health = maxf(max_health * float(g.get("health_frac", 1.0)), max_health * 0.05)

	last_pos = global_position
	home_pos = global_position
	attack_timer = attack_cooldown
	mesh_rest = mesh.position
	if g.personality == "erratic":
		_pick_mood()

	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.albedo_color = Color(1, 0, 0, 0)
	for m in find_children("*", "MeshInstance3D", true, false):
		m.material_overlay = flash_mat

	if show_name_tag:
		var tag := Label3D.new()
		tag.name = "NameTag"
		tag.text = display_name
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.no_depth_test = true
		tag.fixed_size = true
		tag.pixel_size = 0.0015
		tag.modulate = Color(1, 0.4, 0.3)
		tag.position = Vector3(0, 11.0 * mesh.scale.y, 0)
		add_child(tag)

func _apply_genome(power: float) -> void:
	var sc: float = clampf(pow(power, 0.35) * float(g.body_size), 0.7, 2.3)
	var dm: float = pow(power, 0.6) * float(g.damage_mult)
	health = 200.0 * power * float(g.health_mult)

	attack_damage *= dm
	sweep_damage *= dm
	charge_damage *= dm
	spit_damage *= dm

	var sp: float = g.speed_mult
	speed *= sp
	run_speed *= sp
	charge_speed *= lerpf(1.0, sp, 0.5)
	acceleration *= lerpf(1.0, sp, 0.7)

	attack_range *= sc
	sweep_range *= sc
	charge_hit_range *= sc
	stride *= sc
	attack_cooldown *= float(g.cooldown_mult) * lerpf(1.25, 0.75, float(g.aggression))

	retreat_chance = g.retreat_chance
	escape_chance = g.escape_chance
	flee_threshold = g.flee_threshold
	has_regen = g.specials.has("regen")
	var inj: Dictionary = g.get("injuries", {})
	if inj.has("limp"):
		speed *= 0.85
		run_speed *= 0.85
	if inj.has("cracked_hide"):
		for k in ["punch", "blade", "cannon"]:
			g.resist[k] = maxf(float(g.resist.get(k, 0.0)) - 0.1, 0.0)
	if inj.has("scorched"):
		attack_cooldown *= 1.15
	attack_cooldown *= lerpf(1.0, 0.9, float(g.get("intelligence", 0.0)))   # smarter kaiju recover faster

	crit_spots = KaijuModel.build(mesh, tail, g)   # procedural body; weak points sit on its parts
	anim = KaijuAnimator.attach(self, mesh, tail)
	mesh.scale = Vector3.ONE * sc
	mass = pow(sc, 2.2)
	tail.scale = Vector3.ONE * sc
	tail.position *= sc
	var col: CollisionShape3D = $CollisionShape3D
	var cap := col.shape.duplicate() as CapsuleShape3D
	cap.radius *= sc
	cap.height *= sc
	col.shape = cap
	position.y += (sc - 1.0) * 7.0

# ---------- Queries used by other scripts ----------
func is_winding_up() -> bool:
	return state == State.WINDUP or state == State.CHARGE or grapple.winding_up()

## Name of the attack being telegraphed (for parry prompts)
func incoming_kind() -> String:
	if grapple.active():
		return grapple.kind
	return ATTACK_NAMES[attack_kind]

func enter_grapple() -> void:
	state = State.GRAPPLE

func exit_grapple(_exposed: bool) -> void:
	if state == State.GRAPPLE:
		_enter(State.RECOVER)

func behaviour_text() -> String:
	var bits: Array = [KaijuGenome.PERSONALITIES[g.personality].label]
	if g.personality == "erratic" and mood != "steady":
		bits.append(mood)
	if state == State.BRACE:
		bits.append("bracing")
	if state == State.FLEE:
		bits.append("FLEEING")
	if down_time > 0.0:
		bits.append("DOWN")
	if held:
		bits.append("HELD")
	if enraged:
		bits.append("ENRAGED")
	if not g.mutations.is_empty():
		bits.append("%d mutation%s" % [g.mutations.size(), "" if g.mutations.size() == 1 else "s"])
	return ", ".join(bits)

func _valid(n: Node) -> bool:
	return n != null and is_instance_valid(n) and not bool(n.get("dead"))

func _victims() -> Array:
	var out: Array = [real_player]
	for b in get_tree().get_nodes_in_group("boats"):
		if _valid(b):
			out.append(b)
	if _valid(scav_box):
		out.append(scav_box)
	return out

func _aim_point(n: Node3D) -> Vector3:
	return n.global_position + Vector3(0, 4.0 if n == real_player else 1.5, 0)

# ---------- Main loop ----------
func _physics_process(delta: float) -> void:
	if Game.intro:
		return
	if real_player == null or dead or escaping or real_player.dead:
		return

	_update_projectiles(delta)
	_tick_status(delta)
	if dead:
		return
	_tick_timers(delta)
	_tick_crits(delta)

	if stun_time > 0.0 or down_time > 0.0 or held:
		velocity.x = move_toward(velocity.x, 0.0, 40.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 40.0 * delta)
		if not is_on_floor():
			velocity.y -= gravity * delta
		move_and_slide()
		return

	_update_target(delta)
	var to_t := target.global_position - global_position
	to_t.y = 0.0
	var distance := to_t.length()
	var dir := to_t.normalized() if distance > 0.1 else Vector3.ZERO

	var desired := Vector3.ZERO
	var face := dir
	var accel := acceleration
	var spd := speed * _speed_factor()

	match state:
		State.CHASE:
			var attacked := attack_timer <= 0.0 and _choose_attack(distance)
			if not attacked:
				desired = _chase_velocity(delta, distance, dir, spd)

		State.WINDUP:
			var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.04)
			flash_mat.albedo_color = Color(1, 0.05, 0.0, 0.25 + 0.4 * pulse)
			if state_timer <= 0.0:
				if attack_kind == Attack.CHARGE:
					charge_dir = dir
					charge_hit = false
					charge_time = clampf((distance + 4.0) / charge_speed, 0.5, 1.3)
					_animate_strike()
					_enter(State.CHARGE)
				else:
					_animate_strike()
					match attack_kind:
						Attack.SLAM:
							_strike(distance)
						Attack.SWEEP:
							_sweep_delayed()
						_:
							_spit()
					_enter(State.RECOVER)

		State.CHARGE:
			desired = charge_dir * charge_speed
			face = charge_dir
			accel = 90.0
			if not charge_hit and distance <= charge_hit_range:
				charge_hit = true
				_hurt(target, charge_damage, false, "charge")
				Fx.splash(global_position, 1.0)
			if state_timer <= 0.0 or charge_hit or is_on_wall():
				_enter(State.RECOVER)

		State.RECOVER:
			accel = 30.0
			if state_timer <= 0.0:
				# Cautious kaiju hit and run
				if g.personality == "cautious" and retreat_timer <= 0.0 and randf() < 0.4:
					_enter(State.RETREAT)
					state_timer = 1.2
				else:
					_enter(State.CHASE)

		State.RETREAT:
			desired = -dir * run_speed
			face = -dir
			if state_timer <= 0.0 or is_on_wall() or distance > 40.0:
				_enter(State.CHASE)

		State.BRACE:
			if state_timer <= 0.0:
				_reset_pose()
				_enter(State.CHASE)

		State.FLEE:
			desired = -dir * run_speed * 1.15
			face = -dir
			var edge := maxf(absf(global_position.x), absf(global_position.z))
			if is_on_wall() or edge > 46.0:
				_escape()
			elif state_timer <= 0.0:
				flee_cd = 10.0
				_enter(State.CHASE)

		State.GRAPPLE:
			desired = grapple.tick(delta, dir, distance)
			accel = 30.0
			if desired.dot(dir) < 0.0:
				face = dir                    # backs away while dragging, still facing its prey

	velocity.x = move_toward(velocity.x, desired.x, accel * delta)
	velocity.z = move_toward(velocity.z, desired.z, accel * delta)

	if face.length() > 0.1:
		var target_yaw := atan2(-face.x, -face.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, turn_speed * delta)

	if not is_on_floor():
		velocity.y -= gravity * delta
	move_and_slide()

	var moved := Vector2(global_position.x - last_pos.x, global_position.z - last_pos.z).length()
	last_pos = global_position
	step_distance += moved
	if step_distance >= stride:
		step_distance = 0.0
		Fx.splash(global_position, 0.9)
		var d := global_position.distance_to(real_player.global_position)
		real_player.add_trauma(clampf(1.0 - d / 80.0, 0.0, 0.4))

func _tick_timers(delta: float) -> void:
	grapple.tick_timers(delta)
	attack_timer -= delta
	retreat_timer -= delta
	state_timer -= delta
	flee_cd = maxf(flee_cd - delta, 0.0)
	brace_cd = maxf(brace_cd - delta, 0.0)
	hit_timer = maxf(hit_timer - delta, 0.0)
	provoked_time = maxf(provoked_time - delta, 0.0)
	since_hit += delta
	recent_damage = maxf(recent_damage - max_health * 0.05 * delta, 0.0)
	if g.personality == "erratic":
		mood_timer -= delta
		if mood_timer <= 0.0:
			_pick_mood()
	if has_regen and since_hit > 5.0 and health > 0.0 and health < max_health * 0.7:
		regen_acc += delta
		regen_seen = true
		if regen_acc >= 0.5:
			health = minf(health + max_health * 0.015 * regen_acc, max_health * 0.7)
			regen_acc = 0.0
			health_changed.emit(health, max_health)

func _speed_factor() -> float:
	return mood_speed * (1.25 if enraged else 1.0) * lerpf(0.92, 1.1, float(g.aggression))

# ---------- Erratic moods (rule-based, shown on the HUD) ----------
func _pick_mood() -> void:
	var hpf := health / maxf(max_health, 1.0)
	var weights := {"steady": 1.0, "frenzied": float(g.aggression),
		"skittish": (1.0 - hpf) + 0.2, "stalking": 0.5 * (1.0 - float(g.aggression))}
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var r := randf() * total
	mood = "steady"
	for k in weights:
		r -= float(weights[k])
		if r <= 0.0:
			mood = k
			break
	mood_timer = randf_range(4.0, 7.0)
	mood_speed = {"steady": 1.0, "frenzied": 1.3, "skittish": 1.0, "stalking": 0.55}[mood]
	mood_cd = {"steady": 1.0, "frenzied": 0.6, "skittish": 1.3, "stalking": 1.0}[mood]

# ---------- Targeting: the Jaeger, civilian boats, the gunboat, the crew box ----------
func _update_target(delta: float) -> void:
	if state != State.CHASE:
		if not _valid(target):
			target = real_player
		return

	# A gunboat distraction wins while it lasts
	if distraction_time > 0.0:
		distraction_time -= delta
		if _valid(distraction):
			target = distraction
			return
		distraction_time = 0.0

	var base: Node3D = real_player
	if _valid(scav_box):
		var dp := real_player.global_position.distance_to(global_position)
		if dp < 20.0:
			aggro_player = true
		elif dp > 32.0:
			aggro_player = false
		base = real_player if aggro_player else scav_box

	if boat_time > 0.0:
		boat_time -= delta
		if _valid(boat_target):
			target = boat_target
			return
		boat_time = 0.0

	decide_timer -= delta
	if decide_timer <= 0.0:
		decide_timer = 3.0
		var b := _nearest_boat()
		if b != null:
			var pe: Dictionary = KaijuGenome.PERSONALITIES[g.personality]
			var interest: float = pe.boat
			var bd := b.global_position.distance_to(global_position)
			var home_d := b.global_position.distance_to(home_pos)
			if g.personality == "territorial" and home_d < territory_radius:
				interest *= 1.8                               # boats in its waters are fair game
			var chance := interest * clampf(1.0 - bd / boat_notice_range, 0.25, 1.0)
			if hit_timer > 0.0:
				chance *= 0.3                                 # being hurt keeps its eyes on the Jaeger
			if randf() < chance:
				boat_target = b
				boat_time = randf_range(5.0, 9.0)
	target = base

func _nearest_boat() -> Node3D:
	var best: Node3D = null
	var best_d := boat_notice_range * lerpf(0.6, 1.0, CombatWeather.visibility())   # fog hides boats from it too
	for b in get_tree().get_nodes_in_group("boats"):
		if not _valid(b) or b.kind == "navy":
			continue
		var d: float = b.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = b
	return best

# Called by the gunboat. Personality decides whether the bait works.
func distract(boat: Node3D) -> void:
	if dead or escaping or state == State.WINDUP or state == State.CHARGE or state == State.FLEE:
		return
	if distraction == boat and distraction_time > 0.0:
		distraction_time = maxf(distraction_time, 2.0)
		return
	var pe: Dictionary = KaijuGenome.PERSONALITIES[g.personality]
	if randf() < float(pe.bait):
		distraction = boat
		distraction_time = float(pe.bait_time)
		real_player.crew.chatter.emit("NAVY", "The kaiju is turning on the gunboat!", Color(0.6, 0.85, 1.0))

# ---------- Movement behaviours per personality ----------
func _chase_velocity(delta: float, distance: float, dir: Vector3, spd: float) -> Vector3:
	var pers: String = g.personality

	# Territorial: defends its ground and won't follow far outside it
	if pers == "territorial" and provoked_time <= 0.0:
		var intruder := target.global_position - home_pos
		intruder.y = 0.0
		if intruder.length() > territory_radius:
			var to_home := home_pos - global_position
			to_home.y = 0.0
			return to_home.normalized() * spd * 0.8 if to_home.length() > 6.0 else Vector3.ZERO

	var tangent := dir.cross(Vector3.UP) * strafe_dir
	strafe_timer -= delta
	if strafe_timer <= 0.0:
		strafe_dir = [-1.0, 1.0].pick_random()
		strafe_timer = randf_range(1.5, 3.5)

	# Cautious ranged kaiju keep their distance
	if pers == "cautious" and g.attacks.has("spit"):
		if distance < 20.0:
			return -dir * spd * 0.7
		if distance > 42.0:
			return dir * spd
		return tangent * spd * 0.5

	# Erratic moods
	if pers == "erratic":
		if mood == "skittish":
			if distance < 22.0:
				return -dir * spd
			return tangent * spd * 0.8
		if mood == "stalking":
			return dir * spd * 0.6 if distance > attack_range else tangent * spd * 0.4

	if distance > attack_range:
		return dir * spd
	var press := 0.8 if pers == "aggressive" else 0.3
	return (tangent * (1.0 - press * 0.5) + dir * press).normalized() * spd * 0.6

# ---------- Attack selection: fair rotation weighted by personality ----------
func _can(attack_id: String) -> bool:
	return g.attacks.has(attack_id)

func _choose_attack(distance: float) -> bool:
	if grapple.choose(distance):
		return true
	var options: Array = []
	if _can("slam") and distance <= attack_range * 1.1:
		options.append(Attack.SLAM)
	if _can("sweep") and distance <= sweep_range * 0.85:
		options.append(Attack.SWEEP)
	if _can("charge") and distance >= charge_min and distance <= charge_max:
		options.append(Attack.CHARGE)
	if _can("spit") and distance >= spit_min and distance <= spit_max:
		options.append(Attack.SPIT)
	if options.is_empty():
		return false
	if options.size() > 1:
		options.erase(last_attack)

	var pref: Dictionary = KaijuGenome.PERSONALITIES[g.personality].pref
	var weights: Array = []
	var total := 0.0
	for o in options:
		var w: float = float(pref[ATTACK_NAMES[o]]) / (1.0 + float(attack_counts[o]))
		if g.personality == "erratic":
			w *= randf_range(0.5, 1.5)
		weights.append(w)
		total += w
	var r := randf() * total
	var pick: int = options[0]
	for i in options.size():
		r -= float(weights[i])
		if r <= 0.0:
			pick = options[i]
			break

	attack_kind = pick
	attack_counts[pick] += 1
	last_attack = pick
	_enter(State.WINDUP)
	return true

func _windup_for(kind: int) -> float:
	match kind:
		Attack.SLAM: return windup_time
		Attack.SWEEP: return sweep_windup_time
		Attack.CHARGE: return charge_windup
		_: return spit_windup

func _recover_for(kind: int) -> float:
	match kind:
		Attack.SLAM: return recover_time
		Attack.SWEEP: return sweep_recover_time
		Attack.CHARGE: return charge_recover
		_: return spit_recover

func _enter(new_state: State) -> void:
	state = new_state
	match new_state:
		State.WINDUP:
			state_timer = _windup_for(attack_kind)
			_animate_windup(state_timer)
			ImpactFx.sound("whoosh", global_position, 0.6 * mesh.scale.y)
		State.CHARGE:
			state_timer = charge_time
		State.RECOVER:
			state_timer = _recover_for(attack_kind)
			attack_timer = attack_cooldown * mood_cd * (0.8 if enraged else 1.0)
			if stun_time <= 0.0:
				_spawn_crit(3.5, "damage")          # it is exposed right after attacking
		State.RETREAT:
			state_timer = retreat_time
			retreat_timer = retreat_cooldown
		State.BRACE:
			state_timer = 1.2
			_animate_brace()
		State.FLEE:
			state_timer = 9.0
			_reset_pose()
			real_player.crew.chatter.emit("TARGETING", "The kaiju is fleeing! Stop it!", Color(1.0, 0.8, 0.3))
	if new_state == State.BRACE:
		flash_mat.albedo_color = Color(0.3, 0.55, 1.0, 0.3)
	elif new_state != State.WINDUP:
		flash_mat.albedo_color = Color(1, 0, 0, 0)

# ---------- Choreography ----------
func _new_pose_tween() -> Tween:
	if pose_tween:
		pose_tween.kill()
	pose_tween = create_tween()
	return pose_tween

func _reset_pose() -> void:
	var tw := _new_pose_tween().set_parallel(true)
	tw.tween_property(mesh, "rotation:x", 0.0, 0.2)
	tw.tween_property(mesh, "rotation:y", 0.0, 0.2)
	tw.tween_property(tail, "rotation:y", 0.0, 0.2)
	if down_time <= 0.0:
		tw.tween_property(mesh, "position:y", mesh_rest.y, 0.2)
		tw.tween_property(mesh, "rotation:z", 0.0, 0.2)

func _animate_brace() -> void:
	var tw := _new_pose_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	tw.tween_property(mesh, "rotation:x", deg_to_rad(18.0), 0.2)
	tw.tween_property(mesh, "position:y", mesh_rest.y - 1.2, 0.2)
	if anim: anim.play_brace()

func _animate_windup(time: float) -> void:
	if anim: anim.play_windup(ATTACK_NAMES[attack_kind], time)
	var tw := _new_pose_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	match attack_kind:
		Attack.SLAM:
			tw.tween_property(mesh, "rotation:x", deg_to_rad(25.0), time)
			tw.tween_property(mesh, "position:y", mesh_rest.y + 1.0, time)
		Attack.SWEEP:
			tw.tween_property(mesh, "rotation:y", deg_to_rad(30.0), time)
			tw.tween_property(mesh, "position:y", mesh_rest.y - 1.5, time)
			tw.tween_property(tail, "rotation:y", deg_to_rad(-80.0), time)
		Attack.CHARGE:
			tw.tween_property(mesh, "rotation:x", deg_to_rad(-22.0), time)
			tw.tween_property(mesh, "position:y", mesh_rest.y - 2.0, time)
		Attack.SPIT:
			tw.tween_property(mesh, "rotation:x", deg_to_rad(48.0), time)
			tw.tween_property(mesh, "position:y", mesh_rest.y + 1.8, time)

func _animate_strike() -> void:
	if anim: anim.play_strike(ATTACK_NAMES[attack_kind], charge_time if attack_kind == Attack.CHARGE else 0.0)
	var tw := _new_pose_tween()
	match attack_kind:
		Attack.SLAM:
			tw.tween_property(mesh, "rotation:x", deg_to_rad(-35.0), 0.1) \
				.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(mesh, "position:y", mesh_rest.y, 0.1)
			tw.tween_property(mesh, "rotation:x", 0.0, 0.5).set_trans(Tween.TRANS_SINE)
		Attack.SWEEP:
			tw.tween_property(tail, "rotation:y", deg_to_rad(360.0), 0.3) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.parallel().tween_property(mesh, "rotation:y", deg_to_rad(-25.0), 0.3)
			tw.parallel().tween_property(mesh, "position:y", mesh_rest.y, 0.3)
			tw.tween_callback(func(): tail.rotation.y = 0.0)
			tw.tween_property(mesh, "rotation:y", 0.0, 0.4)
		Attack.CHARGE:
			tw.tween_property(mesh, "rotation:x", deg_to_rad(-15.0), 0.1)
			tw.parallel().tween_property(mesh, "position:y", mesh_rest.y, 0.1)
			tw.tween_property(mesh, "rotation:x", 0.0, 0.4).set_delay(charge_time)
		Attack.SPIT:
			tw.tween_property(mesh, "rotation:x", deg_to_rad(-20.0), 0.08) \
				.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(mesh, "position:y", mesh_rest.y, 0.08)
			tw.tween_property(mesh, "rotation:x", 0.0, 0.5).set_trans(Tween.TRANS_SINE)

# ---------- Attacks ----------
func _hurt(node: Node3D, amount: float, stuns := false, kind := "") -> String:
	if not _valid(node):
		return ""
	amount *= 1.2 if enraged else 1.0
	if node == real_player and node.has_method("take_hit"):
		return node.take_hit(amount, stuns, kind, _force_for(kind), global_position)
	node.take_damage(amount, stuns, kind)
	return ""

func _force_for(kind: String) -> float:
	var f: float = float(ATTACK_FORCE.get(kind, 0.4)) * mass
	if kind == "charge":
		f *= clampf(Vector2(velocity.x, velocity.z).length() / 22.0, 0.5, 1.4)
	return f * (1.15 if enraged else 1.0)

## Knocked about by the Jaeger: impulse is in baseline-Jaeger units, so mass soaks it up.
func shove(impulse: Vector3, stagger := 0.0) -> void:
	if dead or escaping:
		return
	impulse.y = 0.0
	velocity += impulse / maxf(mass, 0.3)
	if stagger > 0.0:
		apply_stun(stagger)

## Visible flinch and ichor on solid hits. Wind-ups aren't interrupted; the rigged animator takes over when present.
func _hit_react(amount: float) -> void:
	var from := real_player.global_position - global_position
	from.y = 0.0
	var force := clampf(amount / (max_health * 0.1), 0.3, 1.5)
	var chest := global_position + Vector3(0, 5.0 * mesh.scale.y, 0) + from.normalized() * 2.5 * mesh.scale.y
	ImpactFx.fluid(chest, force)
	if amount >= max_health * 0.08:
		ImpactFx.wound(self, chest)
	var anim := get_node_or_null("Animator")
	if anim != null and anim.has_method("play_hit_react"):
		anim.play_hit_react(from.normalized(), force)
		return
	if state != State.CHASE and state != State.RECOVER or down_time > 0.0:
		return
	var tw := _new_pose_tween()
	tw.tween_property(mesh, "rotation:x", deg_to_rad(10.0 * force), 0.07)
	tw.tween_property(mesh, "rotation:x", 0.0, 0.3).set_trans(Tween.TRANS_SINE)

func _strike(distance: float) -> void:
	if distance <= attack_range * 1.3:
		_hurt(target, attack_damage, false, "slam")
		Fx.splash(global_position, 1.0)
	else:
		# Whiffed slams still hit the water hard
		var at := global_position - global_transform.basis.z * attack_range * 0.8
		ImpactFx.water_burst(at, 1.0 * mesh.scale.y)
		ImpactFx.sound("thud", at, 0.8)

func _sweep_delayed() -> void:
	await get_tree().create_timer(0.12).timeout
	if dead or escaping or real_player.dead:
		return
	_sweep()

func _sweep() -> void:
	_show_sweep_zone()
	real_player.add_trauma(0.6)
	for v in _victims():
		var d: Vector3 = v.global_position - global_position
		d.y = 0.0
		if d.length() <= sweep_range:
			_hurt(v, sweep_damage, true, "sweep")     # boats and the crew box get hit too

func _show_sweep_zone() -> void:
	var zone := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = sweep_range
	cyl.bottom_radius = sweep_range
	cyl.height = 0.2
	cyl.radial_segments = 24
	zone.mesh = cyl

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(1.0, 0.05, 0.0, 0.6)
	zone.material_override = mat

	get_tree().current_scene.add_child(zone)
	zone.global_position = Vector3(global_position.x, Fx.WATER_LEVEL + 0.5, global_position.z)
	zone.scale = Vector3(0.15, 1.0, 0.15)
	var tw := zone.create_tween()
	tw.tween_property(zone, "scale", Vector3.ONE, 0.12)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.5)
	tw.tween_callback(zone.queue_free)
	for i in 6:
		var a := TAU * i / 6.0
		Fx.splash(global_position + Vector3(cos(a), 0, sin(a)) * sweep_range * 0.8, 0.7)

func _spit() -> void:
	var proj := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 1.2
	ball.height = 2.4
	ball.radial_segments = 8
	ball.rings = 4
	proj.mesh = ball
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.5, 1.0, 0.2)
	proj.material_override = mat
	proj.top_level = true
	add_child(proj)
	var s := mesh.scale.y
	var origin := global_position + (-global_transform.basis.z) * 4.0 * s + Vector3(0, 5.0 * s, 0)
	proj.global_position = origin
	var vel := (_aim_point(target) - origin).normalized() * spit_speed
	projectiles.append({"node": proj, "vel": vel, "life": 4.0})
	Fx.splash(origin, 0.4)

func _update_projectiles(delta: float) -> void:
	for p in projectiles.duplicate():
		var node: Node3D = p["node"]
		p["life"] -= delta
		p["vel"] += CombatWeather.drift(delta, 0.4)        # slow spit drifts on the wind
		node.global_position += p["vel"] * delta
		var hit := false
		for v in _victims():
			var r := spit_hit_radius * (1.0 if v == real_player else 1.5)
			if node.global_position.distance_to(_aim_point(v)) < r:
				_hurt(v, spit_damage, false, "spit")
				hit = true
				break
		if hit or p["life"] <= 0.0 or node.global_position.y < Fx.WATER_LEVEL - 1.0:
			Fx.splash(node.global_position, 0.6)
			node.queue_free()
			projectiles.erase(p)

# ---------- Critical points ----------
func _tick_crits(delta: float) -> void:
	crit_timer -= delta
	if crit_timer <= 0.0:
		crit_timer = randf_range(7.0, 11.0)
		_spawn_crit(CRIT_LIFE)
	var pulse := 1.0 + 0.25 * sin(Time.get_ticks_msec() * 0.012)
	var tracked := _targeting_online()
	for c in crits.duplicate():
		c.life -= delta
		var n: Node3D = c.node
		n.scale = Vector3.ONE * pulse
		n.visible = tracked
		if c.life <= 0.0:
			n.queue_free()
			crits.erase(c)

# A badly damaged Jaeger head, sensor static or poor visibility at range hides the weak points
func _targeting_online() -> bool:
	if real_player == null or not real_player.has_method("targeting_online"):
		return true
	if not real_player.targeting_online():
		return false
	return global_position.distance_to(real_player.global_position) <= CombatWeather.crit_spot_range()

func _spawn_crit(life: float, force := "") -> void:
	if crits.size() >= MAX_CRITS or dead or escaping:
		return
	var used: Array = []
	for c in crits:
		used.append(c.spot)
	var open_spots: Array = []
	for i in crit_spots.size():
		if not used.has(i):
			open_spots.append(i)
	var spot: int = open_spots.pick_random()
	var ctype := force if force != "" else ("stun" if randf() < 0.35 else "damage")

	var node := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55
	sm.height = 1.1
	sm.radial_segments = 8
	sm.rings = 4
	node.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.9, 0.2) if ctype == "stun" else Color(1.0, 0.12, 0.08)
	node.material_override = m
	node.visible = _targeting_online()
	(crit_spots[spot] as Node3D).add_child(node)
	crits.append({"node": node, "ctype": ctype, "life": life, "spot": spot})

# hit_pos = where a projectile landed. Melee passes nothing and uses the Jaeger's aim line.
func _crit_hit(hit_pos: Vector3) -> Dictionary:
	if crits.is_empty() or not _targeting_online():
		return {}
	var rad: float = CRIT_RADIUS * mesh.scale.y
	var origin: Vector3 = real_player.head.global_position
	var dir: Vector3 = -real_player.head.global_transform.basis.z
	for c in crits:
		var p: Vector3 = c.node.global_position
		if hit_pos != Vector3.INF:
			if p.distance_to(hit_pos) <= rad + 0.8:
				return c
		else:
			var rel := p - origin
			var t := rel.dot(dir)
			if t > 0.0 and t < 45.0 and (rel - dir * t).length() <= rad * 1.3:
				return c
	return {}

func _pop_crit(c: Dictionary) -> float:
	crit_hits += 1
	var weak: bool = c.ctype == "damage"
	crits.erase(c)
	var n: Node3D = c.node
	Fx.splash(n.global_position, 0.8)
	n.queue_free()
	real_player.add_trauma(0.4)
	Fx.hit_stop(0.1)
	real_player.crew.chatter.emit("TARGETING",
		"CRITICAL: weak point!" if weak else "CRITICAL: nerve cluster, kaiju stunned!",
		Color(1.0, 0.35, 0.2) if weak else Color(1.0, 0.9, 0.2))
	real_player.crew.record_crit()
	var bonus: float = float(real_player.trait_bonus("crit_damage")) if real_player.has_method("trait_bonus") else 0.0
	return (2.5 if weak else 1.5) * (1.0 + bonus)

# ---------- Damage, defences and reactions ----------
func _apply_defences(amount: float, kind: String, dot: bool) -> float:
	var r: float = clampf(float(g.resist.get(kind, 0.0)), 0.0, KaijuGenome.MAX_RESIST)
	amount *= 1.0 - r
	if not dot and state == State.BRACE:
		amount *= 0.5
	return amount

func take_damage(amount: float, dot := false, kind := "punch", hit_pos := Vector3.INF) -> void:
	if dead or escaping:
		return
	var raw := amount
	amount = _apply_defences(amount, kind, dot)

	var stun_crit := false
	if not dot:
		var c := _crit_hit(hit_pos)
		if not c.is_empty():
			stun_crit = c.ctype == "stun"
			amount *= _pop_crit(c)

	damage_by_kind[kind] = float(damage_by_kind.get(kind, 0.0)) + raw
	health = maxf(health - amount, 0.0)
	health_changed.emit(health, max_health)
	if not dot:
		print("Kaiju health: ", health)
	if health <= 0.0:
		die()
		return
	if anim and not dot: anim.play_hit_react(global_position - real_player.global_position, 0.3 + amount / max_health * 8.0)
	if dot:
		return

	recent_damage += amount
	if grapple.holding() and amount >= max_health * 0.05:
		grapple.on_kaiju_hit(true)                    # a solid blow makes it let go
	if kind != "naval":
		since_hit = 0.0
		hit_timer = 3.0
		if g.personality == "territorial":
			var off := real_player.global_position - home_pos
			off.y = 0.0
			if off.length() > territory_radius:
				provoked_time = 8.0                   # hit from outside: it comes out after you
		if boat_time > 0.0 and randf() < float(g.aggression) * 0.5:
			boat_time = 0.0                           # retaliates against the Jaeger
		if kind == "punch" and g.specials.has("spines"):
			spines_seen = true
			real_player.take_damage(0.5 * float(g.damage_mult), false, "spine")


	if not enraged and g.specials.has("enrage") and health < max_health * 0.3:
		enraged = true
		real_player.add_trauma(0.8)
		real_player.crew.chatter.emit("TARGETING", "The kaiju is enraged!", Color(1.0, 0.4, 0.2))

	if stun_crit:
		apply_stun(1.2)
		return

	if amount >= max_health * 0.03:
		_hit_react(amount)
	# Defensive kaiju brace under sustained pressure
	if g.personality == "defensive" and brace_cd <= 0.0 and recent_damage > max_health * 0.1 \
			and (state == State.CHASE or state == State.RECOVER):
		brace_cd = 7.0
		_enter(State.BRACE)
		return

	_consider_flee()
	if state == State.CHASE or state == State.RECOVER:
		if retreat_timer <= 0.0 and randf() < retreat_chance:
			_enter(State.RETREAT)

func _consider_flee() -> void:
	if not can_escape or dead or flee_tries >= 2 or flee_cd > 0.0:
		return
	if state == State.WINDUP or state == State.CHARGE or state == State.FLEE:
		return
	if health / max_health > flee_threshold:
		return
	flee_cd = 8.0                                     # one roll per window, not one per hit
	if randf() < escape_chance:
		flee_tries += 1
		_enter(State.FLEE)

func _escape() -> void:
	if escaping or dead:
		return
	grapple.abort()
	escaping = true
	remove_from_group("kaiju")
	$CollisionShape3D.set_deferred("disabled", true)
	if pose_tween:
		pose_tween.kill()
	flash_mat.albedo_color = Color(1, 0, 0, 0)
	for c in crits:
		c.node.queue_free()
	crits.clear()
	Game.start_ending()
	real_player.crew.chatter.emit("TARGETING", "The kaiju dives and escapes into the ocean!", Color(1.0, 0.7, 0.3))
	Fx.splash(global_position, 1.0)
	var tw := create_tween()
	tw.tween_property(self, "position:y", position.y - 12.0, 1.6).set_trans(Tween.TRANS_QUAD)
	await get_tree().create_timer(2.0, true, false, true).timeout
	Game.end_fight(false, "escaped")

# ---------- Status effects ----------
func _tick_status(delta: float) -> void:
	if burn_time > 0.0:
		burn_time -= delta
		burn_tick += delta
		if burn_tick >= 0.5:
			burn_tick = 0.0
			take_damage(burn_dps * 0.5, true, "fire")
		if burn_time <= 0.0:
			_set_fire(false)
	if stun_time > 0.0:
		stun_time -= delta
		if stun_time <= 0.0:
			flash_mat.albedo_color = Color(1, 0, 0, 0)
	if down_time > 0.0:
		down_time -= delta * (0.5 if held else 1.0)
		if down_time <= 0.0:
			_get_up()

# ---------- Physical states from Jaeger melee ----------
func is_down() -> bool:
	return down_time > 0.0

func is_vulnerable() -> bool:
	return stun_time > 0.0 or down_time > 0.0 or state == State.RECOVER

func knockdown(duration: float) -> void:
	if dead or escaping:
		return
	grapple.abort()
	var was_down := down_time > 0.0
	down_time = maxf(down_time, duration)
	if state == State.WINDUP or state == State.CHARGE or state == State.FLEE or state == State.BRACE:
		_enter(State.RECOVER)
	state_timer = maxf(state_timer, 0.4)
	if was_down:
		return
	down_side = [-1.0, 1.0].pick_random()
	var tw := _new_pose_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(mesh, "rotation:z", deg_to_rad(70.0) * down_side, 0.35)
	tw.tween_property(mesh, "position:y", mesh_rest.y - 2.5 * mesh.scale.y, 0.35)
	ImpactFx.water_burst(global_position, 1.5)
	ImpactFx.sound("thud", global_position, 1.3)
	real_player.add_trauma(0.4)

func _get_up() -> void:
	down_time = 0.0
	var tw := _new_pose_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	tw.tween_property(mesh, "rotation:z", 0.0, 0.6)
	tw.tween_property(mesh, "position:y", mesh_rest.y, 0.6)
	Fx.splash(global_position, 0.8)

func set_held(on: bool) -> void:
	held = on and not dead and not escaping
	if held and (state == State.WINDUP or state == State.CHARGE or state == State.FLEE):
		_enter(State.RECOVER)
		_reset_pose()

## A parried attack leaves the kaiju reeling and open
func on_parried(power: float) -> void:
	apply_stun(0.6 + 0.5 * power)
	var away := global_position - real_player.global_position
	away.y = 0.0
	shove(away.normalized() * 6.0 * power)

func apply_burn(dps: float, duration: float) -> void:
	if dead:
		return
	burn_dps = dps
	burn_time = duration
	_set_fire(true)

func apply_stun(duration: float) -> void:
	if dead or escaping:
		return
	grapple.abort()
	stun_time = maxf(stun_time, duration)
	if state == State.WINDUP or state == State.CHARGE or state == State.FLEE or state == State.BRACE:
		if state == State.FLEE:
			flee_cd = 10.0
		_enter(State.RECOVER)
		state_timer = 0.3
		_reset_pose()
	flash_mat.albedo_color = Color(1.0, 0.9, 0.2, 0.35)
	if anim: anim.play_stagger(duration)

func _set_fire(on: bool) -> void:
	if fire == null:
		if not on:
			return
		fire = CPUParticles3D.new()
		fire.amount = 30
		fire.lifetime = 0.8
		fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		fire.emission_sphere_radius = 2.5
		fire.direction = Vector3(0, 1, 0)
		fire.spread = 25.0
		fire.initial_velocity_min = 3.0
		fire.initial_velocity_max = 7.0
		fire.gravity = Vector3.ZERO
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 1.0])
		grad.colors = PackedColorArray([Color(1.0, 0.7, 0.1, 0.9), Color(0.8, 0.1, 0.0, 0.0)])
		fire.color_ramp = grad
		var sm := SphereMesh.new()
		sm.radius = 0.6
		sm.height = 1.2
		sm.radial_segments = 6
		sm.rings = 3
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		sm.material = m
		fire.mesh = sm
		fire.scale = Vector3.ONE * mesh.scale.y
		add_child(fire)
		fire.position = Vector3(0, 4.0, 0)
	fire.emitting = on

func report() -> Dictionary:
	var used: Array = []
	for i in ATTACK_NAMES.size():
		if int(attack_counts[i]) > 0:
			used.append(ATTACK_NAMES[i])
	var seen: Array = []
	if enraged:
		seen.append("enrage")
	if spines_seen:
		seen.append("spines")
	if regen_seen:
		seen.append("regen")
	var dmg := {}
	for k in damage_by_kind:
		dmg[k] = float(damage_by_kind[k]) / maxf(max_health, 1.0)
	return {"health_frac": clampf(health / maxf(max_health, 1.0), 0.0, 1.0), "damage": dmg,
		"crit_hits": crit_hits, "attacks": used, "specials": seen, "fled": escaping, "dead": dead}

# ---------- Death ----------
func die() -> void:
	grapple.abort()
	if pose_tween:
		pose_tween.kill()
	if anim: anim.play_fall()
	burn_time = 0.0
	_set_fire(false)
	dead = true
	set_physics_process(false)
	remove_from_group("kaiju")
	$CollisionShape3D.set_deferred("disabled", true)
	flash_mat.albedo_color = Color(1, 0, 0, 0)
	for p in projectiles:
		p["node"].queue_free()
	projectiles.clear()
	for c in crits:
		c.node.queue_free()
	crits.clear()
	var tag := get_node_or_null("NameTag")
	if tag:
		tag.visible = false

	Game.start_ending()
	Engine.time_scale = 0.3
	real_player.add_trauma(1.0)
	Fx.splash(global_position, 1.0)

	var fall := create_tween().set_parallel(true)
	fall.tween_property(self, "rotation:x", deg_to_rad(80.0), 0.5) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(self, "position:y", position.y - 6.0, 0.7).set_delay(0.3)

	for i in 4:
		await get_tree().create_timer(0.4, true, false, true).timeout
		Fx.splash(global_position + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5)), 1.0)
		real_player.add_trauma(0.6)
	await get_tree().create_timer(0.8, true, false, true).timeout
	Game.end_fight(true)
