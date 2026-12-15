class_name Jaeger
extends RefCounted

const DRIFT_FULL := 70.0
const DRIFT_LOW_SHARED := 0.75
const PART_REPAIR_WEIGHT := 0.25
const PART_IDS := ["head", "torso", "arm_l", "arm_r", "leg_l", "leg_r"]
const PART_NAMES := {
	"head": "Head", "torso": "Torso/Reactor",
	"arm_l": "Left Arm", "arm_r": "Right Arm",
	"leg_l": "Left Leg", "leg_r": "Right Leg",
}
const NAME_A := [
	"Guardian", "Crimson", "Titan", "Iron", "Hollow", "Storm", "Ashen",
	"Sentinel", "Gale", "Obsidian", "Valiant", "Wraith", "Cherno", "Horizon",
	"Romeo", "November",
	"Pacific", "Atlas", "Sovereign", "Silver", "Golden", "Rogue",
	"Phantom", "Thunder", "Midnight", "Azure", "Arctic", "Infernal",
	"Radiant", "Eternal", "Grim", "Resolute", "Tempest", "Savage",
	"Liberty", "Freedom", "Majestic", "Monarch", "Imperial", "Steel",
	"Onyx", "Emerald", "Violet", "Scarlet", "Cobalt", "Granite",
	"Valiant", "Frontier", "Vigilant", "Armoured", "Striker", "Reaper",
	"Warborn", "Indomitable", "Dread", "Rising", "Celestial", "Titanium",
	"Polar", "Southern", "Northern", "Western", "Eastern", "Atlantic",
	"Neptune", "Olympian", "Ares", "Jupiter", "Valkyrie", "Samurai",
	"Ronin", "Berserker", "Phalanx", "Rampart", "Nomad", "Renegade",
	"Wild", "Heavy", "Black", "White", "Red", "Blue"
]
const NAME_B := [
	"Vanguard", "Ward", "Echo", "Tide", "Aegis", "Fang", "Bastion",
	"Dawn", "Halberd", "Reckoner", "Lantern", "Hammer", "Man", "Oracle",
	"Alpha", "Brave", "Blue", "Ajax",
	"Breaker", "Destroyer", "Defender", "Protector", "Avenger",
	"Paladin", "Gladius", "Legion", "Centurion", "Marshal", "Knight",
	"Colossus", "Leviathan", "Ranger", "Hunter", "Stalker", "Revenant",
	"Spectre", "Ghost", "Requiem", "Fortress", "Citadel", "Bulwark",
	"Watchman", "Overlord", "Warrior", "Champion", "Conqueror",
	"Crusader", "Pilgrim", "Saviour", "Executioner", "Judgement",
	"Dominion", "Victory", "Triumph", "Glory", "Valor", "Resolve",
	"Miracle", "Prophet", "Spearhead", "Longbow", "Claymore", "Lancer",
	"Sabre", "Trident", "Marauder", "Outrider", "Vindicator",
	"Sentencer", "Nemesis", "Thunderbolt", "Aftershock", "Wildfire",
	"Firestorm", "Undertow", "Crossfire", "Redoubt", "Warlock",
	"Rook", "Falcon", "Eagle", "Condor", "Dragon", "Phoenix",
	"Pegasus", "Hydra", "Wolf", "Lion", "Bear", "Shark"
]

const ROMAN := ["I", "II", "III", "IV", "V"]

enum Status { READY, DEPLOYING, FIGHTING, RETURNING, REPAIRING, DESTROYED,
	AWAITING_FUNDS, TRANSFERRING, ON_SITE }

var name := ""
var home := ""
var strength := 100.0
var height := 60.0
var speed_stat := 1.0
var illegal := false
var hull := 100.0
var status := Status.READY
var pos := Vector2.ZERO
var from_pos := Vector2.ZERO
var dest_pos := Vector2.ZERO
var depart_time := 0.0
var busy_until := 0.0
var target = null
var transfer_to := ""
var kills := 0
var rush := false
var repair_from := 0.0
var repair_start := 0.0
var repair_paid := 0.0
var pilots: Array[Pilot] = []
var _drift_free := 60.0

# Drift belongs to the pilot pair, not the frame: swapping a pilot changes it
var drift: float:
	get:
		if pilots.size() >= 2:
			return float(pilots[0].relation(pilots[1]).drift)
		return _drift_free
	set(v):
		v = clampf(v, 0.0, 100.0)
		if pilots.size() >= 2:
			pilots[0].relation(pilots[1]).drift = v
			pilots[1].relation(pilots[0]).drift = v
		else:
			_drift_free = v

# Call whenever the crew changes so each pilot knows who their partner is
func link_pilots() -> void:
	for p in pilots:
		p.partner_uid = ""
	if pilots.size() >= 2:
		Pilot.meet(pilots[0], pilots[1])
		pilots[0].partner_uid = pilots[1].uid
		pilots[1].partner_uid = pilots[0].uid

func pair_relation() -> Dictionary:
	return pilots[0].relation(pilots[1]) if pilots.size() >= 2 else {}

func veteran_trait() -> String:
	var r := pair_relation()
	return str(r.get("veteran", "")) if not r.is_empty() else ""

var weapon_l := "fist"
var weapon_r := "fist"
var special := ""
var mods := {}

var parts := {"head": 100.0, "torso": 100.0, "arm_l": 100.0, "arm_r": 100.0,
	"leg_l": 100.0, "leg_r": 100.0}
var repair_from_parts := {}
var burnout := 0.0

func _init(n: String, h: String, s: float, p: Vector2) -> void:
	name = n
	home = h
	strength = s
	pos = p

static func make_random(h: String, p: Vector2, quality := 1.0) -> Jaeger:
	var n := "%s %s" % [NAME_A.pick_random(), NAME_B.pick_random()]
	var j := Jaeger.new(n, h, randf_range(75.0, 120.0) * quality, p)
	j.height = randf_range(45.0, 85.0)
	j.speed_stat = clampf(randf_range(0.8, 1.2) * lerpf(1.0, quality, 0.5), 0.7, 1.4)
	return j

func rating() -> float:
	return strength / 100.0 * 40.0 + speed_stat * 30.0 + (height - 30.0) / 60.0 * 30.0

func mark() -> int:
	var r := rating()
	if r < 55.0: return 1
	if r < 70.0: return 2
	if r < 85.0: return 3
	if r < 100.0: return 4
	return 5

func mark_text() -> String:
	return "Mk " + ROMAN[mark() - 1]

func armor_mult() -> float:
	return lerpf(1.08, 0.92, clampf((height - 45.0) / 40.0, 0.0, 1.0))

## Relative mass for combat physics: 1.0 is a 60 m, strength-100 frame.
func weight() -> float:
	return pow(height / 60.0, 1.2) * lerpf(0.9, 1.1, clampf(strength / 150.0, 0.0, 1.0))

func head_y() -> float:
	return 8.0 * height / 60.0

func stats_text() -> String:
	return "%s  Power %d  Speed %.2f  Height %dm" % [mark_text(), int(strength), speed_stat, int(height)]

func get_slot(slot: String) -> String:
	match slot:
		"weapon_l": return weapon_l
		"weapon_r": return weapon_r
		"special": return special
	return str(mods.get(slot, ""))

func set_slot(slot: String, id: String) -> void:
	match slot:
		"weapon_l": weapon_l = id
		"weapon_r": weapon_r = id
		"special": special = id
		_:
			if id == "":
				mods.erase(slot)
			else:
				mods[slot] = id

func effective_strength() -> float:
	return strength * lerpf(0.4, 1.0, hull / 100.0) * lerpf(0.7, 1.0, parts_avg() / 100.0)

func status_name() -> String:
	return Status.keys()[status].capitalize()

func parts_avg() -> float:
	var total := 0.0
	for k in PART_IDS:
		total += float(parts[k])
	return total / float(PART_IDS.size())

func part_missing() -> float:
	var total := 0.0
	for k in PART_IDS:
		total += 100.0 - float(parts[k])
	return total

func repair_points() -> float:
	return (100.0 - hull) + part_missing() * PART_REPAIR_WEIGHT

func reset_parts() -> void:
	for k in PART_IDS:
		parts[k] = 100.0

func parts_short() -> String:
	return "HD%d RX%d LA%d RA%d LL%d RL%d" % [int(parts.head), int(parts.torso),
		int(parts.arm_l), int(parts.arm_r), int(parts.leg_l), int(parts.leg_r)]

func trait_ids(list: Array = []) -> Array:
	var src: Array = list if not list.is_empty() else pilots
	var ids := []
	for p in src:
		for t in p.traits:
			if not ids.has(t):
				ids.append(t)
	return ids

func trait_strength(id: String, list: Array = []) -> float:
	var src: Array = list if not list.is_empty() else pilots
	var n := 0
	for p in src:
		if p.traits.has(id):
			n += 1
	if n == 0:
		return 0.0
	if n == 1:
		return 0.5
	return 1.0 if drift >= DRIFT_FULL else DRIFT_LOW_SHARED

func bonus(key: String, list: Array = []) -> float:
	var src: Array = list if not list.is_empty() else pilots
	var total := 0.0
	for id in trait_ids(list):
		var fx: Dictionary = Pilot.TRAITS[id].fx
		if fx.has(key):
			total += float(fx[key]) * trait_strength(id, list)
	# Prestige traits work at full strength for whoever carries them
	for p in src:
		if p.prestige != "":
			total += float(Pilot.PRESTIGE_TRAITS[p.prestige].fx.get(key, 0.0))
	# The veteran trait only works while both halves of the pair are aboard
	var v := veteran_trait()
	if v != "" and src.size() >= 2:
		total += float(Pilot.VETERAN_TRAITS[v].fx.get(key, 0.0))
	return total
