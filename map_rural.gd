extends BattleMap
## Rural Region: flat farmland ringed by hills, with fields, barns, silos, a farmhouse and a
## power line crossing the east side.

const SOIL := Color(0.36, 0.3, 0.2)
const FIELD_COLORS := [Color(0.45, 0.55, 0.22), Color(0.7, 0.62, 0.28), Color(0.33, 0.45, 0.2),
	Color(0.5, 0.38, 0.22), Color(0.6, 0.66, 0.3)]

func build() -> void:
	water_rect = Rect2()
	land_y = Fx.WATER_LEVEL
	player_spawn = Vector3(0, 10, 20)
	kaiju_spawn = Vector3(0, land_y + 1.0, -30)

	ground_slab(Rect2(-100, -100, 200, 200), land_y, Color(0.32, 0.42, 0.2), land_y)
	_fields()
	box(self, Vector3(6, 0.08, 200), Vector3(-8, land_y + 0.05, 0), SOIL)      # dirt road
	box(self, Vector3(120, 0.08, 5), Vector3(-50, land_y + 0.05, 44), SOIL)
	_hills()
	_barn(Vector3(-36, land_y, 16), 0.0)
	_barn(Vector3(38, land_y, -28), PI * 0.5)
	_silo(Vector3(-24, land_y, 4))
	_silo(Vector3(-24, land_y, -4))
	_silo(Vector3(50, land_y, -40))
	_farmhouse(Vector3(-48, land_y, 52))
	_power_line()
	_trees()
	_small_props()

func _fields() -> void:
	for gx in range(-80, 80, 32):
		for gz in range(-80, 80, 32):
			if absf(gx + 16 + 8) < 6:
				continue
			var c: Color = FIELD_COLORS.pick_random()
			var center := Vector3(gx + 16, land_y + 0.03, gz + 16)
			box(self, Vector3(29, 0.06, 29), center, c)
			var along_x := randf() < 0.5
			for i in range(-12, 13, 4):                    # crop rows
				var off := Vector3(0, 0.04, i) if along_x else Vector3(i, 0.04, 0)
				var size := Vector3(28, 0.1, 0.8) if along_x else Vector3(0.8, 0.1, 28)
				box(self, size, center + off, c.darkened(0.25))

func _hills() -> void:
	for i in 14:
		var a := TAU * i / 14.0 + randf_range(-0.1, 0.1)
		var r := randf_range(90, 105)
		var size := randf_range(22, 34)
		sphere(self, size, Vector3(cos(a) * r, land_y - size * 0.15, sin(a) * r),
			Color(0.3, 0.42, 0.22).lerp(Color(0.4, 0.4, 0.3), randf()), Vector3(1.0, randf_range(0.35, 0.6), 1.0))

func _barn(pos: Vector3, rot: float) -> void:
	var b := structure("barn", pos, ["barn", "cover", "destructible"], Vector3(14, 10, 20), Vector3(0, 5, 0))
	b.rotation.y = rot
	box(b, Vector3(14, 8, 20), Vector3(0, 4, 0), Color(0.6, 0.16, 0.12))
	roof(b, Vector3(15, 5, 21), Vector3(0, 10.5, 0), Color(0.3, 0.28, 0.27))
	box(b, Vector3(6, 6, 0.2), Vector3(0, 3, -10.1), Color(0.9, 0.88, 0.8))
	point(b, "grab", Vector3(0, 3, -10.5))        # barn doors can be torn off
	point(b, "cover", Vector3(0, 0, -13))
	point(b, "climb", Vector3(0, 10, 0))

func _silo(pos: Vector3) -> void:
	var s := structure("silo", pos, ["silo", "topple", "climb", "grab"], Vector3(6, 18, 6), Vector3(0, 9, 0))
	cyl(s, 3.0, 16, Vector3(0, 8, 0), Color(0.72, 0.74, 0.76))
	sphere(s, 3.0, Vector3(0, 16, 0), Color(0.55, 0.58, 0.6), Vector3(1, 0.6, 1))
	point(s, "topple", Vector3(0, 2, 0))
	point(s, "grab", Vector3(0, 12, 0))

func _farmhouse(pos: Vector3) -> void:
	var h := structure("farmhouse", pos, ["house", "destructible"], Vector3(10, 7, 8), Vector3(0, 3.5, 0))
	box(h, Vector3(10, 5, 8), Vector3(0, 2.5, 0), Color(0.88, 0.86, 0.8))
	roof(h, Vector3(11, 3, 9), Vector3(0, 6.5, 0), Color(0.25, 0.3, 0.4))
	box(h, Vector3(1.5, 1.2, 0.1), Vector3(-2.5, 3, -4.05), Color(1, 0.85, 0.5), 0.0, 1.5)

func _power_line() -> void:
	var pylons: Array[Node3D] = []
	for z in range(-80, 81, 32):
		var p := structure("pylon", Vector3(64, land_y, z), ["power_pylon", "topple", "hazard"],
			Vector3(4, 22, 4), Vector3(0, 11, 0))
		var steel := Color(0.55, 0.57, 0.6)
		for lx in [-1.6, 1.6]:
			for lz in [-1.6, 1.6]:
				var leg := box(p, Vector3(0.35, 22, 0.35), Vector3(lx * 0.6, 11, lz * 0.6), steel)
				leg.rotation = Vector3(-lz * 0.04, 0, lx * 0.04)
		box(p, Vector3(10, 0.5, 0.5), Vector3(0, 20, 0), steel)
		box(p, Vector3(7, 0.5, 0.5), Vector3(0, 16, 0), steel)
		point(p, "topple", Vector3(0, 2, 0))
		point(p, "grab", Vector3(0, 20, 0))
		point(p, "hazard", Vector3(4.5, 20, 0))
		pylons.append(p)
	for i in pylons.size() - 1:                          # sagging wires between neighbours
		var a: Vector3 = pylons[i].position
		var b: Vector3 = pylons[i + 1].position
		for side in [-4.5, 4.5]:
			var wire := box(self, Vector3(0.08, 0.08, b.z - a.z), Vector3(a.x + side, a.y + 19.5, (a.z + b.z) * 0.5),
				Color(0.1, 0.1, 0.1))
			wire.add_to_group("power_line")
			wire.set_meta("pylons", [str(pylons[i].name), str(pylons[i + 1].name)])

func _trees() -> void:
	for i in 26:
		var p := Vector3(randf_range(-85, 85), land_y, randf_range(-85, 85))
		if absf(p.x) < 18 and absf(p.z) < 40:
			continue                                     # keep the fight lane clear
		cyl(self, 0.4, 3, p + Vector3(0, 1.5, 0), Color(0.35, 0.25, 0.15))
		sphere(self, randf_range(2.0, 3.2), p + Vector3(0, 4.5, 0), Color(0.18, 0.35, 0.15))

func _small_props() -> void:
	for i in 10:
		movable("hay_bale", Vector3(1.6, 1.8, 1.8), Vector3(randf_range(-60, -20), land_y + 1.0, randf_range(-50, -20)),
			Color(0.85, 0.72, 0.35), ["hay_bale", "throwable", "flammable"], 400.0, randf() * TAU, true)
	for i in 2:
		var t := movable("tractor", Vector3(2.4, 2.6, 4.2), Vector3(-30 + i * 70, land_y + 1.4, -10 + i * 30),
			Color(0.2, 0.55, 0.2) if i == 0 else Color(0.75, 0.2, 0.15), ["tractor", "throwable"], 6000.0, randf() * TAU)
		box(t, Vector3(2.6, 1.8, 1.8), Vector3(0, -0.4, 1.2), Color(0.12, 0.12, 0.12))
	for i in 3:
		movable("water_tank", Vector3(2.5, 2.5, 2.5), Vector3(-30 + i * 4, land_y + 1.5, 30),
			Color(0.6, 0.62, 0.65), ["tank", "throwable"], 2500.0, 0.0, true)
