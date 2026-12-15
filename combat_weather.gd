class_name CombatWeather
extends RefCounted

## How the Weather autoload's modifiers translate into combat numbers. Tuned to be noticeable
## but fair: weather makes things harder, it never takes control away from the player.

const CRIT_SPOT_RANGE := 90.0       # weak points trackable this far in clear weather
const STATIC_HIDES_CRITS := 0.6     # sensor static above this hides weak points
const AIM_ERROR_DEG := 14.0         # extra ranged spread at targeting_mult 0
const PROJECTILE_DRIFT := 0.6       # fraction of wind speed applied as sideways accel to shots
const GUST_MIN_WIND := 8.0
const LIGHTNING_BALANCE := 30.0     # stability lost at the strike point, falls off over 3x radius

## Extra ranged spread in degrees (fog, rain, lightning static)
static func aim_error_deg() -> float:
	return (1.0 - Weather.targeting_mult()) * AIM_ERROR_DEG

## How far away weak points can be tracked
static func crit_spot_range() -> float:
	return CRIT_SPOT_RANGE * Weather.visibility_mult() * Weather.sensor_mult()

static func sensors_jammed() -> bool:
	return Weather.sensor_interference() > STATIC_HIDES_CRITS

## Sideways push for a projectile this frame
static func drift(delta: float, factor := 1.0) -> Vector3:
	return Weather.wind_vector() * PROJECTILE_DRIFT * factor * delta

## Footing multiplier where the Jaeger stands (1 = clear, calm)
static func footing(pos: Vector3) -> float:
	return Weather.stability_mult(pos)

## Stability lost per second just standing in rough water and wind
static func ambient_balance_loss(pos: Vector3) -> float:
	var rough := Weather.water_roughness() if BattleMaps.is_water(pos) else 0.0
	var wind := Weather.wind_vector().length()
	return rough * 3.0 + maxf(wind - GUST_MIN_WIND, 0.0) * 0.25
