class_name CombatWeather
extends RefCounted

## How the Weather autoload's modifiers translate into combat numbers. Tuned to be noticeable
## but fair: weather makes things harder, it never takes control away from the player.
## Global class scripts must not name the Weather autoload directly (the editor can't resolve it
## while parsing class_name scripts), so every combat script reaches it through _w() here.

const CRIT_SPOT_RANGE := 90.0       # weak points trackable this far in clear weather
const STATIC_HIDES_CRITS := 0.6     # sensor static above this hides weak points
const AIM_ERROR_DEG := 14.0         # extra ranged spread at targeting_mult 0
const PROJECTILE_DRIFT := 0.6       # fraction of wind speed applied as sideways accel to shots
const GUST_MIN_WIND := 8.0
const LIGHTNING_BALANCE := 30.0     # stability lost at the strike point, falls off over 3x radius

## The live Weather autoload, or null outside a running game
static func _w() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Weather") if tree != null else null

static func _query(method: String, fallback: Variant, arg: Variant = null) -> Variant:
	var w := _w()
	if w == null:
		return fallback
	return w.call(method) if arg == null else w.call(method, arg)

static func visibility() -> float:
	return float(_query("visibility_mult", 1.0))

static func targeting() -> float:
	return float(_query("targeting_mult", 1.0))

static func sensors() -> float:
	return float(_query("sensor_mult", 1.0))

static func interference() -> float:
	return float(_query("sensor_interference", 0.0))

static func air_support() -> float:
	return float(_query("air_support_mult", 1.0))

static func wind() -> Vector3:
	return _query("wind_vector", Vector3.ZERO) as Vector3

static func water_roughness() -> float:
	return float(_query("water_roughness", 0.0))

## Connect to the lightning_strike(pos, radius, damage) signal, if weather is running
static func on_lightning(callable: Callable) -> void:
	var w := _w()
	if w != null and w.has_signal("lightning_strike"):
		w.connect("lightning_strike", callable)

# ---------- Derived combat numbers ----------
## Extra ranged spread in degrees (fog, rain, lightning static)
static func aim_error_deg() -> float:
	return (1.0 - targeting()) * AIM_ERROR_DEG

## How far away weak points can be tracked
static func crit_spot_range() -> float:
	return CRIT_SPOT_RANGE * visibility() * sensors()

static func sensors_jammed() -> bool:
	return interference() > STATIC_HIDES_CRITS

## Sideways push for a projectile this frame
static func drift(delta: float, factor := 1.0) -> Vector3:
	return wind() * PROJECTILE_DRIFT * factor * delta

## Footing multiplier where the Jaeger stands (1 = clear, calm)
static func footing(pos: Vector3) -> float:
	return float(_query("stability_mult", 1.0, pos))

## Stability lost per second just standing in rough water and wind
static func ambient_balance_loss(pos: Vector3) -> float:
	var rough := water_roughness() if BattleMaps.is_water(pos) else 0.0
	return rough * 3.0 + maxf(wind().length() - GUST_MIN_WIND, 0.0) * 0.25
