class_name PilotViews
extends RefCounted

# Command-screen views for the battle summary, campaign events and the pilot hub.
# Builds into the strategy screen's action column through its _label/_button helpers.

var ui                        # strategy_screen.gd
var sel: Pilot = null         # pilot shown in the detail view
var act_id := ""              # activity waiting for a partner choice

func _init(screen) -> void:
	ui = screen

func _gs() -> Node:
	return GameState

func _go(v: String) -> void:
	ui.view = v
	ui._refresh()

# ---------- Battle summary ----------
func build_summary() -> void:
	var gs := _gs()
	var s: Dictionary = gs.last_summary
	var head := "%s\n%s vs %s" % [s.title, s.jaeger, s.kaiju]
	if s.where != "":
		head += " at %s" % s.where
	ui._label(head)
	var t := "Hull %d%% -> %d%%" % [int(s.hull_before), int(s.hull_after)]
	if s.played:
		t += "   Damage taken %d" % int(s.damage_taken)
	if s.rows.size() == 2 and float(s.drift_after) > 0.0:
		t += "\nDrift %d%% -> %d%%   Kills together: %d" % [int(s.drift_before), int(s.drift_after), int(s.kills_together)]
	ui._label(t)
	if not s.lines.is_empty():
		ui._label("WHAT HAPPENED\n- " + "\n- ".join(s.lines.slice(0, 8)))

	ui._label("PILOTS")
	for r in s.rows:
		var p: Pilot = r.pilot
		var line := "%s (%s seat)  %s" % [p.name, r.seat, r.status]
		if s.played:
			var acc := "%d/%d hits" % [r.hits, r.swings]
			line += "\n  %s, %d damage, %d weak points, peak fear %d%%" % [acc, int(r.damage), r.crits, int(r.peak_fear)]
		if not (p.kia or str(r.status).begins_with("Killed")):
			line += "\n  +%d XP   Level %d   %s" % [int(r.xp), p.level, p.emotional_state()]
		for n in r.notes:
			line += "\n  * " + n
		ui._label(line)
		if p.pending_picks > 0 and not p.pick_offer.is_empty() and not p.kia:
			trait_choice(p)
		if p.prestige_unlocked and p.prestige == "" and not p.kia:
			prestige_choice(p)

	for u in s.unlocks:
		ui._label(u)
	for j in gs.living_jaegers():
		if j.name == s.jaeger and not gs.life.pending_veteran(j).is_empty():
			veteran_choice(j)
	ui._button("Continue", func():
		gs.last_summary = {}
		_go("command"))

# ---------- Trait choices (shared by the summary and the pilot screen) ----------
func trait_choice(p: Pilot) -> void:
	var partner: Pilot = null
	var j: Jaeger = _gs().life.jaeger_of(p)
	if j != null:
		for q in j.pilots:
			if q != p:
				partner = q
	ui._label("%s levelled up: choose one trait" % p.name)
	for id in p.pick_offer:
		var note := "Only %s has it: half strength." % p.name
		if partner != null and partner.traits.has(id):
			note = "Partner has it too: full strength at %d%%+ drift." % int(Jaeger.DRIFT_FULL)
		ui._button("%s\n%s" % [Pilot.full_text(id), note], func():
			_gs().pick_trait(p, id)
			ui._refresh())

func prestige_choice(p: Pilot) -> void:
	ui._label("PRESTIGE: %s can take one Prestige trait (4th slot, always full strength)" % p.name)
	for id in p.prestige_offer:
		ui._button(Pilot.full_text(id), func():
			_gs().pick_prestige(p, id)
			ui._refresh())

func veteran_choice(j: Jaeger) -> void:
	ui._label("VETERAN PAIR: %s and %s can choose one Veteran trait. It belongs to this pair and only works while they fly together." % [j.pilots[0].name, j.pilots[1].name])
	for id in _gs().life.pending_veteran(j):
		ui._button(Pilot.full_text(id), func():
			_gs().life.choose_veteran(j, id)
			ui._refresh())

# ---------- Campaign events ----------
func build_event() -> void:
	var card: Dictionary = _gs().events.queue[0]
	ui._label("%s\n%s" % [card.title, card.text])
	for i in card.choices.size():
		ui._button(card.choices[i], func():
			_gs().events.resolve(i)
			ui._refresh())

# ---------- Pilot hub ----------
func build_roster() -> void:
	var gs := _gs()
	ui._label("PILOTS & DRIFT")
	for j in gs.living_jaegers():
		var t := "%s  [%s]" % [j.name, j.status_name()]
		if j.pilots.size() == 2:
			var r: Dictionary = j.pair_relation()
			var sync := "STABLE" if j.drift >= Jaeger.DRIFT_FULL else "low drift"
			t += "\nDrift %d%% (%s)   Kills together %d" % [int(j.drift), sync, int(r.kills)]
			if str(r.veteran) != "":
				t += "\nVeteran trait: %s" % Pilot.VETERAN_TRAITS[r.veteran].name
			else:
				t += "\nVeteran: %s" % _veteran_progress(j)
		ui._label(t)
		for p in j.pilots:
			_pilot_button(p)
		if not gs.life.pending_veteran(j).is_empty():
			veteran_choice(j)
	if not gs.reserve_pilots.is_empty():
		ui._label("RESERVE POOL")
		for p in gs.reserve_pilots:
			_pilot_button(p)
	ui._button("Recruit pilots (%d available)" % gs.life.recruits.size(), _go.bind("recruit"))
	ui._button("Back", _go.bind("command"))

func _veteran_progress(j: Jaeger) -> String:
	var r := j.pair_relation()
	var lv := mini(j.pilots[0].level, j.pilots[1].level)
	return "drift %d/%d, level %d/%d, kills %d/%d" % [int(j.drift), int(PilotLife.VETERAN_DRIFT),
		lv, Pilot.MAX_LEVEL, int(r.kills), PilotLife.KILLS_TOGETHER]

func _pilot_button(p: Pilot) -> void:
	var flags := ""
	if p.pending_picks > 0 or (p.prestige_unlocked and p.prestige == ""):
		flags += "  [TRAIT CHOICE]"
	if not _gs().life.free_today(p):
		flags += "  (busy today)"
	ui._button("%s  Lv%d %s  %s  Fatigue %d%%%s" % [p.name, p.level, p.personality_name(),
		p.emotional_state(), int(p.fatigue), flags], func():
			sel = p
			_go("pilot"))

func build_pilot() -> void:
	var gs := _gs()
	var p := sel
	if p == null or not gs.life.all_pilots().has(p):
		_go("pilots")
		return
	var j: Jaeger = gs.life.jaeger_of(p)
	var xp_text: String = "MAX" if p.level >= Pilot.MAX_LEVEL else "%d/%d XP" % [int(p.xp), int(p.xp_needed())]
	var t := "%s  Level %d (%s)\n%s. %s\n" % [p.name, p.level, xp_text, p.personality_name(),
		Pilot.PERSONALITIES[p.personality].desc]
	t += "%s\n" % p.backstory
	t += "Assigned: %s\n" % (j.name if j != null else "Reserve pool")
	t += "Fights %d   Confirmed kills %d   %s\n" % [p.fights, p.kills, "Veteran" if p.is_veteran() else "Rookie"]
	t += "Mood: %s (morale %d, fear %d)\n" % [p.emotional_state(), int(p.morale), int(p.fear)]
	t += "Courage %d  Loyalty %d  Ambition %d\n" % [int(p.courage), int(p.loyalty), int(p.ambition)]
	t += "Solo proficiency %d   Fatigue %d%%\n" % [int(p.proficiency), int(p.fatigue)]
	var ws := []
	for w in p.weapon_prof:
		ws.append("%s %d" % [Pilot.WEAPON_NAMES.get(w, w), int(p.weapon_prof[w])])
	t += "Weapon skill: " + ", ".join(ws)
	ui._label(t)

	var tr := "TRAITS (%d/%d)" % [p.traits.size(), Pilot.MAX_TRAITS]
	for id in p.traits:
		tr += "\n- " + Pilot.full_text(id)
	tr += "\nPrestige slot: "
	if p.prestige != "":
		tr += "\n- " + Pilot.full_text(p.prestige)
	elif p.prestige_unlocked:
		tr += "unlocked, choose below"
	else:
		tr += "locked (100%% drift and %d kills with one partner)" % PilotLife.KILLS_TOGETHER
	ui._label(tr)
	if p.pending_picks > 0 and not p.pick_offer.is_empty():
		trait_choice(p)
	if p.prestige_unlocked and p.prestige == "":
		prestige_choice(p)

	if not p.relations.is_empty():
		var rel := "RELATIONSHIPS"
		for uid in p.relations:
			var r: Dictionary = p.relations[uid]
			var tags: Array = r.tags.filter(func(x): return x != "dated")
			rel += "\n- %s: %s (%d)%s, drift %d%%%s" % [r.name, Pilot.relation_label(float(r.affinity)),
				int(r.affinity), " [%s]" % ", ".join(tags) if not tags.is_empty() else "",
				int(r.drift), "  PARTNER" if uid == p.partner_uid else ""]
		ui._label(rel)
	if not p.history.is_empty():
		ui._label("HISTORY\n" + "\n".join(p.history.slice(maxi(p.history.size() - 8, 0))))

	# Downtime
	if gs.life.free_today(p):
		ui._label("DOWNTIME (one activity per day)")
		for id in PilotLife.ACTIVITIES:
			var a: Dictionary = PilotLife.ACTIVITIES[id]
			var label := "%s (%d)  %s" % [a.name, int(a.cost), a.desc]
			if a.kind == "single":
				var why: String = gs.life.can_do(id, p)
				ui._button(label, func():
					gs.life.do_activity(id, p)
					ui._refresh(), why != "")
			else:
				ui._button(label + "  > choose partner", func():
					act_id = id
					_go("activity"), gs.funds < float(a.cost))
	else:
		ui._label("Busy today or away from the dome: no downtime activities.")

	# Assignment
	if gs.reserve_pilots.has(p):
		for jj in gs.living_jaegers():
			if not gs.life.can_swap(jj):
				continue
			for seat in 2:
				var cur: String = jj.pilots[seat].name if seat < jj.pilots.size() else "empty"
				ui._button("Assign to %s, %s seat (replacing %s)" % [jj.name, "left" if seat == 0 else "right", cur],
					func():
						gs.life.assign(jj, seat, p)
						ui._refresh())
	ui._button("Back to roster", _go.bind("pilots"))

func build_activity() -> void:
	var gs := _gs()
	var p := sel
	if p == null or act_id == "":
		_go("pilots")
		return
	var a: Dictionary = PilotLife.ACTIVITIES[act_id]
	ui._label("%s with %s\n%s" % [a.name, p.name, a.desc])
	var any := false
	for q in gs.life.all_pilots():
		if q == p:
			continue
		var why: String = gs.life.can_do(act_id, p, q)
		var rel := "%s, drift %d%%" % [Pilot.relation_label(p.affinity(q)), int(p.relation(q).drift)] \
			if p.relations.has(q.uid) else "haven't met properly"
		ui._button("%s (%s)%s" % [q.name, rel, ("  - " + why) if why != "" else ""], func():
			gs.life.do_activity(act_id, p, q)
			act_id = ""
			_go("pilot"), why != "")
		any = true
	if not any:
		ui._label("No other pilots available.")
	ui._button("Back", _go.bind("pilot"))

func build_recruit() -> void:
	var gs := _gs()
	ui._label("RECRUITMENT\nNew candidates every %d hours. Hired pilots join the reserve pool; assign them from their pilot page." % int(PilotLife.RECRUIT_REFRESH))
	for i in gs.life.recruits.size():
		var r: Dictionary = gs.life.recruits[i]
		var p: Pilot = r.pilot
		var tnames := p.traits.map(func(id): return Pilot.TRAITS[id].name)
		var t := "%s  (%s, Lv%d)  %s\n%s\nCourage %d  Loyalty %d  Ambition %d  Solo %d\nFights %d  Kills %d  Traits: %s" % [
			p.name, str(r.tier).capitalize(), p.level, p.personality_name(), p.backstory,
			int(p.courage), int(p.loyalty), int(p.ambition), int(p.proficiency), p.fights, p.kills,
			", ".join(tnames) if not tnames.is_empty() else "none"]
		ui._label(t)
		ui._button("Hire %s for %d" % [p.name, int(r.price)], func():
			gs.life.hire(i)
			ui._refresh(), gs.funds < float(r.price))
	if gs.life.recruits.is_empty():
		ui._label("No candidates right now.")
	ui._button("Back", _go.bind("pilots"))
