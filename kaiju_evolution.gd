class_name KaijuEvolution
extends RefCounted

const MAX_RESIST := 0.6                # same cap as KaijuGenome.MAX_RESIST: nothing is ever immune
const ADAPT_THRESHOLD := 0.25          # a damage type that did this share of its max health triggers adaptation

const MUTATIONS := {
	"insulated":      {"name": "Insulated Hide",   "desc": "Electric resistance up."},
	"cryo_tolerance": {"name": "Cold-Blooded",     "desc": "Cold resistance up."},
	"blast_plates":   {"name": "Blast Plating",    "desc": "Explosive and cannon resistance up."},
	"carapace":    {"name": "Reinforced Carapace", "desc": "Punch and blade resistance up, slightly slower."},
	"heat_scales": {"name": "Heat-Scaled Hide",    "desc": "Fire and plasma resistance up."},
	"mirror_hide": {"name": "Mirror Hide",         "desc": "Beam and cannon resistance up."},
	"aquatic":     {"name": "Aquatic Mobility",    "desc": "Escapes more easily."},
	"spined":      {"name": "Spined Back",         "desc": "Punching it hurts the Jaeger."},
	"thick_hide":  {"name": "Thickened Hide",      "desc": "More health."},
	"swift":       {"name": "Swift Musculature",   "desc": "Faster."},
	"feral":       {"name": "Feral Instinct",      "desc": "More aggressive, shorter cooldowns."},
}
# Which mutation a repeatedly-used damage type eventually produces
const ADAPT_MUTATION := {"punch": "carapace", "blade": "carapace", "fire": "heat_scales",
	"plasma": "heat_scales", "beam": "mirror_hide", "cannon": "mirror_hide",
	"electric": "insulated", "cold": "cryo_tolerance", "explosive": "blast_plates"}
const KIND_LABELS := {"punch": "punches", "blade": "blade strikes", "plasma": "plasma fire",
	"cannon": "heavy shells", "beam": "energy beams", "fire": "flame",
	"electric": "electric shocks", "cold": "freezing", "explosive": "explosives"}
const INJURIES := {
	"limp":         {"name": "Damaged leg",  "hours": 70.0},
	"cracked_hide": {"name": "Cracked hide", "hours": 90.0},
	"scorched":     {"name": "Burn scars",   "hours": 60.0},
}

static func _bump(g: Dictionary, kind: String, amount: float) -> void:
	g.resist[kind] = minf(float(g.resist.get(kind, 0.0)) + amount, MAX_RESIST)

static func apply_mutation(g: Dictionary, id: String) -> void:
	if g.mutations.has(id):
		return
	g.mutations.append(id)
	match id:
		"insulated":
			_bump(g, "electric", 0.12)
		"cryo_tolerance":
			_bump(g, "cold", 0.12)
		"blast_plates":
			_bump(g, "explosive", 0.1)
			_bump(g, "cannon", 0.05)
		"carapace":
			_bump(g, "punch", 0.1)
			_bump(g, "blade", 0.1)
			g.speed_mult = float(g.speed_mult) * 0.95
		"heat_scales":
			_bump(g, "fire", 0.1)
			_bump(g, "plasma", 0.1)
		"mirror_hide":
			_bump(g, "beam", 0.12)
			_bump(g, "cannon", 0.05)
		"aquatic":
			g.escape_chance = minf(float(g.escape_chance) + 0.15, 0.95)
		"spined":
			if not g.specials.has("spines"):
				g.specials.append("spines")
		"thick_hide":
			g.health_mult = float(g.health_mult) * 1.12
		"swift":
			g.speed_mult = minf(float(g.speed_mult) * 1.1, 1.7)
		"feral":
			g.aggression = minf(float(g.aggression) + 0.12, 1.0)
			g.cooldown_mult = float(g.cooldown_mult) * 0.92

# Called after an encounter the kaiju survived. dmg = damage per type as a share of its max health.
static func adapt(g: Dictionary, dmg: Dictionary) -> Array:
	var notes: Array = []
	var counts: Dictionary = g.get("adapt_count", {})
	for kind in dmg:
		if not g.resist.has(kind) and KaijuGenome.KINDS.has(kind):
			g.resist[kind] = 0.0
		if not g.resist.has(kind) or float(dmg[kind]) < ADAPT_THRESHOLD:
			continue
		var r: float = float(g.resist[kind])
		var gain := 0.07 * (1.0 + float(g.intelligence)) * (1.0 - r / MAX_RESIST)
		g.resist[kind] = minf(r + gain, MAX_RESIST)
		counts[kind] = int(counts.get(kind, 0)) + 1
		notes.append("it is adapting to %s (resistance %d%%)" % [
			KIND_LABELS.get(kind, kind), int(float(g.resist[kind]) * 100.0)])
		var mid: String = ADAPT_MUTATION.get(kind, "")
		if mid != "" and int(counts[kind]) >= 2 and not g.mutations.has(mid):
			apply_mutation(g, mid)
			notes.append("MUTATION: %s" % MUTATIONS[mid].name)
		if kind == "punch" and int(counts[kind]) >= 3 and not g.mutations.has("spined"):
			apply_mutation(g, "spined")
			notes.append("MUTATION: %s" % MUTATIONS["spined"].name)
	g["adapt_count"] = counts
	return notes

static func roll_injuries(g: Dictionary, health_frac: float, crit_hits: int, dmg: Dictionary) -> Array:
	var notes: Array = []
	if crit_hits > 0 and randf() < 0.6:
		_injure(g, "cracked_hide", notes)
	if health_frac < 0.4 and randf() < 0.5:
		_injure(g, "limp", notes)
	if float(dmg.get("fire", 0.0)) >= 0.2:
		_injure(g, "scorched", notes)
	return notes

static func _injure(g: Dictionary, id: String, notes: Array) -> void:
	if g.injuries.has(id):
		return
	g.injuries[id] = float(INJURIES[id].hours)
	notes.append("it has suffered: %s" % INJURIES[id].name)

# Returns a note if the escape caused a mutation
static func note_escape(g: Dictionary) -> String:
	g.escapes = int(g.escapes) + 1
	g.aggression = minf(float(g.aggression) + 0.04, 1.0)
	g.intelligence = minf(float(g.intelligence) + 0.07, 1.0)
	if int(g.escapes) >= 2 and not g.mutations.has("aquatic"):
		apply_mutation(g, "aquatic")
		return "MUTATION: %s (it learned the ocean is a safe retreat)" % MUTATIONS["aquatic"].name
	return ""

static func heal(g: Dictionary, hours: float) -> void:
	var rate := 0.012 * (2.0 if g.specials.has("regen") else 1.0)
	g.health_frac = minf(float(g.health_frac) + rate * hours, 1.0)
	for id in g.injuries.keys():
		g.injuries[id] = float(g.injuries[id]) - hours
		if float(g.injuries[id]) <= 0.0:
			g.injuries.erase(id)

# A returning kaiju may have mutated on its own
static func on_return(g: Dictionary, threat: float) -> Array:
	var notes: Array = []
	if randf() < clampf(0.12 + (threat - 1.0) * 0.3, 0.0, 0.6):
		var pool: Array = ["thick_hide", "swift", "feral"].filter(func(m): return not g.mutations.has(m))
		if not pool.is_empty():
			var id: String = pool.pick_random()
			apply_mutation(g, id)
			notes.append("MUTATION: %s" % MUTATIONS[id].name)
	return notes

static func threat_score(g: Dictionary) -> float:
	var rs := 0.0
	for k in g.resist:
		rs += float(g.resist[k])
	return float(g.health_mult) * 0.6 + float(g.damage_mult) * 0.6 + float(g.speed_mult) * 0.3 \
		+ rs * 0.8 + g.mutations.size() * 0.12 + float(g.intelligence) * 0.5 + g.attacks.size() * 0.1

static func threat_estimate(g: Dictionary, known: bool) -> String:
	if not known:
		return "unknown"
	var sc := threat_score(g)
	var label := "Low"
	if sc >= 3.2:
		label = "Extreme"
	elif sc >= 2.7:
		label = "Severe"
	elif sc >= 2.2:
		label = "High"
	elif sc >= 1.8:
		label = "Moderate"
	return label + (" (rough)" if int(g.encounters) < 2 else "")

static func resist_text(g: Dictionary) -> String:
	var bits := []
	for k in g.resist:
		if float(g.resist[k]) >= 0.08:
			bits.append("%s %d%%" % [k, int(float(g.resist[k]) * 100.0)])
	return ", ".join(bits) if not bits.is_empty() else "none noted"
