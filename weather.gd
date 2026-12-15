extends Node
## Autoload "Weather": per-mission weather, its arena presentation and the gameplay modifier API.
##
## Rolled once per mission (stored as mission["weather"], saved with the alert), so it never
## changes mid-mission. Combat code should only read the getters below; they are always safe to
## call (outside an arena they report the current/last weather, or clear).

signal weather_changed(id: String)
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

const LIGHTNING_WARN := 2.5          # seconds of telegraph before a strike
const LIGHTNING_GAP := Vector2(14.0, 28.0)
const LIGHTNING_RADIUS := 7.0
const LIGHTNING_DAMAGE := 4.0        # light: never enough to stun or disable on its own
const INTERFERENCE_TIME := 1.5

var id := "clear"
var data: Dictionary = TYPES.clear
var wind_dir := Vector3.RIGHT        # fixed per mission (stored as wind_angle)
var interference := 0.0              # 0..1 transient sensor static after a nearby strike

var _arena: Node3D
var _root: Node3D                     # holds all weather visuals; freed with the arena
var _rain: GPUParticles3D
var _label: Label
var _flash: ColorRect
var _sun: DirectionalLight3D
var _env: Environment
var _sun_base := 0.15
var _next_strike := 0.0
var _gust_t := 0.0


# ---------- Generation (independent of the map) ----------
## Rolls weather for a mission dictionary if it has none yet. Safe for old saves.
## `has_sea` only stops sea storms on landlocked maps; otherwise map choice doesn't matter.
static func ensure(mission: Dictionary, has_sea := true) -> void:
	if not TYPES.has(str(mission.get("weather", ""))):
		mission["weather"] = roll(has_sea)
	elif not has_sea and TYPES[mission.weather].get("needs_sea", false):
		mission["weather"] = "thunderstorm"            # a sea storm over farmland is a thunderstorm
	if not mission.has("wind_angle"):
		mission["wind_angle"] = randf() * TAU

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

static func label_of(weather_id: String) -> String:
	return str(TYPES.get(weather_id, TYPES.clear).label)

## One-line forecast for menus, e.g. "Heavy Rain (vis 60%, air 65%)".
static func forecast_text(weather_id: String) -> String:
	var d: Dictionary = TYPES.get(weather_id, TYPES.clear)
	var bits := ["vis %d%%" % int(d.visibility * 100.0)]
	if d.air_support < 1.0:
		bits.append("air %d%%" % int(d.air_support * 100.0))
	if d.lightning:
		bits.append("lightning")
	if d.stability < 0.9:
		bits.append("unstable footing")
	return "%s (%s)" % [d.label, ", ".join(bits)]


# ---------- Modifier API (read-only for combat code) ----------
func set_weather(weather_id: String, wind_angle := 0.0) -> void:
	id = weather_id if TYPES.has(weather_id) else "clear"
	data = TYPES[id]
	wind_dir = Vector3.RIGHT.rotated(Vector3.UP, wind_angle)
	interference = 0.0
	weather_changed.emit(id)

func label() -> String:
	return str(data.label)

## Multiplier for spotting/engagement ranges (fog, rain).
func visibility_mult() -> float:
	return float(data.visibility)

## Multiplier for accuracy/lock-on (lower = more misses / slower locks).
func targeting_mult() -> float:
	return float(data.targeting) * (1.0 - 0.3 * interference)

## Multiplier for scanner/sensor quality; dips briefly after nearby lightning.
func sensor_mult() -> float:
	return float(data.sensors) * (1.0 - 0.5 * interference)

## 0..1 transient sensor static from lightning (HUD can show static with it).
func sensor_interference() -> float:
	return interference

## Multiplier for aircraft and support effectiveness (helicopters, strikes, drops).
func air_support_mult() -> float:
	return float(data.air_support)

## Wave roughness 0..1 (only meaningful where there is water).
func water_roughness() -> float:
	return float(data.water)

## Footing multiplier. Pass a position to include rough water at that spot.
func stability_mult(pos := Vector3.INF) -> float:
	var s := float(data.stability)
	if pos != Vector3.INF and BattleMaps.is_water(pos):
		s *= 1.0 - 0.15 * water_roughness()
	return s

## Current wind as a world-space vector (m/s), including gusts. Horizontal only.
func wind_vector() -> Vector3:
	var gust := 1.0 + float(data.gust) * sin(_gust_t * 0.7) * sin(_gust_t * 1.9 + 1.0)
	return wind_dir * float(data.wind) * gust

func has_lightning() -> bool:
	return bool(data.lightning)

## Everything at once, for debugging or a single lookup.
func modifiers() -> Dictionary:
	return {"id": id, "visibility": visibility_mult(), "targeting": targeting_mult(),
		"sensors": sensor_mult(), "air_support": air_support_mult(), "water": water_roughness(),
		"stability": stability_mult(), "wind": wind_vector(), "lightning": has_lightning()}


# ---------- Arena presentation ----------
## Called by the arena's map loader after the map is built.
func setup_arena(arena: Node3D, env: Environment, sun: DirectionalLight3D, water: MeshInstance3D) -> void:
	_arena = arena
	_env = env
	_sun = sun
	interference = 0.0
	_rain = null
	_label = null
	_flash = null
	_root = Node3D.new()
	_root.name = "WeatherFx"
	arena.add_child.call_deferred(_root)
	_next_strike = randf_range(LIGHTNING_GAP.x, LIGHTNING_GAP.y) * 0.6
	arena.tree_exiting.connect(func(): _arena = null)

	if env:
		env.fog_density = float(data.fog)
		env.volumetric_fog_density = float(data.fog)
		env.volumetric_fog_enabled = float(data.fog) >= 0.02          # light haze only reads as murk
		env.fog_light_color = data.horizon
		env.volumetric_fog_albedo = data.horizon
		env.ambient_light_energy = float(data.ambient)
		var sky_mat := env.sky.sky_material as ProceduralSkyMaterial if env.sky else null
		if sky_mat:
			sky_mat.sky_top_color = data.sky
			sky_mat.sky_horizon_color = data.horizon
			sky_mat.ground_horizon_color = data.horizon
			sky_mat.sky_energy_multiplier = 0.3 + float(data.sun) * 0.7
	if sun:
		sun.light_energy = float(data.sun)
		_sun_base = sun.light_energy
	if water:
		var m := water.material_override as ShaderMaterial
		if m:
			m = m.duplicate()
			water.material_override = m
			var r := water_roughness()
			m.set_shader_parameter("wave_height", lerpf(0.4, 2.2, r))
			m.set_shader_parameter("wave_speed", lerpf(4.0, 14.0, r))
			m.set_shader_parameter("foam", r)

	if int(data.rain) > 0:
		_rain = _make_rain(int(data.rain))
		_root.add_child(_rain)
	if id == "strong_winds" or id == "sea_storm":
		_root.add_child(_make_debris())
	_build_hud(arena)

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
	_label.text = "WX: " + label().to_upper()
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_color_override("font_color", Color(0.7, 0.85, 1.0, 0.85))
	_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_label.position = Vector2(-30, -14)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(_label)


# ---------- Lightning: telegraph, then a light strike ----------
func _begin_strike() -> void:
	var pos := _strike_spot()
	lightning_warning.emit(pos, LIGHTNING_WARN)
	var marker := _make_marker()
	_root.add_child(marker)
	marker.global_position = pos
	if _label:
		_label.text = "WX: %s  !! LIGHTNING WARNING !!" % label().to_upper()
	# build-up: faint sky flickers and a pulsing ring on the ground
	var tw := marker.create_tween()
	for i in 5:
		tw.tween_callback(_sky_flash.bind(0.08 + 0.03 * i))
		tw.tween_interval(LIGHTNING_WARN / 5.0)
	tw.tween_callback(_strike.bind(pos, marker))

func _strike_spot() -> Vector3:
	# Usually somewhere near the fight, never dead-on a target: the ring gives time to step away.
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
		_label.text = "WX: " + label().to_upper()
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
	var fx = get_node_or_null("/root/Fx")      # by path: this script is preloaded by global classes
	if fx != null:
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
				interference = 1.0                     # sensors fuzz briefly; controls are never touched
				if n3.has_method("add_trauma"):
					n3.add_trauma(0.3)
