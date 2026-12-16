class_name StructureDamage
extends RefCounted
## Registry of structure HP and destruction state for BattleMap. The map owns the bodies;
## this class owns the bookkeeping so BattleMap.damage_structure()/topple_structure()/
## damage_structures_in_radius() can act on them.
##
## Usage from BattleMap:
##   StructureDamage.hp_for(kind, tags)             -> default HP
##   StructureDamage.destroy(body, visuals, world)  -> swap body for debris + rubble
##   StructureDamage.topple(body, visuals, world, fall_dir) -> rotate over, then destroy
##   StructureDamage.tick_debris()                  -> freeze settled chunks (call per frame)

const HP_BY_TAG := {
	"crane": 280.0, "warehouse": 420.0, "building": 520.0, "barn": 320.0,
	"silo": 260.0, "fuel_tank": 140.0, "pylon": 120.0, "pier": 220.0,
	"oil_rig": 300.0, "farmhouse": 220.0,
}
const DEFAULT_HP := 250.0
const DEBRIS_GROUP := "structure_debris"
const DEBRIS_FREEZE_AFTER := 8.0       # seconds before a chunk freezes
const DEBRIS_MAX_CHUNKS := 6
const CHUNK_MASS := 400.0

static func hp_for(kind: String, tags: Array) -> float:
	for t in tags:
		if HP_BY_TAG.has(str(t)):
			return float(HP_BY_TAG[str(t)])
	return float(HP_BY_TAG.get(kind, DEFAULT_HP))

# ---------- Destroy: swap the StaticBody3D for debris chunks + a walkable rubble mound ----------
static func destroy(body: StaticBody3D, visuals: Array, world: Node3D) -> void:
	if body == null or not is_instance_valid(body):
		return
	var parent: Node = world if world != null else body.get_parent()
	var pos := body.global_position
	var footprint := Vector3(6, 0.6, 6)
	var cs := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if cs != null and cs.shape is BoxShape3D:
		var b := cs.shape as BoxShape3D
		footprint = Vector3(b.size.x, 0.6, b.size.z)
		pos += cs.position

	# Debris chunks: reuse the visual nodes' transforms, turn each into a RigidBody3D box.
	for i in min(visuals.size(), DEBRIS_MAX_CHUNKS):
		var v: MeshInstance3D = visuals[i]
		if v == null or not is_instance_valid(v):
			continue
		var rb := RigidBody3D.new()
		rb.name = "Debris"
		rb.mass = CHUNK_MASS
		rb.add_to_group(DEBRIS_GROUP)
		rb.collision_layer = 1
		rb.collision_mask = 1
		rb.can_sleep = true
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var sz := Vector3(2.0, 2.0, 2.0)
		if v.mesh is BoxMesh:
			sz = (v.mesh as BoxMesh).size
		bm.size = sz * 0.7
		mi.mesh = bm
		mi.material_override = v.material_override
		rb.add_child(mi)
		parent.add_child(rb)
		rb.global_position = v.global_position
		rb.global_rotation = v.global_rotation
		var dir: Vector3 = v.global_position - pos
		if dir.length() < 0.1:
			dir = Vector3(randf_range(-1, 1), 1, randf_range(-1, 1))
		dir = dir.normalized()
		rb.apply_central_impulse(dir * 8.0 * rb.mass + Vector3.UP * 5.0 * rb.mass)
		rb.set_meta("_freeze_at", Time.get_ticks_msec() + int(DEBRIS_FREEZE_AFTER * 1000.0))

	# Rubble mound: a short StaticBody3D the actors can stand on (layer 1 + structure layer).
	var mound := StaticBody3D.new()
	mound.name = "Rubble"
	mound.add_to_group("map_structure")
	mound.collision_layer = 1 | (1 << 2)
	mound.collision_mask = 0
	var cs2 := CollisionShape3D.new()
	var box2 := BoxShape3D.new()
	box2.size = footprint
	cs2.shape = box2
	mound.add_child(cs2)
	var m2 := MeshInstance3D.new()
	var bm2 := BoxMesh.new()
	bm2.size = footprint
	var rubble_mat := StandardMaterial3D.new()
	rubble_mat.albedo_color = Color(0.35, 0.33, 0.30)
	bm2.material = rubble_mat
	m2.mesh = bm2
	mound.add_child(m2)
	parent.add_child(mound)
	mound.global_position = Vector3(pos.x, pos.y + footprint.y * 0.5, pos.z)
	mound.set_meta("structure_id", "")
	mound.set_meta("tags", ["rubble"])

	# Fade the original visuals and remove the body
	for v in visuals:
		if v != null and is_instance_valid(v):
			v.queue_free()
	body.queue_free()

	# Splash / dust
	var tree := Engine.get_main_loop() as SceneTree
	var fx := tree.root.get_node_or_null("Fx") if tree != null else null
	if fx != null and fx.has_method("splash"):
		fx.splash(pos, 1.2)

# ---------- Topple: rotate about the base, then destroy ----------
static func topple(body: StaticBody3D, visuals: Array, world: Node3D, fall_dir: Vector3) -> void:
	if body == null or not is_instance_valid(body):
		return
	var parent: Node = world if world != null else body.get_parent()
	var pos := body.global_position
	var pivot := Node3D.new()
	pivot.name = "TopplePivot"
	parent.add_child(pivot)
	pivot.global_position = pos
	# Re-parent visuals under the pivot so the whole structure rotates together
	for v in visuals:
		if v != null and is_instance_valid(v):
			var t: Transform3D = v.global_transform
			v.get_parent().remove_child(v)
			pivot.add_child(v)
			v.global_transform = t
	# Fall direction: lateral axis is cross(fall_dir, UP). Angle is around that axis.
	var axis := fall_dir.normalized().cross(Vector3.UP).normalized()
	if axis.length() < 0.01:
		axis = Vector3.RIGHT
	var angle := deg_to_rad(80.0)
	var tw := pivot.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# Use a rotation basis on the pivot's transform: rotate around `axis` by `angle`.
	var target_basis := Basis(axis, angle)
	tw.tween_method(func(k: float):
		pivot.global_transform = Transform3D(Basis(axis, angle * k), pos), 0.0, 1.0, 1.4)
	tw.tween_callback(func(): destroy(body, visuals, parent))

# ---------- Per-frame freeze of settled chunks ----------
static func tick_debris() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var now := Time.get_ticks_msec()
	for n in tree.get_nodes_in_group(DEBRIS_GROUP):
		var rb := n as RigidBody3D
		if rb == null or rb.freeze:
			continue
		if now >= int(rb.get_meta("_freeze_at", 0)):
			rb.freeze = true
			rb.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			rb.remove_meta("_freeze_at")
