class_name Pilot
extends RefCounted

const MAX_TRAITS := 3
const MAX_LEVEL := 4

const FIRST_NAMES := [
	"Rin", "Marcus", "Aroha", "Kenji", "Elena", "Tane", "Mei", "Viktor",
	"Sione", "Hana", "Jorge", "Priya", "Tomas", "Nia", "Ravi", "Ayla",
	"Isabel", "Dmitri", "Luca", "Amara", "Santiago", "Yuki", "Mikhail", "Leilani",
	"Gabriel", "Sofia", "Andrei", "Anika", "Mateo", "Zara", "Ethan", "Freya",
	"Jun", "Kaito", "Maya", "Noah", "Ingrid", "Rafael", "Chloe", "Samira",
	"Arjun", "Emilia", "Hiro", "Mila", "Daniel", "Talia", "Nikolai", "Sasha",
	"Lucia", "Malik", "Eva", "Tariq", "Oliver", "Akira", "Sienna", "Felix",
	"Naomi", "Alejandro", "Lena", "Caleb", "Marek", "Keiko", "Darius", "Mara",
	"Thiago", "Yasmin", "Connor", "Amir", "Anya", "Pavel", "Mika", "Estelle",
	"Jin", "Rowan", "Camila", "Oskar", "Laila", "Theo", "Esme", "Hassan",
	"Valentina", "Reuben", "Min", "Kieran", "Zoya", "Emilio", "Nadia", "Soren",
	"Maeve", "Isaac", "Yara", "Anton", "Tessa", "Riku", "Amina", "Dante", "Gizelle"
]
const LAST_NAMES := [
	"Tanaka", "Okafor", "Ngata", "Volkov", "Reyes", "Chen", "Hart", "Silva",
	"Walker", "Park", "Moana", "Lindqvist", "Adeyemi", "Cruz", "Hale", "Mori",
	"Yamamoto", "Petrov", "Williams", "Kowalski", "Fernandez", "Nakamura", "Bennett", "Dubois",
	"Kim", "Andersen", "Moretti", "Santos", "Ivanov", "Campbell", "Rahman", "Fischer",
	"Thompson", "Kaur", "Sato", "Johansson", "Costa", "Murphy", "Khan", "Laurent",
	"Mitchell", "Rossi", "O'Connor", "Haddad", "Berg", "Mendoza", "Patel", "Schneider",
	"Wilson", "Yilmaz", "Chow", "Petrescu", "Dawson", "Ibrahim", "Suzuki", "Novak",
	"Clarke", "Alvarez", "Kobayashi", "Eriksson", "Mbeki", "Bouchard", "Singh", "Romero",
	"MacLeod", "Costa", "Hernandez", "Watanabe", "Svensson", "Abdullah", "Keller", "Serrano",
	"Fujimoto", "Olsen", "Pereira", "Bauer", "Hughes", "Chandra", "Kuznetsov", "Dela Cruz",
	"Wallace", "Sokolov", "Foster", "Ishikawa", "Mensah", "Bernard", "Ali", "Kavanagh",
	"Rasmussen", "Torres", "Yoon", "McKenzie", "Petrova", "Larsen", "Ndlovu", "Desai", "Li"
]
# Stat ranges (min, max) rolled at creation. Personality shapes the character; the numbers vary.
const PERSONALITIES := {
	"loyal":      {"name": "Loyal",      "desc": "Won't leave a partner behind.",
		"courage": Vector2(40, 65), "loyalty": Vector2(70, 95), "ambition": Vector2(20, 50)},
	"fearful":    {"name": "Fearful",    "desc": "Panics under fire. Quick to eject.",
		"courage": Vector2(15, 40), "loyalty": Vector2(35, 65), "ambition": Vector2(20, 50)},
	"heroic":     {"name": "Heroic",     "desc": "Stays for the kill, whatever the odds.",
		"courage": Vector2(70, 95), "loyalty": Vector2(45, 75), "ambition": Vector2(60, 90)},
	"ambitious":  {"name": "Ambitious",  "desc": "Wants the glory of the kill.",
		"courage": Vector2(45, 75), "loyalty": Vector2(25, 55), "ambition": Vector2(75, 100)},
	"pragmatic":  {"name": "Pragmatic",  "desc": "Cool-headed. Leaves when the math says so.",
		"courage": Vector2(50, 75), "loyalty": Vector2(40, 65), "ambition": Vector2(30, 60)},
}

# How naturally two personalities fit together (order doesn't matter). Unlisted pairs: 0.55.
const PERSONALITY_FIT := {
	"loyal|loyal": 0.75, "loyal|fearful": 0.65, "loyal|heroic": 0.7, "loyal|ambitious": 0.4,
	"loyal|pragmatic": 0.6, "fearful|fearful": 0.35, "fearful|heroic": 0.6, "fearful|ambitious": 0.3,
	"fearful|pragmatic": 0.55, "heroic|heroic": 0.6, "heroic|ambitious": 0.45,
	"heroic|pragmatic": 0.45, "ambitious|ambitious": 0.3, "ambitious|pragmatic": 0.55,
	"pragmatic|pragmatic": 0.7,
}

const WEAPON_NAMES := {"fist": "Fists", "plasma": "Plasma", "sword": "Blade",
	"laser": "Reactor Beam", "dragon": "Flamers", "warmachine": "Heavy Cannon",
	"chainfist": "Chain Fists", "arcwhip": "Arc Whip", "rocketfist": "Rocket Fists",
	"harpoon": "Harpoon", "shield": "Shield", "piledriver": "Pile Driver", "drill": "Bore Drill",
	"winch": "Winch", "cryo": "Cryo Mist",
	"pulse": "Shock Pulse", "barrier": "Barrier", "rocketpod": "Rocket Pod", "silo": "Missile Silo"}

const BACKSTORIES := [
	"Former navy helicopter pilot.", "Grew up in a coastal evacuation camp.",
	"Ex-firefighter who wanted to fight back.", "Academy graduate, top of the simulator boards.",
	"Lost family in an early kaiju attack.", "Former deep-sea welder on the Wall project.",
	"Transferred from a decommissioned Jaeger program.", "Ran rescue boats during the first breach.",
	"Combat engineer turned pilot.", "Child of two Jaeger technicians.",
	"Former professional kickboxer.", "Volunteered the day the Shatterdome opened.",
]

const FX_LABELS := {
	"punch_damage": "punch damage",
	"punch_cooldown": "punch cooldown",
	"stamina_regen": "stamina regen",
	"max_stamina": "max stamina",
	"block_strength": "block strength",
	"block_drain": "block stamina drain",
	"dash_cost": "dash stamina cost",
	"dash_cooldown": "dash cooldown",
	"damage_taken": "damage taken",
	"repair_cost": "repair cost",
	"travel_speed": "travel speed",
	"repair_speed": "repair speed",
	"xp_gain": "XP gain",
	"resolve_chance": "auto-resolve win chance",
}

const TRAITS := {
	"brawler":   {"name": "Brawler",        "fx": {"punch_damage": 0.20, "punch_cooldown": -0.10}},
	"steady":    {"name": "Steady Hands",   "fx": {"stamina_regen": 0.25, "max_stamina": 0.15}},
	"bulwark":   {"name": "Bulwark",        "fx": {"block_strength": 0.25, "block_drain": -0.20}},
	"nimble":    {"name": "Nimble",         "fx": {"dash_cost": -0.20, "dash_cooldown": -0.20}},
	"ironclad":  {"name": "Ironclad",       "fx": {"damage_taken": -0.08, "repair_cost": -0.15}},
	"response":  {"name": "Rapid Response", "fx": {"travel_speed": 0.15, "repair_speed": 0.15}},
	"tactician": {"name": "Tactician",      "fx": {"xp_gain": 0.25, "resolve_chance": 0.06}},
}

var name := ""
var xp := 0.0
var level := 1
var traits: Array[String] = []
var pending_picks := 0

# ---------- Character ----------
var personality := "pragmatic"
var courage := 50.0
var loyalty := 50.0
var ambition := 50.0
var proficiency := 40.0          # solo piloting skill (separate from the pair's drift)
var backstory := ""
var morale := 60.0               # emotional state, 0 (broken) - 100 (elated)
var fear := 10.0                 # lingering fear carried between fights; recovers slowly
var weapon_prof := {}            # weapon id -> 0-100
var fatigue := 0.0               # 0-100, recovers while resting at a dome
var fights := 0                  # combat experience
var bond := 50.0                 # how they feel about their current partner
var memories: Array[Dictionary] = []
var ejected := false             # transient: set during a fight, cleared afterwards
var kia := false                 # transient: killed in the cockpit this fight

func _init(n := "") -> void:
	name = n if n != "" else "%s %s" % [FIRST_NAMES.pick_random(), LAST_NAMES.pick_random()]
	personality = PERSONALITIES.keys().pick_random()
	var cfg: Dictionary = PERSONALITIES[personality]
	courage = randf_range(float(cfg.courage.x), float(cfg.courage.y))
	loyalty = randf_range(float(cfg.loyalty.x), float(cfg.loyalty.y))
	ambition = randf_range(float(cfg.ambition.x), float(cfg.ambition.y))
	proficiency = randf_range(15.0, 70.0)
	backstory = BACKSTORIES.pick_random()
	morale = randf_range(50.0, 70.0)
	fear = randf_range(0.0, 20.0)
	for w in WEAPON_NAMES:
		weapon_prof[w] = randf_range(0.0, 20.0)

func personality_name() -> String:
	return PERSONALITIES[personality].name

func xp_needed() -> float:
	return 100.0 * level

func weapon_skill(weapon_id: String) -> float:
	return float(weapon_prof.get(weapon_id, 0.0))

func own_bonus(key: String) -> float:
	var total := 0.0
	for trait_id in traits:
		if TRAITS.has(trait_id):
			total += float(TRAITS[trait_id].fx.get(key, 0.0))
	return total

func train_weapon(weapon_id: String, amount: float) -> void:
	var current := weapon_skill(weapon_id)
	weapon_prof[weapon_id] = minf(current + amount * lerpf(1.0, 0.3, current / 100.0), 100.0)

func add_xp(amount: float) -> int:
	if level >= MAX_LEVEL:
		return 0
	xp += amount
	var gained := 0
	while level < MAX_LEVEL and xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		gained += 1
		proficiency = minf(proficiency + 2.0, 100.0)
		if traits.size() + pending_picks < MAX_TRAITS:
			pending_picks += 1
	if level >= MAX_LEVEL:
		xp = 0.0
	return gained

# ---------- Relationships ----------
func remember(kind: String, about: String, bond_change: float) -> void:
	memories.append({"kind": kind, "about": about})
	if memories.size() > 8:
		memories.pop_front()
	bond = clampf(bond + bond_change, 0.0, 100.0)

func count_memories(kind: String) -> int:
	var n := 0
	for m in memories:
		if m.kind == kind:
			n += 1
	return n

func memory_text(m: Dictionary) -> String:
	match m.kind:
		"abandoned": return "%s ejected and left them aboard" % m.about
		"saved":     return "%s ejected them out of danger" % m.about
		"stood_by":  return "%s refused to eject and stayed" % m.about
		"reckless":  return "%s refused to eject, chasing glory" % m.about
		"overruled": return "%s forced them out and denied the kill" % m.about
	return ""

func last_memory_text() -> String:
	if memories.is_empty():
		return ""
	return memory_text(memories[memories.size() - 1])

func mood() -> String:
	if count_memories("abandoned") > 0 and bond < 45.0:
		return "Betrayed"
	if bond >= 75.0: return "Devoted"
	if bond >= 60.0: return "Trusting"
	if bond >= 40.0: return "Guarded"
	if bond >= 25.0: return "Resentful"
	return "Estranged"

# Used when a fight is auto-resolved: higher = more likely to be the one who bails
func eject_inclination() -> float:
	return (100.0 - courage) + fatigue * 0.3 - loyalty * 0.5 - ambition * 0.3

static func describe(id: String, strength := 1.0) -> String:
	var parts := []
	var fx: Dictionary = TRAITS[id].fx
	for key in fx:
		var v: float = fx[key] * strength
		parts.append("%+d%% %s" % [roundi(v * 100.0), FX_LABELS[key]])
	return ", ".join(parts)
