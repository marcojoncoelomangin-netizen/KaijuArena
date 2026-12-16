extends Node
## First child of the arena scene: builds the mission's map, places spawns and applies weather
## before the Jaeger and kaiju run their _ready().
## Debug: `godot -- --map=rural --weather=fog --time=night` forces a map/weather/time in any fight.

const WeatherScript = preload("res://weather.gd")
const MainMenuScript = preload("res://main_menu.gd")

func _ready() -> void:
	var arena := get_parent() as Node3D
	var map_id := ""
	var weather_id := ""
	var time_id := ""
	var wind_angle := randf() * TAU
	if GameState.arena_active:
		map_id = GameState.arena_map
		weather_id = GameState.arena_weather
		time_id = str(GameState.arena_time)
		wind_angle = GameState.arena_wind
	else:
		map_id = str(MainMenuScript.quick_arena.get("map", ""))
		weather_id = str(MainMenuScript.quick_arena.get("weather", ""))
		time_id = str(MainMenuScript.quick_arena.get("time", ""))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map="):
			map_id = arg.trim_prefix("--map=")
		elif arg.begins_with("--weather="):
			weather_id = arg.trim_prefix("--weather=")
		elif arg.begins_with("--time="):
			time_id = arg.trim_prefix("--time=")
	if not BattleMaps.MAPS.has(map_id):
		map_id = BattleMaps.MAPS.keys().pick_random()
	if not WeatherScript.TYPES.has(weather_id):
		weather_id = WeatherScript.roll(BattleMaps.has_sea(map_id))
	elif not BattleMaps.has_sea(map_id) and WeatherScript.TYPES[weather_id].get("needs_sea", false):
		weather_id = "thunderstorm"
	if not WeatherScript.TIMES.has(time_id):
		time_id = WeatherScript.roll_time()

	print("MapLoader loading map_id=", map_id, " weather_id=", weather_id, " time_id=", time_id)

	var map := BattleMaps.create(map_id)
	if map == null:
		push_error("MapLoader: BattleMaps.create('%s') returned null — map did not load" % map_id)
		return
	BattleMaps.current = map
	# We are inside the arena's child-setup phase, so add_child() is blocked (Godot reports
	# "Parent node is busy setting up children"). Defer the add; then do the rest of the setup
	# once the map is actually in the tree. Deferred calls run in FIFO order, so _finish_setup
	# runs after add_child completes.
	arena.add_child.call_deferred(map)
	_finish_setup.call_deferred(arena, map, weather_id, time_id, wind_angle)


func _finish_setup(arena: Node3D, map: BattleMap, weather_id: String, time_id: String, wind_angle: float) -> void:
	if not is_instance_valid(map) or not map.is_inside_tree():
		push_error("MapLoader: map never entered the tree")
		return
	map.build()

	var water := arena.get_node_or_null("Water/MeshInstance3D") as MeshInstance3D
	var seabed := arena.get_node_or_null("SeaBed/MeshInstance3D") as MeshInstance3D
	if map.water_rect.has_area():
		if water:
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

	# Access the Weather autoload by path, not by bare name: on a fresh parse the autoload is not
	# registered yet, so a bare `Weather.` identifier fails to compile.
	var wx := get_node_or_null("/root/Weather")
	print("MapLoader: Weather autoload=", wx, "  weather_id=", weather_id, "  time_id=", time_id)   # DEBUG
	if wx:
		wx.set_weather(weather_id, wind_angle)
		wx.set_time_of_day(time_id)

	var env_node := arena.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var env: Environment = env_node.environment.duplicate(true) if env_node else null
	if env_node:
		env_node.environment = env
	print("MapLoader: env_node=", env_node, "  sun=", arena.get_node_or_null("DirectionalLight3D"),
		"  water=", water)   # DEBUG
	if wx and wx.has_method("setup_arena"):
		wx.setup_arena(arena, env, arena.get_node_or_null("DirectionalLight3D"),
			water if map.water_rect.has_area() else null)


func _exit_tree() -> void:
	BattleMaps.current = null
