extends Node

# Temporary: boots the arena with a live deploy intro and captures frames.
var t := 0.0
var shots := [3.0, 6.0, 6.6, 7.0, 7.6, 8.45, 8.9, 9.4]
var taken := {}

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/verify")
	GameState.new_game()
	var j: Jaeger = GameState.jaegers[0]
	var alert: Dictionary = GameState.alerts[0]
	j.target = alert
	j.status = Jaeger.Status.FIGHTING
	GameState.arena_jaeger = j
	GameState.arena_scav = false
	GameState.arena_attack = false
	GameState.arena_power = GameState.kaiju_power(alert, GameState.clock)
	GameState.arena_kaiju_name = alert.kaiju_name
	GameState.arena_boat_penalty = 0.0
	GameState.arena_genome = alert.get("genome", {})
	if GameState.arena_genome.is_empty():
		GameState.arena_genome = KaijuGenome.generate(GameState.arena_power, 0)
		GameState.arena_genome["name"] = alert.kaiju_name
	BattleMaps.ensure(alert)
	GameState.arena_map = alert.map
	GameState.arena_weather = alert.weather
	GameState.arena_time = str(alert.get("time_of_day", "day"))
	GameState.arena_wind = float(alert.wind_angle)
	GameState.arena_active = true
	var arena: Node = load("res://main.tscn").instantiate()
	add_child(arena)

func _process(delta: float) -> void:
	t += delta
	for s in shots:
		if t >= s and not taken.has(s):
			taken[s] = true
			var img := get_viewport().get_texture().get_image()
			img.save_png("/tmp/verify/intro_%04d.png" % int(s * 10.0))
			print("SHOT t=", t, " -> ", int(s * 10.0))
	if t > 12.0:
		get_tree().quit()
