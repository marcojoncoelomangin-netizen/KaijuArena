class_name PilotLife
extends RefCounted

# Pilot development between and after fights: battle summaries, progression unlocks,
# downtime activities, relationships and recruitment. Owned by GameState (like Economy).

const VETERAN_DRIFT := 85.0
const PRESTIGE_DRIFT := 99.5           # "100%" with a little float tolerance
const KILLS_TOGETHER := 10
const RECRUIT_REFRESH := 48.0          # hours between new recruit boards

const ACTIVITIES := {
	"training":     {"name": "Joint training", "kind": "pair", "cost": 20.0,
		"desc": "Drift +2-4 and weapon skill for both. Tiring; tired or unhappy pilots may refuse."},
	"simulation":   {"name": "Drift simulation", "kind": "pair", "cost": 45.0,
		"desc": "Drift +3-6 and a little solo skill. Works best when neither is afraid."},
	"conversation": {"name": "Conversation", "kind": "pair", "cost": 0.0,
		"desc": "Free. Can bring them closer, or turn into an argument if they clash."},
	"meal":         {"name": "Shared meal", "kind": "pair", "cost": 10.0,
		"desc": "Relationship and mood up, a little rest."},
	"date":         {"name": "Date", "kind": "pair", "cost": 30.0, "min_affinity": 65.0,
		"desc": "Needs Friendly+ (65). Big boost if it goes well; awkward if it doesn't."},
	"drills":       {"name": "Solo drills", "kind": "single", "cost": 15.0,
		"desc": "Solo piloting skill +4-7. Tiring."},
	"range":        {"name": "Weapon range", "kind": "single", "cost": 15.0,
		"desc": "Practice with their Jaeger's equipped weapons."},
	"leave":        {"name": "Shore leave", "kind": "single", "cost": 25.0,
		"desc": "Fatigue -30, fear down, mood up."},
}

var gs: Node
var recruits: Array = []                # [{"pilot": Pilot, "price": float, "tier": String}]
var next_recruit_refresh := 0.0
var fight_info := {}                    # captured from the arena crew for the next summary
var _open := {}                         # summary being assembled

func _init(g: Node) -> void:
	gs = g

func reset() -> void:
	recruits.clear()
	next_recruit_refresh = 0.0
	fight_info = {}
	_open = {}

func day() -> int:
	return int(gs.clock / 24.0) + 1

# ---------- Battle summary ----------
# Called from the arena with the live crew before campaign resolution starts
func capture_crew(crew: Crew) -> void:
	fight_info = {
		"played": true,
		"pilots": crew.pilots.duplicate(),
		"stats": crew.stats.duplicate(true),
		"uses": crew.weapon_uses.duplicate(true),
		"ejected_idx": crew.ejected_idx,
		"killed": crew.killed.duplicate(),
		"damage_taken": crew.damage_taken,
		"special_damage": crew.special_damage,
		"story": Array(crew.story).duplicate(),
		"peak_strain": crew.peak_strain,
	}

func open_summary(j: Jaeger, alert: Dictionary, won: bool, outcome: String, escort := false) -> void:
	var info := fight_info
	fight_info = {}
	var played: bool = info.get("played", false)
	var roster: Array = info.get("pilots", j.pilots.duplicate())
	var rows := []
	for i in roster.size():
		var p: Pilot = roster[i]
		var st: Dictionary = info.stats[i] if played else {}
		var status := "Aboard"
		if p.kia:
			status = "Killed in action"
		elif p.ejected:
			status = "Ejected"
		rows.append({"pilot": p, "seat": "Left" if i == 0 else "Right", "status": status,
			"swings": int(st.get("swings", 0)), "hits": int(st.get("hits", 0)),
			"damage": float(st.get("damage", 0.0)), "crits": int(st.get("crits", 0)),
			"peak_fear": float(st.get("peak_fear", 0.0)), "xp": 0.0, "levels": 0,
			"level_before": p.level, "notes": []})
	var title := "VICTORY" if won else "DEFEAT"
	if escort:
		title = "SALVAGE COMPLETE" if won else "SALVAGE FAILED"
	elif outcome == "escaped":
		title = "KAIJU ESCAPED"
	elif outcome == "crew_lost":
		title = "CREW LOST"
	elif outcome == "meltdown":
		title = "REACTOR MELTDOWN"
	_open = {
		"title": title, "won": won, "outcome": outcome, "escort": escort, "played": played,
		"jaeger": j.name, "where": str(alert.get("city_name", "")),
		"kaiju": str(alert.get("kaiju_name", "the kaiju")),
		"drift_before": j.drift, "rows": rows, "lines": Array(info.get("story", [])),
		"damage_taken": float(info.get("damage_taken", 0.0)), "uses": info.get("uses", [{}, {}]),
		"unlocks": [], "hull_before": j.hull,
	}

func note_xp(p: Pilot, amount: float, levels: int) -> void:
	var r := _row(p)
	if r.is_empty():
		return
	r.xp += amount
	r.levels += levels

func note_fate(p: Pilot, killed: bool) -> void:
	var r := _row(p)
	if not r.is_empty():
		r.status = "Killed when the Jaeger fell" if killed else ("Survived (ejected)" if p.ejected else "Survived the loss")

func _row(p: Pilot) -> Dictionary:
	if _open.is_empty():
		return {}
	for r in _open.rows:
		if r.pilot == p:
			return r
	return {}

# Individual XP: everyone gets the mission share, the pilot who did more of the damage gets a bit extra
func xp_share(p: Pilot, base: float) -> float:
	var r := _row(p)
	if r.is_empty() or not _open.played:
		return base
	var total := 0.0
	for x in _open.rows:
		total += float(x.damage)
	var share := float(r.damage) / total if total > 0.0 else 0.5
	var mult := 0.85 + 0.3 * share
	if r.status == "Ejected":
		mult *= 0.6
	return base * mult

func close_summary(j: Jaeger, hull_left: float) -> void:
	if _open.is_empty():
		return
	var s := _open
	_open = {}
	var won: bool = s.won
	var d := day()
	var living := []
	for r in s.rows:
		var p: Pilot = r.pilot
		if p.kia or r.status.begins_with("Killed"):
			continue
		living.append(r)
		if not s.played:
			p.fights += 1
			p.fatigue = minf(p.fatigue + 10.0 * (1.0 - clampf(p.own_bonus("fatigue_resist"), 0.0, 0.9)), 100.0)
		# Mood and lingering fear
		var aboard: bool = r.status == "Aboard"
		if won:
			p.shift_mood(8.0 + (4.0 if p.personality in ["ambitious", "heroic"] else 0.0))
			if aboard and not s.escort:
				p.kills += 1
		else:
			p.shift_mood(-10.0 if s.outcome != "escaped" else -5.0)
		var rough: bool = hull_left < 35.0 or not won or float(r.peak_fear) > 60.0
		if rough:
			p.scare(randf_range(10.0, 22.0))
		else:
			p.fear = maxf(p.fear - 5.0, 0.0)
		# Weapon skill grows with what they actually used
		var seat := 0 if r.seat == "Left" else 1
		var uses: Dictionary = s.uses[seat] if s.played and s.uses.size() > seat else {}
		if uses.is_empty():
			for w in [j.weapon_l, j.weapon_r, j.special]:
				if w != "":
					uses[w] = 3
		for w in uses:
			p.train_weapon(w, minf(float(uses[w]) * 0.5, 8.0))
		var verdict := "victory" if won else "defeat"
		p.log_event(d, "%s vs %s at %s (%s), %d XP." % [s.jaeger, s.kaiju, s.where, verdict, int(r.xp)])
		if r.levels > 0:
			r.notes.append("Reached level %d!" % p.level)
			p.log_event(d, "Promoted to level %d." % p.level)
		if p.pending_picks > 0:
			r.notes.append("Trait choice ready")

	# KIA: partners and the whole roster feel it
	for r in s.rows:
		var dead: Pilot = r.pilot
		if not (dead.kia or r.status.begins_with("Killed")):
			continue
		for other in living:
			var q: Pilot = other.pilot
			var close := q.affinity(dead) if q.relations.has(dead.uid) else 50.0
			q.shift_mood(-15.0 - close * 0.25)
			q.scare(15.0 + close * 0.2)
			q.log_event(d, "Lost %s in the cockpit." % dead.name)

	# The pair: shared missions and danger bring them together
	if living.size() == 2 and j.pilots.size() == 2:
		var a: Pilot = j.pilots[0]
		var b: Pilot = j.pilots[1]
		var both_aboard: bool = living[0].status == "Aboard" and living[1].status == "Aboard"
		var ra := a.relation(b)
		var rb := b.relation(a)
		ra.fights += 1
		rb.fights += 1
		if won and both_aboard and not s.escort:
			ra.kills += 1
			rb.kills += 1
			if int(ra.kills) == 1:
				Pilot.add_shared_memory(a, b, "Their first kill together, at %s." % s.where)
		Pilot.bond_change(a, b, 3.0 if won else 1.0)
		if hull_left < 35.0 and both_aboard:
			Pilot.bond_change(a, b, 4.0)
			s.lines.append("%s and %s came through a close call together." % [a.name, b.name])
			Pilot.add_shared_memory(a, b, "Came through a close call at %s together." % s.where)
		# A close relationship lifts them after a win
		if won and a.relation_kind(b) in ["friend", "dating", "married", "sibling"]:
			a.shift_mood(2.0)
			b.shift_mood(2.0)
		_check_unlocks(j, s)

	s["drift_after"] = j.drift if j.pilots.size() == 2 else s.drift_before
	s["kills_together"] = int(j.pair_relation().get("kills", 0)) if j.pilots.size() == 2 else 0
	s["hull_after"] = hull_left
	gs.last_summary = s
	gs.last_mission = {"won": won, "outcome": s.outcome, "city": s.where, "kaiju": s.kaiju,
		"jaeger": s.jaeger, "hull": hull_left, "clock": gs.clock,
		"kia": s.rows.filter(func(r): return r.pilot.kia or r.status.begins_with("Killed")).map(func(r): return r.pilot.name),
		"destroyed": hull_left <= 0.0}

func _check_unlocks(j: Jaeger, s: Dictionary) -> void:
	var a: Pilot = j.pilots[0]
	var b: Pilot = j.pilots[1]
	var r := a.relation(b)
	var kills := int(r.kills)
	if j.drift >= VETERAN_DRIFT and a.level >= Pilot.MAX_LEVEL and b.level >= Pilot.MAX_LEVEL \
			and kills >= KILLS_TOGETHER and str(r.veteran) == "" and r.veteran_offer.is_empty():
		var pool: Array = Pilot.VETERAN_TRAITS.keys()
		pool.shuffle()
		var offer := pool.slice(0, 3)
		a.relation(b).veteran_offer = offer
		b.relation(a).veteran_offer = offer.duplicate()
		s.unlocks.append("VETERAN PAIR: %s and %s can choose a Veteran trait!" % [a.name, b.name])
		gs._log("%s and %s are a veteran pair. Choose their Veteran trait." % [a.name, b.name])
	if j.drift >= PRESTIGE_DRIFT and kills >= KILLS_TOGETHER:
		for p in [a, b]:
			if p.unlock_prestige():
				s.unlocks.append("PRESTIGE SLOT: %s unlocked a fourth, Prestige trait slot!" % p.name)
				gs._log("%s unlocked a Prestige trait slot." % p.name)

func choose_veteran(j: Jaeger, id: String) -> void:
	if j.pilots.size() < 2:
		return
	var a: Pilot = j.pilots[0]
	var b: Pilot = j.pilots[1]
	var r := a.relation(b)
	if str(r.veteran) != "" or not r.veteran_offer.has(id):
		return
	for pair in [[a, b], [b, a]]:
		var rel: Dictionary = pair[0].relation(pair[1])
		rel.veteran = id
		rel.veteran_offer = []
		pair[0].log_event(day(), "Earned the Veteran trait %s with %s." % [Pilot.VETERAN_TRAITS[id].name, pair[1].name])
	gs._log("%s and %s earned %s." % [a.name, b.name, Pilot.VETERAN_TRAITS[id].name])
	gs.changed.emit()

func pending_veteran(j: Jaeger) -> Array:
	if j.pilots.size() < 2:
		return []
	return j.pair_relation().get("veteran_offer", [])

# ---------- Downtime activities ----------
func at_dome(p: Pilot) -> bool:
	if gs.reserve_pilots.has(p):
		return true
	var j := jaeger_of(p)
	return j != null and j.status in [Jaeger.Status.READY, Jaeger.Status.REPAIRING, Jaeger.Status.AWAITING_FUNDS]

func jaeger_of(p: Pilot) -> Jaeger:
	for j in gs.jaegers:
		if j.status != Jaeger.Status.DESTROYED and j.pilots.has(p):
			return j
	return null

func free_today(p: Pilot) -> bool:
	return at_dome(p) and p.activity_day != day()

func all_pilots() -> Array:
	var out := []
	for j in gs.living_jaegers():
		out.append_array(j.pilots)
	out.append_array(gs.reserve_pilots)
	return out

func can_do(id: String, a: Pilot, b: Pilot = null) -> String:
	var act: Dictionary = ACTIVITIES[id]
	if gs.funds < float(act.cost):
		return "Not enough funds."
	if not free_today(a) or (b != null and not free_today(b)):
		return "Already busy today, or away from the dome."
	if act.kind == "pair":
		if b == null or b == a:
			return "Needs a second pilot."
		if act.has("min_affinity") and a.affinity(b) < float(act.min_affinity):
			return "They aren't close enough."
	return ""

func do_activity(id: String, a: Pilot, b: Pilot = null) -> String:
	if can_do(id, a, b) != "":
		return ""
	var act: Dictionary = ACTIVITIES[id]
	gs.funds -= float(act.cost)
	a.activity_day = day()
	if b != null:
		b.activity_day = day()
	var text: String = call("_act_" + id, a, b)
	var d := day()
	a.log_event(d, text)
	if b != null:
		b.log_event(d, text)
	gs._log(text)
	gs.changed.emit()
	return text

func _refuses(p: Pilot) -> bool:
	var risk := maxf(p.fatigue - 60.0, 0.0) / 60.0 + maxf(35.0 - p.morale, 0.0) / 50.0
	return randf() < clampf(risk, 0.0, 0.8)

func _pair_drift_gain(a: Pilot, b: Pilot, amount: float) -> float:
	var g := amount * (1.0 + (a.own_bonus("drift_growth") + b.own_bonus("drift_growth")) * 0.5
		+ a.relation_bonus(b, "drift_growth"))
	if Pilot.has_tag(a, b, "romance"):
		g *= 1.25
	var r := a.relation(b)
	var nd := clampf(float(r.drift) + g, 0.0, 100.0)
	r.drift = nd
	b.relation(a).drift = nd
	return g

func _act_training(a: Pilot, b: Pilot) -> String:
	for p in [a, b]:
		if _refuses(p):
			p.shift_mood(-3.0)
			p.loyalty = maxf(p.loyalty - 1.0, 0.0)
			return "%s refused to train with %s (too tired or fed up)." % [p.name, (b if p == a else a).name]
	var g := _pair_drift_gain(a, b, randf_range(2.0, 4.0))
	for p in [a, b]:
		p.fatigue = minf(p.fatigue + 10.0, 100.0)
		var j := jaeger_of(p)
		for w in ([j.weapon_l, j.weapon_r] if j != null else ["fist"]):
			p.train_weapon(w, 3.0)
	Pilot.bond_change(a, b, 1.5)
	return "%s and %s trained together: drift +%.1f." % [a.name, b.name, g]

func _act_simulation(a: Pilot, b: Pilot) -> String:
	var scared := (a.fear + b.fear) * 0.5
	var g := _pair_drift_gain(a, b, randf_range(3.0, 6.0) * lerpf(1.0, 0.5, scared / 100.0))
	for p in [a, b]:
		p.fatigue = minf(p.fatigue + 6.0, 100.0)
		p.proficiency = minf(p.proficiency + 1.5, 100.0)
	return "%s and %s ran drift simulations: drift +%.1f." % [a.name, b.name, g]

func _act_conversation(a: Pilot, b: Pilot) -> String:
	var f := Pilot.fit(a, b)
	var delta := randf_range(-4.0, 7.0) + (f - 0.5) * 12.0
	Pilot.bond_change(a, b, delta)
	if delta < -1.0:
		a.shift_mood(-3.0)
		b.shift_mood(-3.0)
		if a.affinity(b) < 30.0:
			Pilot.tag(a, b, "rivals")
		return "%s and %s argued; they see the world very differently." % [a.name, b.name]
	if a.affinity(b) >= 70.0 and not Pilot.has_tag(a, b, "friends"):
		Pilot.tag(a, b, "friends")
		if a.relation_kind(b) in ["coworker", "comrade"]:
			Pilot.set_relation_kind(a, b, "friend")
		return "%s and %s talked late into the night. They're close friends now." % [a.name, b.name]
	return "%s and %s talked. They get along a little better (%s)." % [a.name, b.name,
		Pilot.relation_label(a.affinity(b))]

func _act_meal(a: Pilot, b: Pilot) -> String:
	Pilot.bond_change(a, b, randf_range(2.0, 5.0))
	for p in [a, b]:
		p.shift_mood(5.0)
		p.fatigue = maxf(p.fatigue - 6.0, 0.0)
	return "%s and %s shared a meal in the mess." % [a.name, b.name]

func _act_date(a: Pilot, b: Pilot) -> String:
	var chance := 0.4 + (a.affinity(b) - 65.0) / 50.0 + Pilot.fit(a, b) * 0.3
	if randf() < clampf(chance, 0.15, 0.9):
		Pilot.bond_change(a, b, 10.0)
		a.shift_mood(12.0)
		b.shift_mood(12.0)
		if Pilot.has_tag(a, b, "dated"):
			Pilot.tag(a, b, "romance")
			if Pilot.can_be_couple(a, b):
				if a.relation_kind(b) == "dating" and a.affinity(b) >= 85.0:
					Pilot.set_relation_kind(a, b, "married")
					return "%s and %s got married." % [a.name, b.name]
				Pilot.set_relation_kind(a, b, "dating")
			return "%s and %s are officially together." % [a.name, b.name]
		Pilot.tag(a, b, "dated")
		return "%s and %s went out. It went really well." % [a.name, b.name]
	Pilot.bond_change(a, b, -6.0)
	a.shift_mood(-5.0)
	b.shift_mood(-5.0)
	return "%s and %s went on a date. It was awkward." % [a.name, b.name]

func _act_drills(a: Pilot, _b: Pilot) -> String:
	if _refuses(a):
		a.shift_mood(-3.0)
		return "%s skipped solo drills." % a.name
	var g := randf_range(4.0, 7.0) * lerpf(1.0, 0.4, a.proficiency / 100.0)
	a.proficiency = minf(a.proficiency + g, 100.0)
	a.fatigue = minf(a.fatigue + 12.0, 100.0)
	return "%s ran solo drills: solo proficiency +%.1f." % [a.name, g]

func _act_range(a: Pilot, _b: Pilot) -> String:
	var j := jaeger_of(a)
	var ws: Array = [j.weapon_l, j.weapon_r] if j != null else ["fist", "plasma", "sword"]
	if j != null and j.special != "":
		ws.append(j.special)
	for w in ws:
		a.train_weapon(w, 5.0)
	a.fatigue = minf(a.fatigue + 8.0, 100.0)
	return "%s spent the day on the weapon range." % a.name

func _act_leave(a: Pilot, _b: Pilot) -> String:
	a.fatigue = maxf(a.fatigue - 30.0, 0.0)
	a.fear = maxf(a.fear - 12.0, 0.0)
	a.shift_mood(10.0)
	return "%s took shore leave and came back rested." % a.name

# Daily drift of feelings while resting
func rest(hours: float) -> void:
	for p in all_pilots():
		p.fear = maxf(p.fear - 0.25 * hours, 0.0)
		p.morale = move_toward(p.morale, 60.0, 0.15 * hours)

# ---------- Recruitment ----------
func refresh_recruits(force := false) -> void:
	if not force and gs.clock < next_recruit_refresh:
		return
	next_recruit_refresh = gs.clock + RECRUIT_REFRESH
	recruits.clear()
	for i in 3:
		var roll := randf()
		recruits.append(make_recruit("veteran" if roll < 0.08 else ("experienced" if roll < 0.35 else "rookie")))

func make_recruit(tier: String) -> Dictionary:
	var p := Pilot.new()
	var price := 0.0
	match tier:
		"rookie":
			p.proficiency = randf_range(15.0, 40.0)
			price = randf_range(80.0, 120.0)
			p.history.append("Fresh out of the Academy.")
		"experienced":
			p.level = 2
			p.fights = randi_range(3, 6)
			p.kills = randi_range(0, 2)
			p.proficiency = randf_range(35.0, 60.0)
			_random_traits(p, 1)
			for w in p.weapon_prof:
				p.weapon_prof[w] = float(p.weapon_prof[w]) + randf_range(15.0, 35.0)
			price = randf_range(200.0, 260.0)
			p.history.append("Served %d sorties with another Shatterdome." % p.fights)
		"veteran":
			p.level = 3
			p.fights = randi_range(10, 16)
			p.kills = randi_range(3, 6)
			p.proficiency = randf_range(55.0, 80.0)
			p.fear = randf_range(15.0, 35.0)
			p.courage = minf(p.courage + 10.0, 100.0)
			_random_traits(p, 2)
			for w in p.weapon_prof:
				p.weapon_prof[w] = float(p.weapon_prof[w]) + randf_range(30.0, 55.0)
			price = randf_range(420.0, 520.0)
			p.history.append("Veteran of %d sorties and %d confirmed kills." % [p.fights, p.kills])
			p.history.append(["Lost a co-pilot in the early war.", "Survived a Jaeger going down at sea.",
				"Decorated for holding the line alone."].pick_random())
	return {"pilot": p, "price": price, "tier": tier}

func _random_traits(p: Pilot, n: int) -> void:
	var pool: Array = Pilot.TRAITS.keys()
	pool.shuffle()
	for i in n:
		p.traits.append(pool[i])

func hire(i: int) -> void:
	if i < 0 or i >= recruits.size():
		return
	var r: Dictionary = recruits[i]
	if gs.funds < float(r.price):
		return
	gs.funds -= float(r.price)
	recruits.remove_at(i)
	var p: Pilot = r.pilot
	gs.reserve_pilots.append(p)
	p.log_event(day(), "Joined the PPDC roster.")
	gs._log("Recruited %s (%s) for %d." % [p.name, r.tier, int(r.price)])
	gs.changed.emit()

func can_swap(j: Jaeger) -> bool:
	return j.status in [Jaeger.Status.READY, Jaeger.Status.REPAIRING, Jaeger.Status.AWAITING_FUNDS]

func assign(j: Jaeger, seat: int, p: Pilot) -> void:
	if not can_swap(j) or not gs.reserve_pilots.has(p) or seat < 0 or seat > 1:
		return
	gs.reserve_pilots.erase(p)
	var old: Pilot = j.pilots[seat] if seat < j.pilots.size() else null
	if old != null:
		gs.reserve_pilots.append(old)
		old.partner_uid = ""
		old.log_event(day(), "Stood down from %s." % j.name)
		j.pilots[seat] = p
	else:
		j.pilots.append(p)
	j.link_pilots()
	p.log_event(day(), "Assigned to %s." % j.name)
	gs._log("%s now flies %s%s. Drift with partner: %d%%." % [p.name, j.name,
		(" in place of %s" % old.name) if old != null else "", int(j.drift)])
	gs.changed.emit()
