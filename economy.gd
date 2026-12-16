class_name Economy
extends RefCounted

const RESEARCH_RATE := 1.5          # points per hour
const SCAV_TIME_AWAY := 10.0        # hours a crew works alone
const SCAV_COOLDOWN_OK := 12.0
const SCAV_COOLDOWN_FAIL := 48.0
const SECOND_ATTACK_CHANCE := 0.4
const SITE_LIFETIME := 48.0
const MAX_CREWS := 3
const CREW_COST := 50.0
const RETROFIT_COST := 200.0

const TECH := {
	"ejection":     {"name": "Ejection Systems",    "cost": 25.0,  "req": [], "desc": "Pilots can eject (Z / C), and your crews can bail out."},
	"salvage":      {"name": "Salvage Operations",  "cost": 10.0,  "req": [], "desc": "Lets you hire scavenger crews."},
	"plasma":       {"name": "Plasma Cannon Arm",   "cost": 50.0,  "req": [], "desc": "Unlocks the plasma gun for purchase."},
	"blade":        {"name": "Blade Arm",           "cost": 50.0,  "req": [], "desc": "Unlocks the sword arm for purchase."},
	"chainfist":  {"name": "Chain Fists",         "cost": 40.0,  "req": [], "desc": "Unlocks fast bleeding punches."},
	"arcwhip":    {"name": "Arc Whip",            "cost": 70.0,  "req": ["plasma"], "desc": "Unlocks the electric lash."},
	"rocketfist": {"name": "Rocket Fists",        "cost": 80.0,  "req": ["chainfist"], "desc": "Unlocks launchable fists."},
	"harpoon":    {"name": "Harpoon Launcher",    "cost": 70.0,  "req": ["blade"], "desc": "Unlocks the tether harpoon."},
	"shield":     {"name": "Shield Arm",          "cost": 50.0,  "req": ["blade"], "desc": "Unlocks the shield arm."},
	"piledriver": {"name": "Pile Driver",         "cost": 95.0,  "req": ["blade"], "desc": "Unlocks the hydraulic ram."},
	"drill":      {"name": "Bore Drill",          "cost": 75.0,  "req": ["chainfist"], "desc": "Unlocks the stamina-hungry bore drill."},
	"tesla":      {"name": "Tesla Coil",          "cost": 80.0,  "req": ["arcwhip"], "desc": "Unlocks a torso coil that arcs lightning at close range."},
	"chestgun":   {"name": "Chest Autocannon",    "cost": 70.0,  "req": ["plasma"], "desc": "Unlocks a torso cannon that fires on its own."},
	"winch":      {"name": "Grapple Winch",       "cost": 80.0,  "req": ["harpoon"], "desc": "Unlocks the heavy winch special."},
	"cryo":       {"name": "Cryo Mist",           "cost": 70.0,  "req": ["dragon"], "desc": "Unlocks the frost sprayers."},
	"pulse":      {"name": "Shock Pulse",         "cost": 70.0,  "req": ["arcwhip"], "desc": "Unlocks the EMP burst."},
	"barrier":    {"name": "Aegis Barrier",       "cost": 90.0,  "req": ["shield"], "desc": "Unlocks the energy barrier."},
	"rocketpod":  {"name": "Rocket Pod",          "cost": 90.0,  "req": ["warmachine"], "desc": "Unlocks the lofted, laser-guided rocket."},
	"silo":       {"name": "Missile Silo",        "cost": 120.0, "req": ["rocketpod"], "desc": "Unlocks the shoulder missile volley."},
	"hydraulic":  {"name": "Hydraulic Legs",      "cost": 60.0,  "req": [], "desc": "Unlocks stabilised legs."},
	"servos":     {"name": "Sprint Servos",       "cost": 50.0,  "req": ["hydraulic"], "desc": "Unlocks faster legs."},
	"ablative":   {"name": "Ablative Plating",    "cost": 70.0,  "req": ["plating"], "desc": "Unlocks first-hit armour."},
	"sensor":     {"name": "Sensor Suite",        "cost": 60.0,  "req": ["salvage"], "desc": "Unlocks the targeting suite."},
	"cooler":     {"name": "Reactor Cooler",      "cost": 90.0,  "req": ["overdrive"], "desc": "Unlocks overload cooling."},
	"capacitor":  {"name": "Capacitor Bank",      "cost": 90.0,  "req": ["reactor2"], "desc": "Unlocks faster special recharge."},
	"thrusters":    {"name": "Leg Thrusters",       "cost": 50.0,  "req": [], "desc": "Unlocks thrusters: dash in any direction."},
	"plating":      {"name": "Reinforced Plating",  "cost": 75.0, "req": ["salvage"], "desc": "Unlocks torso armor plating."},
	"overdrive":    {"name": "Reactor Overdrive",   "cost": 100.0, "req": ["ejection"], "desc": "Unlocks the emergency overload (R)."},
	"dragon":       {"name": "Dragon's Breath",     "cost": 75.0, "req": ["plasma"], "desc": "Unlocks shoulder flamethrowers."},
	"warmachine":   {"name": "War Machine",         "cost": 75.0, "req": ["plasma"], "desc": "Unlocks the shoulder-mounted heavy cannon."},
	"reactor_beam": {"name": "Reactor Beam",        "cost": 80.0, "req": ["overdrive"], "desc": "Unlocks the chest laser."},
	"reactor2":     {"name": "Reactor Core Mk II",  "cost": 100.0, "req": ["overdrive"], "desc": "Unlocks an upgraded reactor core."},
	"navy":         {"name": "Naval Support",       "cost": 60.0,  "req": [], "desc": "Calls a navy gunboat into fights (B). It distracts the kaiju."},
}


# kind: weapon / special / part.  "tech" is the research that puts it in the shop.
const ITEMS := {
	"chainfist":  {"name": "Chain Fists",        "kind": "weapon",  "tech": "chainfist",  "price": 180.0, "desc": "Fast punches. Each hit adds a stack of bleed."},
	"arcwhip":    {"name": "Arc Whip",           "kind": "weapon",  "tech": "arcwhip",    "price": 260.0, "desc": "Electric lash. Three quick hits stun the kaiju."},
	"rocketfist": {"name": "Rocket Fist",        "kind": "weapon",  "tech": "rocketfist", "price": 320.0, "desc": "Fires the fist. Huge damage and knockback, then it takes a few seconds to return."},
	"harpoon":    {"name": "Harpoon Launcher",   "kind": "weapon",  "tech": "harpoon",    "price": 260.0, "desc": "Tethers the kaiju: it is slowed and you are reeled in."},
	"shield":     {"name": "Shield Arm",         "kind": "weapon",  "tech": "shield",     "price": 240.0, "desc": "Bash to stagger, with a brief guard. Stronger blocking."},
	"piledriver": {"name": "Pile Driver",        "kind": "weapon",  "tech": "piledriver", "price": 440.0, "desc": "Slow hydraulic ram. Huge damage, knockback and a stun. You are rooted while it charges."},
	"drill":      {"name": "Bore Drill",         "kind": "weapon",  "tech": "drill",      "price": 340.0, "desc": "Hold the arm button to grind. Continuous close damage. Drains stamina until you release or the motor stalls."},
	"winch":      {"name": "Grapple Winch",      "kind": "special", "tech": "winch",      "price": 380.0, "desc": "Haul the kaiju off balance. Breaks its holds."},
	"cryo":       {"name": "Cryo Mist",          "kind": "special", "tech": "cryo",       "price": 330.0, "desc": "Frost cone: slows the kaiju, douses fire, stops regeneration."},
	"pulse":      {"name": "Shock Pulse",        "kind": "special", "tech": "pulse",      "price": 330.0, "desc": "EMP burst. Interrupts attacks and destroys spit."},
	"barrier":    {"name": "Aegis Barrier",      "kind": "special", "tech": "barrier",    "price": 400.0, "desc": "Four seconds of heavy damage reduction. Costs stamina."},
	"rocketpod":  {"name": "Rocket Pod",         "kind": "special", "tech": "rocketpod",  "price": 400.0, "desc": "A rocket climbs, paints the kaiju with a laser, then dives."},
	"silo":       {"name": "Missile Silo",       "kind": "special", "tech": "silo",       "price": 520.0, "desc": "Launches a volley of homing missiles."},
	"hydraulic":  {"name": "Hydraulic Legs",     "kind": "part", "slot": "legs",    "tech": "hydraulic", "price": 260.0, "desc": "40% less knockback."},
	"servos":     {"name": "Sprint Servos",      "kind": "part", "slot": "legs",    "tech": "servos",    "price": 220.0, "desc": "Faster movement and cheaper dashes."},
	"ablative":   {"name": "Ablative Plating",   "kind": "part", "slot": "torso",   "tech": "ablative",  "price": 240.0, "desc": "The first real hit of each fight is mostly absorbed."},
	"sensor":     {"name": "Sensor Suite",       "kind": "part", "slot": "torso",   "tech": "sensor",    "price": 230.0, "desc": "Weak points stay trackable even with a wrecked head."},
	"tesla":      {"name": "Tesla Coil",         "kind": "part", "slot": "torso",   "tech": "tesla",     "price": 360.0, "desc": "Passive. Sparks lightning into a kaiju that stays close. The arcs build into a short stun."},
	"chestgun":   {"name": "Chest Autocannon",   "kind": "part", "slot": "torso",   "tech": "chestgun",  "price": 300.0, "desc": "Passive. Fires cannon shells at a kaiju in front of the Jaeger."},
	"cooler":     {"name": "Reactor Cooler",     "kind": "part", "slot": "reactor", "tech": "cooler",    "price": 300.0, "desc": "Overload instability climbs 30% slower."},
	"capacitor":  {"name": "Capacitor Bank",     "kind": "part", "slot": "reactor", "tech": "capacitor", "price": 320.0, "desc": "Specials recharge 25% faster. Slightly slower stamina regen."},
	"plasma":     {"name": "Plasma Cannon Arm",  "kind": "weapon",  "tech": "plasma",       "price": 220.0, "desc": "Replaces a fist with a plasma gun."},
	"sword":      {"name": "Blade Arm",          "kind": "weapon",  "tech": "blade",        "price": 200.0, "desc": "Replaces a fist with a heavy sword."},
	"laser":      {"name": "Reactor Beam",       "kind": "special", "tech": "reactor_beam", "price": 400.0, "desc": "Charged chest laser. Huge damage, but you are rooted and drained."},
	"dragon":     {"name": "Dragon's Breath",    "kind": "special", "tech": "dragon",       "price": 300.0, "desc": "Shoulder flamers. Sets the kaiju on fire. Usable with any action."},
	"warmachine": {"name": "War Machine",        "kind": "special", "tech": "warmachine",   "price": 350.0, "desc": "Heavy cannon. Stuns, but bad bloom: don't punch or move."},
	"thrusters":  {"name": "Leg Thrusters",      "kind": "part", "slot": "legs",    "tech": "thrusters", "price": 250.0, "desc": "Dash in any direction."},
	"plating":    {"name": "Reinforced Plating", "kind": "part", "slot": "torso",   "tech": "plating",   "price": 220.0, "desc": "Less damage taken."},
	"reactor2":   {"name": "Reactor Core Mk II", "kind": "part", "slot": "reactor", "tech": "reactor2",  "price": 300.0, "desc": "Bigger stamina pool, faster regen."},
}

const MATERIALS := {
	"blood":  {"name": "Blood Samples", "sell": 25.0,  "rp": 8.0},
	"tissue": {"name": "Tissue",        "sell": 50.0,  "rp": 12.0},
	"armour": {"name": "Armour Plates", "sell": 70.0,  "rp": 25.0},
	"organs": {"name": "Organs",        "sell": 100.0,  "rp": 35.0},
	"unique": {"name": "Unique Biological Material", "sell": 300.0, "rp": 80.0},
}

const COMMISSIONS := {
	"standard": {"label": "Standard Frame", "cost": 400.0,  "hours": 10.0,  "quality": 1.0},
	"advanced": {"label": "Advanced Frame", "cost": 750.0,  "hours": 20.0,  "quality": 1.2},
	"elite":    {"label": "Elite Frame",    "cost": 1300.0, "hours": 30.0, "quality": 1.5},
}

var gs: Node
var researched := {}
var progress := {}               # tech id -> points
var current := ""
var inventory := {}              # item id -> count owned (not equipped)
var materials := {}
var crews: Array = []
var sites: Array = []
var shop: Array = []
var black: Array = []
var commissions: Array = []
var bm_mult := 1.0
var site_counter := 0
var crew_counter := 0
var day_count := 0

func _init(g: Node) -> void:
	gs = g

func reset() -> void:
	researched.clear()
	progress.clear()
	current = ""
	inventory.clear()
	materials.clear()
	crews.clear()
	sites.clear()
	commissions.clear()
	bm_mult = 1.0
	site_counter = 0
	crew_counter = 0
	day_count = 0
	restock()

# ---------- Lookups ----------
func has_tech(id: String) -> bool:
	return researched.has(id)

func item_name(id: String) -> String:
	if id == "fist":
		return "Fists"
	if id == "":
		return "None"
	return ITEMS[id].name

func jaeger_price(j: Jaeger, discount := 1.0) -> float:
	return (60.0 + j.rating() * 5.0) * discount

func jaeger_summary(j: Jaeger) -> String:
	var s := "%s\n  %s" % [j.name, j.stats_text()]
	if j.hull < 99.0 or j.part_missing() > 1.0:
		s += "\n  Condition: hull %d%%  %s" % [int(j.hull), j.parts_short()]
	if j.illegal:
		s += "\n  UNLICENSED: audit risk until retrofitted"
	return s

# ---------- Research ----------
func can_research(id: String) -> bool:
	if researched.has(id):
		return false
	for r in TECH[id].req:
		if not researched.has(r):
			return false
	return true

func start_research(id: String) -> void:
	if not can_research(id):
		return
	current = id
	gs._log("Research begun: %s." % TECH[id].name)
	gs.changed.emit()

func remaining() -> float:
	if current == "":
		return INF
	return maxf(float(TECH[current].cost) - float(progress.get(current, 0.0)), 0.0)

func tick(hours: float) -> void:
	if current == "":
		return
	progress[current] = float(progress.get(current, 0.0)) + RESEARCH_RATE * hours
	_check_complete()

func _check_complete() -> void:
	if current == "":
		return
	if float(progress.get(current, 0.0)) >= float(TECH[current].cost) - 0.001:
		researched[current] = true
		gs._log("RESEARCH COMPLETE: %s." % TECH[current].name)
		current = ""

func feed_scientists(mat: String, amount := 1) -> void:
	if current == "" or int(materials.get(mat, 0)) < amount:
		return
	materials[mat] = int(materials[mat]) - amount
	progress[current] = float(progress.get(current, 0.0)) + float(MATERIALS[mat].rp) * amount
	gs._log("Scientists studied %d %s." % [amount, MATERIALS[mat].name])
	_check_complete()
	gs.changed.emit()

# ---------- Time ----------
func next_event_time() -> float:
	var t := INF
	if current != "":
		t = gs.clock + remaining() / RESEARCH_RATE
	for c in commissions:
		t = minf(t, float(c.arrive))
	for c in crews:
		if c.state == "away":
			t = minf(t, float(c.until))
	return t

func process() -> void:
	const EPS := 0.001
	for c in commissions.duplicate():
		if float(c.arrive) <= gs.clock + EPS:
			commissions.erase(c)
			place_jaeger(c.j, c.dome)
			gs._log("Commission complete: %s delivered to %s." % [c.j.name, gs.domes[c.dome].name])
	for c in crews:
		if c.state == "away" and float(c.until) <= gs.clock + EPS:
			_finish_crew(c)
	sites = sites.filter(func(s): return s.state == "active" \
		or (s.state == "open" and gs.clock < float(s.expires)))

func daily() -> void:
	day_count += 1
	bm_mult = clampf(bm_mult + randf_range(-0.15, 0.15), 0.7, 1.6)
	if day_count % 3 == 0:
		restock()

# ---------- Shop and black market stock ----------
func restock() -> void:
	shop.clear()
	for i in 3:
		shop.append(_make_surplus())
	black.clear()
	for i in 2:
		black.append(_make_illegal())
	for i in 2:
		var id: String = ITEMS.keys().pick_random()
		black.append({"kind": "item", "id": id, "base": float(ITEMS[id].price) * 2.2})

func _make_surplus() -> Dictionary:
	var j := Jaeger.make_random("", Vector2.ZERO, randf_range(0.7, 0.95))
	for k in Jaeger.PART_IDS:
		j.parts[k] = randf_range(55.0, 100.0)
	j.hull = randf_range(70.0, 100.0)
	return {"j": j, "price": jaeger_price(j, 0.55)}

func _make_illegal() -> Dictionary:
	var j := Jaeger.make_random("", Vector2.ZERO, randf_range(1.05, 1.3))
	j.illegal = true
	for k in Jaeger.PART_IDS:
		j.parts[k] = randf_range(15.0, 55.0)
	j.hull = randf_range(30.0, 60.0)
	return {"kind": "jaeger", "j": j, "base": jaeger_price(j, 0.45)}

func place_jaeger(j: Jaeger, dome_id: String) -> void:
	j.home = dome_id
	j.pos = gs.domes[dome_id].pos
	j.status = Jaeger.Status.READY
	gs.staff_jaeger(j)
	gs.jaegers.append(j)
	if j.repair_points() > 0.01:
		gs._begin_repair(j)           # damaged frames go straight into the repair queue

# ---------- Buying ----------
func buy_stock(i: int, dome_id: String) -> void:
	if i >= shop.size():
		return
	var e: Dictionary = shop[i]
	if gs.funds < float(e.price):
		return
	gs.funds -= float(e.price)
	shop.remove_at(i)
	gs._log("Purchased %s for %d." % [e.j.name, int(e.price)])
	place_jaeger(e.j, dome_id)
	gs.changed.emit()

func commission(tier: String, dome_id: String) -> void:
	var c: Dictionary = COMMISSIONS[tier]
	if gs.funds < float(c.cost):
		return
	gs.funds -= float(c.cost)
	var j := Jaeger.make_random("", Vector2.ZERO, float(c.quality))
	commissions.append({"tier": tier, "dome": dome_id, "arrive": gs.clock + float(c.hours), "j": j})
	gs._log("Commissioned a %s for %s (%dh)." % [c.label, gs.domes[dome_id].name, int(c.hours)])
	gs.changed.emit()

func buy_gear(id: String) -> void:
	var price: float = ITEMS[id].price
	if gs.funds < price or not has_tech(ITEMS[id].tech):
		return
	gs.funds -= price
	inventory[id] = int(inventory.get(id, 0)) + 1
	gs._log("Purchased %s." % ITEMS[id].name)
	gs.changed.emit()

func buy_black(i: int, dome_id: String) -> void:
	if i >= black.size():
		return
	var e: Dictionary = black[i]
	var price: float = float(e.base) * bm_mult
	if gs.funds < price:
		return
	gs.funds -= price
	black.remove_at(i)
	if e.kind == "jaeger":
		gs._log("Quietly acquired %s. Don't ask where it came from." % e.j.name)
		place_jaeger(e.j, dome_id)
	else:
		inventory[e.id] = int(inventory.get(e.id, 0)) + 1
		gs._log("Black market: bought %s." % ITEMS[e.id].name)
	gs.changed.emit()

func retrofit(j: Jaeger) -> void:
	if not j.illegal or gs.funds < RETROFIT_COST:
		return
	gs.funds -= RETROFIT_COST
	j.illegal = false
	j.strength += 6.0
	gs._log("%s retrofitted and licensed. Power +6." % j.name)
	gs.changed.emit()

func hire_crew() -> void:
	if not has_tech("salvage") or crews.size() >= MAX_CREWS or gs.funds < CREW_COST:
		return
	gs.funds -= CREW_COST
	crew_counter += 1
	crews.append({"id": crew_counter, "name": "Salvage Team %d" % crew_counter,
		"state": "idle", "until": 0.0, "site_id": -1})
	gs._log("Hired Salvage Team %d." % crew_counter)
	gs.changed.emit()

# ---------- Materials ----------
func sell_price(mat: String) -> float:
	return float(MATERIALS[mat].sell) * bm_mult

func sell_material(mat: String, amount := 1) -> void:
	var have: int = int(materials.get(mat, 0))
	amount = mini(amount, have)
	if amount <= 0:
		return
	materials[mat] = have - amount
	var gain := sell_price(mat) * amount
	gs.funds += gain
	gs._log("Sold %d %s on the black market for %d." % [amount, MATERIALS[mat].name, int(gain)])
	gs.changed.emit()

# ---------- Equipment ----------
func fits(slot: String, id: String) -> bool:
	var it: Dictionary = ITEMS[id]
	match slot:
		"weapon_l", "weapon_r":
			return it.kind == "weapon"
		"special":
			return it.kind == "special"
	return it.kind == "part" and it.slot == slot

func equip(j: Jaeger, slot: String, id: String) -> void:
	if j.status != Jaeger.Status.READY:
		return
	var empty := "fist" if slot.begins_with("weapon") else ""
	var cur := j.get_slot(slot)
	if id == cur:
		return
	if id != empty:
		if int(inventory.get(id, 0)) <= 0 or not fits(slot, id):
			return
		inventory[id] = int(inventory[id]) - 1
	if cur != empty:
		inventory[cur] = int(inventory.get(cur, 0)) + 1
	j.set_slot(slot, id)
	gs.changed.emit()

# ---------- Transfers ----------
func transfer_jaeger(j: Jaeger, dome_id: String) -> void:
	if j.status != Jaeger.Status.READY or j.home == dome_id:
		return
	var d: Dictionary = gs.domes[dome_id]
	j.from_pos = j.pos
	j.dest_pos = d.pos
	j.depart_time = gs.clock
	j.transfer_to = dome_id
	j.status = Jaeger.Status.TRANSFERRING
	j.busy_until = gs.clock + j.pos.distance_to(d.pos) / gs.travel_speed(j)
	gs._log("%s transferring to %s (ETA %.1fh)." % [j.name, d.name, j.busy_until - gs.clock])
	gs.changed.emit()

# ---------- Salvage ----------
func crew_ready(c: Dictionary) -> bool:
	return c.state == "idle" or (c.state == "cooldown" and gs.clock >= float(c.until))

func first_ready_crew():
	for c in crews:
		if crew_ready(c):
			return c
	return null

func find_crew(id: int):
	for c in crews:
		if c.id == id:
			return c
	return null

func crew_status(c: Dictionary) -> String:
	if c.state == "away":
		return "on a salvage run"
	if crew_ready(c):
		return "ready"
	return "cooling down (%.0fh)" % (float(c.until) - gs.clock)

func create_site(alert: Dictionary) -> bool:
	if crews.is_empty():
		return false
	site_counter += 1
	var power: float = alert.base_power
	sites.append({
		"id": site_counter, "scav": true,
		"city_name": alert.city_name, "pos": alert.pos, "area_type": alert.area_type,
		"kaiju_name": alert.kaiju_name, "power": power,
		"base_power": power * randf_range(0.7, 1.0),     # strength of a possible second kaiju
		"spawn_time": gs.clock, "expires": gs.clock + SITE_LIFETIME,
		"loot": _roll_loot(power), "state": "open", "attack": false,
		"assigned": null, "resolved": false, "crew_id": -1,
	})
	gs._log("Salvage site ready at %s: the remains of %s." % [alert.city_name, alert.kaiju_name])
	return true

func _roll_loot(power: float) -> Dictionary:
	var loot := {}
	loot["blood"] = randi_range(2, 5)
	loot["tissue"] = randi_range(1, 4)
	if randf() < 0.5 + (power - 0.8) * 0.3:
		loot["armour"] = randi_range(1, 2)
	if randf() < 0.4:
		loot["organs"] = randi_range(1, 2)
	if randf() < clampf(0.08 + (power - 0.8) * 0.25, 0.05, 0.35):
		loot["unique"] = 1
	return loot

func launch_crew_only(site: Dictionary, crew: Dictionary) -> void:
	if site.state != "open" or not crew_ready(crew):
		return
	site.state = "active"
	site.crew_id = crew.id
	site.attack = randf() < SECOND_ATTACK_CHANCE
	crew.state = "away"
	crew.until = gs.clock + SCAV_TIME_AWAY
	crew.site_id = site.id
	gs._log("%s sent to %s without an escort." % [crew.name, site.city_name])
	gs.changed.emit()

func launch_escorted(site: Dictionary, crew: Dictionary, j: Jaeger) -> void:
	if site.state != "open" or not crew_ready(crew):
		return
	site.state = "active"
	site.crew_id = crew.id
	site.attack = randf() < SECOND_ATTACK_CHANCE
	site.spawn_time = gs.clock
	crew.state = "away"
	crew.until = INF
	crew.site_id = site.id
	gs._log("%s will escort %s at %s." % [j.name, crew.name, site.city_name])
	if j.status == Jaeger.Status.ON_SITE:
		j.status = Jaeger.Status.FIGHTING
		j.target = site
		site.assigned = j
		gs.changed.emit()
		gs.start_arena_fight(j)
	else:
		gs.dispatch(j, site)

func _finish_crew(c: Dictionary) -> void:
	var site = null
	for s in sites:
		if s.id == c.site_id:
			site = s
	if site == null:
		c.state = "idle"
		return
	if site.attack:
		gs._log("%s was ambushed at %s by a second kaiju. The samples are lost." % [c.name, site.city_name])
		c.until = gs.clock + SCAV_COOLDOWN_FAIL
	else:
		_grant_loot(site)
		c.until = gs.clock + SCAV_COOLDOWN_OK
	c.state = "cooldown"
	c.site_id = -1
	site.state = "done"

func finish_escort(site: Dictionary, success: bool) -> void:
	var c = find_crew(int(site.crew_id))
	if success:
		_grant_loot(site)
	else:
		gs._log("The salvage run at %s failed. The samples are lost." % site.city_name)
	if c != null:
		c.state = "cooldown"
		c.until = gs.clock + (SCAV_COOLDOWN_OK if success else SCAV_COOLDOWN_FAIL)
		c.site_id = -1
	site.state = "done"
	site.assigned = null

func _grant_loot(site: Dictionary) -> void:
	var bits := []
	for k in site.loot:
		materials[k] = int(materials.get(k, 0)) + int(site.loot[k])
		bits.append("%d %s" % [int(site.loot[k]), MATERIALS[k].name])
	gs._log("Salvage recovered at %s: %s." % [site.city_name, ", ".join(bits)])
