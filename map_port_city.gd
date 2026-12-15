extends BattleMap
## Port City: harbour on the -z side (where the kaiju arrives), quays, cranes and a container
## yard in the middle, warehouses, fuel tanks and city blocks behind.

const QUAY_Z := -8.0
const SHORE_Z := -24.0               # seabed starts rising to the quay here

const CONCRETE := Color(0.5, 0.5, 0.48)
const ASPHALT := Color(0.24, 0.25, 0.27)
const CONTAINER_COLORS := [Color(0.7, 0.2, 0.15), Color(0.15, 0.35, 0.65), Color(0.2, 0.5, 0.3),
	Color(0.85, 0.55, 0.15), Color(0.55, 0.55, 0.6)]

func build() -> void:
	water_rect = Rect2(-100, -100, 200, 100 + QUAY_Z)
	land_y = Fx.WATER_LEVEL + 0.3
	player_spawn = Vector3(0, 10, 20)
	kaiju_spawn = Vector3(0, 1, -30)

	ground_slab(Rect2(-100, QUAY_Z, 200, 100 - QUAY_Z), land_y, ASPHALT, land_y)
	ramp(-100, 100, SHORE_Z, QUAY_Z, 0.0, land_y, Color(0.35, 0.33, 0.28))
	box(self, Vector3(200, 0.1, 4), Vector3(0, land_y + 0.02, QUAY_Z + 2), CONCRETE)   # quay apron
	for x in range(-90, 91, 12):
		cyl(self, 0.35, 0.8, Vector3(x, land_y + 0.4, QUAY_Z + 0.6), Color(0.2, 0.2, 0.2))  # bollards

	_piers()
	_crane(Vector3(-24, land_y, QUAY_Z + 3))
	_crane(Vector3(22, land_y, QUAY_Z + 3))
	_container_yard()
	_warehouses()
	_fuel_tanks()
	_city_blocks()
	_small_props()

func ground_y(pos: Vector3) -> float:
	if pos.z >= QUAY_Z:
		return land_y
	if pos.z <= SHORE_Z:
		return 0.0
	return land_y * (pos.z - SHORE_Z) / (QUAY_Z - SHORE_Z)

func _piers() -> void:
	for x in [-55.0, 48.0]:
		var p := structure("pier", Vector3(x, land_y, QUAY_Z - 15), ["pier", "destructible"],
			Vector3(8, 1, 30), Vector3(0, 0.3, 0))
		box(p, Vector3(8, 0.6, 30), Vector3(0, 0.3, 0), Color(0.42, 0.33, 0.24))
		for z in range(-12, 13, 6):
			for side in [-3.5, 3.5]:
				cyl(p, 0.35, land_y + 1.0, Vector3(side, -land_y * 0.5, z), Color(0.3, 0.25, 0.2))
		point(p, "throw_anchor", Vector3(0, 0.6, -14))

func _crane(base: Vector3) -> void:
	var c := structure("crane", base, ["crane", "topple", "climb", "grab"],
		Vector3(10, 22, 8), Vector3(0, 11, 0))
	var steel := Color(0.85, 0.6, 0.1)
	for lx in [-5.0, 5.0]:
		for lz in [-4.0, 4.0]:
			box(c, Vector3(1, 20, 1), Vector3(lx, 10, lz), steel)
	box(c, Vector3(11, 1.2, 1.2), Vector3(0, 20, -4), steel)
	box(c, Vector3(11, 1.2, 1.2), Vector3(0, 20, 4), steel)
	box(c, Vector3(2.2, 1.4, 40), Vector3(0, 21.5, -10), steel)          # boom out over the water
	box(c, Vector3(3, 3, 3), Vector3(0, 23.5, 2), Color(0.8, 0.8, 0.75))   # cab
	box(c, Vector3(0.15, 10, 0.15), Vector3(0, 16, -26), Color(0.15, 0.15, 0.15))  # hoist cable
	box(c, Vector3(0.6, 0.6, 0.6), Vector3(0, 24, -29), Color(1, 0.2, 0.1), 0.0, 3.0)  # warning light
	point(c, "topple", Vector3(0, 2, 0))
	point(c, "climb", Vector3(5, 10, 4))
	point(c, "grab", Vector3(0, 21.5, -29))       # boom tip
	point(c, "hazard", Vector3(0, 11, -26))       # swinging hook

func _container_yard() -> void:
	for row in 3:
		for col in 4:
			var stack := randi_range(1, 3)
			for h in stack:
				var pos := Vector3(-48 + col * 7.5, land_y + 1.3 + h * 2.6, 6 + row * 4.0)
				movable("container", Vector3(6, 2.6, 2.5), pos, CONTAINER_COLORS.pick_random(),
					["container", "throwable", "cover"], 12000.0)

func _warehouses() -> void:
	for spec in [[Vector3(32, land_y, 16), Vector3(22, 9, 14)], [Vector3(56, land_y, 26), Vector3(16, 7, 18)]]:
		var pos: Vector3 = spec[0]
		var size: Vector3 = spec[1]
		var w := structure("warehouse", pos, ["warehouse", "cover", "destructible"], size, Vector3(0, size.y * 0.5, 0))
		box(w, size, Vector3(0, size.y * 0.5, 0), Color(0.55, 0.52, 0.45))
		roof(w, Vector3(size.x, 2.5, size.z), Vector3(0, size.y + 1.25, 0), Color(0.3, 0.35, 0.4))
		box(w, Vector3(6, 5, 0.2), Vector3(0, 2.5, -size.z * 0.5 - 0.1), Color(0.35, 0.3, 0.25))
		point(w, "cover", Vector3(0, 0, -size.z * 0.5 - 2))
		point(w, "climb", Vector3(size.x * 0.5, size.y, 0))

func _fuel_tanks() -> void:
	for i in 3:
		var pos := Vector3(66 + (i % 2) * 9, land_y, -2 + i * 7)
		var t := structure("fuel_tank", pos, ["fuel_tank", "explosive", "hazard"], Vector3(7, 8, 7), Vector3(0, 4, 0))
		cyl(t, 3.5, 8, Vector3(0, 4, 0), Color(0.82, 0.82, 0.78))
		cyl(t, 3.6, 0.4, Vector3(0, 5.5, 0), Color(0.7, 0.15, 0.1))
		point(t, "hazard", Vector3(0, 4, 0))

func _city_blocks() -> void:
	var tones := [Color(0.42, 0.44, 0.48), Color(0.5, 0.47, 0.42), Color(0.35, 0.38, 0.42), Color(0.58, 0.56, 0.52)]
	var x := -80.0
	while x < 80.0:
		var w := randf_range(9, 15)
		var d := randf_range(9, 14)
		var h := randf_range(14, 40)
		var z := randf_range(46, 58)
		var b := structure("building", Vector3(x + w * 0.5, land_y, z), ["building", "cover", "destructible", "climb"],
			Vector3(w, h, d), Vector3(0, h * 0.5, 0))
		box(b, Vector3(w, h, d), Vector3(0, h * 0.5, 0), tones.pick_random())
		for floor_y in range(4, int(h) - 2, 4):             # lit window bands facing the harbour
			if randf() < 0.6:
				box(b, Vector3(w * 0.8, 0.8, 0.1), Vector3(0, floor_y, -d * 0.5 - 0.06),
					Color(1.0, 0.85, 0.5), 0.0, 1.5)
		point(b, "climb", Vector3(0, h, 0))
		point(b, "cover", Vector3(0, 0, -d * 0.5 - 2))
		x += w + randf_range(3, 7)

func _small_props() -> void:
	for i in 6:
		movable("car", Vector3(1.8, 1.4, 4.2), Vector3(randf_range(-20, 20), land_y + 0.8, randf_range(30, 40)),
			Color(randf(), randf(), randf()).lerp(Color.GRAY, 0.4), ["car", "throwable"], 1500.0, randf() * TAU)
	for i in 2:
		movable("forklift", Vector3(1.6, 2.2, 3), Vector3(-15 + i * 6, land_y + 1.2, 18),
			Color(0.95, 0.75, 0.1), ["forklift", "throwable"], 4000.0, randf() * TAU)
	for i in 5:
		movable("barrel", Vector3(1.2, 1.2, 1.2), Vector3(60 + i * 1.5, land_y + 0.7, 12),
			Color(0.2, 0.4, 0.7), ["barrel", "throwable", "explosive"], 300.0, 0.0, true)
