class_name BoatManager
extends Node

const FISHING_COUNT := Vector2i(2, 4)
const SHIPPING_COUNT := Vector2i(0, 2)

var navy: GunBoat

func _ready() -> void:
	add_to_group("boat_manager")
	var sea := BattleMaps.boat_rect()
	if sea.size.x <= 0.0 or sea.size.y <= 0.0:
		return                                         # landlocked map: no boats, no navy
	if not GameState.arena_scav:                       # no civilians in salvage escorts
		for i in randi_range(FISHING_COUNT.x, FISHING_COUNT.y):
			_spawn("fishing")
		for i in randi_range(SHIPPING_COUNT.x, SHIPPING_COUNT.y):
			_spawn("shipping")
	if GameState.feature("navy"):
		navy = _spawn("navy") as GunBoat

func _spawn(kind: String) -> Boat:
	var b: Boat = GunBoat.new() if kind == "navy" else Boat.new()
	b.kind = kind
	b.position = _free_spot()
	get_parent().add_child(b)
	b.destroyed.connect(_on_destroyed)
	return b

func _free_spot() -> Vector3:
	var avoid: Array = []
	for grp in ["player", "kaiju", "boats"]:
		for n in get_tree().get_nodes_in_group(grp):
			avoid.append(n.global_position)
	var pos := Vector3.ZERO
	for i in 25:
		var sea := BattleMaps.boat_rect()
		pos = Vector3(randf_range(sea.position.x, sea.end.x), Fx.WATER_LEVEL, randf_range(sea.position.y, sea.end.y))
		var ok := true
		for a in avoid:
			if Vector2(pos.x - a.x, pos.z - a.z).length() < 16.0:
				ok = false
		if ok:
			break
	return pos

func _say(text: String, color := Color(0.6, 0.85, 1.0)) -> void:
	var pl = get_tree().get_first_node_in_group("player")
	if pl != null and pl.get("crew") != null:
		pl.crew.chatter.emit("NAVY", text, color)

func call_navy() -> void:
	if navy == null:
		_say("No naval support in this engagement.", Color(0.8, 0.8, 0.8))
		return
	var reason := navy.order_attack()
	if reason != "":
		_say(reason, Color(0.8, 0.8, 0.8))
	else:
		_say("Gunboat engaging the kaiju!")
		if CombatWeather.air_support() < 0.6:
			_say("Spotter helicopters grounded by the weather: expect scattered fire.", Color(0.8, 0.85, 1.0))

func hud_text() -> String:
	return "" if navy == null else "[B] NAVY GUNBOAT: " + navy.hud_state()

func _on_destroyed(b: Boat) -> void:
	if GameState.arena_active:
		GameState.arena_boat_penalty += b.penalty
	_say("%s destroyed!" % b.cfg.label, Color(1.0, 0.5, 0.3))
