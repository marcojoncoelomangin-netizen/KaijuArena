class_name BattleMaps
extends RefCounted
## Registry of arena maps and how missions pick one.
##
## Each alert area has a terrain (from AREA_TERRAIN by area type, or an explicit "terrain" key on
## the area). A map lists the terrains it fits; a mission picks randomly among compatible maps and
## falls back to any map when the terrain is unknown. To add a map: write a BattleMap subclass and
## add a row here. To add a region: give its area a type/terrain that some map lists.

# Preloaded (not the "Weather" autoload name): global classes can be parsed before autoloads exist.
const WeatherScript = preload("res://weather.gd")

const MAPS := {
	"port_city": {"name": "Port City", "script": "res://map_port_city.gd", "has_sea": true,
		"terrains": ["coastal", "harbour", "industrial", "urban"], "weight": 1.0},
	"rural":     {"name": "Rural Region", "script": "res://map_rural.gd", "has_sea": false,
		"terrains": ["farmland", "countryside"], "weight": 1.0},
	"open_sea":  {"name": "Open Sea", "script": "res://map_open_sea.gd", "has_sea": true,
		"terrains": ["open_sea", "ocean", "sea"], "weight": 1.0},
}

# Default terrain per GameState.AREA_TYPES key. Missing/empty = unknown = random map.
const AREA_TERRAIN := {
	"city": "coastal", "port": "harbour", "industrial": "industrial", "rural": "farmland",
}

static var current: BattleMap        # the map built in the running arena, or null


static func terrain_of(mission: Dictionary) -> String:
	if mission.has("terrain"):
		return str(mission.terrain)
	var area: Dictionary = GameState.cities.get(str(mission.get("city", "")), {})
	if area.has("terrain"):
		return str(area.terrain)
	return str(AREA_TERRAIN.get(str(mission.get("area_type", "")), ""))

static func compatible(terrain: String) -> Array:
	return MAPS.keys().filter(func(k): return terrain in MAPS[k].terrains)

static func pick(mission: Dictionary) -> String:
	var pool := compatible(terrain_of(mission))
	if pool.is_empty():
		pool = MAPS.keys()
	var total := 0.0
	for k in pool:
		total += float(MAPS[k].weight)
	var r := randf() * total
	for k in pool:
		r -= float(MAPS[k].weight)
		if r <= 0.0:
			return k
	return pool[0]

## Fills mission["map"] and mission["weather"] (and time_of_day via WeatherScript.ensure) if
## missing. Safe for new alerts, salvage sites, and old saves.
static func ensure(mission: Dictionary) -> void:
	if not MAPS.has(str(mission.get("map", ""))):
		mission["map"] = pick(mission)
	WeatherScript.ensure(mission, has_sea(mission.map))

static func has_sea(map_id: String) -> bool:
	return bool(MAPS.get(map_id, MAPS.port_city).has_sea)

static func label_of(map_id: String) -> String:
	return str(MAPS.get(map_id, {"name": "Open Sea"}).name)

static func create(map_id: String) -> BattleMap:
	var key := map_id if MAPS.has(map_id) else "port_city"
	var path: String = str(MAPS[key].script)
	var script: GDScript = load(path) as GDScript
	if script == null:
		push_error("BattleMaps.create: failed to load map script '%s' for map '%s'" % [path, key])
		return null
	var m := script.new() as BattleMap
	if m == null:
		push_error("BattleMaps.create: map script '%s' did not produce a BattleMap (missing 'extends BattleMap'?)" % path)
		return null
	m.map_id = key
	m.name = "BattleMap"
	return m

# ---------- Queries against the running map (defaults = the old all-sea arena) ----------
static func _live() -> BattleMap:
	return current if current != null and is_instance_valid(current) else null

static func is_water(pos: Vector3) -> bool:
	var m := _live()
	return true if m == null else m.is_water(pos)

static func ground_y(pos: Vector3) -> float:
	var m := _live()
	return 0.0 if m == null else m.ground_y(pos)

## Area (x, z) where boats may sail. Empty rect = no boats.
static func boat_rect() -> Rect2:
	var m := _live()
	var arena := Rect2(-44, -44, 88, 88)
	return arena if m == null else m.water_rect.intersection(arena).grow(-4.0)
