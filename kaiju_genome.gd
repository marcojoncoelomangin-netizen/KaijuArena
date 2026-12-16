class_name KaijuGenome
extends RefCounted

const MAX_RESIST := 0.6          # no kaiju is ever immune
const KINDS := ["punch", "blade", "plasma", "cannon", "beam", "fire", "electric", "cold", "explosive"]

# Dictionary keys here avoid names like "size" because Dictionary already has that method.
const SPECIES := {
	"brute": {"label": "Brute", "body": Vector2(1.1, 1.35), "health": Vector2(1.2, 1.6),
		"damage": Vector2(1.0, 1.3), "speed": Vector2(0.65, 0.9), "cooldown": Vector2(1.0, 1.3),
		"armor": Vector2(0.1, 0.3), "attacks": ["slam", "sweep"], "optional": ["charge"],
		"specials": ["spines", "enrage"],
		"weights": {"aggressive": 3.0, "territorial": 3.0, "defensive": 2.0, "cautious": 0.5, "erratic": 1.0}},
	"stalker": {"label": "Stalker", "body": Vector2(0.75, 0.95), "health": Vector2(0.7, 0.9),
		"damage": Vector2(0.9, 1.2), "speed": Vector2(1.15, 1.45), "cooldown": Vector2(0.75, 1.0),
		"armor": Vector2(0.0, 0.08), "attacks": ["sweep", "charge"], "optional": ["slam"],
		"tune": {"sweep_range": 0.8, "sweep_windup_time": 0.85},     # Scythe horn sweep: shorter, quicker
		"specials": ["regen", "enrage"],
		"weights": {"aggressive": 2.0, "cautious": 3.0, "erratic": 3.0, "territorial": 1.0, "defensive": 0.5}},
	"spitter": {"label": "Spitter", "body": Vector2(0.9, 1.1), "health": Vector2(0.8, 1.0),
		"damage": Vector2(0.8, 1.1), "speed": Vector2(0.9, 1.1), "cooldown": Vector2(0.9, 1.2),
		"armor": Vector2(0.05, 0.15), "attacks": ["spit", "charge"], "optional": ["slam"],
		# Ghoul lunge-bite: a short, fast, low-damage charge
		"tune": {"charge_min": 0.55, "charge_max": 0.55, "charge_windup": 0.65, "charge_recover": 0.65,
			"charge_damage": 0.75, "charge_speed": 1.2, "charge_hit_range": 1.5},
		"specials": ["regen"],
		"weights": {"cautious": 3.0, "defensive": 2.0, "territorial": 2.0, "erratic": 1.5, "aggressive": 0.7}},
	"leviathan": {"label": "Leviathan", "body": Vector2(1.2, 1.6), "health": Vector2(1.0, 1.4),
		"damage": Vector2(0.9, 1.2), "speed": Vector2(0.8, 1.0), "cooldown": Vector2(1.0, 1.2),
		"armor": Vector2(0.08, 0.2), "attacks": ["slam", "charge"], "optional": ["sweep"],
		"tune": {"charge_windup": 1.15, "charge_damage": 1.15, "charge_hit_range": 1.1},   # Reaver crest ram
		"specials": ["regen", "spines"],
		"weights": {"territorial": 3.0, "defensive": 2.0, "aggressive": 1.5, "cautious": 1.0, "erratic": 1.0}},
	"wraith": {"label": "Wraith", "unlock": 1.3, "body": Vector2(0.7, 0.9), "health": Vector2(0.8, 1.05),
		"damage": Vector2(1.0, 1.3), "speed": Vector2(1.3, 1.6), "cooldown": Vector2(0.65, 0.9),
		"armor": Vector2(0.0, 0.1), "attacks": ["charge", "sweep"], "optional": ["slam"],
		"tune": {"sweep_range": 0.8, "sweep_windup_time": 0.85},
		"specials": ["regen", "enrage"],
		"weights": {"cautious": 3.0, "erratic": 3.0, "aggressive": 1.5, "territorial": 0.5, "defensive": 0.5}},
	"colossus": {"label": "Colossus", "unlock": 1.8, "body": Vector2(1.5, 1.9), "health": Vector2(1.6, 2.2),
		"damage": Vector2(1.2, 1.6), "speed": Vector2(0.55, 0.75), "cooldown": Vector2(1.1, 1.4),
		"armor": Vector2(0.2, 0.35), "attacks": ["slam", "sweep"], "optional": ["charge", "spit"],
		"specials": ["spines", "enrage", "regen"],
		"weights": {"territorial": 3.0, "aggressive": 2.0, "defensive": 2.0, "erratic": 1.0, "cautious": 0.3}},
}

# aggr/retreat/escape/flee are (min, max) ranges.  boat = interest in civilian boats,
# bait = chance to take the gunboat's bait, pref = attack preference weights.
const PERSONALITIES := {
	"aggressive": {"label": "Aggressive", "aggr": Vector2(0.7, 1.0), "retreat": Vector2(0.05, 0.2),
		"escape": Vector2(0.05, 0.2), "flee": Vector2(0.05, 0.12), "boat": 0.15, "bait": 0.35, "bait_time": 3.0,
		"pref": {"slam": 1.4, "sweep": 1.0, "charge": 1.4, "spit": 0.5}},
	"territorial": {"label": "Territorial", "aggr": Vector2(0.4, 0.8), "retreat": Vector2(0.2, 0.4),
		"escape": Vector2(0.1, 0.3), "flee": Vector2(0.1, 0.2), "boat": 0.35, "bait": 0.85, "bait_time": 6.0,
		"pref": {"slam": 1.2, "sweep": 1.4, "charge": 0.8, "spit": 1.0}},
	"cautious": {"label": "Cautious", "aggr": Vector2(0.2, 0.5), "retreat": Vector2(0.5, 0.8),
		"escape": Vector2(0.5, 0.85), "flee": Vector2(0.35, 0.55), "boat": 0.5, "bait": 0.8, "bait_time": 6.0,
		"pref": {"slam": 0.7, "sweep": 1.0, "charge": 0.8, "spit": 1.6}},
	"defensive": {"label": "Defensive", "aggr": Vector2(0.3, 0.6), "retreat": Vector2(0.2, 0.45),
		"escape": Vector2(0.2, 0.45), "flee": Vector2(0.2, 0.35), "boat": 0.2, "bait": 0.4, "bait_time": 4.0,
		"pref": {"slam": 0.8, "sweep": 1.4, "charge": 0.4, "spit": 1.0}},
	"erratic": {"label": "Erratic", "aggr": Vector2(0.3, 0.9), "retreat": Vector2(0.2, 0.7),
		"escape": Vector2(0.15, 0.7), "flee": Vector2(0.15, 0.5), "boat": 0.5, "bait": 0.5, "bait_time": 4.0,
		"pref": {"slam": 1.0, "sweep": 1.0, "charge": 1.0, "spit": 1.0}},
}

const NAME_A := ["Kar", "Maw", "Thorn", "Vor", "Skar", "Dread", "Ash", "Hollow", "Grav", "Nyx", "Zar", "Ulk"]
const NAME_B := ["aghul", "tide", "back", "lith", "nox", "fin", "maw", "spine", "gore", "wyrm"]

static func _r(v: Vector2) -> float:
	return randf_range(v.x, v.y)

static func _weighted(w: Dictionary) -> String:
	var total := 0.0
	for k in w:
		total += float(w[k])
	var r := randf() * total
	for k in w:
		r -= float(w[k])
		if r <= 0.0:
			return str(k)
	return str(w.keys()[0])

static func make_name() -> String:
	return NAME_A.pick_random() + NAME_B.pick_random()

static func generate(power := 1.0, id := 0, species := "", personality := "", threat := 1.0) -> Dictionary:
	if species == "":
		var w := {}
		for sid in SPECIES:
			if threat >= float(SPECIES[sid].get("unlock", 1.0)):
				w[sid] = 0.7 if SPECIES[sid].has("unlock") else (0.8 if sid == "leviathan" else 1.0)
		species = _weighted(w)
	var sp: Dictionary = SPECIES[species]
	if personality == "":
		personality = _weighted(sp.weights)
	var pe: Dictionary = PERSONALITIES[personality]

	var body := _r(sp.body)
	var armor := _r(sp.armor)
	var resist := {}
	for k in KINDS:
		resist[k] = 0.0
	resist["punch"] = armor
	resist["blade"] = armor * 0.8
	resist["cannon"] = armor * 0.5
	resist["explosive"] = armor * 0.4

	var attacks: Array = sp.attacks.duplicate()
	for o in sp.optional:
		if randf() < clampf(0.35 + (power - 0.8) * 0.4, 0.2, 0.9):
			attacks.append(o)

	var pool: Array = sp.specials.duplicate()
	pool.shuffle()
	var n := 1 if randf() < 0.65 else 0
	if power > 1.2 and randf() < 0.5:
		n += 1
	var specials: Array = []
	for i in mini(n, pool.size()):
		specials.append(pool[i])

	return {
		"id": id, "designation": "KJ-%03d" % id, "name": make_name(),
		"species": species, "personality": personality,
		"body_size": body,                                   # bigger = slower
		"health_mult": _r(sp.health), "damage_mult": _r(sp.damage),
		"speed_mult": clampf(_r(sp.speed) / pow(body, 0.3), 0.55, 1.6),
		"cooldown_mult": _r(sp.cooldown),
				"aggression": clampf(_r(pe.aggr) + (threat - 1.0) * 0.05, 0.0, 1.0),
		"retreat_chance": _r(pe.retreat), "escape_chance": _r(pe.escape), "flee_threshold": _r(pe.flee),
		"attacks": attacks, "specials": specials, "resist": resist,
		"tune": sp.get("tune", {}),       # per-species attack stat multipliers, applied by the kaiju
		# Filled in by the campaign in step 13B
		"mutations": [], "observed": [], "history": [], "injuries": {},
				"health_frac": 1.0, "intelligence": clampf((threat - 1.0) * 0.15, 0.0, 0.6),
		"encounters": 0, "escapes": 0, "kills": 0,
	}

static func summary(g: Dictionary) -> String:
	var pe: Dictionary = PERSONALITIES[g.personality]
	var sp: Dictionary = SPECIES[g.species]
	return "%s \"%s\"  %s, %s\n  Attacks: %s   Abilities: %s" % [
		g.designation, g.name, sp.label, pe.label,
		", ".join(g.attacks), ", ".join(g.specials) if not g.specials.is_empty() else "none"]
