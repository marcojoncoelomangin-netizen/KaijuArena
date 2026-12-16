extends BattleMap
## Port City — populated straight U-shape neon harbour.
## Ground plane is always visible (plain StandardMaterial). Spawns are right at ground level.

const MAP_HALF := 165.0
const BAY_X0 := -88.0
const BAY_X1 := 88.0
const BAY_Z0 := -165.0
const BAY_Z1 := 20.0
const WATER_DEPTH := 6.0

const DOCK_X0 := -56.0
const DOCK_X1 := 56.0
const DOCK_Z0 := 20.0
const DOCK_Z1 := 64.0

# Spawns right at ground level so nobody drops from the sky
const PLAYER_SPAWN_Y := 3.0
const KAIJU_SPAWN_Y := 2.0

const COL_CITY := Color(0.24, 0.23, 0.3)
const COL_DOCK := Color(0.46, 0.35, 0.25)
const COL_QUAY := Color(0.38, 0.38, 0.37)
const COL_SEABED := Color(0.16, 0.2, 0.26)
const COL_ROAD := Color(0.18, 0.19, 0.21)
const COL_CONCRETE := Color(0.42, 0.42, 0.4)
const COL_RAMP := Color(0.34, 0.35, 0.38)
const COL_ROAD_MARK := Color(0.9, 0.82, 0.35)
const COL_HAZARD := Color(0.9, 0.72, 0.15)
const COL_LAMP := Color(1.0, 0.88, 0.62)

const NEON := [Color(1.0, 0.2, 0.5), Color(0.2, 0.85, 1.0), Color(0.95, 0.85, 0.2),
	Color(0.35, 1.0, 0.5), Color(0.9, 0.35, 1.0), Color(1.0, 0.55, 0.15),
	Color(0.2, 0.6, 1.0), Color(1.0, 0.3, 0.3)]
const CONTAINERS := [Color(0.7, 0.2, 0.15), Color(0.15, 0.35, 0.65), Color(0.2, 0.5, 0.3),
	Color(0.85, 0.55, 0.15), Color(0.55, 0.55, 0.6), Color(0.85, 0.85, 0.82),
	Color(0.65, 0.22, 0.18), Color(0.2, 0.42, 0.62)]
const BUILDING_TONES := [Color(0.2, 0.22, 0.28), Color(0.28, 0.26, 0.32), Color(0.16, 0.18, 0.24),
	Color(0.34, 0.32, 0.36), Color(0.14, 0.16, 0.2), Color(0.36, 0.34, 0.36)]
const WINDOW_WARM := Color(1.0, 0.88, 0.55)
const WINDOW_COOL := Color(0.75, 0.88, 1.0)

var _neon_mats: Array[StandardMaterial3D] = []
var _lamp_mats: Array[StandardMaterial3D] = []
var _cars: Array = []
var _neon_t := 0.0

func build() -> void:
	land_y = water_level() + 0.2
	var seabed_y := water_level() - WATER_DEPTH
	player_spawn = Vector3(0, land_y + PLAYER_SPAWN_Y, -28)
	kaiju_spawn = Vector3(0, water_level() + KAIJU_SPAWN_Y, -88)

	water_rect = Rect2(BAY_X0, BAY_Z0, BAY_X1 - BAY_X0, BAY_Z1 - BAY_Z0)

	var rocks := get_parent().get_node_or_null("Rocks")
	if rocks != null:
		rocks.queue_free()

	# Plain visible ground slabs (no PSX shader) so the floor always renders.
	_ground_slab_safe(Rect2(BAY_X0, BAY_Z0, BAY_X1 - BAY_X0, BAY_Z1 - BAY_Z0), seabed_y, COL_SEABED, 6.0)
	_ground_slab_safe(Rect2(-MAP_HALF, -MAP_HALF, BAY_X0 + MAP_HALF, MAP_HALF * 2.0), land_y, COL_CITY, 6.0)
	_ground_slab_safe(Rect2(BAY_X1, -MAP_HALF, MAP_HALF - BAY_X1, MAP_HALF * 2.0), land_y, COL_CITY, 6.0)
	_ground_slab_safe(Rect2(BAY_X0, BAY_Z1, BAY_X1 - BAY_X0, MAP_HALF - BAY_Z1), land_y, COL_CITY, 6.0)

	_bay_ramps(seabed_y)
	_paint_land()
	_roads_and_lamps()
	_city_blocks()
	_port_dressing()
	_props()
	_spawn_traffic()
	_bay_billboards()
	set_process(true)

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

func ground_y(pos: Vector3) -> float:
	if pos.x >= BAY_X0 and pos.x <= BAY_X1 and pos.z >= BAY_Z0 and pos.z <= BAY_Z1:
		return water_level() - WATER_DEPTH
	return land_y

func _process(delta: float) -> void:
	_neon_t += delta
	var night_k := 0.45
	var w := get_node_or_null("/root/Weather")
	if w != null and "time_id" in w:
		match str(w.time_id):
			"night": night_k = 1.0
			"dusk", "dawn": night_k = 0.7
			_: night_k = 0.45
	var pulse := 0.88 + 0.18 * sin(_neon_t * 2.0)
	for m in _neon_mats:
		if m != null:
			m.emission_energy_multiplier = (1.2 + night_k * 2.2) * pulse
	for m in _lamp_mats:
		if m != null:
			m.emission_energy_multiplier = 1.4 + night_k * 1.8
	for c in _cars:
		var n: Node3D = c.node
		if n == null or not is_instance_valid(n):
			continue
		n.global_position += c.dir * c.speed * delta
		if c.axis == 0:
			if n.global_position.x > c.max_v:
				n.global_position.x = c.min_v
			elif n.global_position.x < c.min_v:
				n.global_position.x = c.max_v
		else:
			if n.global_position.z > c.max_v:
				n.global_position.z = c.min_v
			elif n.global_position.z < c.min_v:
				n.global_position.z = c.max_v

# =====================================================================
# WEDGE RAMPS
# =====================================================================

func _bay_ramps(seabed_y: float) -> void:
	var run := 7.0
	var x := BAY_X0 + 4.0
	while x < BAY_X1 - 4.0:
		var seg_w: float = minf(10.0, BAY_X1 - x)
		_wedge_ramp(Vector3(x, land_y, BAY_Z1), Vector3(x, seabed_y, BAY_Z1 - run),
			Vector3(x + seg_w, land_y, BAY_Z1), Vector3(x + seg_w, seabed_y, BAY_Z1 - run),
			Vector3(x + seg_w, seabed_y, BAY_Z1), Vector3(x, seabed_y, BAY_Z1))
		x += seg_w
	var z := BAY_Z0 + 4.0
	while z < BAY_Z1 - 4.0:
		var seg_l: float = minf(10.0, BAY_Z1 - z)
		_wedge_ramp(Vector3(BAY_X0, land_y, z), Vector3(BAY_X0 + run, seabed_y, z),
			Vector3(BAY_X0, land_y, z + seg_l), Vector3(BAY_X0 + run, seabed_y, z + seg_l),
			Vector3(BAY_X0, seabed_y, z + seg_l), Vector3(BAY_X0, seabed_y, z))
		z += seg_l
	z = BAY_Z0 + 4.0
	while z < BAY_Z1 - 4.0:
		var seg_l2: float = minf(10.0, BAY_Z1 - z)
		_wedge_ramp(Vector3(BAY_X1, land_y, z), Vector3(BAY_X1 - run, seabed_y, z),
			Vector3(BAY_X1, land_y, z + seg_l2), Vector3(BAY_X1 - run, seabed_y, z + seg_l2),
			Vector3(BAY_X1, seabed_y, z + seg_l2), Vector3(BAY_X1, seabed_y, z))
		z += seg_l2

func _wedge_ramp(top_a: Vector3, bot_a: Vector3, top_b: Vector3, bot_b: Vector3,
		base_a: Vector3, base_b: Vector3) -> void:
	var pts := PackedVector3Array([top_a, top_b, bot_b, bot_a,
		top_a, top_b, base_b, base_a, bot_a, bot_b, base_b, base_a])
	var body := StaticBody3D.new()
	body.name = "WedgeRamp"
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
	m.albedo_color = COL_RAMP
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	body.add_child(mi)

func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)

# =====================================================================
# PAINT + ROADS + LAMPS
# =====================================================================

func _paint_land() -> void:
	var y := land_y + 0.03
	box(self, Vector3(DOCK_X1 - DOCK_X0, 0.04, DOCK_Z1 - DOCK_Z0),
		Vector3((DOCK_X0 + DOCK_X1) * 0.5, y, (DOCK_Z0 + DOCK_Z1) * 0.5), COL_DOCK)
	box(self, Vector3(BAY_X1 - BAY_X0 + 6.0, 0.06, 3.2),
		Vector3(0.0, land_y + 0.04, BAY_Z1 + 1.6), COL_QUAY)
	box(self, Vector3(3.2, 0.06, BAY_Z1 - BAY_Z0),
		Vector3(BAY_X0 - 1.6, land_y + 0.04, (BAY_Z0 + BAY_Z1) * 0.5), COL_QUAY)
	box(self, Vector3(3.2, 0.06, BAY_Z1 - BAY_Z0),
		Vector3(BAY_X1 + 1.6, land_y + 0.04, (BAY_Z0 + BAY_Z1) * 0.5), COL_QUAY)
	for x: float in _range_f(BAY_X0 + 3.0, BAY_X1 - 3.0, 6.0):
		box(self, Vector3(2.4, 0.05, 0.45), Vector3(x, land_y + 0.07, BAY_Z1 + 0.5), COL_HAZARD)

func _roads_and_lamps() -> void:
	var y := land_y + 0.06
	box(self, Vector3(BAY_X1 - BAY_X0, 0.05, 5.0),
		Vector3((BAY_X0 + BAY_X1) * 0.5, y, BAY_Z1 + 10.0), COL_ROAD)
	for x: float in _range_f(BAY_X0 + 4.0, BAY_X1 - 4.0, 10.0):
		box(self, Vector3(3.2, 0.04, 0.24), Vector3(x, y + 0.03, BAY_Z1 + 10.0), COL_ROAD_MARK)
	for x: float in [-152.0, -126.0, -100.0]:
		box(self, Vector3(5.0, 0.05, MAP_HALF * 2.0), Vector3(x, y, 0.0), COL_ROAD)
		_lamps_along_z(x + 2.8, -MAP_HALF + 6.0, MAP_HALF - 6.0, 26.0)
	for x: float in [100.0, 126.0, 152.0]:
		box(self, Vector3(5.0, 0.05, MAP_HALF * 2.0), Vector3(x, y, 0.0), COL_ROAD)
		_lamps_along_z(x - 2.8, -MAP_HALF + 6.0, MAP_HALF - 6.0, 26.0)
	for z: float in [78.0, 110.0, 142.0]:
		box(self, Vector3(MAP_HALF * 2.0, 0.05, 5.0), Vector3(0.0, y, z), COL_ROAD)
		_lamps_along_x(z + 2.8, -MAP_HALF + 6.0, MAP_HALF - 6.0, 26.0)

func _range_f(a: float, b: float, step: float) -> Array[float]:
	var out: Array[float] = []
	var v := a
	while v <= b:
		out.append(v)
		v += step
	return out

func _lamps_along_z(x: float, z0: float, z1: float, step: float) -> void:
	var z := z0
	while z <= z1:
		_lamp(Vector3(x, land_y, z))
		z += step

func _lamps_along_x(z: float, x0: float, x1: float, step: float) -> void:
	var x := x0
	while x <= x1:
		_lamp(Vector3(x, land_y, z))
		x += step

func _lamp(p: Vector3) -> void:
	cyl(self, 0.12, 5.5, p + Vector3(0, 2.75, 0), Color(0.15, 0.15, 0.17))
	var m := StandardMaterial3D.new()
	m.albedo_color = COL_LAMP
	m.emission_enabled = true
	m.emission = COL_LAMP
	m.emission_energy_multiplier = 2.4
	_lamp_mats.append(m)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.5, 0.3, 0.8)
	bm.material = m
	mi.mesh = bm
	mi.position = p + Vector3(0, 5.6, 0)
	add_child(mi)
	var ol := OmniLight3D.new()
	ol.light_color = COL_LAMP
	ol.light_energy = 1.4
	ol.omni_range = 14.0
	ol.position = p + Vector3(0, 5.4, 0)
	add_child(ol)

# =====================================================================
# CITY BLOCKS
# =====================================================================

func _city_blocks() -> void:
	var west_zones: Array[float] = [-150.0, -116.0, -82.0, -48.0, -14.0, 20.0]
	var west_road_x: Array[float] = [-146.0, -118.0, -92.0]
	var east_road_x: Array[float] = [92.0, 118.0, 146.0]
	var south_x: Array[float] = _range_f(-130.0, 130.0, 20.0)
	var south_z: Array[float] = [68.0, 96.0, 126.0]

	for z: float in west_zones:
		for x: float in west_road_x:
			var bx: float = x + 9.0
			var bz: float = z + 16.0
			if bx + 8.0 > BAY_X0 - 4.0:
				continue
			_place_varied_building(Vector3(bx, land_y, bz), "west")
	for z: float in west_zones:
		for x: float in east_road_x:
			var bx: float = x - 9.0
			var bz: float = z + 16.0
			if bx - 8.0 < BAY_X1 + 4.0:
				continue
			_place_varied_building(Vector3(bx, land_y, bz), "east")
	for x: float in south_x:
		for z: float in south_z:
			_place_varied_building(Vector3(x, land_y, z), "south")

func _place_varied_building(pos: Vector3, district: String) -> void:
	var hsh := absi(hash(Vector2i(int(pos.x), int(pos.z))))
	match hsh % 5:
		0: _bldg_tower(pos, district, hsh)
		1: _bldg_stepped(pos, district, hsh)
		2: _bldg_twin(pos, district, hsh)
		3: _bldg_billboard(pos, district, hsh)
		_: _bldg_pagoda(pos, district, hsh)

func _rng(seed_v: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	return r

func _bldg_tower(pos: Vector3, district: String, hsh: int) -> void:
	var r := _rng(hsh + 1)
	var w: float = r.randf_range(8.0, 11.0)
	var d: float = r.randf_range(8.0, 11.0)
	var h: float = r.randf_range(14.0, 22.0)
	var tone: Color = BUILDING_TONES[hsh % BUILDING_TONES.size()]
	var b := structure("building", pos, ["building", "cover", "destructible", "climb"],
		Vector3(w, h, d), Vector3(0, h * 0.5, 0))
	box(b, Vector3(w, h, d), Vector3(0, h * 0.5, 0), tone)
	box(b, Vector3(w * 0.65, 1.6, d * 0.65), Vector3(0, h + 0.8, 0), tone.darkened(0.16))
	box(b, Vector3(0.22, 3.5, 0.22), Vector3(0, h + 3.4, 0), Color(0.16, 0.16, 0.18))
	_windows_rows(b, w, d, h, district)
	_roof_sign(b, w, d, h, district, hsh)
	point(b, "climb", Vector3(0, h, 0))
	point(b, "cover", Vector3(0, 0, -d * 0.5 - 1.5))

func _bldg_stepped(pos: Vector3, district: String, hsh: int) -> void:
	var r := _rng(hsh + 2)
	var w: float = r.randf_range(9.0, 12.0)
	var d: float = r.randf_range(9.0, 12.0)
	var h: float = r.randf_range(12.0, 18.0)
	var tone: Color = BUILDING_TONES[(hsh + 1) % BUILDING_TONES.size()]
	var b := structure("building", pos, ["building", "cover", "destructible", "climb"],
		Vector3(w, h, d), Vector3(0, h * 0.5, 0))
	box(b, Vector3(w, h * 0.7, d), Vector3(0, h * 0.35, 0), tone)
	box(b, Vector3(w * 0.72, h * 0.35, d * 0.72), Vector3(0, h * 0.7 + h * 0.175, 0), tone.darkened(0.12))
	box(b, Vector3(w * 0.45, 1.4, d * 0.45), Vector3(0, h + 0.7, 0), tone.darkened(0.2))
	_windows_rows(b, w, d, h * 0.7, district)
	_roof_sign(b, w * 0.72, d * 0.72, h, district, hsh + 7)
	point(b, "climb", Vector3(0, h, 0))
	point(b, "cover", Vector3(0, 0, -d * 0.5 - 1.5))

func _bldg_twin(pos: Vector3, district: String, hsh: int) -> void:
	var r := _rng(hsh + 3)
	var w: float = r.randf_range(4.0, 5.5)
	var d: float = r.randf_range(7.0, 10.0)
	var h: float = r.randf_range(11.0, 17.0)
	var gap := 3.0
	var tone: Color = BUILDING_TONES[(hsh + 2) % BUILDING_TONES.size()]
	var b := structure("building", pos, ["building", "cover", "destructible", "climb"],
		Vector3(w * 2 + gap, h, d), Vector3(0, h * 0.5, 0))
	box(b, Vector3(w, h, d), Vector3(-(w + gap) * 0.5, h * 0.5, 0), tone)
	box(b, Vector3(w, h, d), Vector3((w + gap) * 0.5, h * 0.5, 0), tone.darkened(0.08))
	box(b, Vector3(w * 0.7, 1.2, d * 0.7), Vector3(-(w + gap) * 0.5, h + 0.6, 0), tone.darkened(0.16))
	box(b, Vector3(w * 0.7, 1.2, d * 0.7), Vector3((w + gap) * 0.5, h + 0.6, 0), tone.darkened(0.22))
	_windows_rows(b, w * 0.9, d, h, district)
	_roof_sign(b, w * 2 + gap, d, h, district, hsh + 11)
	point(b, "climb", Vector3(0, h, 0))
	point(b, "cover", Vector3(0, 0, -d * 0.5 - 1.5))

func _bldg_billboard(pos: Vector3, district: String, hsh: int) -> void:
	var r := _rng(hsh + 4)
	var w: float = r.randf_range(9.0, 12.0)
	var d: float = r.randf_range(8.0, 10.0)
	var h: float = r.randf_range(9.0, 13.0)
	var tone: Color = BUILDING_TONES[(hsh + 3) % BUILDING_TONES.size()]
	var b := structure("building", pos, ["building", "cover", "destructible", "climb"],
		Vector3(w, h, d), Vector3(0, h * 0.5, 0))
	box(b, Vector3(w, h, d), Vector3(0, h * 0.5, 0), tone)
	_windows_rows(b, w, d, h, district)
	_framed_billboard(b, Vector3(0, h + 3.0, -d * 0.15), w * 0.9, 4.2, hsh)
	point(b, "climb", Vector3(0, h, 0))
	point(b, "cover", Vector3(0, 0, -d * 0.5 - 1.5))

func _bldg_pagoda(pos: Vector3, district: String, hsh: int) -> void:
	var w := 8.0
	var d := 8.0
	var h := 6.0
	var b := structure("building", pos, ["building", "cover", "destructible", "climb"],
		Vector3(w, h, d), Vector3(0, h * 0.5, 0))
	box(b, Vector3(w, h, d), Vector3(0, h * 0.5, 0), Color(0.44, 0.26, 0.2))
	roof(b, Vector3(w + 1.0, 1.2, d + 1.0), Vector3(0, h + 0.6, 0), Color(0.34, 0.15, 0.11))
	roof(b, Vector3(w * 0.55, 1.0, d * 0.55), Vector3(0, h + 1.5, 0), Color(0.3, 0.13, 0.1))
	for lx: float in [-w * 0.35, w * 0.35]:
		sphere(b, 0.28, Vector3(lx, h - 0.45, -d * 0.5 - 0.3), Color(1.0, 0.22, 0.15), Vector3(1, 1.15, 1))
	for r in int(h / 2.2):
		box(b, Vector3(w * 0.68, 0.45, 0.1), Vector3(0, 1.7 + r * 2.2, -d * 0.5 - 0.05),
			WINDOW_WARM, 0.0, 2.0)
	_roof_sign(b, w, d, h, district, hsh)
	point(b, "climb", Vector3(0, h, 0))
	point(b, "cover", Vector3(0, 0, -d * 0.5 - 1.5))

func _windows_rows(b: Node3D, w: float, d: float, h: float, _district: String) -> void:
	var rows := int(h / 2.4)
	for r in rows:
		if randf() < 0.65:
			var col := WINDOW_WARM if randf() < 0.75 else WINDOW_COOL
			box(b, Vector3(w * 0.7, 0.38, 0.1), Vector3(0, 1.6 + r * 2.4, -d * 0.5 - 0.05), col, 0.0, 1.5)
			if randf() < 0.4:
				box(b, Vector3(0.1, 0.38, d * 0.5), Vector3(-w * 0.5 - 0.05, 1.6 + r * 2.4, 0), WINDOW_WARM, 0.0, 1.5)

func _roof_sign(b: Node3D, w: float, d: float, h: float, _district: String, hsh: int) -> void:
	var nc: Color = NEON[hsh % NEON.size()]
	box(b, Vector3(w * 0.65, 1.5, 0.25), Vector3(0, h + 0.75, -d * 0.45), Color(0.12, 0.12, 0.15))
	var mm := _neon_material(nc)
	for s: float in [-1.0, 1.0]:
		_neon_bar(b, Vector3(w * 0.65 * 0.5 * s, h + 1.45, -d * 0.45 - 0.15), Vector3(0.14, 0.14, 1.0), mm)
		_neon_bar(b, Vector3(0, h + 0.75 + 0.65 * s, -d * 0.45 - 0.15), Vector3(w * 0.65, 0.14, 0.08), mm)

func _neon_bar(b: Node3D, pos: Vector3, size: Vector3, mm: StandardMaterial3D) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mm
	mi.position = pos
	b.add_child(mi)

func _framed_billboard(b: Node3D, pos: Vector3, w: float, h: float, hsh: int) -> void:
	box(b, Vector3(0.28, 2.2, 0.28), pos + Vector3(-w * 0.35, -h * 0.4 - 1.1, 0), Color(0.15, 0.15, 0.17))
	box(b, Vector3(0.28, 2.2, 0.28), pos + Vector3(w * 0.35, -h * 0.4 - 1.1, 0), Color(0.15, 0.15, 0.17))
	box(b, Vector3(w, h, 0.3), pos, Color(0.1, 0.1, 0.12))
	var nc: Color = NEON[hsh % NEON.size()]
	var nc2: Color = NEON[(hsh + 3) % NEON.size()]
	box(b, Vector3(w * 0.86, h * 0.72, 0.12), pos + Vector3(0, 0.2, -0.2), nc.darkened(0.5))
	var mm := _neon_material(nc)
	_neon_bar(b, pos + Vector3(0, h * 0.5 - 0.15, -0.25), Vector3(w, 0.16, 0.1), mm)
	_neon_bar(b, pos + Vector3(0, -h * 0.5 + 0.15, -0.25), Vector3(w, 0.16, 0.1), mm)
	_neon_bar(b, pos + Vector3(-w * 0.5 + 0.15, 0, -0.25), Vector3(0.16, h, 0.1), mm)
	_neon_bar(b, pos + Vector3(w * 0.5 - 0.15, 0, -0.25), Vector3(0.16, h, 0.1), mm)
	var mm2 := _neon_material(nc2)
	_neon_bar(b, pos + Vector3(-w * 0.08, 0.35, -0.3), Vector3(w * 0.5, 0.35, 0.08), mm2)
	_neon_bar(b, pos + Vector3(w * 0.12, -0.25, -0.3), Vector3(w * 0.35, 0.28, 0.08), mm2)

func _neon_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 2.8
	_neon_mats.append(m)
	return m

# =====================================================================
# PORT DRESSING
# =====================================================================

func _port_dressing() -> void:
	for row in 7:
		for col in 11:
			var cx: float = DOCK_X0 + 7.0 + col * 7.0
			var cz: float = DOCK_Z0 + 5.0 + row * 4.2
			if cx > DOCK_X1 - 5.0 or cz > DOCK_Z1 - 4.0:
				continue
			if row == 3:
				continue
			var stack := randi_range(1, 3)
			for h in stack:
				movable("container", Vector3(4.8, 2.1, 2.1),
					Vector3(cx, land_y + 1.05 + h * 2.1, cz),
					CONTAINERS.pick_random(), ["container", "throwable", "cover"], 12000.0)
	for row in 7:
		var lz: float = DOCK_Z0 + 3.0 + row * 4.2
		box(self, Vector3(DOCK_X1 - DOCK_X0 - 8.0, 0.04, 0.22),
			Vector3((DOCK_X0 + DOCK_X1) * 0.5, land_y + 0.05, lz), COL_ROAD_MARK)
	_gantry_crane(Vector3(-46, land_y, DOCK_Z0 + 2))
	_gantry_crane(Vector3(46, land_y, DOCK_Z0 + 2))
	for spec in [[Vector3(-40, land_y, 58), Vector3(14, 4.6, 8)],
			[Vector3(0, land_y, 58), Vector3(14, 4.6, 8)],
			[Vector3(40, land_y, 58), Vector3(14, 4.6, 8)]]:
		var pos: Vector3 = spec[0]
		var size: Vector3 = spec[1]
		var w := structure("warehouse", pos, ["warehouse", "cover", "destructible"],
			size, Vector3(0, size.y * 0.5, 0))
		box(w, size, Vector3(0, size.y * 0.5, 0), Color(0.5, 0.46, 0.4))
		roof(w, Vector3(size.x, 1.0, size.z), Vector3(0, size.y + 0.5, 0), Color(0.26, 0.3, 0.34))
		for i in 2:
			box(w, Vector3(3.6, 3.4, 0.2), Vector3(-size.x * 0.25 + i * size.x * 0.5, 1.7, -size.z * 0.5 - 0.1),
				Color(0.3, 0.26, 0.2))
		point(w, "cover", Vector3(0, 0, -size.z * 0.5 - 1.5))
		point(w, "climb", Vector3(size.x * 0.5, size.y, 0))
	for fp: Vector3 in [Vector3(DOCK_X0 + 4, land_y, DOCK_Z0 + 2),
			Vector3(DOCK_X1 - 4, land_y, DOCK_Z0 + 2),
			Vector3(DOCK_X0 + 4, land_y, DOCK_Z1 - 6),
			Vector3(DOCK_X1 - 4, land_y, DOCK_Z1 - 6)]:
		_floodlight_tower(fp)
	for x: float in _range_f(BAY_X0 + 4.0, BAY_X1 - 4.0, 8.0):
		cyl(self, 0.32, 0.85, Vector3(x, land_y + 0.42, BAY_Z1 + 0.9), Color(0.2, 0.2, 0.22))
		var tf := cyl(self, 0.55, 0.35, Vector3(x + 2.5, land_y - 0.6, BAY_Z1 - 0.35), Color(0.08, 0.08, 0.09))
		tf.rotation.x = PI * 0.5
	for z: float in _range_f(BAY_Z0 + 6.0, BAY_Z1 - 4.0, 10.0):
		cyl(self, 0.32, 0.85, Vector3(BAY_X0 - 0.9, land_y + 0.42, z), Color(0.2, 0.2, 0.22))
		cyl(self, 0.32, 0.85, Vector3(BAY_X1 + 0.9, land_y + 0.42, z), Color(0.2, 0.2, 0.22))
	for px: float in [-34.0, 0.0, 34.0]:
		var pon := StaticBody3D.new()
		pon.name = "Pontoon"
		add_child(pon)
		pon.position = Vector3(px, water_level() + 0.35, BAY_Z1 - 5.0)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(14.0, 0.6, 4.5)
		cs.shape = sh
		pon.add_child(cs)
		box(pon, Vector3(14.0, 0.5, 4.5), Vector3.ZERO, Color(0.36, 0.3, 0.24))
		for cx: float in [-5.5, 5.5]:
			box(pon, Vector3(0.6, 0.4, 0.6), Vector3(cx, 0.4, 1.6), Color(0.18, 0.18, 0.2))
	for i in 3:
		var t := structure("fuel_tank", Vector3(-20 + i * 20, land_y, 60),
			["fuel_tank", "explosive", "hazard"], Vector3(4.0, 4.0, 4.0), Vector3(0, 2.0, 0))
		cyl(t, 1.9, 4.0, Vector3(0, 2.0, 0), Color(0.82, 0.82, 0.78))
		cyl(t, 2.0, 0.28, Vector3(0, 2.8, 0), Color(0.7, 0.15, 0.1))
		point(t, "hazard", Vector3(0, 2.0, 0))
	for i in 6:
		var mi := cyl(self, 1.2, 2.2, Vector3(DOCK_X0 + 12 + i * 14, land_y + 1.1, DOCK_Z1 + 4),
			Color(0.42, 0.32, 0.22))
		mi.rotation.z = PI * 0.5
	for i in 8:
		box(self, Vector3(2.2, 2.0, 2.2),
			Vector3(randf_range(DOCK_X0 + 6, DOCK_X1 - 6), land_y + 1.0, randf_range(DOCK_Z0 + 2, DOCK_Z0 + 10)),
			Color(0.42, 0.34, 0.24))

func _gantry_crane(base: Vector3) -> void:
	var c := structure("crane", base, ["crane", "topple", "climb", "grab"], Vector3(7.0, 12.0, 5.0), Vector3(0, 6.0, 0))
	var steel := Color(0.85, 0.62, 0.14)
	var dark := Color(0.18, 0.18, 0.2)
	for lx: float in [-2.8, 2.8]:
		for lz: float in [-1.8, 1.8]:
			box(c, Vector3(0.55, 10.5, 0.55), Vector3(lx, 5.25, lz), steel)
	box(c, Vector3(6.4, 0.7, 0.7), Vector3(0, 10.6, -1.8), steel)
	box(c, Vector3(6.4, 0.7, 0.7), Vector3(0, 10.6, 1.8), steel)
	box(c, Vector3(1.3, 0.85, 22.0), Vector3(0, 11.4, -7.0), steel)
	box(c, Vector3(0.25, 0.25, 18.0), Vector3(-0.9, 11.8, -7.0), dark)
	box(c, Vector3(0.25, 0.25, 18.0), Vector3(0.9, 11.8, -7.0), dark)
	box(c, Vector3(1.8, 1.7, 1.8), Vector3(0, 12.4, 2.0), Color(0.78, 0.78, 0.72))
	box(c, Vector3(0.08, 6.0, 0.08), Vector3(0, 8.4, -16.5), dark)
	box(c, Vector3(2.2, 0.45, 1.2), Vector3(0, 5.3, -16.5), Color(0.75, 0.55, 0.1))
	box(c, Vector3(0.35, 0.35, 0.35), Vector3(0, 13.5, 2.0), Color(1.0, 0.2, 0.1), 0.0, 3.0)
	point(c, "topple", Vector3(0, 1.0, 0))
	point(c, "climb", Vector3(2.8, 5.25, 1.8))
	point(c, "grab", Vector3(0, 11.4, -16.5))

func _floodlight_tower(base: Vector3) -> void:
	cyl(self, 0.28, 14.0, base + Vector3(0, 7.0, 0), Color(0.18, 0.18, 0.2))
	box(self, Vector3(3.2, 0.25, 1.0), base + Vector3(0, 14.0, 0), Color(0.18, 0.18, 0.2))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.95, 0.8)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.92, 0.72)
	m.emission_energy_multiplier = 3.5
	_lamp_mats.append(m)
	for sx: float in [-1.1, -0.35, 0.35, 1.1]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.55, 0.45, 0.3)
		bm.material = m
		mi.mesh = bm
		mi.position = base + Vector3(sx, 13.9, -0.5)
		mi.rotation.x = 0.35
		add_child(mi)
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.92, 0.75)
	ol.light_energy = 2.6
	ol.omni_range = 26.0
	ol.position = base + Vector3(0, 13.2, -1.0)
	add_child(ol)

func _bay_billboards() -> void:
	for z: float in [-135.0, -95.0, -55.0, -15.0]:
		_bay_billboard(Vector3(BAY_X0 - 4.5, land_y, z), PI * 0.5, 11 + int(z))
		_bay_billboard(Vector3(BAY_X1 + 4.5, land_y, z), -PI * 0.5, 17 + int(z))

func _bay_billboard(pos: Vector3, rot: float, hsh: int) -> void:
	var p := structure("billboard", pos, ["billboard", "cover"], Vector3(2.0, 11.5, 8.5), Vector3(0, 5.75, 0))
	p.rotation.y = rot
	for lz: float in [-3.0, 3.0]:
		box(p, Vector3(0.5, 6.5, 0.5), Vector3(0, 3.25, lz), Color(0.16, 0.16, 0.18))
	_framed_billboard(p, Vector3(0.0, 8.6, 0.0), 7.6, 4.4, hsh)
	point(p, "cover", Vector3(1.2, 3, 0))

# =====================================================================
# PROPS + TRAFFIC
# =====================================================================

func _props() -> void:
	for i in 12:
		movable("car", Vector3(1.8, 1.4, 4.2),
			Vector3(randf_range(-140, 140), land_y + 0.5, randf_range(70, 150)),
			Color(randf(), randf(), randf()).lerp(Color.GRAY, 0.4), ["car", "throwable"], 1500.0, randf() * TAU)
	for i in 8:
		movable("barrel", Vector3(1.2, 1.2, 1.2),
			Vector3(DOCK_X0 + 6 + i * 1.5, land_y + 0.45, DOCK_Z0 + 3.0),
			Color(0.2, 0.4, 0.7), ["barrel", "throwable", "explosive"], 300.0, 0.0, true)
	for i in 4:
		movable("forklift", Vector3(1.6, 2.2, 3),
			Vector3(-30 + i * 18, land_y + 0.9, DOCK_Z0 + 8),
			Color(0.95, 0.75, 0.1), ["forklift", "throwable"], 4000.0, randf() * TAU)

func _spawn_traffic() -> void:
	var lanes := [
		{"axis": 1, "x": -147.0, "min": -MAP_HALF + 6.0, "max": MAP_HALF - 6.0},
		{"axis": 1, "x": -121.0, "min": -MAP_HALF + 6.0, "max": MAP_HALF - 6.0},
		{"axis": 1, "x": -95.0, "min": -MAP_HALF + 6.0, "max": MAP_HALF - 6.0},
		{"axis": 1, "x": 95.0, "min": -MAP_HALF + 6.0, "max": MAP_HALF - 6.0},
		{"axis": 1, "x": 121.0, "min": -MAP_HALF + 6.0, "max": MAP_HALF - 6.0},
		{"axis": 1, "x": 147.0, "min": -MAP_HALF + 6.0, "max": MAP_HALF - 6.0},
		{"axis": 0, "z": 78.0, "min": -MAP_HALF + 6.0, "max": MAP_HALF - 6.0},
		{"axis": 0, "z": 110.0, "min": -MAP_HALF + 6.0, "max": MAP_HALF - 6.0},
		{"axis": 0, "z": 142.0, "min": -MAP_HALF + 6.0, "max": MAP_HALF - 6.0},
	]
	var idx := 0
	for lane in lanes:
		for k in 3:
			idx += 1
			var dir_v := Vector3.ZERO
			var pos := Vector3.ZERO
			if int(lane.axis) == 1:
				dir_v = Vector3(0, 0, 1.0 if (idx % 2 == 0) else -1.0)
				pos = Vector3(float(lane.x), land_y + 0.7, lerpf(float(lane.min), float(lane.max), randf()))
			else:
				dir_v = Vector3(1.0 if (idx % 2 == 0) else -1.0, 0, 0)
				pos = Vector3(lerpf(float(lane.min), float(lane.max), randf()), land_y + 0.7, float(lane.z))
			var car := Node3D.new()
			car.name = "TrafficCar"
			add_child(car)
			car.position = pos
			if dir_v.z != 0.0:
				car.rotation.y = 0.0 if dir_v.z > 0.0 else PI
			else:
				car.rotation.y = PI * 0.5 if dir_v.x > 0.0 else -PI * 0.5
			var body_col: Color = BUILDING_TONES[idx % BUILDING_TONES.size()].lightened(0.1)
			box(car, Vector3(1.8, 1.2, 4.0), Vector3(0, 0.5, 0), body_col)
			box(car, Vector3(1.6, 0.6, 1.8), Vector3(0, 1.1, -0.2), body_col.darkened(0.2))
			var hl_mat := StandardMaterial3D.new()
			hl_mat.albedo_color = Color(1.0, 0.95, 0.75)
			hl_mat.emission_enabled = true
			hl_mat.emission = Color(1.0, 0.95, 0.75)
			hl_mat.emission_energy_multiplier = 3.0
			_lamp_mats.append(hl_mat)
			var tl_mat := StandardMaterial3D.new()
			tl_mat.albedo_color = Color(1.0, 0.15, 0.1)
			tl_mat.emission_enabled = true
			tl_mat.emission = Color(1.0, 0.15, 0.1)
			tl_mat.emission_energy_multiplier = 2.5
			_neon_mats.append(tl_mat)
			for sx: float in [-0.6, 0.6]:
				var hmi := MeshInstance3D.new()
				var hbm := BoxMesh.new()
				hbm.size = Vector3(0.35, 0.25, 0.12)
				hbm.material = hl_mat
				hmi.mesh = hbm
				hmi.position = Vector3(sx, 0.55, -2.05)
				car.add_child(hmi)
				var tmi := MeshInstance3D.new()
				var tbm := BoxMesh.new()
				tbm.size = Vector3(0.35, 0.25, 0.12)
				tbm.material = tl_mat
				tmi.mesh = tbm
				tmi.position = Vector3(sx, 0.55, 2.05)
				car.add_child(tmi)
			_cars.append({"node": car, "dir": dir_v, "speed": randf_range(6.0, 11.0),
				"axis": int(lane.axis), "min_v": float(lane.min), "max_v": float(lane.max)})
