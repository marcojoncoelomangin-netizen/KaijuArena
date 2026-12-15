extends Node
## First child of the arena scene: builds the mission's map, places spawns and applies weather
## before the Jaeger and kaiju run their _ready().
## Debug: `godot -- --map=rural --weather=fog` forces a map/weather in any fight.

const WeatherScript = preload("res://weather.gd")

func _ready() -> void:
	var arena := get_parent() as Node3D
	var map_id := ""
	var weather_id := ""
	var wind_angle := randf() * TAU
	if GameState.arena_active:
		map_id = GameState.arena_map
		weather_id = GameState.arena_weather
		wind_angle = GameState.arena_wind
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map="):
			map_id = arg.trim_prefix("--map=")
		elif arg.begins_with("--weather="):
			weather_id = arg.trim_prefix("--weather=")
	if not BattleMaps.MAPS.has(map_id):
		map_id = BattleMaps.MAPS.keys().pick_random()
	if not WeatherScript.TYPES.has(weather_id):
		weather_id = WeatherScript.roll(BattleMaps.has_sea(map_id))

	var map := BattleMaps.create(map_id)
	BattleMaps.current = map
	map.build()
	arena.add_child.call_deferred(map)

	var water := arena.get_node_or_null("Water/MeshInstance3D") as MeshInstance3D
	var seabed := arena.get_node_or_null("SeaBed/MeshInstance3D") as MeshInstance3D
	if map.water_rect.has_area():
		if water:                                       # shrink the sea to the map's water area
			var pm := (water.mesh as PlaneMesh).duplicate() as PlaneMesh
			pm.size = map.water_rect.size
			water.mesh = pm
			var c := map.water_rect.get_center()
			water.position = Vector3(c.x, water.position.y, c.y)
	else:
		if water:
			water.get_parent().queue_free()
		if seabed:
			seabed.visible = false
	var rocks := arena.get_node_or_null("Rocks")
	if rocks:
		for r in rocks.get_children():
			if not map.is_water((r as Node3D).global_position):
				r.queue_free()

	var jaeger := arena.get_node_or_null("Jaeger1") as Node3D
	var kaiju := arena.get_node_or_null("Kaiju_1") as Node3D
	if jaeger:
		jaeger.position = map.player_spawn
	if kaiju:
		kaiju.position = map.kaiju_spawn

	Weather.set_weather(weather_id, wind_angle)
	var env_node := arena.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var env: Environment = env_node.environment.duplicate(true) if env_node else null
	if env_node:
		env_node.environment = env
	Weather.setup_arena(arena, env, arena.get_node_or_null("DirectionalLight3D"), water if map.water_rect.has_area() else null)

func _exit_tree() -> void:
	BattleMaps.current = null
