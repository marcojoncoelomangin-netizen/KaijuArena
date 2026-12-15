extends CanvasLayer

func _ready() -> void:
	Game.enter_menu()
	var options := []
	if GameState.campaign_active and not GameState.game_over:
		options.append(["Continue Campaign", _open_campaign])
	if SaveGame.exists():
		options.append(["Load Saved Game", _load_game])
	options.append(["New Campaign", _new_campaign])
	options.append(["Quick Fight", Game.start_fight])
	options.append(["Quit", get_tree().quit])
	Game.build_menu(self, "KAIJU ARENA", "Pacific Rim-inspired prototype", options, 1.0)

func _open_campaign() -> void:
	get_tree().change_scene_to_file(Game.STRATEGY_SCENE)

func _load_game() -> void:
	if SaveGame.load_game():
		_open_campaign()

func _new_campaign() -> void:
	GameState.campaign_active = false
	_open_campaign()
