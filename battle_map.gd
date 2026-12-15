class_name BattleMap
extends Node3D
## Base for arena maps: builds terrain and set dressing from primitives at runtime.
##
## Hooks for combat (not used by combat yet):
## - group "movable_prop": small RigidBody3D objects (containers, cars, hay bales...).
##   meta "tags" (Array[String]), meta "mass_class" ("light"/"medium"/"heavy").
## - group "map_structure": large StaticBody3D landmarks (cranes, barns, silos, pylons...).
##   meta "tags", meta "structure_id".
## - group "interaction_point": Marker3D children of props/structures, meta "kind"
##   ("grab", "topple", "climb", "cover", "hazard", "throw_anchor") and meta "owner_id".
## Props and structures sit on their own physics layers so they never block movement or AI
## until combat code opts in by adding those layers to a mask.

const PROP_LAYER := 1 << 3           # physics layer 4
const STRUCTURE_LAYER := 1 << 2      # physics layer 3

var map_id := ""
var water_rect := Rect2()             # xz area that is sea (empty = landlocked)
var land_y: float = Fx.WATER_LEVEL + 0.3   # typed: Fx <-> BattleMaps cycle breaks inference on fresh import
var player_spawn := Vector3(0, 10, 20)
var kaiju_spawn := Vector3(0, 1, -30)

var _mats := {}
var _ids := 0


## Override: build everything as children.
func build() -> void:
	pass

## Override for terrain with slopes/sea.
func ground_y(_pos: Vector3) -> float:
	return land_y

func is_water(pos: Vector3) -> bool:
	return water_rect.has_point(Vector2(pos.x, pos.z)) and ground_y(pos) < Fx.WATER_LEVEL

## Sky/ground tint the map wants before weather is applied.
func ground_color() -> Color:
	return Color(0.4, 0.45, 0.35)


# ---------- Primitive helpers ----------
func mat(color: Color, emissive := 0.0) -> StandardMaterial3D:
	var key := "%s/%s" % [color, emissive]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.9
		if emissive > 0.0:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = emissive
		_mats[key] = m
	return _mats[key]

func box(parent: Node, size: Vector3, pos: Vector3, color: Color, rot_y := 0.0, emissive := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat(color, emissive)
	mi.mesh = bm
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	return mi

func cyl(parent: Node, radius: float, height: float, pos: Vector3, color: Color, top := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius if top < 0.0 else top
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 12
	cm.material = mat(color)
	mi.mesh = cm
	mi.position = pos
	parent.add_child(mi)
	return mi

func sphere(parent: Node, radius: float, pos: Vector3, color: Color, squash := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	sm.material = mat(color)
	mi.mesh = sm
	mi.position = pos
	mi.scale = squash
	parent.add_child(mi)
	return mi

func roof(parent: Node, size: Vector3, pos: Vector3, color: Color, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = size
	pm.material = mat(color)
	mi.mesh = pm
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	return mi

## Walkable ground slab (layer 1) whose top is at `top_y`.
func ground_slab(rect: Rect2, top_y: float, color: Color, depth := 2.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Ground"
	add_child(body)
	var size := Vector3(rect.size.x, depth, rect.size.y)
	var center := Vector3(rect.get_center().x, top_y - depth * 0.5, rect.get_center().y)
	box(body, size, center, color)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = center
	body.add_child(cs)
	return body

## Ramp rising along +z from y0 at z0 to y1 at z1, spanning x0..x1 (walkable, layer 1).
func ramp(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Ramp"
	add_child(body)
	var pts := PackedVector3Array([
		Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x0, y1, z1), Vector3(x1, y1, z1),
		Vector3(x0, y0, z1), Vector3(x1, y0, z1)])
	var cs := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	cs.shape = shape
	body.add_child(cs)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [pts[0], pts[2], pts[1], pts[1], pts[2], pts[3]]:
		st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m: StandardMaterial3D = mat(color).duplicate()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	body.add_child(mi)
	return body


# ---------- Tagged gameplay objects ----------
func _next_id(prefix: String) -> String:
	_ids += 1
	return "%s_%d" % [prefix, _ids]

## Large landmark. `shape_size` is a box collider centred `shape_offset` above `pos`.
func structure(kind: String, pos: Vector3, tags: Array, shape_size: Vector3, shape_offset := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	var sid := _next_id(kind)
	body.name = sid
	body.position = pos
	body.collision_layer = STRUCTURE_LAYER
	body.collision_mask = 0
	body.add_to_group("map_structure")
	body.set_meta("structure_id", sid)
	body.set_meta("tags", tags)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = shape_size
	cs.shape = shape
	cs.position = shape_offset
	body.add_child(cs)
	add_child(body)
	return body

## Small physics object a Jaeger or kaiju could later pick up, kick or throw.
func movable(kind: String, size: Vector3, pos: Vector3, color: Color, tags: Array, mass: float, rot_y := 0.0, round := false) -> RigidBody3D:
	var rb := RigidBody3D.new()
	var pid := _next_id(kind)
	rb.name = pid
	rb.position = pos
	rb.rotation.y = rot_y
	rb.mass = mass
	rb.collision_layer = PROP_LAYER
	rb.collision_mask = 1 | PROP_LAYER
	rb.can_sleep = true
	rb.add_to_group("movable_prop")
	rb.set_meta("tags", tags)
	rb.set_meta("mass_class", "light" if mass < 4000.0 else ("medium" if mass < 20000.0 else "heavy"))
	var cs := CollisionShape3D.new()
	if round:
		var c := CylinderShape3D.new()
		c.radius = size.y * 0.5
		c.height = size.x
		cs.shape = c
		cs.rotation.z = PI * 0.5
		var mi := cyl(rb, size.y * 0.5, size.x, Vector3.ZERO, color)
		mi.rotation.z = PI * 0.5
	else:
		var b := BoxShape3D.new()
		b.size = size
		cs.shape = b
		box(rb, size, Vector3.ZERO, color)
	rb.add_child(cs)
	add_child(rb)
	point(rb, "grab", Vector3(0, size.y * 0.5, 0))
	return rb

func point(owner_node: Node3D, kind: String, local_pos: Vector3) -> Marker3D:
	var m := Marker3D.new()
	m.name = "IP_" + kind
	m.position = local_pos
	m.add_to_group("interaction_point")
	m.set_meta("kind", kind)
	m.set_meta("owner_id", str(owner_node.name))
	owner_node.add_child(m)
	return m
