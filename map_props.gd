class_name MapProps
extends Node
## Arena prop interaction: pick up / carry / throw movable_prop RigidBodies or boats,
## and use structure interaction points (topple, climb, throw_anchor).

const REACH := 12.0
const CONE := 0.55
const HOLD_DIST := 6.5
const HOLD_DROP := 1.6
const THROW_COST := 15.0
const THROW_BASE_SPEED := 26.0
const IMPACT_DAMAGE_MULT := 0.9
const PROP_IMPACT_MIN_SPEED := 6.0

var player: Node3D
var held: Node3D = null
var held_kind := ""
var held_orig_freeze := true
var throw_cd := 0.0
var _pending_player: Node3D = null

func _ready() -> void:
	add_to_group("map_props")
	if _pending_player != null:
		player = _pending_player
		_pending_player = null

func bind_player(p: Node3D) -> void:
	player = p
	if not is_inside_tree():
		_pending_player = p

func _physics_process(delta: float) -> void:
	throw_cd = maxf(throw_cd - delta, 0.0)
	if held != null and not is_instance_valid(held):
		held = null
	if held == null:
		return
	if player == null or not is_instance_valid(player) or player.get("dead") == true:
		_drop_silent()
		return
	_carry()

func _carry() -> void:
	var cam := player.get("camera") as Camera3D
	if cam == null:
		return
	var fwd := -cam.global_transform.basis.z
	var target := cam.global_position + fwd * HOLD_DIST + Vector3(0, -HOLD_DROP, 0)
	if held_kind == "prop":
		var rb := held as RigidBody3D
		if rb != null:
			if not rb.freeze:
				rb.freeze = true
				rb.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			rb.global_position = rb.global_position.lerp(target, 0.35)
			rb.global_rotation = rb.global_rotation.lerp(cam.global_transform.basis.get_euler(), 0.25)
	elif held_kind == "boat":
		held.global_position = held.global_position.lerp(target, 0.35)

# ---------- Public API ----------
func try_pick_up(p: Node3D) -> bool:
	player = p
	if held != null:
		if Input.is_action_pressed("block"):
			_drop()
		else:
			_throw()
		return true
	if _try_interaction_point():
		return true
	var item := _nearest_throwable()
	if item == null:
		return false
	var cls: String = str(item.get_meta("mass_class", "light"))
	if item.is_in_group("boats"):
		cls = "boat"
	var cls_rank: int = int({"light": 0, "medium": 1, "heavy": 2, "boat": 1}.get(cls, 0))
	var player_rank: int = _player_capacity(p)
	if cls_rank > player_rank:
		_msg("Too heavy to lift (%s)." % cls)
		return true
	if not _can_act(p):
		return false
	_pick_up(item, cls)
	return true

func hud_prompt() -> Array:
	if not is_inside_tree() or player == null or not is_instance_valid(player):
		return ["", -1.0]
	if held != null:
		var tag: String = "object"
		if held.has_meta("tags"):
			var tags: Array = held.get_meta("tags")
			if not tags.is_empty():
				tag = str(tags[0])
		elif held.is_in_group("boats"):
			var cfg = held.get("cfg")
			tag = str(cfg.label) if cfg != null else "boat"
		return ["HOLDING %s: G throw  |  RMB drop" % tag.to_upper(), -1.0]
	var ip := _nearest_interaction_point()
	if ip != null:
		var k: String = str(ip.get_meta("kind", "use"))
		return ["%s: G to %s" % [k.to_upper(), k], -1.0]
	var item := _nearest_throwable()
	if item != null:
		var tag2: String = "object"
		if item.has_meta("tags"):
			var tags2: Array = item.get_meta("tags")
			if not tags2.is_empty():
				tag2 = str(tags2[0])
		elif item.is_in_group("boats"):
			var cfg2 = item.get("cfg")
			tag2 = str(cfg2.label) if cfg2 != null else "boat"
		var cls2: String = str(item.get_meta("mass_class", "light"))
		if item.is_in_group("boats"):
			cls2 = "boat"
		return ["G: GRAB %s (%s)" % [tag2.to_upper(), cls2], -1.0]
	return ["", -1.0]

# ---------- Pickup / throw / drop ----------
func _pick_up(item: Node3D, cls: String) -> void:
	held = item
	if item is RigidBody3D:
		held_kind = "prop"
		var rb := item as RigidBody3D
		held_orig_freeze = rb.freeze
		rb.freeze = true
		rb.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		rb.collision_layer = 0
		rb.collision_mask = 0
	elif item.is_in_group("boats"):
		held_kind = "boat"
		if item.has_method("set_captured"):
			item.set_captured(true)
	if player.has_method("add_trauma"):
		player.add_trauma(0.15)
	_msg("Picked up: %s" % cls)

func _throw() -> void:
	if held == null or not is_instance_valid(held) or throw_cd > 0.0:
		return
	if player.get("stamina") != null and float(player.stamina) < THROW_COST:
		_msg("Too winded to throw")
		return
	if player.has_method("_spend"):
		player._spend(THROW_COST)
	throw_cd = 0.4
	var cam := player.get("camera") as Camera3D
	if cam == null:
		_drop_silent()
		return
	var fwd := -cam.global_transform.basis.z
	var item := held
	var kind := held_kind
	held = null
	held_kind = ""
	if kind == "prop":
		var rb := item as RigidBody3D
		var cls: String = str(rb.get_meta("mass_class", "light"))
		var mass_k: float = float({"light": 1.0, "medium": 1.35, "heavy": 1.75}.get(cls, 1.0))
		var mom: float = 0.0
		if player.get("dyn") != null and player.dyn.has_method("momentum"):
			mom = clampf(float(player.dyn.momentum()), -1.0, 1.0)
		var speed: float = THROW_BASE_SPEED * mass_k * (1.0 + 0.35 * maxf(mom, 0.0))
		rb.freeze = false
		rb.collision_layer = 1 << 3
		rb.collision_mask = 1 | (1 << 3)
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
		rb.apply_central_impulse(fwd * speed * rb.mass + Vector3.UP * 2.5 * rb.mass)
		rb.set_meta("_thrown_by_player", true)
		rb.set_meta("_thrown_mass_k", mass_k)
		if not rb.body_entered.is_connected(_on_prop_hit):
			rb.body_entered.connect(_on_prop_hit.bind(rb))
	elif kind == "boat":
		if item.has_method("set_captured"):
			item.set_captured(false)
		_throw_boat(item, fwd)
	if player.has_method("add_trauma"):
		player.add_trauma(0.25)
	_msg("Thrown!")

func _throw_boat(boat: Node3D, dir: Vector3) -> void:
	if boat.has_method("on_thrown"):
		boat.on_thrown(dir * 22.0 + Vector3.UP * 6.0)
		return
	boat.set_meta("_thrown_by_player", true)
	var tw := boat.create_tween()
	tw.tween_property(boat, "global_position",
		boat.global_position + dir * 10.0 + Vector3.UP * 2.5, 0.6)
	tw.tween_callback(func():
		if boat.has_method("take_damage"):
			boat.take_damage(40.0, false, "impact"))

func _drop() -> void:
	if held == null:
		return
	var item := held
	var kind := held_kind
	held = null
	held_kind = ""
	if kind == "prop":
		var rb := item as RigidBody3D
		rb.freeze = held_orig_freeze
		rb.collision_layer = 1 << 3
		rb.collision_mask = 1 | (1 << 3)
	elif kind == "boat" and item.has_method("set_captured"):
		item.set_captured(false)
	_msg("Dropped")

func _drop_silent() -> void:
	if held == null:
		return
	var item := held
	var kind := held_kind
	held = null
	held_kind = ""
	if kind == "prop":
		var rb := item as RigidBody3D
		if is_instance_valid(rb):
			rb.freeze = held_orig_freeze
			rb.collision_layer = 1 << 3
			rb.collision_mask = 1 | (1 << 3)
	elif kind == "boat" and is_instance_valid(item) and item.has_method("set_captured"):
		item.set_captured(false)

# ---------- Impact: damage + explosion ----------
func _on_prop_hit(body: Node, prop: RigidBody3D) -> void:
	if not is_instance_valid(prop) or not prop.has_meta("_thrown_by_player"):
		return
	var speed: float = prop.linear_velocity.length()
	if speed < PROP_IMPACT_MIN_SPEED:
		return
	var mass_k: float = float(prop.get_meta("_thrown_mass_k", 1.0))
	var cls: String = str(prop.get_meta("mass_class", "light"))
	var dmg: float = mass_k * speed * IMPACT_DAMAGE_MULT \
		* float({"light": 1.0, "medium": 1.6, "heavy": 2.4}.get(cls, 1.0))
	var hit_pos: Vector3 = prop.global_position

	if body.is_in_group("kaiju") and body.has_method("take_damage"):
		body.take_damage(dmg, false, "impact", hit_pos)
		if body.has_method("apply_stun"):
			body.apply_stun(0.35)
		# No shove: the stun + damage + explosion carry the impact. Adding to the kaiju's
		# velocity makes it slide on the ground for the next several frames, which reads badly.
		_explode(prop, 2.0)
	elif body is StaticBody3D and body.has_meta("structure_id"):
		var sid: String = str(body.get_meta("structure_id"))
		var map := BattleMaps.current
		if map != null and map.has_method("damage_structure"):
			map.damage_structure(sid, dmg, "impact")
		_explode(prop, 2.0)
	elif body is RigidBody3D and body.is_in_group("movable_prop"):
		body.apply_central_impulse(prop.linear_velocity * prop.mass * 0.6)
		_explode(prop, 2.0)
	elif body is StaticBody3D:
		_explode(prop, 2.0)
	else:
		_explode(prop, 2.0)
	prop.remove_meta("_thrown_by_player")

func _explode(prop: RigidBody3D, radius: float) -> void:
	if not is_instance_valid(prop):
		return
	var pos: Vector3 = prop.global_position
	var cls: String = str(prop.get_meta("mass_class", "light"))
	var explosive: bool = _has_tag(prop, "explosive")
	var blast: float = radius * (1.6 if explosive else 1.0) \
		* float({"light": 1.0, "medium": 1.3, "heavy": 1.6}.get(cls, 1.0))

	if is_inside_tree():
		for n in get_tree().get_nodes_in_group("kaiju"):
			if n is Node3D and (n as Node3D).global_position.distance_to(pos) <= blast * 3.0 \
					and n.has_method("take_damage"):
				var falloff: float = clampf(1.0 - (n as Node3D).global_position.distance_to(pos) / (blast * 3.0), 0.0, 1.0)
				n.take_damage(22.0 * falloff * (1.5 if explosive else 1.0), false, "explosion", pos)

	var map := BattleMaps.current
	if map != null and map.has_method("damage_structures_in_radius"):
		map.damage_structures_in_radius(pos, blast, 30.0 * (1.5 if explosive else 1.0), "explosion")

	if is_inside_tree():
		for p in get_tree().get_nodes_in_group("player"):
			if p is Node3D and (p as Node3D).global_position.distance_to(pos) <= blast * 2.5 \
					and p.has_method("take_damage"):
				var falloff: float = clampf(1.0 - (p as Node3D).global_position.distance_to(pos) / (blast * 2.5), 0.0, 1.0)
				p.take_damage(8.0 * falloff, false, "explosion")

	# Visuals: two-stage white → orange fireball matching meltdown's blast look
	if is_inside_tree():
		var parent: Node = get_parent() if get_parent() != null else get_tree().current_scene
		ExplosionEffect.spawn(parent, pos, blast, explosive)

	var fx := get_node_or_null("/root/Fx")
	if fx != null and fx.has_method("hit_stop"):
		fx.hit_stop(0.05)
	prop.queue_free()

func _has_tag(prop: Object, tag: String) -> bool:
	if not prop.has_meta("tags"):
		return false
	var tags: Array = prop.get_meta("tags")
	return tags.has(tag)

# ---------- Interaction points ----------
func _nearest_interaction_point() -> Marker3D:
	if player == null or not is_instance_valid(player) or not is_inside_tree():
		return null
	var cam := player.get("camera") as Camera3D
	if cam == null:
		return null
	var origin := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var best: Marker3D = null
	var best_d := 999.0
	for m in get_tree().get_nodes_in_group("interaction_point"):
		if not (m is Marker3D):
			continue
		var kind: String = str(m.get_meta("kind", ""))
		if not kind in ["topple", "climb", "throw_anchor"]:
			continue
		var d: float = (m as Marker3D).global_position.distance_to(origin)
		if d > 14.0:
			continue
		var to: Vector3 = (m as Marker3D).global_position - origin
		if to.length() > 0.01 and fwd.dot(to.normalized()) < 0.2:
			continue
		if d < best_d:
			best_d = d
			best = m
	return best

func _try_interaction_point() -> bool:
	var ip := _nearest_interaction_point()
	if ip == null:
		return false
	var kind: String = str(ip.get_meta("kind", ""))
	var owner_id: String = str(ip.get_meta("owner_id", ""))
	match kind:
		"topple":
			var map := BattleMaps.current
			if map != null and map.has_method("topple_structure"):
				map.topple_structure(owner_id)
				return true
		"climb":
			_climb_to(ip)
			return true
		"throw_anchor":
			_anchor_throw(ip)
			return true
	return false

func _climb_to(m: Marker3D) -> void:
	var body := player as CharacterBody3D
	if body == null:
		return
	body.global_position = m.global_position + Vector3(0, 1.0, 0)
	body.velocity = Vector3.ZERO
	if body.has_method("add_trauma"):
		body.add_trauma(0.3)
	_msg("Climbed")

func _anchor_throw(m: Marker3D) -> void:
	if held == null or held_kind != "prop":
		_msg("Nothing to anchor")
		return
	var cam := player.get("camera") as Camera3D
	if cam == null:
		return
	var target := m.global_position
	var from: Vector3 = cam.global_position - cam.global_transform.basis.z * HOLD_DIST
	var dir := (target - from).normalized()
	var rb := held as RigidBody3D
	held = null
	held_kind = ""
	rb.freeze = false
	rb.collision_layer = 1 << 3
	rb.collision_mask = 1 | (1 << 3)
	rb.linear_velocity = Vector3.ZERO
	rb.angular_velocity = Vector3.ZERO
	rb.apply_central_impulse(dir * 30.0 * rb.mass + Vector3.UP * 3.0 * rb.mass)
	rb.set_meta("_thrown_by_player", true)
	rb.set_meta("_thrown_mass_k", 1.0)
	if not rb.body_entered.is_connected(_on_prop_hit):
		rb.body_entered.connect(_on_prop_hit.bind(rb))
	_msg("Anchored throw")

# ---------- Helpers ----------
func _nearest_throwable() -> Node3D:
	if player == null or not is_instance_valid(player) or not is_inside_tree():
		return null
	var cam := player.get("camera") as Camera3D
	if cam == null:
		return null
	var origin := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var best: Node3D = null
	var best_d := 999.0

	for n in get_tree().get_nodes_in_group("movable_prop"):
		var rb := n as RigidBody3D
		if rb == null or rb == held:
			continue
		var d: float = rb.global_position.distance_to(origin)
		if d > REACH:
			continue
		var to: Vector3 = rb.global_position - origin
		if to.length() > 0.01 and fwd.dot(to.normalized()) < CONE:
			continue
		if d < best_d:
			best_d = d
			best = rb

	if best == null:
		for b in get_tree().get_nodes_in_group("boats"):
			if b is Node3D and b != held and b.has_method("can_be_lifted") and b.can_be_lifted():
				var d2: float = (b as Node3D).global_position.distance_to(origin)
				if d2 > REACH:
					continue
				var to2: Vector3 = (b as Node3D).global_position - origin
				if to2.length() > 0.01 and fwd.dot(to2.normalized()) < CONE:
					continue
				if d2 < best_d:
					best_d = d2
					best = b
	return best

func _player_capacity(p: Node3D) -> int:
	if p.has_method("part"):
		var l: float = float(p.part("arm_l"))
		var r: float = float(p.part("arm_r"))
		if l <= 0.0 or r <= 0.0:
			return 0
		if (l + r) * 0.5 >= 0.7:
			return 1
	return 0

func _can_act(p: Node3D) -> bool:
	if p.get("dead") == true or p.get("crew_lost") == true:
		return false
	if p.get("stun_timer") != null and float(p.stun_timer) > 0.0:
		return false
	if p.get("dyn") != null and p.dyn.has_method("can_control") and not p.dyn.can_control():
		return false
	return true

func _msg(text: String) -> void:
	if player != null and player.get("crew") != null:
		player.crew.chatter.emit("COMBAT", text, Color(0.8, 0.9, 1.0))
