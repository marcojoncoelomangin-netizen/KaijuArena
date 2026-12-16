extends BattleMap
## Open Sea — all-water arena with rocks, floating buoys, two compact oil platforms,
## and a massive floodlit Sea Wall along the south side (no wooden piers).

const ARENA_HALF := 165.0
const WALL_Z0 := 88.0
const WALL_Z1 := 104.0
const WALL_H := 28.0
const PLATFORM_POS := [Vector3(-46, 0, -22), Vector3(48, 0, 14)]

var _buoy_nodes: Array[Node3D] = []

func build() -> void:
	water_rect = Rect2(-ARENA_HALF, -ARENA_HALF, ARENA_HALF * 2.0, ARENA_HALF * 2.0)
	land_y = water_level() - 2.0
	player_spawn = Vector3(0, 10, 34)
	kaiju_spawn = Vector3(0, 1.0, -48)

	var rocks_node := get_parent().get_node_or_null("Rocks")
	if rocks_node != null:
		rocks_node.queue_free()

	# Flat seabed (plain material so PSX never hides the huge floor)
	_ground_slab_safe(Rect2(-ARENA_HALF, -ARENA_HALF, ARENA_HALF * 2.0, ARENA_HALF * 2.0),
		land_y, Color(0.18, 0.22, 0.28), 4.0)

	_rocks()
	_sea_wall()
	_platform(PLATFORM_POS[0], ["oil_rig", "topple", "climb", "hazard"])
	_platform(PLATFORM_POS[1], ["oil_rig", "topple", "climb", "hazard"])
	_buoys()
	set_process(true)

func ground_y(_pos: Vector3) -> float:
	return land_y

func _ground_slab_safe(rect: Rect2, top_y: float, color: Color, depth: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Ground"
	add_child(body)
	var size := Vector3(rect.size.x, depth, rect.size.y)
	var center := Vector3(rect.get_center().x, top_y - depth * 0.5, rect.get_center().y)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.material = m
	mi.mesh = bm
	mi.position = center
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = center
	body.add_child(cs)
	return body

func _process(_delta: float) -> void:
	# Only bob buoys that are still floating freely (not picked up by MapProps, not thrown).
	var t := Time.get_ticks_msec() * 0.001
	var mp := get_tree().get_first_node_in_group("map_props") as MapProps
	var held_node: Node3D = mp.get("held") as Node3D if mp != null else null
	for b in _buoy_nodes:
		if b == null or not is_instance_valid(b):
			continue
		if b == held_node:
			continue
		var rb := b as RigidBody3D
		if rb != null and (not rb.freeze or rb.gravity_scale > 0.01):
			continue
		var base_y: float = float(b.get_meta("_base_y", b.global_position.y))
		b.global_position.y = base_y + sin(t * 1.8 + float(b.get_instance_id() % 7)) * 0.25
		b.rotation.z = sin(t * 1.4 + float(b.get_instance_id() % 5)) * 0.08

# =====================================================================
# ROCKS RING (solid)
# =====================================================================

func _rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for i in 22:
		var a := TAU * float(i) / 22.0 + rng.randf_range(-0.08, 0.08)
		var r := rng.randf_range(78.0, 108.0)
		var x := cos(a) * r
		var z := sin(a) * r
		if z > WALL_Z0 - 14.0:
			continue
		var size := rng.randf_range(3.2, 6.5)
		_rock(Vector3(x, land_y + size * 0.4, z), size, rng)

func _rock(pos: Vector3, size: float, rng: RandomNumberGenerator) -> void:
	var body := StaticBody3D.new()
	body.name = "Rock"
	body.add_to_group("map_structure")
	body.collision_layer = 1 | (1 << 2)
	body.collision_mask = 0
	body.position = pos
	body.set_meta("tags", ["rock", "cover"])
	add_child(body)

	var cs := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = size * 0.85
	cs.shape = shape
	body.add_child(cs)

	sphere(body, size, Vector3.ZERO, Color(0.32, 0.31, 0.29),
		Vector3(1.0, rng.randf_range(0.6, 0.95), 1.0))
	sphere(body, size * 0.55,
		Vector3(rng.randf_range(-0.4, 0.4) * size, size * 0.4, rng.randf_range(-0.4, 0.4) * size),
		Color(0.36, 0.35, 0.33), Vector3(1.0, 0.7, 1.0))
	sphere(body, size * 0.4,
		Vector3(rng.randf_range(-0.5, 0.5) * size, size * 0.25, rng.randf_range(-0.5, 0.5) * size),
		Color(0.28, 0.27, 0.25), Vector3(1.0, 0.65, 1.0))

	point(body, "cover", Vector3(0, size * 0.8, 0))
	point(body, "climb", Vector3(0, size * 1.1, 0))

# =====================================================================
# MASSIVE SEA WALL (south side — clean concrete, no wooden piers)
# =====================================================================

func _sea_wall() -> void:
	var w := ARENA_HALF * 2.0
	var cx := 0.0
	var cz := (WALL_Z0 + WALL_Z1) * 0.5
	var base_y := water_level()
	var top_y := base_y + WALL_H
	var mid_y := (base_y + top_y) * 0.5

	var wall := structure("sea_wall", Vector3(cx, mid_y, cz),
		["sea_wall", "wall", "destructible", "cover"],
		Vector3(w, WALL_H, WALL_Z1 - WALL_Z0), Vector3.ZERO)
	box(wall, Vector3(w, WALL_H, WALL_Z1 - WALL_Z0), Vector3.ZERO, Color(0.42, 0.43, 0.45))
	box(wall, Vector3(w, 4.0, 4.0), Vector3(0, -WALL_H * 0.5 + 2.0, -(WALL_Z1 - WALL_Z0) * 0.5 - 1.5),
		Color(0.34, 0.35, 0.38))
	box(wall, Vector3(w, 0.8, 6.0), Vector3(0, WALL_H * 0.5 + 0.4, 0), Color(0.5, 0.5, 0.52))
	box(wall, Vector3(w, 1.2, 0.8), Vector3(0, WALL_H * 0.5 + 1.4, -(WALL_Z1 - WALL_Z0) * 0.5 + 0.4),
		Color(0.55, 0.55, 0.58))
	box(wall, Vector3(w, 1.1, 0.4), Vector3(0, -WALL_H * 0.5 + 2.6, -(WALL_Z1 - WALL_Z0) * 0.5 - 0.2),
		Color(0.88, 0.72, 0.14))

	var bays := 11
	for i in bays + 1:
		var bx := -w * 0.5 + (w / bays) * i
		box(wall, Vector3(3.2, WALL_H + 2.0, (WALL_Z1 - WALL_Z0) + 2.5),
			Vector3(bx, 0.5, -1.2), Color(0.36, 0.37, 0.4))
		box(wall, Vector3(2.2, 12.0, 2.4), Vector3(bx, -WALL_H * 0.5 + 8.0, -(WALL_Z1 - WALL_Z0) * 0.5 - 1.5),
			Color(0.3, 0.31, 0.34))
		box(wall, Vector3(0.7, 0.7, 0.7), Vector3(bx, WALL_H * 0.5 + 2.4, -(WALL_Z1 - WALL_Z0) * 0.5 + 1.0),
			Color(1.0, 0.15, 0.1), 0.0, 3.5)
	for i in bays:
		var bx := -w * 0.5 + (w / bays) * (i + 0.5)
		box(wall, Vector3((w / bays) - 4.0, WALL_H * 0.62, 0.5),
			Vector3(bx, -2.0, -(WALL_Z1 - WALL_Z0) * 0.5 - 0.3), Color(0.12, 0.13, 0.15))

	var tower_count := 9
	for i in tower_count:
		var tx := -w * 0.44 + (w * 0.88) * float(i) / float(tower_count - 1)
		_wall_floodlight_tower(Vector3(tx, top_y + 1.0, WALL_Z0 + 2.0))
	for i in tower_count - 1:
		var tx := -w * 0.44 + (w * 0.88) * (float(i) + 0.5) / float(tower_count - 1)
		cyl(self, 0.14, 4.5, Vector3(tx, top_y + 3.0, WALL_Z0 + 2.5), Color(0.16, 0.16, 0.18))
		box(self, Vector3(1.4, 0.3, 0.7), Vector3(tx, top_y + 5.3, WALL_Z0 + 2.2),
			Color(1.0, 0.92, 0.72), 0.0, 3.5)

func _wall_floodlight_tower(base: Vector3) -> void:
	cyl(self, 0.45, 18.0, base + Vector3(0, 9.0, 0), Color(0.18, 0.19, 0.21))
	box(self, Vector3(5.4, 0.5, 1.2), base + Vector3(0, 17.8, -0.4), Color(0.18, 0.19, 0.21))
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.96, 0.84)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.94, 0.78)
	lamp_mat.emission_energy_multiplier = 4.0
	for sx: float in [-2.0, -0.7, 0.7, 2.0]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.8, 0.65, 0.35)
		bm.material = lamp_mat
		mi.mesh = bm
		mi.position = base + Vector3(sx, 17.6, -1.1)
		mi.rotation.x = 0.45
		add_child(mi)
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.93, 0.78)
	ol.light_energy = 3.2
	ol.omni_range = 38.0
	ol.position = base + Vector3(0, 16.6, -3.5)
	add_child(ol)

# =====================================================================
# OIL PLATFORMS
# =====================================================================

func _platform(pos: Vector3, tags: Array) -> void:
	var p := structure("oil_rig", pos, tags, Vector3(8, 5, 8), Vector3(0, 2.5, 0))
	var steel := Color(0.6, 0.62, 0.66)
	for lx: float in [-3.0, 3.0]:
		for lz: float in [-3.0, 3.0]:
			cyl(p, 0.5, 6, Vector3(lx, 3, lz), steel)
	box(p, Vector3(8, 0.8, 8), Vector3(0, 6, 0), Color(0.45, 0.45, 0.42))
	for lx: float in [-0.8, 0.8]:
		for lz: float in [-0.8, 0.8]:
			box(p, Vector3(0.25, 4, 0.25), Vector3(lx, 8.2, lz), steel)
	box(p, Vector3(2, 0.3, 2), Vector3(0, 10.2, 0), steel)
	box(p, Vector3(0.2, 3, 0.2), Vector3(2.5, 7.5, -2.5), steel)
	box(p, Vector3(0.5, 0.5, 0.5), Vector3(2.5, 9.2, -2.5), Color(1, 0.3, 0.1), 0.0, 3.0)
	cyl(p, 1.6, 0.12, Vector3(-2.5, 6.5, 2.5), Color(0.8, 0.75, 0.1))
	point(p, "topple", Vector3(0, 1, 0))
	point(p, "climb", Vector3(3, 3, 3))
	point(p, "hazard", Vector3(2.5, 9, -2.5))
	point(p, "grab", Vector3(0, 10, 0))

# =====================================================================
# FLOATING BUOYS
# =====================================================================

func _buoys() -> void:
	var float_y := water_level() + 0.55
	for i in 8:
		var a := TAU * float(i) / 8.0 + 0.25
		var r := 34.0 if i % 2 == 0 else 44.0
		var pos := Vector3(cos(a) * r, float_y, sin(a) * r)
		var b := movable("buoy", Vector3(1.8, 2.4, 1.8), pos, Color(0.88, 0.32, 0.14),
			["buoy", "throwable"], 220.0, randf() * TAU, true)
		b.add_to_group("buoy")
		b.freeze = true
		b.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		b.gravity_scale = 0.0
		b.set_meta("_base_y", float_y)
		box(b, Vector3(0.5, 0.5, 0.5), Vector3(0, 1.55, 0), Color(1.0, 0.2, 0.1), 0.0, 3.5)
		_buoy_nodes.append(b)
