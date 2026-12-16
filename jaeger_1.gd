extends CharacterBody3D

signal health_changed(current: float, maximum: float)
signal stamina_changed(current: float, maximum: float, stunned: bool)
signal hit_taken(softened: bool)
signal parts_changed(parts: Dictionary)
signal overload_warning(text: String, level: int)
signal reactor_blast

# ---------- Overload tuning ----------
const OVERLOAD_MAX_HULL := 0.35
const OVERLOAD_RATE := 3.0
const OVERLOAD_CURVE := 50.0
const OVERLOAD_DAMAGE := 2.2
const OVERLOAD_COOLDOWN := 0.55
const OVERLOAD_SPEED := 1.35
const OVERLOAD_STAMINA := 1.5
const OVERLOAD_REGEN := 3.0
const OVERLOAD_WARNINGS := [
	[25.0, "REACTOR UNSTABLE", 1],
	[50.0, "CONTAINMENT FAILING: COMPONENTS BURNING OUT", 2],
	[75.0, "REACTOR CRITICAL", 3],
	[90.0, "MELTDOWN IMMINENT", 4],
]

# ---------- Component damage tuning ----------
<<<<<<< Updated upstream
const COMPONENT_DAMAGE := 1.5        # component points lost per point of hull damage
=======
const COMPONENT_DAMAGE := 1.5
const HEAD_BLIND := 0.35
const HEAD_DEATH_RISK := 0.35
const CREW_LOST_HOLD := 6.0
>>>>>>> Stashed changes
const DEFAULT_ZONES := {"head": 1.0, "torso": 1.0, "arm_l": 1.0, "arm_r": 1.0, "leg_l": 1.0, "leg_r": 1.0}
const HIT_ZONES := {
	"slam":   {"head": 0.25, "torso": 0.30, "arm_l": 0.20, "arm_r": 0.20, "leg_l": 0.025, "leg_r": 0.025},
	"sweep":  {"leg_l": 0.40, "leg_r": 0.40, "torso": 0.20},
	"charge": {"torso": 0.40, "head": 0.10, "arm_l": 0.10, "arm_r": 0.10, "leg_l": 0.15, "leg_r": 0.15},
	"spit":   {"head": 0.35, "torso": 0.35, "arm_l": 0.15, "arm_r": 0.15},
<<<<<<< Updated upstream
=======
	"grab":   {"arm_l": 0.35, "arm_r": 0.35, "torso": 0.30},
	"bite":   {"head": 0.35, "arm_l": 0.25, "arm_r": 0.25, "torso": 0.15},
	"drag":   {"arm_l": 0.30, "arm_r": 0.30, "leg_l": 0.20, "leg_r": 0.20},
	"shove":  {"torso": 0.60, "arm_l": 0.20, "arm_r": 0.20},
	"pin":    {"torso": 0.50, "leg_l": 0.25, "leg_r": 0.25},
	"maul":   {"head": 0.30, "torso": 0.40, "arm_l": 0.15, "arm_r": 0.15},
	"throw":  {"torso": 0.40, "leg_l": 0.30, "leg_r": 0.30},
>>>>>>> Stashed changes
}

@export_group("Movement")
@export var speed := 6.0
@export var gravity := 20.0
@export var mouse_sensitivity := 0.002

@export_group("Combat")
@export var max_health := 100.0
@export var punch_damage := 20.0
@export var punch_cooldown := 0.6
@export var block_damage_multiplier := 0.2
@export var block_speed_multiplier := 0.4
@export var blocked_sweep_stun := 1.0

@export_group("Stamina")
@export var max_stamina := 100.0
@export var stamina_regen := 30.0
@export var stamina_regen_delay := 0.8
@export var block_drain := 12.0
@export var block_hit_cost := 1.0
@export var min_stamina_to_block := 10.0
@export var guard_break_stun := 1.5
@export var dash_cost := 30.0
@export var dash_speed := 24.0
@export var dash_time := 0.25
@export var dash_cooldown := 0.4
@export var evade_window := 0.45
@export var evade_damage_multiplier := 0.3

@export_group("Camera Feel")
@export var bob_frequency := 1.3
@export var bob_amplitude := 0.35
@export var shake_decay := 2.5
@export var max_shake_offset := 0.6
@export var max_shake_rotation := 0.05

@export_group("Flood Lights")
@export var flood_night_energy := 7.0
@export var flood_dusk_energy := 3.5
@export var flood_day_energy := 0.25
@export var flood_range := 85.0
@export var flood_angle := 38.0
@export var flood_offset_x := 3.0
@export var flood_offset_y := 1.2
@export var flood_pitch_down := 12.0

var health := max_health
var stamina := max_stamina
var dead := false
var blocking := false
var punch_lock := 0.0
var block_tween: Tween
var cooldowns := {"left": 0.0, "right": 0.0}

var psx_fx: PsxScreenFx
var stun_timer := 0.0
var regen_delay := 0.0
var dash_timer := 0.0
var dash_cd := 0.0
var evade_timer := 0.0
var dash_dir := Vector3.ZERO
var last_stamina_sent := -1.0
var last_stunned_sent := false

var bob_time := 0.0
var last_step_index := -1
var bob_offset := Vector3.ZERO
var trauma := 0.0
var last_pos := Vector3.ZERO
var base_fov := 75.0
var base_headlight_energy := 0.0
var headlight_energy := 0.0

var flood_lights: Array[SpotLight3D] = []
var flood_broken := false
var flood_manual_on := true
var flood_tween: Tween
var _flood_last_time_id := ""
var _flood_s := 1.0

var damage_taken_mult := 1.0
var speed_mult := 1.0
var crew: Crew
var gear: Gear
var base_stats := {}

var parts := {"head": 100.0, "torso": 100.0, "arm_l": 100.0, "arm_r": 100.0,
	"leg_l": 100.0, "leg_r": 100.0}

var overload_active := false
var overload_used := false
var exploded := false
<<<<<<< Updated upstream
=======
var crew_lost := false
>>>>>>> Stashed changes
var instability := 0.0
var overload_damage := 0.0
var overload_armed_until := 0
var ov_dmg_timer := 2.0
var warn_stage := 0
<<<<<<< Updated upstream
=======
var brownout := 0.0
var brownout_cd := 6.0
>>>>>>> Stashed changes

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var headlight: SpotLight3D = get_node_or_null("Head/Camera3D/HeadLight")
@onready var punch_areas := {"left": $Head/PunchLeft, "right": $Head/PunchRight}
@onready var fists := {"left": $Head/Camera3D/LeftFist, "right": $Head/Camera3D/RightFist}
@onready var fist_rest := {"left": $Head/Camera3D/LeftFist.position,
						   "right": $Head/Camera3D/RightFist.position}
@onready var fist_block := {"left": Vector3(-1.2, -0.5, -3.5),
							"right": Vector3(1.2, -0.5, -3.5)}

func _ready() -> void:
	add_to_group("player")
	last_pos = global_position
	base_fov = camera.fov
	if headlight:
		base_headlight_energy = headlight.light_energy
		headlight_energy = base_headlight_energy
	Game.begin_fight()
	psx_fx = PsxScreenFx.new()
	add_child(psx_fx)
	base_stats = {
		"punch_damage": punch_damage, "punch_cooldown": punch_cooldown,
		"max_stamina": max_stamina, "stamina_regen": stamina_regen,
		"block_mult": block_damage_multiplier, "block_drain": block_drain,
		"dash_cost": dash_cost, "dash_cooldown": dash_cooldown, "dash_speed": dash_speed,
	}
	var jg: Jaeger = GameState.arena_jaeger if GameState.arena_active else null
	if jg != null:
		health = jg.hull
		parts = jg.parts.duplicate()
		head.position.y = jg.head_y()
<<<<<<< Updated upstream
=======
		_flood_s = jg.height / 60.0
	else:
		_flood_s = 1.0
	CombatInput.ensure()
>>>>>>> Stashed changes
	crew = Crew.new()
	add_child(crew)
	crew.setup(self, jg)
	gear = Gear.new()
	add_child(gear)
	gear.setup(self, jg)
	apply_loadout()
	_build_flood_lights()
	# Arena prop system: pickup/carry/throw + structure interaction points.
	var mp := get_tree().get_first_node_in_group("map_props") as MapProps
	if mp == null:
		mp = MapProps.new()
		mp.name = "MapProps"
		get_parent().add_child.call_deferred(mp)
	arena_env = mp
	mp.bind_player(self)

	health_changed.emit(health, max_health)
	_emit_stamina(true)

	if GameState.arena_active and GameState.arena_scav:
		get_parent().add_child.call_deferred(ScavMission.new())
	get_parent().add_child.call_deferred(BoatManager.new())
	get_parent().add_child.call_deferred(DeployIntro.new())

# ---------- Shoulder flood lights ----------
func _build_flood_lights() -> void:
	if not flood_lights.is_empty():
		return
	for side in [-1.0, 1.0]:
		var light := SpotLight3D.new()
		light.name = "FloodLight_L" if side < 0.0 else "FloodLight_R"
		light.position = Vector3(side * flood_offset_x * _flood_s, flood_offset_y * _flood_s, -0.1 * _flood_s)
		light.rotation = Vector3(deg_to_rad(-flood_pitch_down), 0.0, 0.0)
		light.spot_range = flood_range
		light.spot_angle = flood_angle
		light.spot_angle_attenuation = 1.4
		light.spot_attenuation = 0.8
		light.light_color = Color(0.93, 0.96, 1.0)
		light.light_energy = 0.0
		light.light_specular = 0.5
		light.shadow_enabled = side > 0.0
		light.shadow_bias = 0.1
		light.shadow_normal_bias = 1.5
		head.add_child(light)
		flood_lights.append(light)

func _tick_flood_lights() -> void:
	if flood_lights.is_empty():
		return
	var tid := _current_time_id()
	if tid != _flood_last_time_id:
		_flood_last_time_id = tid
		_apply_flood_energy()
	if not flood_broken and part("head") <= HEAD_BLIND + 0.08 and randf() < get_physics_process_delta_time() * 3.0:
		_flicker_floods(0.4)

func _current_time_id() -> String:
	var w := get_node_or_null("/root/Weather")
	if w != null and "time_id" in w:
		return str(w.time_id)
	return "day"

func _target_flood_energy() -> float:
	if flood_broken or dead or crew_lost or not flood_manual_on:
		return 0.0
	match _current_time_id():
		"night": return flood_night_energy
		"dusk", "dawn": return flood_dusk_energy
		_: return flood_day_energy

func _apply_flood_energy(duration := 0.4) -> void:
	if flood_lights.is_empty():
		return
	var target := _target_flood_energy()
	if flood_tween:
		flood_tween.kill()
	flood_tween = create_tween().set_parallel(true)
	for l in flood_lights:
		if duration <= 0.0:
			l.light_energy = target
		else:
			flood_tween.tween_property(l, "light_energy", target, duration)

func _flicker_floods(strength := 0.5) -> void:
	if flood_lights.is_empty():
		return
	var t := create_tween()
	for l in flood_lights:
		t.parallel().tween_property(l, "light_energy", l.light_energy * (1.0 - strength), 0.04)
	t.chain().tween_callback(_apply_flood_energy.bind(0.25))

func _break_flood_lights() -> void:
	if flood_broken:
		return
	flood_broken = true
	if not flood_lights.is_empty():
		_flash_break()
		_apply_flood_energy(0.15)
	crew.chatter.emit("DAMAGE", "SHOULDER FLOODLIGHTS OFFLINE", Color(1.0, 0.4, 0.25))

func _flash_break() -> void:
	for l in flood_lights:
		l.light_energy = maxf(l.light_energy, 3.0)

# ---------- Component helpers ----------
func part(id: String) -> float:
	return float(parts[id]) / 100.0

func arm_factor(side: String) -> float:
	return part("arm_l" if side == "left" else "arm_r")

func legs_factor() -> float:
	var a := part("leg_l")
	var b := part("leg_r")
	return (a + b) * 0.35 + minf(a, b) * 0.3

func arm_damage_mult(side: String) -> float:
	var a := arm_factor(side)
	return 0.0 if a <= 0.0 else lerpf(0.4, 1.0, a)

func arm_cooldown_mult(side: String) -> float:
	return lerpf(1.6, 1.0, arm_factor(side))

func miss_chance() -> float:
	return (1.0 - part("head")) * 0.3

func _bonus(jg: Jaeger, active: Array, key: String) -> float:
	return jg.bonus(key, active) if jg != null else 0.0

<<<<<<< Updated upstream
=======
func trait_bonus(key: String) -> float:
	var jg: Jaeger = GameState.arena_jaeger if GameState.arena_active else null
	return _bonus(jg, crew.active_pilots(), key)

>>>>>>> Stashed changes
func apply_loadout() -> void:
	var jg: Jaeger = GameState.arena_jaeger if GameState.arena_active else null
	var active: Array = crew.active_pilots()
	var strength := 1.0
	var hull_regen := 1.0
	var fatigue_mult := 1.0
	if jg != null:
		strength = jg.strength / 100.0
		speed_mult = jg.speed_stat
		hull_regen = lerpf(0.5, 1.0, jg.hull / 100.0)
		var fat := 0.0
		for p in active:
			fat += p.fatigue
		fatigue_mult = 1.0 - (fat / active.size()) / 100.0 * 0.25

<<<<<<< Updated upstream
=======
	var drift_k := clampf(crew.pair_drift() / 100.0, 0.0, 1.0)
	var sync_dmg := lerpf(0.9, 1.1, drift_k) if not crew.solo() else 1.0
	var sync_cd := lerpf(1.1, 0.9, drift_k) if not crew.solo() else 1.0
	strength *= sync_dmg

>>>>>>> Stashed changes
	var reactor := part("torso")
	var arms := (part("arm_l") + part("arm_r")) * 0.5
	var legs := legs_factor()
	var ov := overload_active

	punch_damage = base_stats.punch_damage * strength * crew.damage_mult() \
		* lerpf(0.75, 1.0, reactor) * (1.0 + _bonus(jg, active, "punch_damage")) \
		* (OVERLOAD_DAMAGE if ov else 1.0)
	punch_cooldown = base_stats.punch_cooldown * crew.cooldown_mult() \
		* lerpf(1.3, 1.0, reactor) * (1.0 + _bonus(jg, active, "punch_cooldown")) \
		* (OVERLOAD_COOLDOWN if ov else 1.0)

	var frac := stamina / max_stamina if max_stamina > 0.0 else 1.0
	max_stamina = base_stats.max_stamina * (1.0 + _bonus(jg, active, "max_stamina")) \
		* lerpf(0.6, 1.0, reactor) * (OVERLOAD_STAMINA if ov else 1.0) * gear.stamina_mult()
	stamina = frac * max_stamina
	stamina_regen = base_stats.stamina_regen * hull_regen * fatigue_mult \
		* lerpf(0.5, 1.0, reactor) * (1.0 + _bonus(jg, active, "stamina_regen")) \
		* (OVERLOAD_REGEN if ov else 1.0) * gear.regen_mult()

	block_damage_multiplier = clampf(
		base_stats.block_mult * (1.0 - _bonus(jg, active, "block_strength")) * lerpf(1.8, 1.0, arms) * gear.block_mult(),
		0.02, 1.0)
	block_drain = base_stats.block_drain * (1.0 + _bonus(jg, active, "block_drain"))
	dash_cost = base_stats.dash_cost * (1.0 + _bonus(jg, active, "dash_cost")) \
		* lerpf(1.6, 1.0, legs) * (0.5 if ov else 1.0) * gear.dash_cost_mult()
	dash_cooldown = base_stats.dash_cooldown * (1.0 + _bonus(jg, active, "dash_cooldown"))
	dash_speed = base_stats.dash_speed * lerpf(0.6, 1.0, legs)
	damage_taken_mult = (1.0 - _bonus(jg, active, "damage_taken")) \
		* (jg.armor_mult() if jg != null else 1.0) * gear.damage_taken_mult()

	headlight_energy = base_headlight_energy * lerpf(0.25, 1.0, part("head"))
	if headlight:
		headlight.light_energy = headlight_energy
	_emit_stamina(true)

func _unhandled_input(event: InputEvent) -> void:
<<<<<<< Updated upstream
	if dead or Game.intro: 
=======
	if dead or crew_lost:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			and (not Game.intro or Game.intro_look):
		dyn.add_yaw(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-50), deg_to_rad(50))
	if Game.intro:
>>>>>>> Stashed changes
		return
	if event.is_action_pressed("eject_left"):
		crew.order_eject("left")
	elif event.is_action_pressed("eject_right"):
		crew.order_eject("right")
	elif event.is_action_pressed("overload"):
		request_overload()
	elif event.is_action_pressed("special"):
		gear.use_special()
	elif event.is_action_pressed("navy"):
		call_navy()
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-50), deg_to_rad(50))

func call_navy() -> void:
	var bm := get_tree().get_first_node_in_group("boat_manager")
	if bm != null:
		bm.call_navy()

<<<<<<< Updated upstream
func _physics_process(delta: float) -> void:
	if Game.intro:
		_move(delta)         # still lets gravity settle you onto the seabed
		return
=======
func _on_lightning(pos: Vector3, radius: float, _damage: float) -> void:
	if dead or crew_lost or Game.intro:
		return
	dyn.on_lightning(pos, radius)
	var d := Vector2(global_position.x - pos.x, global_position.z - pos.z).length()
	if d <= radius * 3.0:
		_flicker_light()
		crew.chatter.emit("SENSORS", "Lightning strike! Sensor static.", Color(0.75, 0.85, 1.0))

func _physics_process(delta: float) -> void:
	if Game.intro:
		dyn.tick(delta, false)
		_move(delta)
		_tick_flood_lights()
		return
	if crew_lost:
		_move(delta)
		_update_camera(delta)
		_tick_flood_lights()
		return
>>>>>>> Stashed changes
	if not dead:
		stun_timer = maxf(stun_timer - delta, 0.0)
		dash_timer -= delta
		dash_cd -= delta
		evade_timer -= delta
		regen_delay -= delta
		_handle_dash()
	_move(delta)
	if not dead:
		_handle_punches(delta)
		_update_stamina(delta)
		_tick_overload(delta)
	_update_camera(delta)
	_tick_flood_lights()

func _move(delta: float) -> void:
	var input_dir := Vector2.ZERO
	if stun_timer <= 0.0 and not dead and not Game.intro:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if gear.rooted():
		direction = Vector3.ZERO
	var move_speed := speed * (block_speed_multiplier if blocking else 1.0) * crew.move_mult() \
<<<<<<< Updated upstream
		* lerpf(0.4, 1.0, legs_factor()) * (OVERLOAD_SPEED if overload_active else 1.0) * speed_mult

	if dash_timer > 0.0:
		velocity.x = dash_dir.x * dash_speed
		velocity.z = dash_dir.z * dash_speed
	else:
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
		# An unstable reactor makes the controls twitchy
=======
		* lerpf(0.4, 1.0, legs_factor()) * (OVERLOAD_SPEED if overload_active else 1.0) * speed_mult \
		* melee.move_mult() * (0.7 if brownout > 0.0 else 1.0) * gear.speed_mult()

	var hv: Vector3
	if melee.charging_now():
		hv = dyn.hvel + dyn.knock
	elif dash_timer > 0.0:
		dyn.set_dash(dash_dir * dash_speed)
		hv = dyn.hvel + dyn.knock
	else:
		hv = dyn.drive(direction * move_speed, delta)
>>>>>>> Stashed changes
		if overload_active and instability > 40.0:
			var jitter := (instability - 40.0) / 60.0 * 4.0
			velocity.x += randf_range(-1.0, 1.0) * jitter
			velocity.z += randf_range(-1.0, 1.0) * jitter

	if not is_on_floor():
		velocity.y -= gravity * delta
	move_and_slide()
<<<<<<< Updated upstream
=======
	if is_on_wall() and not dead:
		dyn.on_collide(pre_speed, get_wall_normal())
		_impact_structures(pre_speed)

## Running into a building damages it. Speed * mass, so a heavy frame at a run cracks walls.
func _impact_structures(speed: float) -> void:
	if speed < 3.0:
		return
	var map := BattleMaps.current
	if map == null or not map.has_method("damage_structure"):
		return
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var body := col.get_collider()
		if body == null or not (body is StaticBody3D):
			continue
		if not body.has_meta("structure_id"):
			continue
		var sid := str(body.get_meta("structure_id"))
		if sid == "":
			continue
		map.damage_structure(sid, speed * dyn.mass * 0.9, "impact")
>>>>>>> Stashed changes

func _handle_dash() -> void:
	if gear.rooted():
		return
	if stun_timer > 0.0 or dash_cd > 0.0 or dash_timer > 0.0:
		return
	if not Input.is_action_just_pressed("dash") or stamina < dash_cost:
		return
	_spend(dash_cost)
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if gear.thrusters and input_dir != Vector2.ZERO:
		dash_dir = (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	else:
		dash_dir = (transform.basis * Vector3(input_dir.x, 0, 1.0)).normalized()
	dash_timer = dash_time
	dash_cd = dash_cooldown
	evade_timer = evade_window
	add_trauma(0.3)
	Fx.splash(global_position, 0.8)
	var tw := create_tween()
	tw.tween_property(camera, "fov", base_fov + 10.0, 0.08)
	tw.tween_property(camera, "fov", base_fov, 0.25)

func _spend(amount: float, can_break := false) -> void:
	stamina = maxf(stamina - amount, 0.0)
	regen_delay = stamina_regen_delay
	if can_break and stamina <= 0.0 and stun_timer <= 0.0:
		_stun(guard_break_stun)

func _update_stamina(delta: float) -> void:
	if blocking:
		_spend(block_drain * delta, true)
	elif regen_delay <= 0.0 and stun_timer <= 0.0:
		stamina = minf(stamina + stamina_regen * delta, max_stamina)
	_emit_stamina()

func _emit_stamina(force := false) -> void:
	var stunned := stun_timer > 0.0
	if force or not is_equal_approx(stamina, last_stamina_sent) or stunned != last_stunned_sent:
		last_stamina_sent = stamina
		last_stunned_sent = stunned
		stamina_changed.emit(stamina, max_stamina, stunned)

func _stun(duration: float) -> void:
	stun_timer = maxf(stun_timer, duration)
	_set_block(false)
	add_trauma(0.8)
	_emit_stamina(true)

func _handle_punches(delta: float) -> void:
	punch_lock -= delta
	var can_act := stun_timer <= 0.0
	var can_block := part("arm_l") > 0.0 or part("arm_r") > 0.0
	var want_block := can_act and can_block and Input.is_action_pressed("block") \
		and punch_lock <= 0.0 and (blocking or stamina >= min_stamina_to_block) \
		and not gear.rooted()
	_set_block(want_block)

	for side in ["left", "right"]:
		cooldowns[side] -= delta
		var locked := crew.side_locked(side) or arm_factor(side) <= 0.0
		fists[side].visible = not locked and not gear.fist_hidden(side)
		if locked:
			continue
		if blocking or not can_act:
			continue
		if Input.is_action_just_pressed("punch_" + side) and cooldowns[side] <= 0.0 \
				and gear.can_use_weapon(side):
			cooldowns[side] = punch_cooldown * arm_cooldown_mult(side) * gear.weapon_cd_mult(side)
			punch_lock = 0.4
			gear.use_weapon(side)

func _set_block(want: bool) -> void:
	if want == blocking:
		return
	blocking = want
	if block_tween:
		block_tween.kill()
	block_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD)
	for side in ["left", "right"]:
		var target: Vector3 = fist_block[side] if blocking else fist_rest[side]
		block_tween.tween_property(fists[side], "position", target, 0.12)

func _punch(side: String) -> void:
	var fist: Node3D = fists[side]
	var rest: Vector3 = fist_rest[side]
	var inward := 1.0 if side == "left" else -1.0
	var tween := create_tween()
	tween.tween_property(fist, "position", rest + Vector3(inward * 1.5, 1.5, -7.0), 0.1)
	tween.tween_callback(_land_punch.bind(side))
	tween.tween_property(fist, "position", rest, 0.3).set_trans(Tween.TRANS_QUAD)

func _land_punch(side: String) -> void:
	var hit := false
	var missed := false
<<<<<<< Updated upstream
	var dmg := punch_damage * arm_damage_mult(side)
=======
	var dmg := punch_damage * arm_damage_mult(side) * gear.side_mult(side)
	var mom := maxf(dyn.momentum(), 0.0)
	dmg *= 1.0 + 0.35 * mom
	var connects := false
	for body in punch_areas[side].get_overlapping_bodies():
		connects = connects or body.is_in_group("kaiju")
	if connects:
		dmg *= melee.punch_mult()
>>>>>>> Stashed changes
	for body in punch_areas[side].get_overlapping_bodies():
		if body.is_in_group("kaiju"):
			if randf() < miss_chance():
				missed = true
				continue
			body.take_damage(dmg)
			Fx.splash(body.global_position, 0.8)
			hit = true
	if hit:
		crew.on_punch_landed()
		Fx.hit_stop(0.07)
	elif missed:
		crew.chatter.emit("TARGETING", "Lock lost: punch missed", Color(1.0, 0.6, 0.2))
	add_trauma(0.35 if hit else 0.05)

func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)

func _update_camera(delta: float) -> void:
	var travelled := Vector2(global_position.x - last_pos.x, global_position.z - last_pos.z).length()
	last_pos = global_position
	var moving := is_on_floor() and not dead and (travelled / maxf(delta, 0.0001)) > 0.5
	var legs := legs_factor()

	var target_bob := Vector3.ZERO
	if psx_fx != null:
		psx_fx.update_intensity(trauma, instability, Engine.time_scale < 0.5)
	if moving:
		bob_time += delta * bob_frequency * PI
		target_bob.y = -abs(sin(bob_time)) * bob_amplitude
		target_bob.x = sin(bob_time) * bob_amplitude * 0.5 * (1.0 + (1.0 - legs) * 1.5)
		var step_index := int(floor((bob_time - PI / 2.0) / PI))
		if step_index != last_step_index:
			last_step_index = step_index
			_on_footstep()
	bob_offset = bob_offset.lerp(target_bob, 10.0 * delta)

	var shake := trauma * trauma
	var shake_offset := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * max_shake_offset
	camera.rotation = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) \
		* shake * max_shake_rotation
	if stun_timer > 0.0:
		camera.rotation.z += sin(Time.get_ticks_msec() * 0.02) * 0.05
	if legs < 0.7:
		camera.rotation.z += sin(Time.get_ticks_msec() * 0.006) * (0.7 - legs) * 0.08
	trauma = maxf(trauma - shake_decay * delta, 0.0)
	camera.position = bob_offset + shake_offset

func _on_footstep() -> void:
	add_trauma(0.12)
	Fx.splash(global_position, 0.4)
	# Crush anything the foot lands on
	var map := BattleMaps.current
	if map != null and map.has_method("damage_structures_in_radius"):
		map.damage_structures_in_radius(global_position, 4.0, 8.0 * dyn.mass, "footstep")

<<<<<<< Updated upstream
# ---------- Damage ----------
=======
func take_hit(amount: float, stuns: bool, kind: String, force: float, from: Vector3) -> String:
	if dead:
		return ""
	if dyn.down > 0.0:
		amount *= 1.2
	elif melee.try_parry(kind, from):
		take_damage(amount * 0.1, false, kind)
		return "parry"
	take_damage(amount, stuns, kind)
	if dead or crew_lost:
		return ""
	if blocking:
		force *= 0.8
	elif evade_timer > 0.0:
		force *= 0.4
	force *= gear.force_mult()
	return dyn.take_impact(force, from, kind)

>>>>>>> Stashed changes
func take_damage(amount: float, stuns := false, kind := "") -> void:
	if dead:
		return
	amount *= damage_taken_mult
	amount *= gear.absorb_mult(kind)
	if overload_active:
		amount *= 1.0 + instability / 100.0 * 0.25
	var was_blocking := blocking
	var softened := false

	if was_blocking:
		_spend(amount * block_hit_cost, true)
		amount *= block_damage_multiplier
		softened = true
		if stuns:
			_stun(blocked_sweep_stun)
	elif evade_timer > 0.0:
		amount *= evade_damage_multiplier
		softened = true

	_damage_part(_pick_zone(kind, was_blocking), amount * COMPONENT_DAMAGE)

	health = maxf(health - amount, 0.0)
	health_changed.emit(health, max_health)
	crew.on_hit(amount)
<<<<<<< Updated upstream
	hit_taken.emit(softened)
	add_trauma(0.3 if softened else 0.7)
	_flicker_light()
=======
	var spine := kind == "spine"
	hit_taken.emit(softened, kind)
	if spine:
		add_trauma(0.0 if softened else 0.06)
	else:
		add_trauma(0.15 if softened else 0.35)
		dyn.kick(-0.06 if softened else -0.14, randf_range(-0.08, 0.08))
		var front := camera.global_position - camera.global_transform.basis.z * 4.0 - Vector3(0, 1.0, 0)
		ImpactFx.sparks(front, 0.6 if softened else 1.2, camera.global_transform.basis.z)
		if not softened and amount > 6.0:
			ImpactFx.armour(front, clampf(amount / 15.0, 0.5, 2.0))
		ImpactFx.sound("clang" if softened else "thud", global_position, clampf(amount / 15.0, 0.3, 1.2))
		_flicker_light()
>>>>>>> Stashed changes

	if health <= 0.0:
		_die()
	elif not softened:
		Fx.hit_stop(0.05)

func _pick_zone(kind: String, blocked: bool) -> String:
	if blocked and randf() < 0.6:
		return "arm_l" if randf() < 0.5 else "arm_r"
	var table: Dictionary = HIT_ZONES.get(kind, DEFAULT_ZONES)
	var total := 0.0
	for k in table:
		total += float(table[k])
	var r := randf() * total
	for k in table:
		r -= float(table[k])
		if r <= 0.0:
			return k
	return "torso"

func _damage_part(id: String, amount: float, burnout := false) -> void:
	var before: float = parts[id]
	var after := maxf(before - amount, 0.0)
	parts[id] = after
	if burnout:
		overload_damage += before - after
	if before > 0.0 and after <= 0.0:
		crew.chatter.emit("DAMAGE", "%s DESTROYED" % Jaeger.PART_NAMES[id].to_upper(), Color(1.0, 0.3, 0.2))
<<<<<<< Updated upstream
	parts_changed.emit(parts)
	apply_loadout()

=======
	if not burnout and (before > 50.0 and after <= 50.0 or before > 0.0 and after <= 0.0):
		var side := -1.0 if id.ends_with("_l") else (1.0 if id.ends_with("_r") else 0.0)
		var hgt := 1.5 if id.begins_with("leg") else (head.position.y if id == "head" else head.position.y * 0.6)
		var at := global_position + global_transform.basis.x * side * 3.0 + Vector3(0, hgt, 0) \
			- global_transform.basis.z * 3.0
		ImpactFx.armour(at, 2.0)
		ImpactFx.sparks(at, 1.5)
		ImpactFx.sound("crunch", at, 0.9)
	if id == "head" and not burnout:
		_cockpit_warnings(before / 100.0, after / 100.0)
		if before / 100.0 > HEAD_BLIND and after / 100.0 <= HEAD_BLIND:
			crew.chatter.emit("TARGETING", "HEAD SENSORS FAILING: weak points can no longer be tracked",
				Color(1.0, 0.5, 0.2))
			_break_flood_lights()
		_roll_pilot_death(after / 100.0, amount)
	parts_changed.emit(parts)
	apply_loadout()

func targeting_online() -> bool:
	if CombatWeather.sensors_jammed():
		return false
	return part("head") > HEAD_BLIND or trait_bonus("sensor_link") > 0.0 or gear.has_sensor()

func _roll_pilot_death(head_left: float, part_amount: float) -> void:
	if dead or crew_lost or part_amount < 8.0 or head_left > HEAD_BLIND:
		return
	var seats: Array = crew.seated()
	if seats.is_empty():
		return
	var victim: int = seats.pick_random()
	var guard := clampf(crew.pilots[victim].own_bonus("head_protection"), 0.0, 0.9)
	var breach := 1.0 - head_left / HEAD_BLIND
	var chance := HEAD_DEATH_RISK * breach * breach * clampf(part_amount / 25.0, 0.0, 1.5) * (1.0 - guard)
	if randf() < chance:
		crew.kill_pilot(victim)

const COCKPIT_WARNINGS := [
	[0.70, "Cockpit armour cracked.", 0],
	[0.50, "COCKPIT BREACH WARNING: neural feedback spiking.", 1],
	[0.35, "COCKPIT INTEGRITY CRITICAL: pilots exposed to direct hits.", 2],
	[0.15, "COCKPIT FAILING. Protect the head or get out.", 3],
]

func _cockpit_warnings(before: float, after: float) -> void:
	for w in COCKPIT_WARNINGS:
		if before > float(w[0]) and after <= float(w[0]):
			var cols := [Color(1.0, 0.8, 0.4), Color(1.0, 0.6, 0.25), Color(1.0, 0.35, 0.2), Color(1.0, 0.15, 0.15)]
			crew.chatter.emit("COCKPIT", w[1], cols[int(w[2])])
			add_trauma(0.2 + 0.15 * int(w[2]))
	if after < 0.5 and before > after:
		crew.on_hit((before - after) * 30.0)

func on_crew_lost() -> void:
	crew_lost = true
	_set_block(false)
	gear._stop_all()
	Game.start_ending()
	crew.chatter.emit("SYSTEM", "NO PILOT RESPONSE. JAEGER UNRESPONSIVE.", Color(1.0, 0.25, 0.25))
	if headlight:
		create_tween().tween_property(headlight, "light_energy", 0.0, 1.5)
	_apply_flood_energy(1.5)
	var tw := create_tween()
	tw.tween_property(head, "rotation:x", deg_to_rad(-25), 2.5).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(CREW_LOST_HOLD, true, false, true).timeout
	if not dead and not Game.get_tree().paused:
		Game.end_fight(false, "crew_lost")

func _tick_reactor(delta: float) -> void:
	brownout = maxf(brownout - delta, 0.0)
	var r := part("torso")
	if r > 0.35 or overload_active:
		return
	brownout_cd -= delta
	if brownout_cd <= 0.0:
		brownout_cd = lerpf(4.0, 12.0, r / 0.35) * randf_range(0.7, 1.3)
		brownout = 0.8
		_flicker_light()
		if randf() < 0.4:
			crew.chatter.emit("REACTOR", "Power fluctuation!", Color(1.0, 0.7, 0.3))

>>>>>>> Stashed changes
func _flicker_light() -> void:
	if headlight == null:
		return
	var t := create_tween()
	t.tween_property(headlight, "light_energy", headlight_energy * 0.1, 0.05)
	t.tween_property(headlight, "light_energy", headlight_energy, 0.2)
	if not flood_lights.is_empty() and not flood_broken:
		_flicker_floods(0.6)

func overload_available() -> bool:
	return not dead and not overload_active and not overload_used and not exploded \
		and health / max_health <= OVERLOAD_MAX_HULL and part("torso") > 0.0 \
		and not crew.solo() and crew.ejecting_idx == -1 and not crew.used \
		and GameState.feature("overdrive")

func request_overload() -> void:
	if dead or exploded:
		return
	if not overload_available():
		var why := "Overload unavailable."
		if overload_used:
			why = "The reactor has already been pushed past its limit."
		elif not GameState.feature("overdrive"):
			why = "Reactor Overdrive has not been researched."
		elif health / max_health > OVERLOAD_MAX_HULL:
			why = "Overload locked: Jaeger is not in critical condition."
		elif part("torso") <= 0.0:
			why = "Reactor too damaged to overload."
		elif crew.used or crew.solo():
			why = "Overload needs both pilots linked."
		crew.chatter.emit("REACTOR", why, Color(0.8, 0.8, 0.8))
		return

	var now := Time.get_ticks_msec()
	if now > overload_armed_until:
		overload_armed_until = now + 2500
		crew.chatter.emit("REACTOR", "OVERLOAD IS A LAST RESORT. Press R again to confirm.", Color(1.0, 0.5, 0.2))
		return
	_start_overload()

func _start_overload() -> void:
	overload_active = true
	overload_used = true
	instability = 0.0
	warn_stage = 0
	ov_dmg_timer = 2.0
	crew.begin_overload()
	apply_loadout()
	stamina = max_stamina
	_emit_stamina(true)
	add_trauma(0.9)
	if headlight:
		headlight.light_color = Color(1.0, 0.35, 0.2)
	var tw := create_tween()
	tw.tween_property(camera, "fov", base_fov + 8.0, 0.2)
	overload_warning.emit("REACTOR OVERLOAD ENGAGED", 1)

func _tick_overload(delta: float) -> void:
	if not overload_active or exploded:
		return

<<<<<<< Updated upstream
	# Instability snowballs: the higher it is, the faster it climbs
	var rate := OVERLOAD_RATE * (1.0 + instability / OVERLOAD_CURVE) * crew.overload_rate_mult()
=======
	var rate := OVERLOAD_RATE * (1.0 + instability / OVERLOAD_CURVE) * crew.overload_rate_mult() \
		* (1.0 - clampf(trait_bonus("overload_stability") + gear.overload_stability(), 0.0, 0.8))
>>>>>>> Stashed changes
	instability = minf(instability + rate * delta, 100.0)

	add_trauma(delta * instability / 100.0 * 3.0)
	if instability >= 50.0 and randf() < delta * 4.0:
		_flicker_light()

	while warn_stage < OVERLOAD_WARNINGS.size() and instability >= OVERLOAD_WARNINGS[warn_stage][0]:
		var w: Array = OVERLOAD_WARNINGS[warn_stage]
		overload_warning.emit(w[1], w[2])
		if int(w[2]) >= 3:
			_stun(0.5)
		warn_stage += 1

	if instability >= 50.0:
		ov_dmg_timer -= delta
		if ov_dmg_timer <= 0.0:
			ov_dmg_timer = lerpf(2.0, 0.6, (instability - 50.0) / 50.0)
			var id: String = Jaeger.PART_IDS.pick_random()
			_damage_part(id, randf_range(4.0, 8.0) + (instability - 50.0) * 0.1, true)

	if instability >= 100.0:
		_overload_explode()

func _overload_explode() -> void:
	if exploded:
		return
	exploded = true
	dead = true
	_set_block(false)
	health = 0.0
	health_changed.emit(health, max_health)
	Game.start_ending()
	reactor_blast.emit()
	var m := Meltdown.new()
	get_parent().add_child(m)
	m.start(self)

func _die() -> void:
	dead = true
	_set_block(false)
	Game.start_ending()
	Engine.time_scale = 0.3
	add_trauma(1.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(head, "position:y", 2.5, 0.45).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(head, "rotation:z", 0.6, 0.45)
	if headlight:
		tw.tween_property(headlight, "light_energy", 0.0, 0.4)
	_apply_flood_energy(0.4)
	await get_tree().create_timer(1.6, true, false, true).timeout
	Game.end_fight(false)
