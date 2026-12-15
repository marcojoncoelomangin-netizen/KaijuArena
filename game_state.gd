extends Node

signal changed

# ---------- Tuning ----------
const TRAVEL_SPEED := 10.0        # map units per hour
const KAIJU_GROWTH := 0.06        # power gained per hour unopposed
const KAIJU_CAP := 3.0            # power multiplier ceiling
const ALERT_EXPIRY := 36.0        # hours before an ignored kaiju wrecks the city
const REPAIR_COST := 3.0          # funds per repair point
const UNOPPOSED_DRAIN := 0.25     # confidence lost per hour per open alert
const INCOME := 300.0             # per day at 100% confidence
const RUSH_COST := 2.0
const RUSH_SPEED := 2.0
const MAX_BAY := 4
const BAY_SPEED_GAIN := 1.5
const PILOT_DEATH_CHANCE := 0.4   # chance a pilot still aboard dies when the Jaeger is destroyed
const BURNOUT_COST_MULT := 3.0        # overload damage costs this much more to repair
const OVERLOAD_AFTERMATH_HULL := 35.0 # hull cap after surviving an overload

const KAIJU_NAMES := [
	"Karaghul", "Mawtide", "Thornback", "Vorlith",
	"Skarnox", "Dreadfin", "Ashmaw", "Hollowspine", "Te Taniwha",
	"Gravemaw", "Riftclaw", "Blacktide", "Vexor", "Bloodwake",
	"Stormjaw", "Razorback", "Goremaw", "Abyssor", "Dreadnought",
	"Skulltide", "Mournfang", "Ironhide", "Grimscale", "Vorthak",
	"Nightmaw", "Ravager", "Thalgron", "Brinefang", "Cindervore",
	"Bonecrusher", "Voidspine", "Krakenfall", "Mordrake", "Riftmaw",
	"Scourge", "Gravemaw", "Terrorfin", "Wraithscale", "Duskclaw",
	"Blackjaw", "Frostmaw", "Hellbore", "Sunderback", "Ruinwake",
	"Deepstalker", "Carrion", "Vilethorn", "Ashenmaw", "Oblivion",
	"Raventhorn", "Dreadspire", "Murkfang", "Stormbreaker", "Gloomtide",
	"Thalassor", "Bloodspine", "Grimjaw", "Razorfin", "Wretch",
	"Colossus", "Malachor", "Vilewake", "Skullmaw", "Dreadscale",
	"Nightterror", "Basilisk", "Gravemantle", "Riftstalker", "Mawbreaker",
	"Tempest", "Abyssfang", "Rotmaw", "Harrowback", "Voidtide",
	"Shatterhorn", "Blackreef", "Fellwater", "Gorefin", "Doomspine",
	"Leviathan", "Sableclaw", "Mournscale", "Crawlmaw", "Terrorwake"
]
# bill_mult = collateral cost multiplier, reward_mult = payout multiplier
const AREA_TYPES := {
	"city":       {"label": "City",       "color": Color(0.95, 0.95, 0.8), "bill_mult": 1.5, "reward_mult": 1.0},
	"port":       {"label": "Port",       "color": Color(0.4, 0.8, 1.0),    "bill_mult": 1.0, "reward_mult": 1.2},
	"industrial": {"label": "Industrial", "color": Color(1.0, 0.65, 0.2),   "bill_mult": 1.2, "reward_mult": 1.5},
	"island":     {"label": "Island",     "color": Color(0.5, 1.0, 0.6),    "bill_mult": 0.5, "reward_mult": 0.8},
	"rural":      {"label": "Farmland",   "color": Color(0.85, 0.8, 0.35),  "bill_mult": 0.6, "reward_mult": 0.9},
}

const AREAS := {
	"sendai":     {"name": "Sendai Bay",      "type": "port",       "pos": Vector2(118, 28)},
	"osaka":      {"name": "Osaka Harbor",    "type": "city",       "pos": Vector2(102, 50)},
	"canton":     {"name": "Canton Harbor",   "type": "port",       "pos": Vector2(48, 78)},
	"hanoi":      {"name": "Hanoi Gulf",      "type": "city",       "pos": Vector2(22, 92)},
	"manila":     {"name": "Manila Bay",      "type": "city",       "pos": Vector2(65, 100)},
	"cebu":       {"name": "Cebu Strait",     "type": "island",     "pos": Vector2(72, 118)},
	"borneo":     {"name": "Borneo Refinery", "type": "industrial", "pos": Vector2(70, 132)},
	"jakarta":    {"name": "Jakarta Docks",   "type": "port",       "pos": Vector2(62, 152)},
	"moresby":    {"name": "Port Moresby",    "type": "city",       "pos": Vector2(122, 155)},
	"darwin":     {"name": "Darwin Outpost",  "type": "industrial", "pos": Vector2(95, 185)},
	"brisbane":   {"name": "Brisbane Sands",  "type": "city",       "pos": Vector2(148, 200)},
	"perth":      {"name": "Perth Coast",     "type": "port",       "pos": Vector2(48, 215)},
	"atoll":      {"name": "Coral Atoll",     "type": "island",     "pos": Vector2(185, 183)},
	"wellington": {"name": "Wellington",      "type": "city",       "pos": Vector2(192, 262)},
	"yangtze":    {"name": "Yangtze Farmland", "type": "rural",     "pos": Vector2(40, 40)},
	"mekong":     {"name": "Mekong Paddies",  "type": "rural",      "pos": Vector2(12, 104)},
	"murray":     {"name": "Murray Farmlands", "type": "rural",     "pos": Vector2(118, 230)},
}

# ---------- State ----------
var clock := 0.0
var funds := 500.0
var confidence := 70.0
var game_over := false
var game_over_reason := ""

var domes := {}
var cities := {}
var jaegers: Array[Jaeger] = []
var reserve_pilots: Array[Pilot] = []
var alerts: Array = []
var messages: Array[String] = []

var kaiju_db := {}                    # kaiju id -> persistent genome dictionary
var kaiju_counter := 0
var announced_species: Array = []
var pending_report := {}
var arena_kaiju: Node = null
var meltdown_kill := false

var next_alert_time := 0.0
var next_payday := 24.0
var alert_counter := 0

var eco: Economy
var life: PilotLife
var events: CampaignEvents
var last_summary := {}                # battle summary waiting to be shown on the command screen
var last_mission := {}                # what happened most recently, for contextual events

# ---------- Arena handoff ----------
var campaign_active := false
var arena_active := false
var arena_jaeger: Jaeger = null
var arena_power := 1.0
var arena_kaiju_name := "Kaiju"
var arena_scav := false
var arena_attack := false
var arena_genome := {}
var arena_boat_penalty := 0.0
var arena_map := ""                   # BattleMaps id for the current fight
var arena_weather := "clear"          # Weather.TYPES id for the current fight
var arena_wind := 0.0

func _ready() -> void:
	eco = Economy.new(self)
	life = PilotLife.new(self)
	events = CampaignEvents.new(self)

# Quick Fight has every feature; campaign fights need the research
func feature(id: String) -> bool:
	return (not arena_active) or eco.has_tech(id)

func start_arena_fight(j: Jaeger) -> void:
	if j.status != Jaeger.Status.FIGHTING or j.target == null:
		return
	j.link_pilots()
	arena_jaeger = j
	arena_scav = j.target.get("scav", false)
	arena_attack = j.target.get("attack", false)
	arena_power = float(j.target.base_power) if arena_scav else kaiju_power(j.target, clock)
	arena_kaiju_name = j.target.kaiju_name
	arena_boat_penalty = 0.0
	arena_genome = j.target.get("genome", {})
	if arena_genome.is_empty():                       # salvage sites and older alerts have none
		arena_genome = KaijuGenome.generate(arena_power, 0)
		arena_genome["name"] = j.target.kaiju_name
	BattleMaps.ensure(j.target)                       # older saves and salvage sites roll here
	arena_map = j.target.map
	arena_weather = j.target.weather
	arena_wind = float(j.target.wind_angle)
	arena_active = true
	get_tree().change_scene_to_file(Game.ARENA_SCENE)

func category_text(power: float) -> String:
	return ["I", "II", "III", "IV", "V"][clampi(int(power * 1.2), 0, 4)]

func finish_arena(won: bool, hull_left: float, outcome := "") -> void:
	var j: Jaeger = arena_jaeger
	var was_scav := arena_scav
	arena_active = false
	arena_scav = false
	arena_jaeger = null
	if j == null:
		arena_kaiju = null
		return
	if arena_boat_penalty > 0.0:
		confidence = maxf(confidence - arena_boat_penalty, 0.0)
		_log("Civilian and naval losses during the fight: confidence -%d." % int(arena_boat_penalty))
	arena_boat_penalty = 0.0

	# What the kaiju went through (health, damage types, abilities seen)
	pending_report = {}
	if not was_scav and arena_kaiju != null and is_instance_valid(arena_kaiju):
		pending_report = arena_kaiju.report()
	arena_kaiju = null

	var pl = get_tree().get_first_node_in_group("player")
	var meltdown: bool = outcome == "meltdown" or (pl != null and pl.get("exploded") == true)
	if pl != null and pl.get("crew") != null:
		pl.crew.finish_fight(won)
		life.capture_crew(pl.crew)
		for line in pl.crew.story:
			_log(line)
		_bury_kia(j)
		j.parts = pl.parts.duplicate()
		j.burnout += pl.overload_damage

		if meltdown:
			hull_left = 0.0
			won = false
			meltdown_kill = true
			_log("REACTOR MELTDOWN: %s was lost with both pilots aboard." % j.name)
		elif pl.overload_used and hull_left > 0.0:
			hull_left = minf(hull_left, OVERLOAD_AFTERMATH_HULL)
			var burn := 0.0
			for k in Jaeger.PART_IDS:
				var loss: float = minf(randf_range(25.0, 45.0), float(j.parts[k]))
				j.parts[k] = float(j.parts[k]) - loss
				burn += loss
			j.burnout += burn
			_log("%s survived the overload, but the reactor is scorched. Repairs will be severe and expensive." % j.name)
	if was_scav:
		_finish_scav(j, won, hull_left)
	else:
		resolve_fight(j, won, hull_left, outcome)
	if j.status != Jaeger.Status.DESTROYED and j.pilots.size() < 2:
		_refill_crew(j)
	meltdown_kill = false

# Pilots killed in the cockpit are gone whatever happens to the Jaeger
func _bury_kia(j: Jaeger) -> void:
	for p in j.pilots.duplicate():
		if p.kia:
			j.pilots.erase(p)
			confidence = maxf(confidence - 5.0, 0.0)
			_log("%s was killed in the cockpit of %s. Confidence -5." % [p.name, j.name])

# A surviving Jaeger short of pilots takes a reserve pilot, or a rookie if the pool is empty
func _refill_crew(j: Jaeger) -> void:
	while j.pilots.size() < 2:
		var p: Pilot
		if not reserve_pilots.is_empty():
			p = reserve_pilots.pop_front()
		else:
			p = Pilot.new()
		p.ejected = false
		j.pilots.append(p)
		p.log_event(life.day(), "Assigned to %s as a replacement pilot." % j.name)
		_log("%s is assigned to %s as a replacement pilot." % [p.name, j.name])
	j.link_pilots()           # a new pairing starts from its own drift
	
# ---------- New game ----------
func new_game() -> void:
	campaign_active = true
	arena_active = false
	arena_scav = false
	arena_jaeger = null
	arena_genome = {}
	arena_boat_penalty = 0.0
	clock = 0.0
	funds = 600.0
	confidence = 70.0
	game_over = false
	game_over_reason = ""
	alerts.clear()
	messages.clear()
	next_payday = 24.0
	next_alert_time = 14.0
	alert_counter = 0

	domes = {
		"TOKYO": {"name": "Shatterdome Tokyo", "pos": Vector2(110, 40), "repair_rate": 4.0, "fund": 150.0, "bay": 1},
		"TAUPO": {"name": "Shatterdome Taupo", "pos": Vector2(205, 250), "repair_rate": 3.0, "fund": 150.0, "bay": 1},
	}
	cities = AREAS.duplicate(true)

	jaegers.clear()
	for h in ["TOKYO", "TOKYO", "TAUPO"]:
		jaegers.append(Jaeger.make_random(h, domes[h].pos))

	reserve_pilots.clear()
	for j in jaegers:
		_assign_pilots(j)
	eco.reset()
	life.reset()
	events.reset()
	last_summary = {}
	last_mission = {}
	life.refresh_recruits(true)
	for j in jaegers:
		for p in j.pilots:
			p.log_event(1, "Assigned to %s." % j.name)

	kaiju_db.clear()
	kaiju_counter = 0
	pending_report = {}
	meltdown_kill = false
	announced_species.clear()
	for sid in KaijuGenome.SPECIES:
		if float(KaijuGenome.SPECIES[sid].get("unlock", 1.0)) <= 1.0:
			announced_species.append(sid)

	_spawn_alert()
	_log("Systems online. Breach activity detected.")
	changed.emit()

# ---------- Queries ----------
func open_alerts() -> Array:
	return alerts.filter(func(a): return not a.resolved)

func ready_jaegers() -> Array:
	return jaegers.filter(func(j): return j.status == Jaeger.Status.READY)

func pending_fights() -> Array:
	return jaegers.filter(func(j): return j.status == Jaeger.Status.FIGHTING)

func living_jaegers() -> Array:
	return jaegers.filter(func(j): return j.status != Jaeger.Status.DESTROYED)

func travel_speed(j: Jaeger) -> float:
	return TRAVEL_SPEED * j.speed_stat * (1.0 + j.bonus("travel_speed"))

func eta_hours(j: Jaeger, alert: Dictionary) -> float:
	return j.pos.distance_to(alert.pos) / travel_speed(j)

func kaiju_power(alert: Dictionary, at_time: float) -> float:
	var growth: float = minf(1.0 + KAIJU_GROWTH * (at_time - alert.spawn_time), KAIJU_CAP)
	return alert.base_power * growth

func clock_text() -> String:
	return "Day %d, %02d:00" % [int(clock / 24.0) + 1, int(clock) % 24]

# ---------- Player actions ----------
func dispatch(j: Jaeger, alert: Dictionary) -> void:
	if game_over or alert.assigned != null:
		return
	if j.status != Jaeger.Status.READY:
		if not can_scramble(j):
			return
		_pull_from_repair(j)
	j.from_pos = j.pos
	j.dest_pos = alert.pos
	j.depart_time = clock
	j.status = Jaeger.Status.DEPLOYING
	j.target = alert
	j.busy_until = clock + eta_hours(j, alert)
	alert.assigned = j
	_log("%s deployed to %s (ETA %.1fh)." % [j.name, alert.city_name, eta_hours(j, alert)])
	changed.emit()

func advance() -> void:
	if game_over or not pending_fights().is_empty() or not events.queue.is_empty():
		return
	for j in jaegers:
		if j.status == Jaeger.Status.ON_SITE:
			_send_home(j)          # no salvage decision was made: the Jaeger heads home
	var t := _next_event_time()
	var elapsed := t - clock
	confidence -= UNOPPOSED_DRAIN * elapsed * open_alerts().size()
	clock = t
	for kg in kaiju_db.values():
		if kg.status == "escaped":
			KaijuEvolution.heal(kg, elapsed)
	_check_new_species()
	eco.tick(elapsed)
	_rest_pilots(elapsed)
	life.rest(elapsed)
	_process_events()
	_retry_repairs()
	life.refresh_recruits()
	events.tick(elapsed)
	_check_game_over()
	changed.emit()

func auto_resolve(j: Jaeger) -> void:
	var alert: Dictionary = j.target
	var power := kaiju_power(alert, clock)
	var ratio := j.effective_strength() / (power * 100.0)
	var win_chance := clampf(0.5 + (ratio - 1.0) * 0.6 + j.bonus("resolve_chance"), 0.05, 0.95)
	var won := randf() < win_chance
	var damage := randf_range(20.0, 45.0) * power * (0.8 if won else 2.0)
	_log("Auto-resolve: %s vs kaiju x%.2f (win chance %d%%)." % [j.name, power, int(win_chance * 100)])
	if j.hull - damage <= 0.0 and j.pilots.size() == 2 and eco.has_tech("ejection"):
		_auto_eject(j)
	_auto_part_damage(j, damage)
	pending_report = _synthetic_report(j, alert, won)
	resolve_fight(j, won, j.hull - damage)

func _auto_part_damage(j: Jaeger, amount: float) -> void:
	var ids: Array = Jaeger.PART_IDS.duplicate()
	ids.shuffle()
	for k in ids.slice(0, 3):
		j.parts[k] = maxf(float(j.parts[k]) - amount * randf_range(0.3, 0.9), 0.0)

# The arena calls this too, so playing and auto-resolving share all consequences.
func resolve_fight(j: Jaeger, won: bool, hull_left: float, outcome := "") -> void:
	var rep := pending_report
	pending_report = {}
	
	var alert: Dictionary = j.target
	life.open_summary(j, alert, won, outcome)
	_summary_report_lines(rep)
	j.hull = clampf(hull_left, 0.0, 100.0)
	var hours_open: float = clock - alert.spawn_time

	if won:
		alert.resolved = true
		j.kills += 1
		var bonus: float = clampf(8.0 - hours_open * 0.3, 1.0, 8.0) * (1.0 + j.bonus("renown"))
		var atype: Dictionary = AREA_TYPES[alert.area_type]
		var bill: float = hours_open * 10.0 * alert.base_power * atype.bill_mult
		confidence = minf(confidence + bonus, 100.0)
		funds += 150.0 * alert.base_power * atype.reward_mult - bill
		_log("%s killed the kaiju at %s. Confidence +%d." % [j.name, alert.city_name, int(bonus)])
	else:
		alert.assigned = null
		if outcome == "escaped":
			_log("The kaiju at %s escaped into the ocean before %s could finish it." % [alert.city_name, j.name])
		elif outcome == "crew_lost":
			_log("%s went silent at %s with no pilot left alive. The kaiju is still loose." % [j.name, alert.city_name])
		else:
			_log("%s failed to stop the kaiju at %s!" % [j.name, alert.city_name])

	if j.hull <= 0.0:
		j.status = Jaeger.Status.DESTROYED
		confidence = maxf(confidence - 15.0, 0.0)
		_log("%s HAS BEEN DESTROYED. Confidence -15." % j.name)
		_resolve_pilot_fates(j)
		j.pilots.clear()
	else:
		for p in j.pilots:
			p.ejected = false
		_award_xp(j, won, alert)
		if won and eco.create_site(alert):
			j.status = Jaeger.Status.ON_SITE
			_log("%s holds position at %s. Decide on salvage before advancing time." % [j.name, alert.city_name])
		else:
			_send_home(j)
	_update_kaiju(alert, j, won, outcome, rep)
	j.target = null
	life.close_summary(j, j.hull)

	_check_game_over()
	changed.emit()

# What the kaiju did, for the battle summary
func _summary_report_lines(rep: Dictionary) -> void:
	if rep.is_empty() or life._open.is_empty():
		return
	var lines: Array = life._open.lines
	if int(rep.get("crit_hits", 0)) > 0:
		lines.append("Weak points hit: %d." % int(rep.crit_hits))
	var specials: Array = rep.get("specials", [])
	if not specials.is_empty():
		lines.append("Kaiju abilities seen: %s." % ", ".join(specials))
	if rep.get("fled", false):
		lines.append("The kaiju broke off and fled into the sea.")

func _send_home(j: Jaeger) -> void:
	j.from_pos = j.pos
	j.dest_pos = domes[j.home].pos
	j.depart_time = clock
	j.status = Jaeger.Status.RETURNING
	j.busy_until = clock + j.pos.distance_to(domes[j.home].pos) / travel_speed(j)
	_log("%s returning to %s with %d%% hull." % [j.name, domes[j.home].name, int(j.hull)])

# ---------- Salvage escort results ----------
func _finish_scav(j: Jaeger, success: bool, hull_left: float) -> void:
	var site: Dictionary = j.target
	life.open_summary(j, site, success, "", true)
	j.hull = clampf(hull_left, 0.0, 100.0)
	eco.finish_escort(site, success)
	if j.hull <= 0.0:
		j.status = Jaeger.Status.DESTROYED
		confidence = maxf(confidence - 15.0, 0.0)
		_log("%s HAS BEEN DESTROYED on the salvage run. Confidence -15." % j.name)
		_resolve_pilot_fates(j)
		j.pilots.clear()
	else:
		for p in j.pilots:
			p.ejected = false
			var levels := p.add_xp(40.0)
			life.note_xp(p, 40.0, levels)
		_send_home(j)
	j.target = null
	life.close_summary(j, j.hull)
	_check_game_over()
	changed.emit()

func auto_resolve_scav(j: Jaeger) -> void:
	var site: Dictionary = j.target
	var success := true
	var damage := 0.0
	if site.attack:
		var ratio := j.effective_strength() / (float(site.base_power) * 100.0)
		var chance := clampf(0.5 + (ratio - 1.0) * 0.6 + j.bonus("resolve_chance"), 0.05, 0.95)
		success = randf() < chance
		damage = randf_range(15.0, 35.0) * float(site.base_power) * (0.8 if success else 1.8)
		_log("Escort auto-resolve: %s vs a second kaiju (%d%% chance)." % [j.name, int(chance * 100)])
		if j.hull - damage <= 0.0 and j.pilots.size() == 2 and eco.has_tech("ejection"):
			_auto_eject(j)
		_auto_part_damage(j, damage)
	_finish_scav(j, success, j.hull - damage)

# ---------- Time and events ----------
func _next_event_time() -> float:
	var t := minf(next_alert_time, next_payday)
	for j in jaegers:
		if j.status in [Jaeger.Status.DEPLOYING, Jaeger.Status.RETURNING,
				Jaeger.Status.REPAIRING, Jaeger.Status.TRANSFERRING]:
			t = minf(t, j.busy_until)
	for a in open_alerts():
		if a.assigned == null:
			t = minf(t, a.spawn_time + ALERT_EXPIRY)
	t = minf(t, eco.next_event_time())
	return t

func _process_events() -> void:
	const EPS := 0.001
	for j in jaegers:
		match j.status:
			Jaeger.Status.DEPLOYING:
				if j.busy_until <= clock + EPS:
					j.status = Jaeger.Status.FIGHTING
					j.pos = j.target.pos
					_log("%s has reached %s. Kaiju power x%.2f." % [
						j.name, j.target.city_name, kaiju_power(j.target, clock)])
			Jaeger.Status.RETURNING:
				if j.busy_until <= clock + EPS:
					j.pos = domes[j.home].pos
					_begin_repair(j)
			Jaeger.Status.REPAIRING:
				if j.busy_until <= clock + EPS:
					j.hull = 100.0
					j.reset_parts()
					j.burnout = 0.0
					j.rush = false
					j.status = Jaeger.Status.READY
					_log("%s is repaired and ready." % j.name)
			Jaeger.Status.TRANSFERRING:
				if j.busy_until <= clock + EPS:
					j.home = j.transfer_to
					j.pos = domes[j.home].pos
					j.transfer_to = ""
					j.status = Jaeger.Status.READY
					_log("%s arrived at %s." % [j.name, domes[j.home].name])

	eco.process()

	for a in open_alerts():
		if a.assigned == null and clock + EPS >= a.spawn_time + ALERT_EXPIRY:
			a.resolved = true
			confidence = maxf(confidence - 20.0, 0.0)
			_log("%s was devastated. No response arrived. Confidence -20." % a.city_name)
			var kg: Dictionary = kaiju_db.get(int(a.get("kid", -1)), {})
			if not kg.is_empty():
				kg.intelligence = minf(float(kg.intelligence) + 0.04, 1.0)
				_hist(kg, "ravaged %s unopposed" % a.city_name)
				_withdraw(a, kg, "after ravaging %s" % a.city_name, 0.0)

	if clock + EPS >= next_alert_time:
		_spawn_alert()
		next_alert_time = clock + randf_range(8.0, 20.0) / sqrt(threat_level())

	if clock + EPS >= next_payday:
		var pay := INCOME * confidence / 100.0
		funds += pay
		next_payday += 24.0
		_log("Government funding received: %d." % int(pay))
		eco.daily()
		for jg in living_jaegers():
			if jg.illegal and randf() < 0.08:
				confidence = maxf(confidence - 6.0, 0.0)
				_log("AUDIT: inspectors found the unlicensed %s. Confidence -6." % jg.name)

# ---------- Repairs ----------
func _begin_repair(j: Jaeger) -> void:
	if j.repair_points() <= 0.01:
		j.status = Jaeger.Status.READY
		_log("%s is back at %s." % [j.name, domes[j.home].name])
		return
	j.status = Jaeger.Status.AWAITING_FUNDS
	_try_start_repair(j)
	if j.status == Jaeger.Status.AWAITING_FUNDS:
		_log("%s needs %d for repairs but %s only has %d." % [
			j.name, int(repair_cost(j)), domes[j.home].name, int(domes[j.home].fund)])

func repair_cost(j: Jaeger) -> float:
	var base: float = j.repair_points() * REPAIR_COST
	base += minf(j.burnout, j.part_missing()) * Jaeger.PART_REPAIR_WEIGHT * REPAIR_COST * (BURNOUT_COST_MULT - 1.0)
	var c: float = base * maxf(1.0 + j.bonus("repair_cost"), 0.3)
	return c * RUSH_COST if j.rush else c

func repair_hours(j: Jaeger) -> float:
	var rate: float = domes[j.home].repair_rate * (1.0 + j.bonus("repair_speed"))
	if j.rush:
		rate *= RUSH_SPEED
	return j.repair_points() / rate

func _try_start_repair(j: Jaeger) -> void:
	var d: Dictionary = domes[j.home]
	var cost := repair_cost(j)
	if d.fund < cost:
		return
	d.fund -= cost
	j.repair_from = j.hull
	j.repair_start = clock
	j.repair_paid = cost
	j.repair_from_parts = j.parts.duplicate()
	j.status = Jaeger.Status.REPAIRING
	j.busy_until = clock + repair_hours(j)
	_log("%s repairing at %s (%.1fh, cost %d%s)." % [
		j.name, d.name, j.busy_until - clock, int(cost), ", RUSH" if j.rush else ""])

func _retry_repairs() -> void:
	for j in jaegers:
		if j.status == Jaeger.Status.AWAITING_FUNDS:
			_try_start_repair(j)

# ---------- Scrambling unrepaired Jaegers ----------
func scrambleable_jaegers() -> Array:
	return jaegers.filter(func(j): return can_scramble(j))

func can_scramble(j: Jaeger) -> bool:
	return j.status == Jaeger.Status.REPAIRING or j.status == Jaeger.Status.AWAITING_FUNDS

func repair_progress(j: Jaeger) -> float:
	var span := j.busy_until - j.repair_start
	if span <= 0.0:
		return 1.0
	return clampf((clock - j.repair_start) / span, 0.0, 1.0)

func scramble_hull(j: Jaeger) -> float:
	if j.status == Jaeger.Status.REPAIRING:
		return j.repair_from + (100.0 - j.repair_from) * repair_progress(j)
	return j.hull

func _pull_from_repair(j: Jaeger) -> void:
	var d: Dictionary = domes[j.home]
	if j.status == Jaeger.Status.REPAIRING:
		var p := repair_progress(j)
		j.hull = scramble_hull(j)
		if not j.repair_from_parts.is_empty():
			for k in Jaeger.PART_IDS:
				var f: float = j.repair_from_parts[k]
				j.parts[k] = f + (100.0 - f) * p
		j.burnout *= (1.0 - p)
		var refund := j.repair_paid * (1.0 - p)
		d.fund += refund
		_log("%s scrambled mid-repair at %d%% hull (refunded %d)." % [j.name, int(j.hull), int(refund)])
	else:
		_log("%s scrambled unrepaired at %d%% hull." % [j.name, int(j.hull)])
	j.rush = false
	j.status = Jaeger.Status.READY

# ---------- Funding actions ----------
func transfer(dome_id: String, amount: float) -> void:
	var d: Dictionary = domes[dome_id]
	if amount > 0.0 and funds < amount:
		return
	if amount < 0.0 and d.fund < -amount:
		return
	funds -= amount
	d.fund += amount
	_retry_repairs()
	changed.emit()

func bay_cost(dome_id: String) -> float:
	return 150.0 * domes[dome_id].bay

func upgrade_bay(dome_id: String) -> void:
	var d: Dictionary = domes[dome_id]
	var cost := bay_cost(dome_id)
	if d.bay >= MAX_BAY or d.fund < cost:
		return
	d.fund -= cost
	d.bay += 1
	d.repair_rate += BAY_SPEED_GAIN
	_log("%s repair bay upgraded to level %d." % [d.name, d.bay])
	changed.emit()

func toggle_rush(j: Jaeger) -> void:
	if j.status != Jaeger.Status.RETURNING and j.status != Jaeger.Status.AWAITING_FUNDS:
		return
	j.rush = not j.rush
	if j.status == Jaeger.Status.AWAITING_FUNDS:
		_try_start_repair(j)
	changed.emit()

# ---------- Pilots ----------
func _assign_pilots(j: Jaeger) -> void:
	j.pilots.clear()
	j.pilots.append(Pilot.new())
	j.pilots.append(Pilot.new())
	j.link_pilots()

# New Jaegers take pilots from the reserve pool first
func staff_jaeger(j: Jaeger) -> void:
	j.pilots.clear()
	while j.pilots.size() < 2:
		if not reserve_pilots.is_empty():
			var p: Pilot = reserve_pilots.pop_front()
			p.ejected = false
			j.pilots.append(p)
		else:
			j.pilots.append(Pilot.new())
	j.link_pilots()
	for p in j.pilots:
		p.log_event(life.day(), "Assigned to %s." % j.name)

func pick_trait(p: Pilot, id: String) -> void:
	if not p.take_trait(id):
		return
	p.log_event(life.day(), "Learned %s." % Pilot.TRAITS[id].name)
	_log("%s gained %s." % [p.name, Pilot.TRAITS[id].name])
	changed.emit()

func pick_prestige(p: Pilot, id: String) -> void:
	if not p.take_prestige(id):
		return
	p.log_event(life.day(), "Earned the Prestige trait %s." % Pilot.PRESTIGE_TRAITS[id].name)
	_log("%s earned the Prestige trait %s." % [p.name, Pilot.PRESTIGE_TRAITS[id].name])
	changed.emit()

func pending_picks_total() -> int:
	var n := 0
	for p in life.all_pilots():
		n += p.pending_picks
		if p.prestige_unlocked and p.prestige == "":
			n += 1
	for j in living_jaegers():
		if not life.pending_veteran(j).is_empty():
			n += 1
	return n

func _award_xp(j: Jaeger, won: bool, alert: Dictionary) -> void:
	var base: float = 70.0 + 40.0 * alert.base_power if won else 25.0
	var amount: float = base * (1.0 + j.bonus("xp_gain"))
	if j.pilots.size() == 2:
		var a: Pilot = j.pilots[0]
		var b: Pilot = j.pilots[1]
		var bond_avg := (a.bond + b.bond) * 0.5
		var gain: float = (5.0 if won else 2.0) + (bond_avg - 50.0) * 0.08
		if gain > 0.0:
			gain *= 1.0 + (a.own_bonus("drift_growth") + b.own_bonus("drift_growth")) * 0.5
			if Pilot.has_tag(a, b, "friends"):
				gain += 1.0
			if Pilot.has_tag(a, b, "romance"):
				gain += 2.0
		j.drift = clampf(j.drift + gain, 0.0, 100.0)
	for p in j.pilots:
		var mine := life.xp_share(p, amount)
		var levels := p.add_xp(mine)
		life.note_xp(p, mine, levels)
		if levels > 0:
			_log("%s reached level %d.%s" % [p.name, p.level,
				" Trait choice available!" if p.pending_picks > 0 else ""])

func _resolve_pilot_fates(j: Jaeger) -> void:
	for p in j.pilots:
		if meltdown_kill:
			confidence = maxf(confidence - 5.0, 0.0)
			_log("%s was killed in the reactor meltdown. Confidence -5." % p.name)
			life.note_fate(p, true)
			continue
		var was_ejected: bool = p.ejected
		var guard := clampf(p.own_bonus("head_protection"), 0.0, 0.9)
		if not was_ejected and randf() < PILOT_DEATH_CHANCE * (1.0 - guard):
			confidence = maxf(confidence - 5.0, 0.0)
			_log("%s was killed when %s went down. Confidence -5." % [p.name, j.name])
			life.note_fate(p, true)
		else:
			life.note_fate(p, false)
			p.ejected = false
			p.partner_uid = ""
			reserve_pilots.append(p)
			p.log_event(life.day(), "Survived the loss of %s." % j.name)
			_log("%s survived%s." % [p.name, " by ejecting" if was_ejected else ""])

func _auto_eject(j: Jaeger) -> void:
	var a := j.pilots[0]
	var b := j.pilots[1]
	var who := a if a.eject_inclination() >= b.eject_inclination() else b
	var other := b if who == a else a
	who.ejected = true
	other.remember("abandoned", who.name, -8.0)
	_log("%s ejected before the Jaeger fell. %s remembers it." % [who.name, other.name])

func _rest_pilots(hours: float) -> void:
	for j in living_jaegers():
		if j.status in [Jaeger.Status.READY, Jaeger.Status.REPAIRING, Jaeger.Status.AWAITING_FUNDS]:
			for p in j.pilots:
				p.fatigue = maxf(p.fatigue - 1.5 * hours, 0.0)
	for p in reserve_pilots:
		p.fatigue = maxf(p.fatigue - 1.5 * hours, 0.0)

# ---------- Alerts ----------
func _spawn_alert() -> void:
	alert_counter += 1
	var busy := []
	for a in open_alerts():
		busy.append(a.city)
	var free: Array = cities.keys().filter(func(cid): return not busy.has(cid))
	if free.is_empty():
		return

	var g := {}
	var power := 1.0
	var is_return := false
	var due := _due_kaiju()
	if not due.is_empty() and randf() < 0.75:
		g = due.pick_random()
		is_return = true
		var last: String = g.area
		var elsewhere: Array = free.filter(func(cid): return cid != last)
		if not elsewhere.is_empty():
			free = elsewhere                       # it strikes somewhere new
		power = float(g.base_power) * (1.0 + 0.06 * float(g.escapes))
	else:
		power = minf(randf_range(0.8, 1.5) * (1.0 + (threat_level() - 1.0) * 0.3), 2.4)
		kaiju_counter += 1
		g = KaijuGenome.generate(power, kaiju_counter, "", "", threat_level())
		g["base_power"] = power
		g["status"] = "active"
		g["area"] = ""
		g["return_at"] = 0.0
		kaiju_db[kaiju_counter] = g

	var id: String = free.pick_random()
	var area: Dictionary = cities[id]
	g.status = "active"
	g.area = id
	var alert := {
		"id": alert_counter,
		"city": id,
		"city_name": area.name,
		"area_type": area.type,
		"pos": area.pos,
		"spawn_time": clock,
		"base_power": power,
		"kaiju_name": g.name,
		"kid": g.id,
		"genome": g,
		"assigned": null,
		"resolved": false,
	}
	BattleMaps.ensure(alert)                          # battlefield and forecast are fixed per mission
	alerts.append(alert)
	if is_return:
		_log("RETURN: %s \"%s\" is back and makes landfall at %s (%s)!" % [
			g.designation, g.name, alert.city_name, AREA_TYPES[area.type].label])
		for n in KaijuEvolution.on_return(g, threat_level()):
			_log("Analysis of %s: %s" % [g.designation, n])
	else:
		_log("ALERT: %s makes landfall at %s (%s)!" % [
			alert.kaiju_name, alert.city_name, AREA_TYPES[area.type].label])


# ---------- Game over and log ----------
func _check_game_over() -> void:
	if game_over:
		return
	if confidence <= 0.0:
		game_over = true
		game_over_reason = "Government confidence collapsed. The Jaeger program is cancelled."
	elif living_jaegers().is_empty():
		game_over = true
		game_over_reason = "Every Jaeger has been destroyed."

func _log(text: String) -> void:
	messages.push_front("[%s] %s" % [clock_text(), text])
	if messages.size() > 40:
		messages.pop_back()

# ---------- Persistent kaiju ----------
func threat_level() -> float:
	var t := 1.0 + clock / 24.0 * 0.04
	var dead := 0
	for g in kaiju_db.values():
		t += float(g.escapes) * 0.06 + float(g.mutations.size()) * 0.03
		if g.status == "dead":
			dead += 1
	return clampf(t - dead * 0.015, 1.0, 3.5)

func threat_label() -> String:
	var t := threat_level()
	if t < 1.15: return "LOW"
	if t < 1.5: return "ELEVATED"
	if t < 2.0: return "HIGH"
	if t < 2.6: return "SEVERE"
	return "CRITICAL"

func _check_new_species() -> void:
	var t := threat_level()
	for sid in KaijuGenome.SPECIES:
		if t >= float(KaijuGenome.SPECIES[sid].get("unlock", 1.0)) and not announced_species.has(sid):
			announced_species.append(sid)
			_log("INTEL: a new kaiju species has emerged: %s class. Threat level x%.2f." % [
				KaijuGenome.SPECIES[sid].label, t])

func _due_kaiju() -> Array:
	return kaiju_db.values().filter(func(g): return g.status == "escaped" and clock >= float(g.return_at))

func _hist(g: Dictionary, text: String) -> void:
	g.history.append("Day %d: %s" % [int(clock / 24.0) + 1, text])
	if g.history.size() > 12:
		g.history.pop_front()

func _update_kaiju(alert: Dictionary, j: Jaeger, won: bool, outcome: String, rep: Dictionary) -> void:
	var kid: int = int(alert.get("kid", -1))
	if not kaiju_db.has(kid):
		return
	var g: Dictionary = kaiju_db[kid]
	g.encounters = int(g.encounters) + 1
	g.intelligence = minf(float(g.intelligence) + 0.06, 1.0)
	for a in rep.get("attacks", []):
		if not g.observed.has(a):
			g.observed.append(a)
	for sname in rep.get("specials", []):
		if not g.observed.has(sname):
			g.observed.append(sname)

	if won:
		g.status = "dead"
		_hist(g, "killed by %s at %s" % [j.name, alert.city_name])
		return

	var dmg: Dictionary = rep.get("damage", {})
	var hf: float = float(rep.get("health_frac", g.health_frac))
	g.health_frac = clampf(hf, 0.05, 1.0)
	var notes: Array = KaijuEvolution.adapt(g, dmg)
	notes.append_array(KaijuEvolution.roll_injuries(g, hf, int(rep.get("crit_hits", 0)), dmg))
	for n in notes:
		_log("Analysis of %s: %s." % [g.designation, n])

	if j.hull <= 0.0:
		g.kills = int(g.kills) + 1
		_hist(g, "destroyed %s at %s" % [j.name, alert.city_name])
		_withdraw(alert, g, "after destroying %s" % j.name, 10.0)
	elif outcome == "escaped":
		_hist(g, "escaped %s at %d%% health" % [j.name, int(hf * 100.0)])
		_withdraw(alert, g, "into the ocean", 4.0)
	else:
		_hist(g, "fought %s at %s and was driven back" % [j.name, alert.city_name])

# The kaiju leaves the encounter, heals, and returns later somewhere else
func _withdraw(alert: Dictionary, g: Dictionary, how: String, collateral: float) -> void:
	alert.resolved = true
	alert.assigned = null
	g.status = "escaped"
	g.area = alert.city
	var note := KaijuEvolution.note_escape(g)
	g.return_at = clock + randf_range(20.0, 50.0) / (1.0 + float(g.intelligence) * 0.3)
	var cost := ""
	if collateral > 0.0:
		confidence = maxf(confidence - collateral, 0.0)
		cost = " Confidence -%d." % int(collateral)
	_log("%s \"%s\" withdrew %s at %d%% health. It will be back.%s" % [
		g.designation, g.name, how, int(float(g.health_frac) * 100.0), cost])
	if note != "":
		_log("Analysis of %s: %s." % [g.designation, note])

# Auto-resolve has no arena, so invent a plausible report from the Jaeger's loadout
func _synthetic_report(j: Jaeger, alert: Dictionary, won: bool) -> Dictionary:
	var dmg := {}
	var kinds := {"fist": "punch", "plasma": "plasma", "sword": "blade"}
	for w in [j.weapon_l, j.weapon_r]:
		var k: String = kinds.get(w, "punch")
		dmg[k] = float(dmg.get(k, 0.0)) + 0.18
	var specials := {"laser": "beam", "dragon": "fire", "warmachine": "cannon"}
	if specials.has(j.special):
		dmg[specials[j.special]] = 0.2
	var gen: Dictionary = alert.get("genome", {})
	var atk: Array = gen.get("attacks", ["slam"]).duplicate()
	atk.shuffle()
	return {"health_frac": 0.0 if won else randf_range(0.3, 0.9), "damage": dmg,
		"crit_hits": 0, "attacks": atk.slice(0, 2), "specials": []}
