extends Node
## Autoload "Weather": per-mission weather + time of day, their arena presentation, and the
## gameplay modifier API.
##
## Weather and time-of-day are rolled once per mission (stored as mission["weather"] and
## mission["time_of_day"], saved with the alert), so they never change mid-mission. Combat code
## should only read the getters below; they are always safe to call (outside an arena they report
## the current/last weather or clear).

signal weather_changed(id: String)
signal time_changed(id: String)
## A strike is coming at `pos` in `delay` seconds. Shown in-world and on the HUD.
signal lightning_warning(pos: Vector3, delay: float)
## A strike landed. Weather already applies light damage to anything with take_damage in `radius`.
signal lightning_strike(pos: Vector3, radius: float, damage: float)

# visibility/targeting/sensor/air_support: 1.0 = unaffected, lower = worse.
# stability: 1.0 = sure-footed, lower = easier to stagger/knock over.
# water: wave roughness 0..1. wind: base wind speed (m/s). lightning: strikes enabled.
const TYPES := {
	"clear":        {"label": "Clear", "weight": 4.0,
		"visibility": 1.0, "targeting": 1.0, "sensors": 1.0, "air_support": 1.0,
		"stability": 1.0, "water": 0.25, "wind": 2.0, "gust": 0.1, "lightning": false,
		"rain": 0, "fog": 0.005, "sky": Color(0.45, 0.6, 0.8), "horizon": Color(0.7, 0.75, 0.8),
		"sun": 0.9, "ambient": 0.6},
	"rain":         {"label": "Rain", "weight": 3.0,
		"visibility": 0.8, "targeting": 0.92, "sensors": 0.95, "air_support": 0.85,
		"stability": 0.95, "water": 0.45, "wind": 5.0, "gust": 0.25, "lightning": false,
		"rain": 1500, "fog": 0.018, "sky": Color(0.32, 0.36, 0.42), "horizon": Color(0.45, 0.48, 0.52),
		"sun": 0.35, "ambient": 0.4},
	"heavy_rain":   {"label": "Heavy Rain", "weight": 2.0,
		"visibility": 0.6, "targeting": 0.82, "sensors": 0.85, "air_support": 0.65,
		"stability": 0.88, "water": 0.6, "wind": 8.0, "gust": 0.35, "lightning": false,
		"rain": 4000, "fog": 0.03, "sky": Color(0.22, 0.25, 0.3), "horizon": Color(0.32, 0.35, 0.4),
		"sun": 0.2, "ambient": 0.3},
	"fog":          {"label": "Fog", "weight": 2.0,
		"visibility": 0.4, "targeting": 0.8, "sensors": 0.75, "air_support": 0.7,
		"stability": 1.0, "water": 0.15, "wind": 1.0, "gust": 0.05, "lightning": false,
		"rain": 0, "fog": 0.07, "sky": Color(0.55, 0.58, 0.6), "horizon": Color(0.62, 0.64, 0.66),
		"sun": 0.25, "ambient": 0.5},
	"thunderstorm": {"label": "Thunderstorm", "weight": 1.5,
		"visibility": 0.55, "targeting": 0.8, "sensors": 0.75, "air_support": 0.4,
		"stability": 0.85, "water": 0.75, "wind": 11.0, "gust": 0.45, "lightning": true,
		"rain": 4000, "fog": 0.035, "sky": Color(0.13, 0.14, 0.2), "horizon": Color(0.22, 0.22, 0.3),
		"sun": 0.12, "ambient": 0.22},
	"strong_winds": {"label": "Strong Winds", "weight": 1.5,
		"visibility": 0.9, "targeting": 0.85, "sensors": 0.95, "air_support": 0.5,
		"stability": 0.75, "water": 0.8, "wind": 18.0, "gust": 0.6, "lightning": false,
		"rain": 0, "fog": 0.008, "sky": Color(0.42, 0.5, 0.6), "horizon": Color(0.62, 0.62, 0.6),
		"sun": 0.7, "ambient": 0.5},
	"sea_storm":    {"label": "Sea Storm", "weight": 1.0, "needs_sea": true,
		"visibility": 0.45, "targeting": 0.72, "sensors": 0.7, "air_support": 0.25,
		"stability": 0.7, "water": 1.0, "wind": 16.0, "gust": 0.55, "lightning": true,
		"rain": 5000, "fog": 0.04, "sky": Color(0.1, 0.13, 0.16), "horizon": Color(0.2, 0.24, 0.26),
		"sun": 0.1, "ambient": 0.2},
}

const TIMES := {
	"day":   {"label": "Day", "weight": 4.0, "elevation": 55.0, "azimuth": 0.9,
		"sun_mult": 1.0, "ambient_mult": 1.0, "sky_energy_mult": 1.0,
		"sun_color": Color(1.0, 0.97, 0.9),
		"sky_tint": Color(1.0, 1.0, 1.0), "horizon_tint": Color(1.0, 1.0, 1.0),
		"fog_tint": Color(0.0, 0.0, 0.0)},
	"dawn":  {"label": "Dawn", "weight": 1.2, "elevation": 9.0, "azimuth": 0.2,
		"sun_mult": 0.65, "ambient_mult": 0.8, "sky_energy_mult": 0.75,
		"sun_color": Color(1.0, 0.72, 0.5),
		"sky_tint": Color(0.92, 0.86, 0.95), "horizon_tint": Color(1.0, 0.78, 0.66),
		"fog_tint": Color(0.05, 0.02, 0.0)},
	"dusk":  {"label": "Dusk", "weight": 1.2, "elevation": 7.0, "azimuth": 3.4,
		"sun_mult": 0.6, "ambient_mult": 0.75, "sky_energy_mult": 0.7,
		"sun_color": Color(1.0, 0.55, 0.35),
		"sky_tint": Color(0.86, 0.74, 0.86), "horizon_tint": Color(1.0, 0.62, 0.5),
		"fog_tint": Color(0.05, 0.01, 0.02)},
	"night": {"label": "Night", "weight": 2.0, "elevation": -25.0, "azimuth": 2.1,
		"sun_mult": 0.22, "ambient_mult": 0.35, "sky_energy_mult": 0.3,
		"sun_color": Color(0.55, 0.65, 1.0),
		"sky_tint": Color(0.16, 0.2, 0.34), "horizon_tint": Color(0.22, 0.26, 0.4),
		"fog_tint": Color(0.0, 0.01, 0.04)},
}

const LIGHTNING_WARN := 2.5
const LIGHTNING_GAP := Vector2(14.0, 28.0)
const LIGHTNING_RADIUS := 7.0
const LIGHTNING_DAMAGE := 4.0
const INTERFERENCE_TIME := 1.5

var id := "clear"
var data: Dictionary = TYPES.clear
var time_id := "day"
var time: Dictionary = TIMES.day
var wind_dir := Vector3.RIGHT
var interference := 0.0

var _arena: Node3D
var _root: Node3D
var _rain: GPUParticles3D
var _label: Label
var _flash: ColorRect
var _sun: DirectionalLight3D
var _env: Environment
var _sun_base := 0.15
var _next_strike := 0.0
var _gust_t := 0.0


static func ensure(mission: Dictionary, has_sea := true) -> void:
	if not TYPES.has(str(mission.get("weather", ""))):
		mission["weather"] = roll(has_sea)
	elif not has_sea and TYPES[mission.weather].get("needs_sea", false):
		mission["weather"] = "thunderstorm"
	if not mission.has("wind_angle"):
		mission["wind_angle"] = randf() * TAU
	if not TIMES.has(str(mission.get("time_of_day", ""))):
		mission["time_of_day"] = roll_time()

static func roll(has_sea := true) -> String:
	var total := 0.0
	for k in TYPES:
		if has_sea or not TYPES[k].get("needs_sea", false):
			total += float(TYPES[k].weight)
	var r := randf() * total
	for k in TYPES:
		if has_sea or not TYPES[k].get("needs_sea", false):
			r -= float(TYPES[k].weight)
			if r <= 0.0:
				return k
	return "clear"

static func roll_time() -> String:
	var total := 0.0
	for k in TIMES:
		total += float(TIMES[k].weight)
	var r := randf() * total
	for k in TIMES:
		r -= float(TIMES[k].weight)
		if r <= 0.0:
			return k
	return "day"

static func label_of(weather_id: String) -> String:
	return str(TYPES.get(weather_id, TYPES.clear).label)

static func time_label_of(time_of_day: String) -> String:
	return str(TIMES.get(time_of_day, TIMES.day).label)

static func forecast_text(weather_id: String, time_of_day := "day") -> String:
	var d: Dictionary = TYPES.get(weather_id, TYPES.clear)
	var bits := ["vis %d%%" % int(d.visibility * 100.0)]
	if d.air_support < 1.0:
		bits.append("air %d%%" % int(d.air_support * 100.0))
	if d.lightning:
		bits.append("lightning")
	if d.stability < 0.9:
		bits.append("unstable footing")
	var line := "%s (%s)" % [d.label, ", ".join(bits)]
	if time_of_day != "" and time_of_day != "day":
		line += " — " + time_label_of(time_of_day)
	return line

static func time_forecast_text(time_of_day: String) -> String:
	var t: Dictionary = TIMES.get(time_of_day, TIMES.day)
	var bits := []
	if t.sun_mult < 0.5:
		bits.append("low light")
	elif t.sun_mult < 0.9:
		bits.append("warm light")
	if t.elevation < 0.0:
		bits.append("no direct sun")
	if t.sun_color.r - t.sun_color.b > 0.25:
		bits.append("orange sun")
	elif t.sun_color.b - t.sun_color.r > 0.25:
		bits.append("cold blue sun")
	return "%s (%s)" % [t.label, ", ".join(bits) if not bits.is_empty() else "neutral"]


func set_weather(weather_id: String, wind_angle := 0.0) -> void:
	id = weather_id if TYPES.has(weather_id) else "clear"
	data = TYPES[id]
	wind_dir = Vector3.RIGHT.rotated(Vector3.UP, wind_angle)
	interference = 0.0
	print("Weather.set_weather: id=", id, " wind_angle=", wind_angle)   # DEBUG
	weather_changed.emit(id)

func set_time_of_day(new_time: String) -> void:
	time_id = new_time if TIMES.has(new_time) else "day"
	time = TIMES[time_id]
	print("Weather.set_time_of_day: time_id=", time_id)   # DEBUG
	time_changed.emit(time_id)

func label() -> String:
	return str(data.label)

func time_label() -> String:
	return str(time.label)

func visibility_mult() -> float:
	var t_mult := 1.0
	match time_id:
		"dawn", "dusk": t_mult = 0.85
		"night": t_mult = 0.6
	return float(data.visibility) * t_mult

func targeting_mult() -> float:
	return float(data.targeting) * (1.0 - 0.3 * interference) * (0.85 if time_id == "night" else 1.0)

func sensor_mult() -> float:
	return float(data.sensors) * (1.0 - 0.5 * interference)

func sensor_interference() -> float:
	return interference

func air_support_mult() -> float:
	var t_mult := 1.0 if time_id == "day" else (0.85 if time_id in ["dawn", "dusk"] else 0.6)
	return float(data.air_support) * t_mult

func water_roughness() -> float:
	return float(data.water)

func stability_mult(pos := Vector3.INF) -> float:
	var s := float(data.stability)
	if pos != Vector3.INF and BattleMaps.is_water(pos):
		s *= 1.0 - 0.15 * water_roughness()
	return s

func wind_vector() -> Vector3:
	var gust := 1.0 + float(data.gust) * sin(_gust_t * 0.7) * sin(_gust_t * 1.9 + 1.0)
	return wind_dir * float(data.wind) * gust

func has_lightning() -> bool:
	return bool(data.lightning)

func modifiers() -> Dictionary:
	return {"id": id, "time": time_id, "visibility": visibility_mult(), "targeting": targeting_mult(),
		"sensors": sensor_mult(), "air_support": air_support_mult(), "water": water_roughness(),
		"stability": stability_mult(), "wind": wind_vector(), "lightning": has_lightning()}


func setup_arena(arena: Node3D, env: Environment, sun: DirectionalLight3D, water: MeshInstance3D) -> void:
	print("Weather.setup_arena: id=", id, " time_id=", time_id,
		" env=", env, " sun=", sun, " water=", water,
		" env_has_sky=", env.sky != null if env else false)   # DEBUG
	_arena = arena
	_env = env
	_sun = sun
	interference = 0.0
	_rain = null
	_label = null
	_flash = null
	_root = Node3D.new()
	_root.name = "WeatherFx"
	arena.add_child(_root)
	_next_strike = randf_range(LIGHTNING_GAP.x, LIGHTNING_GAP.y) * 0.6
	arena.tree_exiting.connect(func(): _arena = null)

	var t: Dictionary = time
	var fog_color: Color = _tint(data.horizon, t.horizon_tint) + (t.fog_tint as Color)
	var sky_color: Color = _tint(data.sky, t.sky_tint)
	var horizon_color: Color = _tint(data.horizon, t.horizon_tint)
	var sun_energy := float(data.sun) * float(t.sun_mult)
	var ambient_energy := float(data.ambient) * float(t.ambient_mult)

	if env:
		env.fog_density = float(data.fog)
		env.volumetric_fog_density = float(data.fog)
		env.volumetric_fog_enabled = float(data.fog) >= 0.02
		env.fog_light_color = fog_color
		env.volumetric_fog_albedo = fog_color
		env.ambient_light_energy = ambient_energy
		var sky_mat := env.sky.sky_material as ProceduralSkyMaterial if env.sky else null
		if sky_mat:
			sky_mat.sky_top_color = sky_color
			sky_mat.sky_horizon_color = horizon_color
			sky_mat.ground_horizon_color = horizon_color
			sky_mat.sky_energy_multiplier = (0.3 + float(data.sun) * 0.7) * float(t.sky_energy_mult)
		print("Weather.setup_arena: applied to env — fog=", env.fog_density,
			" ambient=", env.ambient_light_energy, " sky_mat=", sky_mat)   # DEBUG
	if sun:
		sun.light_energy = sun_energy
		_sun_base = sun.light_energy
		sun.light_color = t.sun_color
		var elev := deg_to_rad(float(t.elevation))
		var az := float(t.azimuth)
		var to_dir := Vector3(-cos(az) * cos(elev), -sin(elev), -sin(az) * cos(elev)).normalized()
		if elev < 0.0:
			to_dir = Vector3(-cos(az) * 0.5, -0.35, -sin(az) * 0.5).normalized()
		sun.look_at_from_position(sun.global_position, sun.global_position + to_dir, Vector3.UP)
		print("Weather.setup_arena: applied to sun — energy=", sun.light_energy,
			" color=", sun.light_color, " to_dir=", to_dir)   # DEBUG
	if water:
		var m := water.material_override as ShaderMaterial
		if m:
			m = m.duplicate()
			water.material_override = m
			var r := water_roughness()
			m.set_shader_parameter("wave_height", lerpf(0.4, 2.2, r))
			m.set_shader_parameter("wave_speed", lerpf(4.0, 14.0, r))
			m.set_shader_parameter("foam", r)
			print("Weather.setup_arena: applied to water shader — r=", r)   # DEBUG

	if int(data.rain) > 0:
		_rain = _make_rain(int(data.rain))
		_root.add_child(_rain)
		print("Weather.setup_arena: rain particles created, amount=", int(data.rain))   # DEBUG
	if id == "strong_winds" or id == "sea_storm":
		_root.add_child(_make_debris())
	_build_hud(arena)
	print("Weather.setup_arena: done, WeatherFx children=", _root.get_child_count())   # DEBUG

static func _tint(c: Color, by: Color) -> Color:
	return Color(c.r * by.r, c.g * by.g, c.b * by.b, c.a)

func _process(delta: float) -> void:
	_gust_t += delta
	interference = maxf(interference - delta / INTERFERENCE_TIME, 0.0)
	if _arena == null or not is_instance_valid(_arena):
		return
	var cam := get_viewport().get_camera_3d()
	if _rain and cam and _rain.is_inside_tree():
		_rain.global_position = cam.global_position + Vector3(0, 18, 0) - wind_vector() * 0.6
	if has_lightning() and not get_tree().paused:
		_next_strike -= delta
		if _next_strike <= 0.0:
			_next_strike = randf_range(LIGHTNING_GAP.x, LIGHTNING_GAP.y)
			_begin_strike()

func _make_rain(amount: int) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Rain"
	p.amount = amount
	p.lifetime = 1.2
	p.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 60, 80))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(35, 1, 35)
	var w := wind_vector()
	pm.direction = Vector3(w.x * 0.05, -1, w.z * 0.05).normalized()
	pm.spread = 3.0
	pm.initial_velocity_min = 28.0
	pm.initial_velocity_max = 34.0
	pm.gravity = Vector3(w.x, -10, w.z)
	pm.particle_flag_align_y = true
	p.process_material = pm
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.04, 1.1, 0.04)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.75, 0.82, 0.95, 0.45)
	mesh.material = mat
	p.draw_pass_1 = mesh
	return p

func _make_debris() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "WindDebris"
	p.amount = 300
	p.lifetime = 3.0
	p.position = Vector3(0, 9, 0)
	p.visibility_aabb = AABB(Vector3(-80, -20, -80), Vector3(160, 40, 160))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(60, 5, 60)
	var w := wind_vector()
	pm.direction = w.normalized()
	pm.spread = 15.0
	pm.initial_velocity_min = w.length() * 0.8
	pm.initial_velocity_max = w.length() * 1.4
	pm.gravity = Vector3(0, -0.5, 0)
	p.process_material = pm
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.25, 0.04, 0.12)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.85, 0.88, 0.9) if id == "sea_storm" else Color(0.5, 0.45, 0.3)
	mesh.material = mat
	p.draw_pass_1 = mesh
	return p

func _build_hud(arena: Node3D) -> void:
	var layer := CanvasLayer.new()
	layer.name = "WeatherHud"
	layer.layer = 5
	_root.add_child(layer)
	_flash = ColorRect.new()
	_flash.color = Color(0.85, 0.9, 1.0, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_flash)
	_label = Label.new()
	_label.text = _hud_text()
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_color_override("font_color", Color(0.7, 0.85, 1.0, 0.85))
	_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_label.position = Vector2(-60, -14)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(_label)

func _hud_text() -> String:
	return "WX: %s  ·  %s" % [label().to_upper(), time_label().to_upper()]

func _begin_strike() -> void:
	var pos := _strike_spot()
	lightning_warning.emit(pos, LIGHTNING_WARN)
	var marker := _make_marker()
	_root.add_child(marker)
	marker.global_position = pos
	if _label:
		_label.text = "WX: %s  !! LIGHTNING WARNING !!" % label().to_upper()
	var tw := marker.create_tween()
	for i in 5:
		tw.tween_callback(_sky_flash.bind(0.08 + 0.03 * i))
		tw.tween_interval(LIGHTNING_WARN / 5.0)
	tw.tween_callback(_strike.bind(pos, marker))

func _strike_spot() -> Vector3:
	var anchor := Vector3.ZERO
	var pool := get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("kaiju")
	if not pool.is_empty() and randf() < 0.7:
		anchor = (pool.pick_random() as Node3D).global_position
	var p := anchor + Vector3(randf_range(-14, 14), 0, randf_range(-14, 14))
	p.y = BattleMaps.ground_y(p)
	return p

func _make_marker() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = LIGHTNING_RADIUS
	cyl.bottom_radius = LIGHTNING_RADIUS
	cyl.height = 0.15
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.6, 0.75, 1.0, 0.25)
	cyl.material = mat
	m.mesh = cyl
	var tw := m.create_tween().set_loops(int(LIGHTNING_WARN / 0.5))
	tw.tween_property(mat, "albedo_color:a", 0.55, 0.25)
	tw.tween_property(mat, "albedo_color:a", 0.15, 0.25)
	return m

func _sky_flash(strength: float) -> void:
	if _flash:
		_flash.color.a = strength
		_flash.create_tween().tween_property(_flash, "color:a", 0.0, 0.25)
	if _sun:
		_sun.light_energy = _sun_base + strength * 6.0
		_sun.create_tween().tween_property(_sun, "light_energy", _sun_base, 0.3)

func _strike(pos: Vector3, marker: Node3D) -> void:
	if _arena == null or not is_instance_valid(_arena):
		return
	marker.queue_free()
	if _label:
		_label.text = _hud_text()
	_sky_flash(0.7)
	var bolt := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.9
	cyl.height = 80.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.9, 0.95, 1.0)
	cyl.material = mat
	bolt.mesh = cyl
	var light := OmniLight3D.new()
	light.light_color = Color(0.8, 0.85, 1.0)
	light.light_energy = 12.0
	light.omni_range = 40.0
	light.position = Vector3(0, -30, 0)
	bolt.add_child(light)
	_root.add_child(bolt)
	bolt.global_position = pos + Vector3(0, 40, 0)
	get_tree().create_timer(0.18).timeout.connect(bolt.queue_free)
	var fx = get_node_or_null("/root/Fx")
	if fx != null and fx.has_method("splash"):
		fx.splash(pos, 1.0)

	lightning_strike.emit(pos, LIGHTNING_RADIUS, LIGHTNING_DAMAGE)
	for grp in ["player", "kaiju", "boats"]:
		for n in get_tree().get_nodes_in_group(grp):
			var n3 := n as Node3D
			if n3 == null or not n3.has_method("take_damage"):
				continue
			var d := Vector2(n3.global_position.x - pos.x, n3.global_position.z - pos.z).length()
			if d <= LIGHTNING_RADIUS:
				if grp == "kaiju":
					n3.take_damage(LIGHTNING_DAMAGE * 2.0, true, "lightning")
				else:
					n3.take_damage(LIGHTNING_DAMAGE, false, "lightning")
			if grp == "player" and d <= LIGHTNING_RADIUS * 3.0:
				interference = 1.0
				if n3.has_method("add_trauma"):
					n3.add_trauma(0.3)
