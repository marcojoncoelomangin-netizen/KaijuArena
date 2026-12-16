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
	"laser": "Reactor Beam", "dragon": "Flamers", "warmachine": "Heavy Cannon"}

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
	"move_speed": "move speed",
	"weapon_damage": "weapon and special damage",
	"special_cooldown": "special cooldown",
	"crit_damage": "weak-point damage",
	"head_protection": "less chance of dying in a cockpit hit",
	"fear_resist": "less fear in combat",
	"strain_resist": "less solo neural strain",
	"fatigue_resist": "less fatigue after fights",
	"eject_speed": "faster ejection",
	"overload_stability": "slower overload instability",
	"drift_growth": "drift gained",
	"bond_growth": "relationship gains",
	"renown": "confidence from victories",
}
# On/off effects: described by text, not a percentage
const FLAG_FX := {
	"solo_mastery": "no solo-piloting penalties",
	"sensor_link": "weak points stay visible even with a wrecked head",
}
# Effects that act on the pilot who has them, at full strength, rather than on the whole Jaeger
const PERSONAL_FX := ["head_protection", "fear_resist", "strain_resist", "fatigue_resist",
	"eject_speed", "drift_growth", "bond_growth", "solo_mastery"]

# Standard traits: three slots, picked on level-up from three random offers
const TRAITS := {
	"brawler":   {"name": "Brawler", "desc": "Hits harder and faster with the fists.",
		"fx": {"punch_damage": 0.20, "punch_cooldown": -0.10}},
	"steady":    {"name": "Steady Hands", "desc": "Paces the reactor: more stamina, faster recovery.",
		"fx": {"stamina_regen": 0.25, "max_stamina": 0.15}},
	"bulwark":   {"name": "Bulwark", "desc": "A wall when guarding.",
		"fx": {"block_strength": 0.25, "block_drain": -0.20}},
	"nimble":    {"name": "Nimble", "desc": "Cheap, frequent dashes.",
		"fx": {"dash_cost": -0.20, "dash_cooldown": -0.20}},
	"ironclad":  {"name": "Ironclad", "desc": "Takes hits well and keeps repair bills down.",
		"fx": {"damage_taken": -0.08, "repair_cost": -0.15}},
	"response":  {"name": "Rapid Response", "desc": "Gets there sooner and back in the bay faster.",
		"fx": {"travel_speed": 0.15, "repair_speed": 0.15}},
	"tactician": {"name": "Tactician", "desc": "Learns from every fight; better odds when auto-resolving.",
		"fx": {"xp_gain": 0.25, "resolve_chance": 0.06}},
	"berserker": {"name": "Berserker", "desc": "All offence. Huge punches, but drops their guard.",
		"fx": {"punch_damage": 0.30, "damage_taken": 0.06}},
	"marksman":  {"name": "Marksman", "desc": "Makes plasma, blades and specials count.",
		"fx": {"weapon_damage": 0.20}},
	"specialist": {"name": "Systems Specialist", "desc": "Specials come back online sooner.",
		"fx": {"special_cooldown": -0.25}},
	"hunter":    {"name": "Weak-Point Hunter", "desc": "Devastating when a weak point is hit.",
		"fx": {"crit_damage": 0.40}},
	"survivor":  {"name": "Survivor", "desc": "Braces for cockpit hits and gets out fast.",
		"fx": {"head_protection": 0.50, "eject_speed": 0.30}},
	"iron_nerve": {"name": "Iron Nerve", "desc": "Fear barely touches them, even flying alone.",
		"fx": {"fear_resist": 0.40, "strain_resist": 0.25}},
	"endurance": {"name": "Endurance", "desc": "Bounces back from long fights.",
		"fx": {"fatigue_resist": 0.35, "stamina_regen": 0.10}},
	"reactor_whisperer": {"name": "Reactor Whisperer", "desc": "Keeps an overloading reactor together longer.",
		"fx": {"overload_stability": 0.30}},
	"empath":    {"name": "Empath", "desc": "Reads people. Drift and friendships grow faster.",
		"fx": {"drift_growth": 0.40, "bond_growth": 0.30}},
	"fleet":     {"name": "Fleet-Footed", "desc": "Moves the frame like it weighs nothing.",
		"fx": {"move_speed": 0.12, "dash_cooldown": -0.10}},
}

# Prestige traits: an individual fourth slot, unlocked by reaching 100% drift and
# 10 confirmed kills with a partner. Always at full strength.
const PRESTIGE_TRAITS := {
	"ace":           {"name": "Ace Pilot", "desc": "A natural. Everything they touch hits harder.",
		"fx": {"punch_damage": 0.25, "weapon_damage": 0.25, "xp_gain": 0.30}},
	"lone_wolf":     {"name": "Lone Wolf", "desc": "Flies a Jaeger alone as if it were two.",
		"fx": {"solo_mastery": 1.0, "strain_resist": 0.60}},
	"guardian":      {"name": "Guardian Angel", "desc": "Nobody dies on their watch.",
		"fx": {"head_protection": 0.80, "damage_taken": -0.12}},
	"titan_breaker": {"name": "Titan Breaker", "desc": "Knows exactly where to hit a kaiju.",
		"fx": {"crit_damage": 0.60, "punch_damage": 0.15}},
	"living_legend": {"name": "Living Legend", "desc": "The public adores them; fear doesn't.",
		"fx": {"renown": 0.50, "fear_resist": 0.50, "bond_growth": 0.50}},
}

# Veteran traits: one per pilot pair, for pairs with 85+ drift, both pilots at max level
# and 10 confirmed kills together. Only works while that exact pair flies together.
const VETERAN_TRAITS := {
	"one_mind":         {"name": "One Mind", "desc": "Two pilots, one reflex.",
		"fx": {"punch_damage": 0.35, "punch_cooldown": -0.20, "stamina_regen": 0.40}},
	"unbreakable":      {"name": "Unbreakable", "desc": "They will not fall, and they will not run.",
		"fx": {"damage_taken": -0.25, "block_strength": 0.40, "fear_resist": 1.0}},
	"storm_dancers":    {"name": "Storm Dancers", "desc": "The frame moves like a fighter half its size.",
		"fx": {"move_speed": 0.25, "dash_cost": -0.50, "dash_cooldown": -0.40}},
	"hunters_eye":      {"name": "Hunter's Eye", "desc": "They see every weak point, even blind.",
		"fx": {"crit_damage": 1.0, "sensor_link": 1.0}},
	"reactor_symphony": {"name": "Reactor Symphony", "desc": "Specials and weapons in perfect rhythm.",
		"fx": {"special_cooldown": -0.40, "weapon_damage": 0.35, "overload_stability": 0.50}},
}

const BACKSTORIES := [
	"Former navy helicopter pilot.", "Grew up in a coastal evacuation camp.",
	"Ex-firefighter who wanted to fight back.", "Academy graduate, top of the simulator boards.",
	"Lost family in an early kaiju attack.", "Former deep-sea welder on the Wall project.",
	"Transferred from a decommissioned Jaeger program.", "Ran rescue boats during the first breach.",
	"Combat engineer turned pilot.", "Child of two Jaeger technicians.",
	"Former professional kickboxer.", "Volunteered the day the Shatterdome opened.",
]

# Names come from the pilot's nationality and gender.
# The Pacific is carved into power blocs, not old nations.
const NATIONALITIES := {
	"oceania": {"name": "Oceania", "desc": "Australia and New Zealand, the southern wall.",
		"male": ["Tane", "Sione", "Rangi", "Manu", "Jack", "Liam", "Rory", "Angus", "Wade", "Hamish"],
		"female": ["Aroha", "Leilani", "Moana", "Nia", "Matilda", "Bronte", "Isla", "Keeley", "Piper", "Tui"],
		"last": ["Ngata", "Moana", "Parata", "Hemara", "Campbell", "McKenzie", "Kavanagh", "MacLeod", "Walker", "Dawson"]},
	"east_asian_union": {"name": "East Asian Union", "desc": "China, North Korea and Mongolia.",
		"male": ["Wei", "Jin", "Hao", "Lei", "Cheng", "Jun", "Kim", "Ri", "Temur", "Bat-Erdene"],
		"female": ["Lin", "Xia", "Yun", "Jing", "Lan", "Yue", "Hyeon", "Sarangerel", "Altantsetseg", "Mei"],
		"last": ["Chen", "Li", "Wang", "Zhang", "Liu", "Yang", "Kim", "Ri", "Ganbold", "Batbayar"]},
	"seato": {"name": "SEATO", "desc": "Thailand, Burma, Cambodia and Singapore.",
		"male": ["Somchai", "Aung", "Dara", "Rithy", "Chai", "Kyaw", "Vibol", "Seng"],
		"female": ["Mali", "Thiri", "Sreypov", "Chanthou", "Aye", "Kanya", "Sophea", "May"],
		"last": ["Somboon", "Aung", "Sok", "Chai", "Tan", "Lim", "Wong", "Khin"]},
	"indochinese_union": {"name": "Indochinese Union", "desc": "Vietnam and Laos.",
		"male": ["Minh", "Duc", "Thanh", "Khamla", "Bounmy", "Quan", "Vann", "Som"],
		"female": ["Linh", "Mai", "Thao", "Chansy", "Noy", "Hoa", "Lan", "Bua"],
		"last": ["Nguyen", "Tran", "Pham", "Le", "Vong", "Sisavath", "Khamphanh", "Duang"]},
	"empire_of_japan": {"name": "Empire of Japan", "desc": "Japan, Taiwan and South Korea.",
		"male": ["Kenji", "Hiro", "Kaito", "Riku", "Akira", "Min-ho", "Jae", "Takeshi", "Daichi", "Jun"],
		"female": ["Yuki", "Hana", "Mei", "Keiko", "Aiko", "Sakura", "Ji-woo", "Hsin", "Naomi", "Rin"],
		"last": ["Tanaka", "Mori", "Yamamoto", "Nakamura", "Sato", "Suzuki", "Kobayashi", "Kim", "Park", "Lee"]},
	"indonesia": {"name": "Indonesia", "desc": "The archipelago, first to face the breach.",
		"male": ["Budi", "Agus", "Wayan", "Rizky", "Putra", "Eko", "Dwi", "Joko"],
		"female": ["Siti", "Ayu", "Dewi", "Rini", "Putri", "Indah", "Sri", "Kartika"],
		"last": ["Santoso", "Wijaya", "Saputra", "Hidayat", "Nugroho", "Kusuma", "Pratama", "Suryadi"]},
	"philippines": {"name": "Philippines", "desc": "The island chain, always in the storm's path.",
		"male": ["Jose", "Miguel", "Paolo", "Rico", "Carlo", "Andres", "Dante", "Ramon"],
		"female": ["Maria", "Rosa", "Liza", "Corazon", "Imelda", "Ana", "Tess", "Marisol"],
		"last": ["Dela Cruz", "Santos", "Reyes", "Bautista", "Garcia", "Mendoza", "Ramos", "Aquino"]},
	"soviet_union": {"name": "Soviet Union", "desc": "The northern giant.",
		"male": ["Viktor", "Dmitri", "Mikhail", "Andrei", "Nikolai", "Pavel", "Oskar", "Anton"],
		"female": ["Anya", "Zoya", "Nadia", "Lena", "Sasha", "Vera", "Katya", "Irina"],
		"last": ["Volkov", "Petrov", "Ivanov", "Kuznetsov", "Sokolov", "Orlov", "Morozov", "Novak"]},
	"usa": {"name": "USA", "desc": "The Jaeger program's first backer.",
		"male": ["Marcus", "Ethan", "Noah", "Daniel", "Caleb", "Oliver", "Theo", "Reuben", "Isaac", "Connor"],
		"female": ["Elena", "Chloe", "Sienna", "Naomi", "Maeve", "Tessa", "Camila", "Esme", "Harper", "Rowan"],
		"last": ["Hart", "Walker", "Williams", "Bennett", "Campbell", "Thompson", "Murphy", "Mitchell", "Wilson", "Clarke", "Foster", "Hughes"]},
	"latin_union": {"name": "Latin Union", "desc": "French, Spanish and Italian expeditionaries.",
		"male": ["Luca", "Mateo", "Santiago", "Emilio", "Rafael", "Julien", "Matteo", "Alessandro"],
		"female": ["Camila", "Valentina", "Lucia", "Isabel", "Sofia", "Amelie", "Chiara", "Giulia"],
		"last": ["Moretti", "Rossi", "Laurent", "Dubois", "Bernard", "Fernandez", "Alvarez", "Romero", "Costa", "Romano"]},
}

const OCCUPATIONS := [
	"Navy helicopter pilot", "Firefighter", "Deep-sea welder", "Combat engineer",
	"Simulator instructor", "Rescue boat coxswain", "Kickboxer", "Jaeger technician",
	"Field medic", "Salvage diver", "Coast guard navigator", "Construction foreman",
	"Test pilot", "Miner", "Commercial fisher", "Steelworker",
]

# How two pilots are connected. Effects ride on the existing bonus keys so they
# flow through own_bonus() and Jaeger.bonus().
const RELATION_KINDS := {
	"coworker": {"name": "Coworkers", "desc": "Paired by the program. Professional, nothing more.", "fx": {}},
	"comrade":  {"name": "Comrades",  "desc": "They have fought together and trust each other under fire.",
		"fx": {"fear_resist": 0.10, "bond_growth": 0.10}},
	"friend":   {"name": "Friends",   "desc": "Close on and off the battlefield.",
		"fx": {"bond_growth": 0.20}},
	"sibling":  {"name": "Siblings",  "desc": "Family. They would die for each other.",
		"fx": {"fear_resist": 0.20, "bond_growth": 0.30}},
	"dating":   {"name": "Dating",    "desc": "Romantically involved, still finding their footing.",
		"fx": {"drift_growth": 0.20, "bond_growth": 0.20}},
	"married":  {"name": "Married",   "desc": "Married, and flying the same Jaeger. Everything is on the line.",
		"fx": {"drift_growth": 0.30, "bond_growth": 0.30, "fear_resist": 0.15}},
}

# Shared pasts, keyed by how the pair is connected.
const SHARED_PASTS := {
	"coworker": ["Assigned to the same Jaeger on the same day.", "Came up through the same intake class."],
	"comrade":  ["Pulled survivors out of a burning district together.", "Served on the same rescue crew before the program."],
	"friend":   ["Trained together at the Academy.", "Spent two years on the same Wall construction crew."],
	"sibling":  ["Grew up in the same house before the first breach."],
	"dating":   ["Met at a Shatterdome bar and never quite left each other.", "Were pen pals before the program paired them."],
	"married":  ["Married before the war, and posted together on purpose."],
}

var uid := ""
var name := ""
var xp := 0.0
var level := 1
var traits: Array[String] = []
var pending_picks := 0
var pick_offer: Array = []          # the three standard traits offered for the next pick
var prestige := ""                  # fourth-slot trait id
var prestige_unlocked := false
var prestige_offer: Array = []

# ---------- Identity ----------
var gender := "female"           # "male" or "female"
var nationality := "usa"         # key into NATIONALITIES
var occupation := ""             # what they did before the program

# ---------- Character ----------
var personality := "pragmatic"
var courage := 50.0
var loyalty := 50.0
var ambition := 50.0
var proficiency := 40.0          # solo piloting skill (separate from the pair's drift)
var fatigue := 0.0               # 0-100, recovers while resting at a dome
var morale := 60.0               # emotional state, 0 (broken) - 100 (elated)
var fear := 10.0                 # lingering fear carried between fights; recovers slowly
var weapon_prof := {}            # weapon id -> 0-100
var fights := 0                  # combat experience
var kills := 0                   # confirmed kaiju kills
var backstory := ""
var memories: Array[Dictionary] = []
var history: Array[String] = []  # readable life log, newest last
var activity_day := -1           # campaign day of the last downtime activity
var ejected := false             # transient: set during a fight, cleared afterwards
var kia := false                 # transient: killed in the cockpit this fight

# Relationships with every pilot they've known: uid -> {name, affinity, drift, kills, fights, tags, veteran}
var relations := {}
var partner_uid := ""            # current co-pilot
var _bond_free := 50.0

# How they feel about their current partner (stored per relationship)
var bond: float:
	get:
		if partner_uid != "" and relations.has(partner_uid):
			return float(relations[partner_uid].affinity)
		return _bond_free
	set(v):
		v = clampf(v, 0.0, 100.0)
		if partner_uid != "" and relations.has(partner_uid):
			relations[partner_uid].affinity = v
		else:
			_bond_free = v

func _init(n := "") -> void:
	uid = "%08x%04x" % [randi(), randi() % 65536]
	gender = ["male", "female"].pick_random()
	nationality = NATIONALITIES.keys().pick_random()
	name = n if n != "" else "%s %s" % [_given_name(), _family_name()]
	personality = PERSONALITIES.keys().pick_random()
	var cfg: Dictionary = PERSONALITIES[personality]
	courage = randf_range(float(cfg.courage.x), float(cfg.courage.y))
	loyalty = randf_range(float(cfg.loyalty.x), float(cfg.loyalty.y))
	ambition = randf_range(float(cfg.ambition.x), float(cfg.ambition.y))
	proficiency = randf_range(15.0, 70.0)
	occupation = OCCUPATIONS.pick_random()
	backstory = BACKSTORIES.pick_random()
	morale = randf_range(50.0, 70.0)
	fear = randf_range(0.0, 20.0)
	for w in ["fist", "plasma", "sword"]:
		weapon_prof[w] = randf_range(0.0, 20.0)

func _given_name() -> String:
	var nat: Dictionary = NATIONALITIES.get(nationality, NATIONALITIES["usa"])
	var pool: Array = nat.get("male" if gender == "male" else "female", nat.male)
	return pool.pick_random()

func _family_name() -> String:
	return NATIONALITIES.get(nationality, NATIONALITIES["usa"]).last.pick_random()

func nationality_name() -> String:
	return NATIONALITIES.get(nationality, {"name": "Unknown"}).name

func gender_name() -> String:
	return "Male" if gender == "male" else "Female"

func identity_text() -> String:
	return "%s %s, %s. Ex-%s." % [gender_name(), nationality_name(), personality_name(), occupation]

func personality_name() -> String:
	return PERSONALITIES[personality].name

func is_veteran() -> bool:
	return level >= 3 or fights >= 8

# ---------- Experience ----------
func xp_needed() -> float:
	return 100.0 * level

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
	if pending_picks > 0 and pick_offer.is_empty():
		roll_offer()
	return gained

func roll_offer() -> void:
	var pool: Array = TRAITS.keys().filter(func(id): return not traits.has(id))
	pool.shuffle()
	pick_offer = pool.slice(0, 3)

func take_trait(id: String) -> bool:
	if pending_picks <= 0 or traits.size() >= MAX_TRAITS or not pick_offer.has(id):
		return false
	traits.append(id)
	pending_picks -= 1
	pick_offer.clear()
	if pending_picks > 0:
		roll_offer()
	return true

func unlock_prestige() -> bool:
	if prestige_unlocked:
		return false
	prestige_unlocked = true
	var pool: Array = PRESTIGE_TRAITS.keys()
	pool.shuffle()
	prestige_offer = pool.slice(0, 3)
	return true

func take_prestige(id: String) -> bool:
	if not prestige_unlocked or prestige != "" or not prestige_offer.has(id):
		return false
	prestige = id
	prestige_offer.clear()
	return true

# Effects that apply to this pilot personally: own traits, prestige, and the pair's veteran trait
func own_bonus(key: String) -> float:
	var total := 0.0
	for id in traits:
		total += float(TRAITS[id].fx.get(key, 0.0))
	if prestige != "":
		total += float(PRESTIGE_TRAITS[prestige].fx.get(key, 0.0))
	var v := veteran_trait()
	if v != "":
		total += float(VETERAN_TRAITS[v].fx.get(key, 0.0))
	return total

func veteran_trait() -> String:
	if partner_uid == "" or not relations.has(partner_uid):
		return ""
	return str(relations[partner_uid].get("veteran", ""))

func weapon_skill(w: String) -> float:
	return float(weapon_prof.get(w, 0.0))

func train_weapon(w: String, amount: float) -> void:
	# Diminishing returns: the last points are the hardest
	var cur := weapon_skill(w)
	weapon_prof[w] = minf(cur + amount * lerpf(1.0, 0.3, cur / 100.0), 100.0)

# ---------- Emotional state ----------
func emotional_state() -> String:
	if fear >= 70.0: return "Traumatised"
	if morale < 20.0: return "Broken"
	if morale < 38.0: return "Shaken"
	if fear >= 45.0: return "Anxious"
	if morale < 55.0: return "Tense"
	if morale < 75.0: return "Steady"
	if morale < 90.0: return "Confident"
	return "Elated"

func shift_mood(amount: float) -> void:
	morale = clampf(morale + amount, 0.0, 100.0)

func scare(amount: float) -> void:
	var resist := own_bonus("fear_resist") + partner_relation_bonus("fear_resist")
	fear = clampf(fear + amount * (1.0 - clampf(resist, 0.0, 0.9)), 0.0, 100.0)

# ---------- History ----------
func log_event(day: int, text: String) -> void:
	history.append("Day %d: %s" % [day, text])
	if history.size() > 30:
		history.pop_front()

# ---------- Relationships ----------
static func fit(a: Pilot, b: Pilot) -> float:
	var key := "%s|%s" % [a.personality, b.personality]
	var rkey := "%s|%s" % [b.personality, a.personality]
	var base: float = PERSONALITY_FIT.get(key, PERSONALITY_FIT.get(rkey, 0.55))
	# Similar nerve and drive makes it easier to share a mind
	var similar := 1.0 - (absf(a.courage - b.courage) + absf(a.ambition - b.ambition)) / 200.0
	return clampf(base * 0.75 + similar * 0.25, 0.0, 1.0)

# Makes sure both pilots know each other, with a symmetric drift value
static func meet(a: Pilot, b: Pilot) -> void:
	if a == null or b == null or a == b:
		return
	var f := fit(a, b)
	if not a.relations.has(b.uid):
		a.relations[b.uid] = _new_relation(b, 38.0 + f * 28.0 + randf_range(-5.0, 5.0))
	if not b.relations.has(a.uid):
		b.relations[a.uid] = _new_relation(a, 38.0 + f * 28.0 + randf_range(-5.0, 5.0))
	a.relations[b.uid].name = b.name
	b.relations[a.uid].name = a.name
	var d: float = maxf(float(a.relations[b.uid].drift), float(b.relations[a.uid].drift))
	if d < 0.0:
		d = clampf(28.0 + f * 45.0 + randf_range(-6.0, 6.0), 15.0, 80.0)
	a.relations[b.uid].drift = d
	b.relations[a.uid].drift = d
	if str(a.relations[b.uid].get("kind", "")) == "":
		_assign_kind(a, b)

static func _new_relation(other: Pilot, affinity: float) -> Dictionary:
	return {"name": other.name, "affinity": clampf(affinity, 0.0, 100.0), "drift": -1.0,
		"kills": 0, "fights": 0, "tags": [], "veteran": "", "veteran_offer": [],
		"kind": "", "past": "", "memories": []}

# Who they are to each other. Siblings and couples are rarer, and a couple is always
# one man and one woman.
static func _assign_kind(a: Pilot, b: Pilot) -> void:
	var f := fit(a, b)
	var roll := randf()
	var kind := "coworker"
	if a.nationality == b.nationality and roll < 0.10:
		kind = "sibling"
	elif a.gender != b.gender and f >= 0.60 and roll < 0.22:
		kind = "dating"
	elif f >= 0.62:
		kind = "friend"
	elif f >= 0.48:
		kind = "comrade"
	set_relation_kind(a, b, kind)

static func can_be_couple(a: Pilot, b: Pilot) -> bool:
	return a != null and b != null and a != b and a.gender != b.gender

static func set_relation_kind(a: Pilot, b: Pilot, kind: String) -> void:
	if a == null or b == null or a == b:
		return
	if not RELATION_KINDS.has(kind):
		kind = "coworker"
	if (kind == "dating" or kind == "married") and not can_be_couple(a, b):
		return
	var ra := a.relation(b)
	var rb := b.relation(a)
	ra.kind = kind
	rb.kind = kind
	if str(ra.get("past", "")) == "":
		var past: String = SHARED_PASTS.get(kind, [""]).pick_random()
		ra.past = past
		rb.past = past
	if kind == "sibling":
		_share_family_name(a, b)

static func _share_family_name(a: Pilot, b: Pilot) -> void:
	var fa := a.name.split(" ")
	var fb := b.name.split(" ")
	if fa.size() < 2 or fb.size() < 2:
		return
	var family: String = " ".join(fb.slice(1))
	a.name = "%s %s" % [fa[0], family]
	b.name = "%s %s" % [fb[0], family]

func relation(other: Pilot) -> Dictionary:
	if not relations.has(other.uid):
		Pilot.meet(self, other)
	return relations[other.uid]

func relation_kind(other: Pilot) -> String:
	var k := str(relation(other).get("kind", ""))
	return k if k != "" else "coworker"

func relation_kind_info(other: Pilot) -> Dictionary:
	return RELATION_KINDS.get(relation_kind(other), RELATION_KINDS["coworker"])

func relation_bonus(other: Pilot, key: String) -> float:
	return float(relation_kind_info(other).fx.get(key, 0.0))

func partner_relation_bonus(key: String) -> float:
	if partner_uid == "" or not relations.has(partner_uid):
		return 0.0
	var k := str(relations[partner_uid].get("kind", ""))
	return float(RELATION_KINDS.get(k, {}).get("fx", {}).get(key, 0.0))

func shared_past(other: Pilot) -> String:
	return str(relation(other).get("past", ""))

func shared_memories(other: Pilot) -> Array:
	return relation(other).get("memories", [])

static func add_shared_memory(a: Pilot, b: Pilot, text: String) -> void:
	if a == null or b == null or a == b or text == "":
		return
	for pair in [[a, b], [b, a]]:
		var r: Dictionary = pair[0].relation(pair[1])
		var mem: Array = r.get("memories", [])
		if not mem.has(text):
			mem.append(text)
			if mem.size() > 6:
				mem.pop_front()
			r.memories = mem

func affinity(other: Pilot) -> float:
	return float(relation(other).affinity)

# Both sides of a relationship move; growth traits make positive changes bigger
static func bond_change(a: Pilot, b: Pilot, amount: float) -> void:
	var ra := a.relation(b)
	var rb := b.relation(a)
	var ga := (1.0 + a.own_bonus("bond_growth") + a.relation_bonus(b, "bond_growth")) if amount > 0.0 else 1.0
	var gb := (1.0 + b.own_bonus("bond_growth") + b.relation_bonus(a, "bond_growth")) if amount > 0.0 else 1.0
	ra.affinity = clampf(float(ra.affinity) + amount * ga, 0.0, 100.0)
	rb.affinity = clampf(float(rb.affinity) + amount * gb, 0.0, 100.0)

static func tag(a: Pilot, b: Pilot, t: String) -> void:
	for pair in [[a, b], [b, a]]:
		var r: Dictionary = pair[0].relation(pair[1])
		if not r.tags.has(t):
			r.tags.append(t)

static func has_tag(a: Pilot, b: Pilot, t: String) -> bool:
	return a.relation(b).tags.has(t)

static func relation_label(aff: float) -> String:
	if aff >= 85.0: return "Inseparable"
	if aff >= 70.0: return "Close friends"
	if aff >= 55.0: return "Friendly"
	if aff >= 40.0: return "Neutral"
	if aff >= 25.0: return "Tense"
	return "Hostile"

func remember(kind: String, about: String, bond_change_amount: float) -> void:
	memories.append({"kind": kind, "about": about})
	if memories.size() > 8:
		memories.pop_front()
	bond = clampf(bond + bond_change_amount, 0.0, 100.0)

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
		"lost_partner": return "watched %s die beside them in the cockpit" % m.about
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
	return (100.0 - courage) + fatigue * 0.3 - loyalty * 0.5 - ambition * 0.3 + fear * 0.3 \
		- morale * 0.1

# ---------- Trait descriptions ----------
static func trait_info(id: String) -> Dictionary:
	if TRAITS.has(id): return TRAITS[id]
	if PRESTIGE_TRAITS.has(id): return PRESTIGE_TRAITS[id]
	if VETERAN_TRAITS.has(id): return VETERAN_TRAITS[id]
	return {"name": id, "desc": "", "fx": {}}

static func describe(id: String, strength := 1.0) -> String:
	var parts := []
	var fx: Dictionary = trait_info(id).fx
	for key in fx:
		if FLAG_FX.has(key):
			parts.append(FLAG_FX[key])
			continue
		var v: float = fx[key] * strength
		var label: String = FX_LABELS[key]
		if key in ["head_protection", "fear_resist", "strain_resist", "fatigue_resist", "eject_speed",
				"overload_stability"]:
			parts.append("%d%% %s" % [roundi(absf(v) * 100.0), label])
		else:
			parts.append("%+d%% %s" % [roundi(v * 100.0), label])
	return ", ".join(parts)

static func full_text(id: String) -> String:
	var info := trait_info(id)
	return "%s: %s\n   (%s)" % [info.name, info.desc, describe(id)]
