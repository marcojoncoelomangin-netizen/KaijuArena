extends BattleMap
## Rural Region — wide farmland with river valley, paddocks, dairy/milking shed, meat works,
## small town, road network, and evergreen pine forests. 340 m x 340 m.
##
## Player spawns in the south near the dairy; kaiju spawns north up the river valley.
## Bridge crosses the river on the east-west highway.

const MAP_HALF := 170.0

# River corridor running north-south
const RIVER_X0 := -16.0
const RIVER_X1 := 16.0
const RIVER_DEPTH := 1.4
const RIVER_Z0 := -170.0
const RIVER_Z1 := 170.0

# Bridge across the river (on the east-west road)
const BRIDGE_Z := 12.0
const BRIDGE_W := 10.0
const BRIDGE_DECK_H := 2.6

# Spawns
const PLAYER_SPAWN := Vector3(0, 14, 68)
const KAIJU_SPAWN := Vector3(0, 4.0, -88)

const COL_GRASS := Color(0.32, 0.42, 0.2)
const COL_FIELD_A := Color(0.45, 0.55, 0.22)
const COL_FIELD_B := Color(0.7, 0.62, 0.28)
const COL_FIELD_C := Color(0.5, 0.38, 0.22)
const COL_SOIL := Color(0.36, 0.3, 0.2)
const COL_ROAD := Color(0.26, 0.25, 0.23)
const COL_ROAD_MARK := Color(0.85, 0.8, 0.55)
const COL_RIVERBED := Color(0.18, 0.22, 0.26)
const COL_BANK := Color(0.4, 0.34, 0.24)
const COL_WOOD := Color(0.5, 0.16, 0.12)
const COL_BARN_ROOF := Color(0.3, 0.28, 0.27)
const COL_CONCRETE := Color(0.55, 0.55, 0.52)
const COL_BRICK := Color(0.55, 0.32, 0.24)
const COL_TOWN_WALL := Color(0.7, 0.68, 0.62)
const COL_PINE := Color(0.14, 0.3, 0.18)
const COL_PINE_DARK := Color(0.1, 0.22, 0.14)
const COL_PINE_TRUNK := Color(0.3, 0.22, 0.14)
const COL_HAY := Color(0.85, 0.72, 0.35)
const COL_COW := Color(0.6, 0.55, 0.5)
const COL_COW_DARK := Color(0.25, 0.22, 0.2)
const COL_STEEL := Color(0.55, 0.58, 0.62)
const COL_RUST := Color(0.45, 0.28, 0.2)
const COL_WINDOW := Color(1.0, 0.88, 0.55)
const COL_LAMP := Color(1.0, 0.88, 0.62)

const CONTAINERS := [Color(0.3, 0.45, 0.55), Color(0.6, 0.2, 0.15), Color(0.25, 0.4, 0.25)]
const NEON := [Color(1.0, 0.2, 0.5), Color(0.2, 0.85, 1.0), Color(0.95, 0.85, 0.2), Color(1.0, 0.55, 0.15)]

func build() -> void:
	land_y = water_level() + 0.2
	var river_y := water_level() - RIVER_DEPTH
	player_spawn = PLAYER_SPAWN
	kaiju_spawn = KAIJU_SPAWN

	# River water strictly inside the corridor
	water_rect = Rect2(RIVER_X0, RIVER_Z0, RIVER_X1 - RIVER_X0, RIVER_Z1 - RIVER_Z0)

	# Clean default arena rocks
	var rocks := get_parent().get_node_or_null("Rocks")
	if rocks != null:
		rocks.queue_free()

	# Ground slabs: two land halves + river bed
	_ground_slab_safe(Rect2(-MAP_HALF, -MAP_HALF, RIVER_X0 + MAP_HALF, MAP_HALF * 2.0),
		land_y, COL_GRASS, 6.0)
	_ground_slab_safe(Rect2(RIVER_X1, -MAP_HALF, MAP_HALF - RIVER_X1, MAP_HALF * 2.0),
		land_y, COL_GRASS, 6.0)
	_ground_slab_safe(Rect2(RIVER_X0, RIVER_Z0, RIVER_X1 - RIVER_X0, RIVER_Z1 - RIVER_Z0),
		river_y, COL_RIVERBED, 6.0)

	# Riverbank ramps up to the land on both sides
	_river_ramps(land_y, river_y)
	# Riverbank visual soil strips
	_paint_riverbanks()

	_fields()
	_roads()
	_bridge()
	_paddocks()
	_dairy_farm()
	_meat_works()
	_small_town()
	_forests()
	_hills_ring()
	_props()

	set_process(true)

func ground_y(pos: Vector3) -> float:
	if pos.x >= RIVER_X0 and pos.x <= RIVER_X1:
		return water_level() - RIVER_DEPTH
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

# =====================================================================
# RIVER RAMPS + BANKS
# =====================================================================

func _river_ramps(land_y: float, river_y: float) -> void:
	var run := 5.0
	var z := RIVER_Z0 + 6.0
	while z < RIVER_Z1 - 6.0:
		var seg := minf(14.0, RIVER_Z1 - z)
		# West bank wedge
		_wedge(Vector3(RIVER_X0, land_y, z), Vector3(RIVER_X0 + run, river_y, z),
			Vector3(RIVER_X0, land_y, z + seg), Vector3(RIVER_X0 + run, river_y, z + seg),
			Vector3(RIVER_X0, river_y, z + seg), Vector3(RIVER_X0, river_y, z))
		# East bank wedge
		_wedge(Vector3(RIVER_X1, land_y, z), Vector3(RIVER_X1 - run, river_y, z),
			Vector3(RIVER_X1, land_y, z + seg), Vector3(RIVER_X1 - run, river_y, z + seg),
			Vector3(RIVER_X1, river_y, z + seg), Vector3(RIVER_X1, river_y, z))
		z += seg

func _wedge(top_a: Vector3, bot_a: Vector3, top_b: Vector3, bot_b: Vector3,
		base_a: Vector3, base_b: Vector3) -> void:
	var pts := PackedVector3Array([top_a, top_b, bot_b, bot_a,
		top_a, top_b, base_b, base_a, bot_a, bot_b, base_b, base_a])
	var body := StaticBody3D.new()
	add_child(body)
	var cs := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	cs.shape = shape
	body.add_child(cs)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_quad(st, top_a, top_b, bot_b, bot_a)
	_add_quad(st, top_a, top_b, base_b, base_a)
	_add_quad(st, bot_a, bot_b, base_b, base_a)
	st.add_vertex(top_a); st.add_vertex(bot_a); st.add_vertex(base_a)
	st.add_vertex(top_a); st.add_vertex(base_a); st.add_vertex(bot_a)
	st.add_vertex(top_b); st.add_vertex(base_b); st.add_vertex(bot_b)
	st.add_vertex(top_b); st.add_vertex(bot_b); st.add_vertex(base_b)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = COL_BANK
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	body.add_child(mi)

func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)

func _paint_riverbanks() -> void:
	box(self, Vector3(4.0, 0.05, RIVER_Z1 - RIVER_Z0),
		Vector3(RIVER_X0 - 2.0, land_y + 0.03, 0.0), COL_BANK)
	box(self, Vector3(4.0, 0.05, RIVER_Z1 - RIVER_Z0),
		Vector3(RIVER_X1 + 2.0, land_y + 0.03, 0.0), COL_BANK)

# =====================================================================
# FIELDS
# =====================================================================

func _fields() -> void:
	var cols := [COL_FIELD_A, COL_FIELD_B, COL_FIELD_C]
	# Field patches on the west side (outside river)
	for row in 3:
		for col in 2:
			var cx: float = -148.0 + col * 52.0 + 26.0
			var cz: float = -148.0 + row * 56.0 + 28.0
			var col_c: Color = cols[(row + col) % cols.size()]
			box(self, Vector3(44.0, 0.04, 44.0), Vector3(cx, land_y + 0.02, cz), col_c)
			for i in range(-18, 19, 6):
				box(self, Vector3(42.0, 0.06, 0.8), Vector3(cx, land_y + 0.05, cz + i), col_c.darkened(0.22))
	# Field patches on the east side
	for row in 3:
		for col in 2:
			var cx: float = 60.0 + col * 50.0 + 24.0
			var cz: float = -120.0 + row * 60.0 + 28.0
			var col_c: Color = cols[(row + col + 1) % cols.size()]
			if cx > 110.0 and cz > 0.0 and cz < 90.0:
				continue  # leave town area clear
			box(self, Vector3(42.0, 0.04, 42.0), Vector3(cx, land_y + 0.02, cz), col_c)
			for i in range(-16, 17, 6):
				box(self, Vector3(40.0, 0.06, 0.8), Vector3(cx, land_y + 0.05, cz + i), col_c.darkened(0.22))

# =====================================================================
# ROADS
# =====================================================================

func _roads() -> void:
	var y := land_y + 0.06
	# East-West highway (crossing the bridge at z = 12)
	box(self, Vector3(MAP_HALF * 2.0, 0.05, 6.0), Vector3(0, y, BRIDGE_Z), COL_ROAD)
	for x: float in _range_f(-MAP_HALF + 6.0, MAP_HALF - 6.0, 12.0):
		if x > RIVER_X0 - 3.0 and x < RIVER_X1 + 3.0:
			continue
		box(self, Vector3(4.0, 0.04, 0.25), Vector3(x, y + 0.03, BRIDGE_Z), COL_ROAD_MARK)
	# West-side north-south farm road
	box(self, Vector3(5.0, 0.05, MAP_HALF * 2.0), Vector3(-62.0, y, 0.0), COL_ROAD)
	for z: float in _range_f(-MAP_HALF + 6.0, MAP_HALF - 6.0, 12.0):
		box(self, Vector3(0.25, 0.04, 4.0), Vector3(-62.0, y + 0.03, z), COL_ROAD_MARK)
	# East-side north-south town road
	box(self, Vector3(5.0, 0.05, MAP_HALF * 2.0), Vector3(70.0, y, 0.0), COL_ROAD)
	for z: float in _range_f(-MAP_HALF + 6.0, MAP_HALF - 6.0, 12.0):
		box(self, Vector3(0.25, 0.04, 4.0), Vector3(70.0, y + 0.03, z), COL_ROAD_MARK)
	# Town cross streets
	for z: float in [30.0, 60.0, 90.0]:
		box(self, Vector3(70.0, 0.05, 4.5), Vector3(105.0, y, z), COL_ROAD)

func _range_f(a: float, b: float, step: float) -> Array[float]:
	var out: Array[float] = []
	var v := a
	while v <= b:
		out.append(v)
		v += step
	return out

# =====================================================================
# BRIDGE (straight road bridge across river)
# =====================================================================

func _bridge() -> void:
	var deck_y := land_y + BRIDGE_DECK_H
	var span := RIVER_X1 - RIVER_X0 + 4.0
	var mid := Vector3(0.0, deck_y, BRIDGE_Z)

	var deck := structure("bridge_deck", mid, ["bridge", "destructible", "cover"],
		Vector3(span, 0.6, BRIDGE_W), Vector3.ZERO)
	box(deck, Vector3(span, 0.25, BRIDGE_W), Vector3.ZERO, COL_ROAD)
	box(deck, Vector3(span, 0.45, 0.4), Vector3(0, 0.35, -BRIDGE_W * 0.5 + 0.25), COL_CONCRETE)
	box(deck, Vector3(span, 0.45, 0.4), Vector3(0, 0.35, BRIDGE_W * 0.5 - 0.25), COL_CONCRETE)
	for x: float in _range_f(-span * 0.5 + 2.0, span * 0.5 - 2.0, 4.0):
		box(deck, Vector3(2.0, 0.04, 0.22), Vector3(x, 0.15, 0), COL_ROAD_MARK)
	# Support piers under the bridge
	for px: float in [-10.0, 10.0]:
		for pz: float in [-3.5, 3.5]:
			cyl(self, 0.6, 3.0, Vector3(px, water_level() - 0.5, BRIDGE_Z + pz), COL_CONCRETE)
	# Approach ramps
	_ramp_x(Vector3(-span * 0.5, deck_y, BRIDGE_Z), Vector3(-span * 0.5 - 12.0, land_y, BRIDGE_Z), BRIDGE_W)
	_ramp_x(Vector3(span * 0.5, deck_y, BRIDGE_Z), Vector3(span * 0.5 + 12.0, land_y, BRIDGE_Z), BRIDGE_W)

func _ramp_x(top_pt: Vector3, land_pt: Vector3, width: float) -> void:
	var mid := (top_pt + land_pt) * 0.5
	var span := top_pt.distance_to(land_pt)
	var dir := (top_pt - land_pt).normalized()
	var pitch := asin(dir.y)
	var yaw := atan2(dir.x, dir.z)
	var body := StaticBody3D.new()
	add_child(body)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(width, 0.5, span + 0.6)
	cs.shape = sh
	cs.position = mid
	cs.rotation = Vector3(-pitch, yaw, 0)
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 0.35, span + 0.6)
	var m := StandardMaterial3D.new()
	m.albedo_color = COL_ROAD
	m.roughness = 0.95
	bm.material = m
	mi.mesh = bm
	mi.position = mid
	mi.rotation = Vector3(-pitch, yaw, 0)
	add_child(mi)

# =====================================================================
# PADDOCKS (west side)
# =====================================================================

func _paddocks() -> void:
	# 4 fenced paddocks, 44x44 m each, with cattle sheds & hay bales
	var spots := [Vector3(-124, 0, -84), Vector3(-78, 0, -84), Vector3(-124, 0, -30), Vector3(-78, 0, -30)]
	for p in spots:
		_paddock(p)

func _paddock(pos: Vector3) -> void:
	var x0 := pos.x - 22.0
	var x1 := pos.x + 22.0
	var z0 := pos.z - 22.0
	var z1 := pos.z + 22.0
	# Fence posts + rails
	for side in 4:
		var length: float = x1 - x0 if side < 2 else z1 - z0
		var steps := int(length / 4.0)
		for i in steps + 1:
			var t := float(i) / float(steps)
			var fp := Vector3.ZERO
			match side:
				0: fp = Vector3(lerpf(x0, x1, t), land_y, z0)
				1: fp = Vector3(lerpf(x0, x1, t), land_y, z1)
				2: fp = Vector3(x0, land_y, lerpf(z0, z1, t))
				_: fp = Vector3(x1, land_y, lerpf(z0, z1, t))
			cyl(self, 0.14, 1.6, fp + Vector3(0, 0.8, 0), COL_WOOD)
		# Rails (two parallel thin boxes)
		match side:
			0, 1:
				var rz: float = z0 if side == 0 else z1
				box(self, Vector3(length, 0.12, 0.12), Vector3((x0 + x1) * 0.5, land_y + 0.7, rz), COL_WOOD)
				box(self, Vector3(length, 0.12, 0.12), Vector3((x0 + x1) * 0.5, land_y + 1.25, rz), COL_WOOD)
			_:
				var rx: float = x0 if side == 2 else x1
				box(self, Vector3(0.12, 0.12, length), Vector3(rx, land_y + 0.7, (z0 + z1) * 0.5), COL_WOOD)
				box(self, Vector3(0.12, 0.12, length), Vector3(rx, land_y + 1.25, (z0 + z1) * 0.5), COL_WOOD)
	# Grass tint inside paddock
	box(self, Vector3(x1 - x0, 0.04, z1 - z0), Vector3(pos.x, land_y + 0.02, pos.z),
		COL_FIELD_A.darkened(0.15))
	# Open cattle shed (simple wood roof on posts)
	var shed_pos := pos + Vector3(-12, 0, 0)
	var shed := structure("cattle_shed", Vector3(shed_pos.x, land_y, shed_pos.z),
		["shed", "cover", "destructible"], Vector3(10.0, 4.0, 6.0), Vector3(0, 2.0, 0))
	for sx: float in [-4.5, 4.5]:
		for sz: float in [-2.5, 2.5]:
			box(shed, Vector3(0.3, 3.8, 0.3), Vector3(sx, 1.9, sz), COL_WOOD)
	roof(shed, Vector3(11.0, 1.2, 7.0), Vector3(0, 4.0, 0), COL_BARN_ROOF)
	point(shed, "cover", Vector3(0, 1.0, 0))
	# Hay bales inside (throwable)
	for i in 5:
		var hb := pos + Vector3(randf_range(-14, 14), 0, randf_range(-14, 14))
		movable("hay_bale", Vector3(1.6, 1.8, 1.8), hb + Vector3(0, 1.0, 0),
			COL_HAY, ["hay_bale", "throwable", "flammable"], 400.0, randf() * TAU, true)
	# Cows (visual spheres + legs, non-physics)
	for i in 3:
		var cp := pos + Vector3(randf_range(-10, 10), 0, randf_range(-10, 10))
		box(self, Vector3(1.8, 1.0, 0.9), cp + Vector3(0, 1.2, 0), COL_COW)
		box(self, Vector3(0.6, 0.6, 0.5), cp + Vector3(0.9, 1.4, 0), COL_COW_DARK)
		for lx: float in [-0.7, 0.7]:
			for lz: float in [-0.35, 0.35]:
				cyl(self, 0.1, 0.8, cp + Vector3(lx, 0.4, lz), COL_COW_DARK)

# =====================================================================
# DAIRY FARM (south-west near player spawn)
# =====================================================================

func _dairy_farm() -> void:
	# Farmhouse
	var house_pos := Vector3(-40.0, land_y, 68.0)
	_farmhouse(house_pos)
	# Milking shed (large open-sided shed)
	var shed_pos := Vector3(-22.0, land_y, 64.0)
	var shed := structure("milking_shed", shed_pos, ["milking_shed", "cover", "destructible"],
		Vector3(22.0, 6.5, 14.0), Vector3(0, 3.25, 0))
	box(shed, Vector3(22.0, 5.5, 14.0), Vector3(0, 2.75, 0), COL_CONCRETE)
	roof(shed, Vector3(23.0, 2.5, 15.0), Vector3(0, 7.0, 0), COL_STEEL)
	# Roll-up bay doors
	for bx: float in [-7.0, 0.0, 7.0]:
		box(shed, Vector3(5.0, 4.4, 0.15), Vector3(bx, 2.2, -7.1), COL_STEEL.darkened(0.15))
	# Roof vents & pipes
	for i in 4:
		cyl(shed, 0.4, 2.2, Vector3(-8.0 + i * 5.3, 8.4, 4.0), COL_STEEL)
	point(shed, "cover", Vector3(0, 1.5, -8.5))
	point(shed, "climb", Vector3(0, 8.5, 0))
	# Grain silo next to shed
	var silo_pos := Vector3(-8.0, land_y, 62.0)
	var silo := structure("silo", silo_pos, ["silo", "topple", "climb", "grab"],
		Vector3(6.0, 14.0, 6.0), Vector3(0, 7.0, 0))
	cyl(silo, 3.0, 12.0, Vector3(0, 6.0, 0), COL_STEEL)
	sphere(silo, 3.0, Vector3(0, 12.0, 0), COL_STEEL.darkened(0.1), Vector3(1, 0.55, 1))
	cyl(silo, 3.1, 0.6, Vector3(0, 9.5, 0), COL_RUST)
	point(silo, "topple", Vector3(0, 1.5, 0))
	point(silo, "climb", Vector3(0, 13.0, 0))
	# Tractor (throwable) + hay bales + water troughs
	movable("tractor", Vector3(2.4, 2.6, 4.2), Vector3(-30.0, land_y + 1.3, 58.0),
		Color(0.2, 0.5, 0.2), ["tractor", "throwable"], 6000.0, 0.3)
	for i in 4:
		movable("hay_bale", Vector3(1.6, 1.8, 1.8),
			Vector3(-36.0 + i * 4.0, land_y + 1.0, 72.0),
			COL_HAY, ["hay_bale", "throwable", "flammable"], 400.0, randf() * TAU, true)
	# Water tank (throwable)
	movable("water_tank", Vector3(2.6, 2.6, 2.6), Vector3(-14.0, land_y + 1.5, 72.0),
		Color(0.55, 0.62, 0.68), ["tank", "throwable"], 2500.0, 0.0, true)

func _farmhouse(pos: Vector3) -> void:
	var h := structure("farmhouse", pos, ["house", "cover", "destructible"],
		Vector3(12.0, 6.5, 10.0), Vector3(0, 3.25, 0))
	box(h, Vector3(12.0, 5.0, 10.0), Vector3(0, 2.5, 0), COL_TOWN_WALL)
	roof(h, Vector3(13.0, 3.0, 11.0), Vector3(0, 6.5, 0), COL_BARN_ROOF)
	# Porch + lit windows
	box(h, Vector3(12.0, 0.4, 2.5), Vector3(0, 2.6, -6.0), COL_WOOD)
	for sx: float in [-3.5, 3.5]:
		box(h, Vector3(2.4, 1.6, 0.15), Vector3(sx, 3.2, -5.05), COL_WINDOW, 0.0, 1.8)
	box(h, Vector3(1.2, 2.4, 0.15), Vector3(0, 1.2, -5.05), COL_WOOD.darkened(0.2))
	point(h, "cover", Vector3(0, 1.5, -6.5))
	point(h, "climb", Vector3(0, 8.0, 0))

# =====================================================================
# MEAT WORKS (north-west industrial)
# =====================================================================

func _meat_works() -> void:
	var base := Vector3(-96.0, land_y, -110.0)
	# Main processing hall
	var hall := structure("meat_works", base, ["meat_works", "cover", "destructible", "climb"],
		Vector3(34.0, 10.0, 22.0), Vector3(0, 5.0, 0))
	box(hall, Vector3(34.0, 8.5, 22.0), Vector3(0, 4.25, 0), COL_BRICK)
	roof(hall, Vector3(35.0, 3.0, 23.0), Vector3(0, 10.0, 0), COL_STEEL)
	# Loading bays facing south
	for bx: float in [-10.0, 0.0, 10.0]:
		box(hall, Vector3(6.0, 5.0, 0.2), Vector3(bx, 2.5, 11.1), COL_STEEL.darkened(0.2))
		box(hall, Vector3(6.4, 0.4, 0.3), Vector3(bx, 5.2, 11.15), COL_STEEL)
	# Smokestacks
	for i in 2:
		var sx := -10.0 + i * 20.0
		var stack := structure("smokestack", base + Vector3(sx, 0, 4.0),
			["smokestack", "topple", "hazard"], Vector3(3.0, 22.0, 3.0), Vector3(0, 11.0, 0))
		cyl(stack, 1.4, 22.0, Vector3(0, 11.0, 0), COL_BRICK.darkened(0.1))
		cyl(stack, 1.5, 0.8, Vector3(0, 20.5, 0), COL_RUST)
		box(stack, Vector3(0.6, 0.6, 0.6), Vector3(0, 22.6, 0), Color(1.0, 0.2, 0.1), 0.0, 3.0)
		point(stack, "topple", Vector3(0, 1.5, 0))
		point(stack, "hazard", Vector3(0, 15.0, 0))
	# Cold-storage container yard (throwable)
	for row in 2:
		for col in 4:
			movable("container", Vector3(5.2, 2.2, 2.2),
				base + Vector3(-15.0 + col * 8.0, 1.1 + row * 2.2, 18.0),
				CONTAINERS[(row + col) % CONTAINERS.size()],
				["container", "throwable", "cover"], 12000.0)
	# Parked livestock trucks
	for i in 2:
		var tp := base + Vector3(-14.0 + i * 28.0, 1.2, 24.0)
		movable("truck", Vector3(2.6, 2.6, 6.0), tp, Color(0.7, 0.7, 0.65),
			["truck", "throwable"], 5000.0, 0.0)
	point(hall, "climb", Vector3(0, 11.5, 0))
	point(hall, "cover", Vector3(0, 1.5, 12.5))

# =====================================================================
# SMALL TOWN (east side)
# =====================================================================

func _small_town() -> void:
	# Town Hall (tallest, with clock tower)
	_town_hall(Vector3(105.0, land_y, 60.0))
	# Shops along main street (east of town hall)
	var shops := [
		[Vector3(88.0, land_y, 42.0), Vector3(10.0, 6.0, 8.0), COL_TOWN_WALL],
		[Vector3(104.0, land_y, 42.0), Vector3(11.0, 7.0, 9.0), COL_BRICK],
		[Vector3(122.0, land_y, 42.0), Vector3(10.0, 6.0, 8.0), COL_TOWN_WALL.darkened(0.1)],
		[Vector3(88.0, land_y, 78.0), Vector3(11.0, 5.5, 8.0), COL_TOWN_WALL],
		[Vector3(104.0, land_y, 78.0), Vector3(10.0, 6.5, 8.0), COL_BRICK],
		[Vector3(122.0, land_y, 78.0), Vector3(11.0, 5.5, 8.0), COL_TOWN_WALL.darkened(0.1)],
	]
	for spec in shops:
		_shop(spec[0], spec[1], spec[2])
	# Diner
	_diner(Vector3(138.0, land_y, 78.0))
	# Church with spire
	_church(Vector3(140.0, land_y, 45.0))
	# Water tower
	_water_tower(Vector3(76.0, land_y, 100.0))
	# Town houses
	for i in 6:
		var hx := 84.0 + (i % 3) * 22.0
		var hz := 110.0 + (i / 3) * 22.0
		_town_house(Vector3(hx, land_y, hz))
	# Parked cars
	for i in 8:
		movable("car", Vector3(1.8, 1.4, 4.2),
			Vector3(randf_range(84, 140), land_y + 0.7, randf_range(34, 92)),
			Color(randf(), randf(), randf()).lerp(Color.GRAY, 0.4),
			["car", "throwable"], 1500.0, randf() * TAU)
	# Neon sign on diner (stays lit day and night)
	_neon_sign(Vector3(138.0, land_y + 5.5, 74.0), Color(1.0, 0.25, 0.6))

func _town_hall(pos: Vector3) -> void:
	var th := structure("town_hall", pos, ["town_hall", "cover", "destructible", "climb"],
		Vector3(18.0, 12.0, 14.0), Vector3(0, 6.0, 0))
	box(th, Vector3(18.0, 11.0, 14.0), Vector3(0, 5.5, 0), COL_TOWN_WALL)
	roof(th, Vector3(19.0, 3.0, 15.0), Vector3(0, 12.5, 0), COL_BARN_ROOF)
	# Columns at the entrance
	for cx: float in [-7.0, -4.0, -1.0, 2.0, 5.0, 7.0]:
		cyl(th, 0.35, 6.0, Vector3(cx, 3.0, -7.2), COL_TOWN_WALL.lightened(0.15))
	# Clock tower
	box(th, Vector3(6.0, 16.0, 6.0), Vector3(0, 18.0, 0), COL_TOWN_WALL.darkened(0.1))
	roof(th, Vector3(7.0, 4.0, 7.0), Vector3(0, 28.0, 0), COL_BARN_ROOF)
	# Clock face (emissive)
	cyl(th, 1.4, 0.2, Vector3(0, 21.0, -3.1), COL_WINDOW, 0.0)
	point(th, "cover", Vector3(0, 2.5, -8.0))
	point(th, "climb", Vector3(0, 13.0, 0))

func _shop(pos: Vector3, size: Vector3, tone: Color) -> void:
	var b := structure("shop", pos, ["shop", "cover", "destructible", "climb"],
		size, Vector3(0, size.y * 0.5, 0))
	box(b, size, Vector3(0, size.y * 0.5, 0), tone)
	roof(b, Vector3(size.x + 0.6, 1.8, size.z + 0.6), Vector3(0, size.y + 0.9, 0), COL_BARN_ROOF)
	# Awning + shop window
	box(b, Vector3(size.x * 0.8, 0.3, 1.6), Vector3(0, size.y * 0.5, -size.z * 0.5 - 0.8),
		COL_WOOD)
	box(b, Vector3(size.x * 0.65, 1.8, 0.15), Vector3(0, 1.8, -size.z * 0.5 - 0.05), COL_WINDOW, 0.0, 1.8)
	point(b, "cover", Vector3(0, 1.0, -size.z * 0.5 - 1.2))
	point(b, "climb", Vector3(0, size.y, 0))

func _diner(pos: Vector3) -> void:
	var d := structure("diner", pos, ["diner", "cover", "destructible"],
		Vector3(12.0, 5.0, 9.0), Vector3(0, 2.5, 0))
	box(d, Vector3(12.0, 4.5, 9.0), Vector3(0, 2.25, 0), COL_STEEL)
	box(d, Vector3(13.0, 1.0, 10.0), Vector3(0, 5.0, 0), Color(0.85, 0.25, 0.2))
	box(d, Vector3(10.0, 2.0, 0.15), Vector3(0, 2.2, -4.55), COL_WINDOW, 0.0, 2.2)
	point(d, "cover", Vector3(0, 1.0, -5.5))

func _church(pos: Vector3) -> void:
	var c := structure("church", pos, ["church", "cover", "destructible"],
		Vector3(12.0, 9.0, 16.0), Vector3(0, 4.5, 0))
	box(c, Vector3(12.0, 8.0, 16.0), Vector3(0, 4.0, 0), COL_TOWN_WALL)
	roof(c, Vector3(13.0, 4.0, 17.0), Vector3(0, 10.0, 0), COL_BARN_ROOF)
	# Spire tower
	box(c, Vector3(4.5, 14.0, 4.5), Vector3(0, 13.0, -7.5), COL_TOWN_WALL.darkened(0.1))
	roof(c, Vector3(3.5, 6.0, 3.5), Vector3(0, 23.0, -7.5), COL_BARN_ROOF)
	# Tall stained-glass windows (emissive)
	for wz: float in [-4.0, 0.0, 4.0]:
		box(c, Vector3(1.2, 3.0, 0.15), Vector3(0, 4.5, -8.1 + wz + 8.0), COL_WINDOW, 0.0, 2.0)
	point(c, "cover", Vector3(0, 1.5, -8.5))

func _water_tower(pos: Vector3) -> void:
	var wt := structure("water_tower", pos, ["water_tower", "topple", "climb"],
		Vector3(6.0, 14.0, 6.0), Vector3(0, 7.0, 0))
	for lx: float in [-2.2, 2.2]:
		for lz: float in [-2.2, 2.2]:
			box(wt, Vector3(0.35, 10.0, 0.35), Vector3(lx, 5.0, lz), COL_STEEL)
	box(wt, Vector3(5.5, 4.5, 5.5), Vector3(0, 12.0, 0), COL_WOOD.darkened(0.1))
	roof(wt, Vector3(6.0, 2.0, 6.0), Vector3(0, 15.0, 0), COL_STEEL)
	point(wt, "topple", Vector3(0, 1.5, 0))
	point(wt, "climb", Vector3(0, 11.0, 0))

func _town_house(pos: Vector3) -> void:
	var h := structure("house", pos, ["house", "destructible", "cover"],
		Vector3(8.0, 5.0, 7.0), Vector3(0, 2.5, 0))
	box(h, Vector3(8.0, 4.5, 7.0), Vector3(0, 2.25, 0), COL_TOWN_WALL)
	roof(h, Vector3(9.0, 2.2, 8.0), Vector3(0, 5.6, 0), COL_BARN_ROOF)
	box(h, Vector3(2.0, 1.2, 0.15), Vector3(0, 2.0, -3.55), COL_WINDOW, 0.0, 1.8)
	box(h, Vector3(1.0, 2.0, 0.15), Vector3(2.2, 1.0, -3.55), COL_WOOD.darkened(0.2))
	point(h, "cover", Vector3(0, 1.0, -4.2))

func _neon_sign(pos: Vector3, c: Color) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 3.0
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(8.0, 1.6, 0.25)
	bm.material = m
	mi.mesh = bm
	mi.position = pos
	add_child(mi)

# =====================================================================
# FORESTS (evergreen pines scattered on edges)
# =====================================================================

func _forests() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	# West-edge pine forest
	for i in 40:
		var px: float = rng.randf_range(-MAP_HALF + 6.0, -92.0)
		var pz: float = rng.randf_range(-MAP_HALF + 6.0, MAP_HALF - 6.0)
		_pine(Vector3(px, land_y, pz), rng.randf_range(4.0, 6.5))
	# East-edge pine forest
	for i in 36:
		var px: float = rng.randf_range(132.0, MAP_HALF - 6.0)
		var pz: float = rng.randf_range(-MAP_HALF + 6.0, -4.0)
		_pine(Vector3(px, land_y, pz), rng.randf_range(4.0, 6.5))
	# North rim pines
	for i in 30:
		var px: float = rng.randf_range(-MAP_HALF + 6.0, MAP_HALF - 6.0)
		var pz: float = rng.randf_range(-MAP_HALF + 6.0, -MAP_HALF + 30.0)
		if px > RIVER_X0 - 4.0 and px < RIVER_X1 + 4.0:
			continue
		_pine(Vector3(px, land_y, pz), rng.randf_range(4.0, 6.0))
	# South rim pines
	for i in 24:
		var px: float = rng.randf_range(-MAP_HALF + 6.0, MAP_HALF - 6.0)
		var pz: float = rng.randf_range(MAP_HALF - 26.0, MAP_HALF - 6.0)
		if px > RIVER_X0 - 4.0 and px < RIVER_X1 + 4.0:
			continue
		_pine(Vector3(px, land_y, pz), rng.randf_range(4.0, 6.0))

func _pine(pos: Vector3, height: float) -> void:
	# Trunk + 3 stacked cones
	cyl(self, 0.45, height * 0.35, pos + Vector3(0, height * 0.175, 0), COL_PINE_TRUNK)
	# Cones: use short-radius cylinders tapering to 0, stacked
	for i in 3:
		var layer_h: float = height * 0.45
		var r: float = height * (0.32 - i * 0.08)
		var layer_y: float = height * 0.3 + i * height * 0.25 + layer_h * 0.5
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = r
		c.height = layer_h
		c.radial_segments = 8
		var m := StandardMaterial3D.new()
		m.albedo_color = COL_PINE if i % 2 == 0 else COL_PINE_DARK
		m.roughness = 0.95
		c.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.position = pos + Vector3(0, layer_y, 0)
		add_child(mi)

# =====================================================================
# HILLS RING (far backdrop)
# =====================================================================

func _hills_ring() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in 16:
		var a := TAU * float(i) / 16.0 + rng.randf_range(-0.1, 0.1)
		var r := rng.randf_range(150.0, 178.0)
		var size := rng.randf_range(30.0, 46.0)
		sphere(self, size, Vector3(cos(a) * r, land_y - size * 0.18, sin(a) * r),
			Color(0.28, 0.36, 0.22).lerp(Color(0.4, 0.4, 0.3), rng.randf()),
			Vector3(1.0, rng.randf_range(0.4, 0.65), 1.0))

# =====================================================================
# PROPS (scattered hay bales, tractors)
# =====================================================================

func _props() -> void:
	for i in 8:
		movable("hay_bale", Vector3(1.6, 1.8, 1.8),
			Vector3(randf_range(-148, -40), land_y + 1.0, randf_range(-110, 110)),
			COL_HAY, ["hay_bale", "throwable", "flammable"], 400.0, randf() * TAU, true)
	for i in 3:
		movable("tractor", Vector3(2.4, 2.6, 4.2),
			Vector3(randf_range(-120, -40), land_y + 1.3, randf_range(-60, 60)),
			Color(0.2, 0.5, 0.2) if i == 0 else (Color(0.75, 0.2, 0.15) if i == 1 else Color(0.55, 0.55, 0.6)),
			["tractor", "throwable"], 6000.0, randf() * TAU)
	# Roadside street lamps on the town side
	for z: float in [28.0, 44.0, 60.0, 76.0]:
		_road_lamp(Vector3(70.0, land_y, z))
		_road_lamp(Vector3(105.0, land_y, z))
	for x: float in [80.0, 100.0, 120.0]:
		_road_lamp(Vector3(x, land_y, 60.0))

func _road_lamp(p: Vector3) -> void:
	cyl(self, 0.12, 5.5, p + Vector3(0, 2.75, 0), Color(0.16, 0.16, 0.18))
	var m := StandardMaterial3D.new()
	m.albedo_color = COL_LAMP
	m.emission_enabled = true
	m.emission = COL_LAMP
	m.emission_energy_multiplier = 2.4
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.4, 0.3, 0.7)
	bm.material = m
	mi.mesh = bm
	mi.position = p + Vector3(0, 5.6, 0)
	add_child(mi)
	var ol := OmniLight3D.new()
	ol.light_color = COL_LAMP
	ol.light_energy = 1.2
	ol.omni_range = 12.0
	ol.position = p + Vector3(0, 5.4, 0)
	add_child(ol)
