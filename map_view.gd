extends Control

signal city_clicked(city_id: String)

var map_size := Vector2(640, 360)   # replaced by the real image size in _ready()
var shown_clock := 0.0
var map_tex: Texture2D
var font := ThemeDB.fallback_font

func _ready() -> void:
	if ResourceLoader.exists("res://map.png"):
		map_tex = load("res://map.png")
		map_size = map_tex.get_size()
	shown_clock = GameState.clock
	GameState.changed.connect(_on_changed)

func _on_changed() -> void:
	if GameState.clock < shown_clock:
		shown_clock = GameState.clock
	else:
		create_tween().tween_property(self, "shown_clock", GameState.clock, 0.8)

func _process(_delta: float) -> void:
	queue_redraw()

func _scale() -> float:
	return minf(size.x / map_size.x, size.y / map_size.y)

func _is_travelling(j: Jaeger) -> bool:
	return j.status in [Jaeger.Status.DEPLOYING, Jaeger.Status.RETURNING, Jaeger.Status.TRANSFERRING]

func _jaeger_pos(j: Jaeger) -> Vector2:
	if _is_travelling(j):
		var span: float = j.busy_until - j.depart_time
		var p: float = clampf((shown_clock - j.depart_time) / span, 0.0, 1.0) if span > 0.0 else 1.0
		return j.from_pos.lerp(j.dest_pos, p)
	return j.pos

func _draw() -> void:
	var sc := _scale()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(sc, sc))
	if map_tex:
		draw_texture(map_tex, Vector2.ZERO, Color(0.55, 0.6, 0.7))
	else:
		draw_rect(Rect2(Vector2.ZERO, map_size), Color(0.05, 0.1, 0.16))

	var gs := GameState
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)

	# Domes
	for id in gs.domes:
		var d: Dictionary = gs.domes[id]
		draw_rect(Rect2(d.pos - Vector2(5, 5), Vector2(10, 10)), Color(0.4, 0.8, 1.0))
		draw_string(font, d.pos + Vector2(-20, 20), "Dome " + id, HORIZONTAL_ALIGNMENT_LEFT, -1, 8)

	# Areas, coloured by type
	for id in gs.cities:
		var c: Dictionary = gs.cities[id]
		var t: Dictionary = gs.AREA_TYPES[c.type]
		draw_circle(c.pos, 4, t.color)
		draw_string(font, c.pos + Vector2(-20, 18), c.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 8)

	# Open kaiju alerts
	for a in gs.open_alerts():
		var power: float = gs.kaiju_power(a, shown_clock)
		var col := Color(1, 0.2, 0.1, 0.4 + 0.5 * pulse) if a.assigned == null else Color(1, 0.7, 0.1, 0.8)
		draw_arc(a.pos, 8.0 + power * 5.0, 0.0, TAU, 24, col, 2.0)

	# Salvage sites
	for site in gs.eco.sites:
		if site.state == "open":
			draw_arc(site.pos, 7.0, 0.0, TAU, 16, Color(0.4, 1.0, 0.5, 0.5 + 0.4 * pulse), 1.5)

	for kg in gs.kaiju_db.values():
		if kg.status == "escaped" and gs.cities.has(kg.area):
			draw_arc(gs.cities[kg.area].pos, 5.0, 0.0, TAU, 12, Color(0.7, 0.7, 0.75, 0.5), 1.0)

	# Jaegers
	for j in gs.living_jaegers():
		var p := _jaeger_pos(j)
		if _is_travelling(j):
			draw_dashed_line(p, j.dest_pos, Color(1, 1, 1, 0.5), 1.0, 4.0)
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(0, -6), p + Vector2(5, 4), p + Vector2(-5, 4)]), Color(0.3, 1.0, 0.5))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = event.position / _scale()
		for id in GameState.cities:
			if GameState.cities[id].pos.distance_to(p) < 10.0:
				city_clicked.emit(id)
				return
