class_name CampaignEvents
extends RefCounted

# Contextual random events between fights. Each event has a _check_<id> that looks at the
# campaign and returns data (empty = can't happen now), a _card_<id> that writes it up, and
# an _apply_<id> for events with choices. Events without choices are just logged.

const MIN_GAP := 16.0          # hours between any two events
const COOLDOWN := 120.0        # hours before the same event can happen again
const EVENTS := {
	# Pilot events
	"argue": 3.0, "refuse_training": 2.0, "mentor": 2.0, "reassignment": 2.0,
	"friends": 2.0, "struggle": 3.0, "siblings": 2.0, "couple": 2.5,
	# Dome events
	"defects": 2.0, "samples": 1.5, "celebrate": 2.5, "recruits_arrive": 1.5,
	"memorial": 4.0, "shortage": 2.0,
	# World events
	"news": 2.0, "civilians": 2.5, "demonstration": 2.0, "officials": 1.5,
	"escaped_report": 2.0, "naval": 1.5, "geopolitics": 1.0, "politics": 1.0,
}

var gs: Node
var queue: Array = []          # cards waiting for a decision: {id, title, text, choices, data}
var last_fired := {}
var last_any := -999.0

func _init(g: Node) -> void:
	gs = g

func reset() -> void:
	queue.clear()
	last_fired.clear()
	last_any = -999.0

func tick(elapsed: float) -> void:
	if not queue.is_empty() or gs.clock - last_any < MIN_GAP:
		return
	# About one event per day and a half of campaign time
	if randf() > clampf(elapsed / 36.0, 0.05, 0.6):
		return
	fire()

func fire(force_id := "") -> bool:
	var options := []
	var total := 0.0
	for id in EVENTS:
		if force_id != "" and id != force_id:
			continue
		if force_id == "" and gs.clock - float(last_fired.get(id, -999.0)) < COOLDOWN:
			continue
		var data: Dictionary = call("_check_" + id)
		if data.is_empty():
			continue
		var w: float = float(EVENTS[id]) * float(data.get("_weight", 1.0))
		options.append([id, data, w])
		total += w
	if options.is_empty():
		return false
	var r := randf() * total
	var pick: Array = options[0]
	for o in options:
		r -= float(o[2])
		if r <= 0.0:
			pick = o
			break
	var id: String = pick[0]
	var card: Dictionary = call("_card_" + id, pick[1])
	last_fired[id] = gs.clock
	last_any = gs.clock
	if card.get("choices", []).is_empty():
		gs._log("%s: %s" % [card.title, card.text])
		return true
	card["id"] = id
	card["data"] = pick[1]
	queue.append(card)
	gs.changed.emit()
	return true

func resolve(choice: int) -> void:
	if queue.is_empty():
		return
	var card: Dictionary = queue.pop_front()
	var result: String = call("_apply_" + str(card.id), card.data, choice)
	gs._log("%s: %s" % [card.title, result])
	gs.changed.emit()

# ---------- Helpers ----------
func _pilot(uid: String) -> Pilot:
	for p in gs.life.all_pilots():
		if p.uid == uid:
			return p
	return null

func _home_pilots() -> Array:
	return gs.life.all_pilots().filter(func(p): return gs.life.at_dome(p))

func _crews() -> Array:
	return gs.living_jaegers().filter(func(j): return j.pilots.size() == 2)

func _recent(hours: float) -> bool:
	return not gs.last_mission.is_empty() and gs.clock - float(gs.last_mission.clock) <= hours

func _day() -> int:
	return gs.life.day()

func _both_log(a: Pilot, b: Pilot, text: String) -> void:
	a.log_event(_day(), text)
	b.log_event(_day(), text)

# ---------- Pilot events ----------
func _check_argue() -> Dictionary:
	var cands := []
	for j in _crews():
		var a: Pilot = j.pilots[0]
		var b: Pilot = j.pilots[1]
		var heat: float = maxf(55.0 - (a.bond + b.bond) * 0.5, 0.0) + (1.0 - Pilot.fit(a, b)) * 30.0
		if Pilot.has_tag(a, b, "rivals"):
			heat += 20.0
		if heat > 18.0:
			cands.append([a, b, heat])
	if cands.is_empty():
		return {}
	var c: Array = cands.pick_random()
	return {"a": c[0].uid, "b": c[1].uid, "_weight": 1.0 + float(c[2]) / 30.0,
		"topic": ["who was to blame for the last fight", "credit for a kill", "the ejection protocol",
			"a missed handshake during the last drop", "music in the drivesuit room",
			"whose turn it is to run diagnostics"].pick_random()}

func _card_argue(d: Dictionary) -> Dictionary:
	var a := _pilot(d.a)
	var b := _pilot(d.b)
	return {"title": "ARGUMENT", "text": "%s and %s had a shouting match in the hangar about %s." % [a.name, b.name, d.topic],
		"choices": ["Mediate between them", "Let them sort it out", "Reprimand both"]}

func _apply_argue(d: Dictionary, c: int) -> String:
	var a := _pilot(d.a)
	var b := _pilot(d.b)
	if a == null or b == null:
		return "It blew over."
	match c:
		0:
			Pilot.bond_change(a, b, 6.0)
			_both_log(a, b, "Talked through an argument with a mediator.")
			return "With help, %s and %s cleared the air." % [a.name, b.name]
		1:
			if randf() < 0.5:
				Pilot.bond_change(a, b, 4.0)
				_both_log(a, b, "Settled an argument on their own.")
				return "%s and %s worked it out themselves." % [a.name, b.name]
			Pilot.bond_change(a, b, -8.0)
			var r := a.relation(b)
			r.drift = maxf(float(r.drift) - 3.0, 0.0)
			b.relation(a).drift = r.drift
			Pilot.tag(a, b, "rivals")
			_both_log(a, b, "A fight with their partner festered.")
			return "The argument festered. %s and %s are barely speaking (drift -3)." % [a.name, b.name]
		_:
			Pilot.bond_change(a, b, 2.0)
			for p in [a, b]:
				p.loyalty = maxf(p.loyalty - 3.0, 0.0)
				p.shift_mood(-6.0)
			_both_log(a, b, "Reprimanded after an argument.")
			return "Both were reprimanded. They resent it, but they're civil."

func _check_refuse_training() -> Dictionary:
	var cands := _home_pilots().filter(func(p): return p.fatigue > 55.0 or p.morale < 35.0)
	if cands.is_empty():
		return {}
	return {"p": cands.pick_random().uid}

func _card_refuse_training(d: Dictionary) -> Dictionary:
	var p := _pilot(d.p)
	var why := "exhausted" if p.fatigue > 55.0 else "in a dark place"
	return {"title": "TRAINING REFUSED", "text": "%s refuses to report for training. The medics say they're %s." % [p.name, why],
		"choices": ["Grant a rest day", "Order them to train"]}

func _apply_refuse_training(d: Dictionary, c: int) -> String:
	var p := _pilot(d.p)
	if p == null:
		return "The matter dropped."
	if c == 0:
		p.fatigue = maxf(p.fatigue - 20.0, 0.0)
		p.shift_mood(5.0)
		p.loyalty = minf(p.loyalty + 2.0, 100.0)
		p.log_event(_day(), "Given a rest day when they needed it.")
		return "%s took the day. They appreciated it." % p.name
	p.proficiency = minf(p.proficiency + 3.0, 100.0)
	p.shift_mood(-10.0)
	p.loyalty = maxf(p.loyalty - 5.0, 0.0)
	p.log_event(_day(), "Ordered to train while exhausted.")
	return "%s trained under orders (solo skill +3), resentfully." % p.name

func _check_mentor() -> Dictionary:
	var home := _home_pilots()
	var vets := home.filter(func(p): return p.level >= 3)
	var rookies := home.filter(func(p): return p.level == 1 and p.fights < 4)
	if vets.is_empty() or rookies.is_empty():
		return {}
	return {"v": vets.pick_random().uid, "r": rookies.pick_random().uid}

func _card_mentor(d: Dictionary) -> Dictionary:
	var v := _pilot(d.v)
	var r := _pilot(d.r)
	return {"title": "MENTORSHIP", "text": "Veteran %s offers to take rookie %s under their wing." % [v.name, r.name],
		"choices": ["Approve (40 funds)", "Not now"]}

func _apply_mentor(d: Dictionary, c: int) -> String:
	var v := _pilot(d.v)
	var r := _pilot(d.r)
	if v == null or r == null or c == 1 or gs.funds < 40.0:
		return "The mentorship didn't happen."
	gs.funds -= 40.0
	r.add_xp(60.0)
	r.proficiency = minf(r.proficiency + 6.0, 100.0)
	for w in r.weapon_prof:
		r.train_weapon(w, 4.0)
	Pilot.bond_change(v, r, 8.0)
	v.fatigue = minf(v.fatigue + 8.0, 100.0)
	r.log_event(_day(), "Mentored by %s." % v.name)
	v.log_event(_day(), "Mentored rookie %s." % r.name)
	return "%s learned a lot from %s (+60 XP, solo skill +6)." % [r.name, v.name]

func _check_reassignment() -> Dictionary:
	for j in _crews():
		for i in 2:
			var p: Pilot = j.pilots[i]
			if p.bond < 30.0 and gs.life.can_swap(j):
				return {"p": p.uid, "other": j.pilots[1 - i].uid, "j": j.name, "_weight": 1.5}
	return {}

func _card_reassignment(d: Dictionary) -> Dictionary:
	var p := _pilot(d.p)
	var o := _pilot(d.other)
	return {"title": "REASSIGNMENT REQUEST", "text": "%s formally requests to be moved off %s. They can't work with %s." % [p.name, d.j, o.name],
		"choices": ["Approve (swap in a reserve pilot)", "Refuse", "Order counselling (40 funds)"]}

func _apply_reassignment(d: Dictionary, c: int) -> String:
	var p := _pilot(d.p)
	var o := _pilot(d.other)
	if p == null or o == null:
		return "The request lapsed."
	var j: Jaeger = gs.life.jaeger_of(p)
	match c:
		0:
			if j == null or gs.reserve_pilots.is_empty() or not gs.life.can_swap(j):
				p.shift_mood(-4.0)
				return "No reserve pilot is available; the request is shelved."
			var sub: Pilot = gs.reserve_pilots[0]
			gs.life.assign(j, j.pilots.find(p), sub)
			p.shift_mood(8.0)
			return "%s stands down from %s; %s takes the seat." % [p.name, j.name, sub.name]
		1:
			p.loyalty = maxf(p.loyalty - 8.0, 0.0)
			p.shift_mood(-10.0)
			p.log_event(_day(), "Reassignment request refused.")
			return "%s stays on %s, unhappy about it." % [p.name, d.j]
		_:
			if gs.funds < 40.0:
				return "There's no money for counselling; nothing changes."
			gs.funds -= 40.0
			Pilot.bond_change(p, o, 10.0)
			_both_log(p, o, "Went through counselling together.")
			return "Counselling helped %s and %s find some common ground." % [p.name, o.name]

func _check_friends() -> Dictionary:
	var ps: Array = gs.life.all_pilots()
	for a in ps:
		for b in ps:
			if a != b and a.relations.has(b.uid) and a.affinity(b) >= 70.0 and b.affinity(a) >= 65.0 \
					and not Pilot.has_tag(a, b, "friends"):
				return {"a": a.uid, "b": b.uid}
	return {}

func _card_friends(d: Dictionary) -> Dictionary:
	var a := _pilot(d.a)
	var b := _pilot(d.b)
	Pilot.tag(a, b, "friends")
	a.shift_mood(4.0)
	b.shift_mood(4.0)
	a.log_event(_day(), "Became close friends with %s." % b.name)
	b.log_event(_day(), "Became close friends with %s." % a.name)
	return {"title": "DOME", "text": "%s and %s have become inseparable friends. Their drift grows faster now." % [a.name, b.name]}

# A flying pair whose relationship is one of the given kinds, if any
func _kind_pair(kinds: Array) -> Array:
	for j in gs.living_jaegers():
		if j.pilots.size() < 2:
			continue
		var a: Pilot = j.pilots[0]
		var b: Pilot = j.pilots[1]
		if a.relation_kind(b) in kinds:
			return [a, b]
	return []

func _check_siblings() -> Dictionary:
	var pair := _kind_pair(["sibling"])
	if pair.is_empty():
		return {}
	return {"a": pair[0].uid, "b": pair[1].uid}

func _card_siblings(d: Dictionary) -> Dictionary:
	var a := _pilot(d.a)
	var b := _pilot(d.b)
	return {"title": "FAMILY", "text": "%s and %s are siblings, and the whole dome knows it. An old argument resurfaced in the mess hall." % [a.name, b.name],
		"choices": ["Let them sort it out", "Send them on leave together (40 funds)"]}

func _apply_siblings(d: Dictionary, c: int) -> String:
	var a := _pilot(d.a)
	var b := _pilot(d.b)
	if a == null or b == null:
		return "It passed."
	if c == 0:
		Pilot.bond_change(a, b, -3.0)
		return "%s and %s argued, but they are family. They will get over it." % [a.name, b.name]
	if gs.funds < 40.0:
		return "There was no money for leave."
	gs.funds -= 40.0
	Pilot.bond_change(a, b, 6.0)
	a.shift_mood(6.0)
	b.shift_mood(6.0)
	Pilot.add_shared_memory(a, b, "Took leave together and patched things up.")
	return "%s and %s took leave together. They came back closer." % [a.name, b.name]

func _check_couple() -> Dictionary:
	var pair := _kind_pair(["dating", "married"])
	if pair.is_empty():
		return {}
	return {"a": pair[0].uid, "b": pair[1].uid}

func _card_couple(d: Dictionary) -> Dictionary:
	var a := _pilot(d.a)
	var b := _pilot(d.b)
	if a.relation_kind(b) == "married":
		return {"title": "MARRIED PILOTS", "text": "%s and %s are married and fly the same Jaeger. Command wonders whether that is wise." % [a.name, b.name],
			"choices": ["Keep them paired", "Split them up"]}
	return {"title": "NEW COUPLE", "text": "%s and %s have started seeing each other. The other pilots have noticed." % [a.name, b.name],
		"choices": ["Encourage it", "Tell them to keep it professional"]}

func _apply_couple(d: Dictionary, c: int) -> String:
	var a := _pilot(d.a)
	var b := _pilot(d.b)
	if a == null or b == null:
		return "It passed."
	if c == 0:
		Pilot.bond_change(a, b, 5.0)
		a.shift_mood(5.0)
		b.shift_mood(5.0)
		return "%s and %s were left to it. Their bond deepened." % [a.name, b.name]
	Pilot.bond_change(a, b, -4.0)
	return "Command told %s and %s to keep it professional. It stung." % [a.name, b.name]

func _check_struggle() -> Dictionary:
	var cands := _home_pilots().filter(func(p): return p.fear >= 45.0)
	if cands.is_empty():
		return {}
	var p: Pilot = cands.pick_random()
	return {"p": p.uid, "_weight": 1.0 + (1.0 if _recent(48.0) else 0.0)}

func _card_struggle(d: Dictionary) -> Dictionary:
	var p := _pilot(d.p)
	var where := " after %s" % gs.last_mission.city if _recent(72.0) else ""
	return {"title": "PILOT STRUGGLING", "text": "%s hasn't slept properly since the fight%s. They keep replaying it." % [p.name, where],
		"choices": ["Counselling (50 funds)", "Send them on shore leave", "Tell them to push through"]}

func _apply_struggle(d: Dictionary, c: int) -> String:
	var p := _pilot(d.p)
	if p == null:
		return "It passed."
	match c:
		0:
			if gs.funds < 50.0:
				return "There's no money for counselling."
			gs.funds -= 50.0
			p.fear = maxf(p.fear - 25.0, 0.0)
			p.shift_mood(10.0)
			p.log_event(_day(), "Counselling after a hard fight.")
			return "%s is doing better after counselling (fear -25)." % p.name
		1:
			p.fatigue = maxf(p.fatigue - 20.0, 0.0)
			p.fear = maxf(p.fear - 15.0, 0.0)
			p.activity_day = _day()
			p.log_event(_day(), "Took leave to recover.")
			return "%s took some time away (fear -15)." % p.name
		_:
			if p.courage > 60.0:
				p.courage = minf(p.courage + 3.0, 100.0)
				p.fear = maxf(p.fear - 5.0, 0.0)
				return "%s gritted their teeth and came out tougher (courage +3)." % p.name
			p.shift_mood(-10.0)
			p.fear = minf(p.fear + 5.0, 100.0)
			return "%s tried to push through. It isn't working." % p.name

# ---------- Dome events ----------
func _check_defects() -> Dictionary:
	var js: Array = gs.ready_jaegers()
	if js.is_empty():
		return {}
	var j: Jaeger = js.pick_random()
	return {"j": j.name, "part": Jaeger.PART_IDS.pick_random()}

func _card_defects(d: Dictionary) -> Dictionary:
	return {"title": "MAINTENANCE", "text": "Crews found a defect in %s's %s actuators." % [d.j, Jaeger.PART_NAMES[d.part].to_lower()],
		"choices": ["Fix it now (120 funds)", "Log it and move on"]}

func _apply_defects(d: Dictionary, c: int) -> String:
	var j: Jaeger = null
	for x in gs.jaegers:
		if x.name == d.j:
			j = x
	if j == null:
		return "The report was filed away."
	if c == 0 and gs.funds >= 120.0:
		gs.funds -= 120.0
		return "The defect in %s was fixed before it mattered." % j.name
	j.parts[d.part] = maxf(float(j.parts[d.part]) - 20.0, 5.0)
	return "%s's %s will go into its next fight weakened (-20)." % [j.name, Jaeger.PART_NAMES[d.part].to_lower()]

func _check_samples() -> Dictionary:
	var have := []
	for m in gs.eco.materials:
		if int(gs.eco.materials[m]) > 0:
			have.append(m)
	if have.is_empty():
		return {}
	return {"m": have.pick_random()}

func _card_samples(d: Dictionary) -> Dictionary:
	var mat: String = Economy.MATERIALS[d.m].name
	return {"title": "K-SCIENCE", "text": "The science division wants your %s for an unusual experiment." % mat,
		"choices": ["Hand it over", "Keep it"]}

func _apply_samples(d: Dictionary, c: int) -> String:
	if c == 1 or int(gs.eco.materials.get(d.m, 0)) <= 0:
		return "The scientists will have to wait."
	gs.eco.materials[d.m] = int(gs.eco.materials[d.m]) - 1
	var rp: float = float(Economy.MATERIALS[d.m].rp) * 2.5
	if gs.eco.current != "":
		gs.eco.progress[gs.eco.current] = float(gs.eco.progress.get(gs.eco.current, 0.0)) + rp
		gs.eco._check_complete()
		return "The experiment paid off: +%d research points." % int(rp)
	gs.funds += 100.0
	return "The results earned a grant: +100 funds."

func _check_celebrate() -> Dictionary:
	if not _recent(30.0) or not gs.last_mission.won:
		return {}
	return {"jaeger": gs.last_mission.jaeger, "city": gs.last_mission.city, "_weight": 1.5}

func _card_celebrate(d: Dictionary) -> Dictionary:
	return {"title": "CELEBRATION", "text": "The dome is throwing a party for %s's win at %s." % [d.jaeger, d.city],
		"choices": ["Let everyone celebrate", "Keep them focused"]}

func _apply_celebrate(_d: Dictionary, c: int) -> String:
	for p in _home_pilots():
		if c == 0:
			p.shift_mood(12.0)
			p.fatigue = minf(p.fatigue + 5.0, 100.0)
		else:
			p.shift_mood(3.0)
	if c == 0:
		gs.confidence = minf(gs.confidence + 1.0, 100.0)
		return "A long night in the mess. Spirits are high."
	return "A short toast, then back to work."

func _check_recruits_arrive() -> Dictionary:
	return {"_weight": 1.5 if gs.life.all_pilots().size() < 7 else 0.6}

func _card_recruits_arrive(_d: Dictionary) -> Dictionary:
	return {"title": "NEW ARRIVALS", "text": "A transport brings a fresh Academy graduate asking for a posting.",
		"choices": ["Take them on (free)", "Send them to another Shatterdome"]}

func _apply_recruits_arrive(_d: Dictionary, c: int) -> String:
	if c == 1:
		gs.confidence = minf(gs.confidence + 1.0, 100.0)
		return "The recruit went elsewhere. The other domes are grateful."
	var r: Dictionary = gs.life.make_recruit("rookie")
	var p: Pilot = r.pilot
	gs.reserve_pilots.append(p)
	p.log_event(_day(), "Arrived at the Shatterdome.")
	return "%s joins the reserve pool." % p.name

func _check_memorial() -> Dictionary:
	if not _recent(48.0):
		return {}
	var kia: Array = gs.last_mission.kia
	if kia.is_empty() and not gs.last_mission.destroyed:
		return {}
	return {"names": kia, "jaeger": gs.last_mission.jaeger, "lost_frame": gs.last_mission.destroyed, "_weight": 3.0}

func _card_memorial(d: Dictionary) -> Dictionary:
	var who: String = " and ".join(d.names) if not d.names.is_empty() else "the crew who served on her"
	var what := "for %s" % d.jaeger if d.lost_frame else "for %s" % who
	return {"title": "MEMORIAL", "text": "The dome gathers to hold a memorial %s. %s will be remembered." % [what, who.capitalize() if d.names.is_empty() else who],
		"choices": ["Hold a full ceremony (50 funds)", "Keep it small"]}

func _apply_memorial(_d: Dictionary, c: int) -> String:
	if c == 0 and gs.funds >= 50.0:
		gs.funds -= 50.0
		gs.confidence = minf(gs.confidence + 2.0, 100.0)
		for p in gs.life.all_pilots():
			p.shift_mood(6.0)
			p.fear = maxf(p.fear - 5.0, 0.0)
		return "The ceremony was broadcast across the Pacific. The pilots stood a little taller."
	for p in gs.life.all_pilots():
		p.shift_mood(-3.0)
	return "A quiet service in the hangar."

func _check_shortage() -> Dictionary:
	if gs.funds > 250.0 and gs.confidence > 45.0:
		return {}
	return {"_weight": 1.5}

func _card_shortage(_d: Dictionary) -> Dictionary:
	return {"title": "SHORTAGES", "text": "Parts and personnel are running thin. The quartermaster wants a decision.",
		"choices": ["Cut dome maintenance budgets", "Ask the Council for emergency funds", "Tighten belts"]}

func _apply_shortage(_d: Dictionary, c: int) -> String:
	match c:
		0:
			for id in gs.domes:
				gs.domes[id].fund = maxf(float(gs.domes[id].fund) - 50.0, 0.0)
			gs.funds += 150.0
			return "Dome budgets cut: +150 funds, slower repairs ahead."
		1:
			gs.funds += 200.0
			gs.confidence = maxf(gs.confidence - 4.0, 0.0)
			return "The Council paid up (+200), but they're asking questions (confidence -4)."
		_:
			for p in gs.life.all_pilots():
				p.shift_mood(-5.0)
			return "Rations and overtime. Nobody's happy about it."

# ---------- World events ----------
func _check_news() -> Dictionary:
	if gs.last_mission.is_empty():
		return {}
	return {}.merged(gs.last_mission).merged({"_weight": 1.0})

func _card_news(d: Dictionary) -> Dictionary:
	var lines := [
		"Footage of %s against %s at %s is playing on every channel." % [d.jaeger, d.kaiju, d.city],
		"Analysts argue on air about whether %s should have been sent to %s." % [d.jaeger, d.city],
		"A documentary crew asks to film the %s crew. The request is denied." % d.jaeger,
	]
	if d.won:
		gs.confidence = minf(gs.confidence + 1.0, 100.0)
	return {"title": "NEWS", "text": lines.pick_random()}

func _check_civilians() -> Dictionary:
	if not _recent(24.0):
		return {}
	return {}.merged(gs.last_mission).merged({"_weight": 1.5})

func _card_civilians(d: Dictionary) -> Dictionary:
	if d.won:
		gs.confidence = minf(gs.confidence + 1.0, 100.0)
		return {"title": "PUBLIC", "text": ["Crowds line the harbour at %s to cheer %s home." % [d.city, d.jaeger],
			"Children in %s are painting %s on school walls." % [d.city, d.jaeger]].pick_random()}
	gs.confidence = maxf(gs.confidence - 1.0, 0.0)
	return {"title": "PUBLIC", "text": ["Residents of %s ask why the Jaegers couldn't stop %s." % [d.city, d.kaiju],
		"Evacuees from %s sleep in stadiums tonight." % d.city].pick_random()}

func _check_demonstration() -> Dictionary:
	if gs.confidence >= 55.0:
		return {}
	return {"_weight": 1.0 + (55.0 - gs.confidence) / 20.0}

func _card_demonstration(_d: Dictionary) -> Dictionary:
	var what: String = ["Anti-Wall protesters", "Families of evacuees", "A crowd demanding more Jaegers",
		"Activists calling the program a waste"].pick_random()
	return {"title": "DEMONSTRATION", "text": "%s have gathered outside the Shatterdome gates." % what,
		"choices": ["Address the crowd (50 funds)", "Ignore them", "Have police clear the gates"]}

func _apply_demonstration(_d: Dictionary, c: int) -> String:
	match c:
		0:
			if gs.funds < 50.0:
				return "There was no budget for a proper address."
			gs.funds -= 50.0
			gs.confidence = minf(gs.confidence + 4.0, 100.0)
			return "The Marshal spoke to the crowd. It went over well (confidence +4)."
		1:
			gs.confidence = maxf(gs.confidence - 2.0, 0.0)
			return "The protest made the evening news (confidence -2)."
		_:
			gs.confidence = maxf(gs.confidence - 4.0, 0.0)
			for p in gs.life.all_pilots():
				p.shift_mood(-3.0)
			return "Footage of the crackdown spread fast (confidence -4)."

func _check_officials() -> Dictionary:
	return {"_weight": 1.0}

func _card_officials(_d: Dictionary) -> Dictionary:
	if gs.confidence >= 70.0:
		gs.funds += 50.0
		return {"title": "GOVERNMENT", "text": "A senator praised the PPDC's record on the floor. A small bonus grant followed (+50)."}
	if gs.confidence < 45.0:
		gs.confidence = maxf(gs.confidence - 1.0, 0.0)
		return {"title": "GOVERNMENT", "text": "A minister called the Jaeger program 'a failing experiment'."}
	return {"title": "GOVERNMENT", "text": "Officials say they're 'monitoring PPDC performance closely'."}

func _check_escaped_report() -> Dictionary:
	var esc := []
	for g in gs.kaiju_db.values():
		if g.status == "escaped":
			esc.append(g)
	if esc.is_empty():
		return {}
	var g: Dictionary = esc.pick_random()
	return {"name": str(g.name), "where": str(gs.AREAS.values().pick_random().name), "_weight": 1.5}

func _card_escaped_report(d: Dictionary) -> Dictionary:
	return {"title": "SIGHTING", "text": "A fishing fleet near %s reports a huge shape in the water. The scars match %s." % [d.where, d.name]}

func _check_naval() -> Dictionary:
	return {"_weight": 1.0}

func _card_naval(_d: Dictionary) -> Dictionary:
	return {"title": "NAVAL REPORT", "text": "Navy sonar picked up unusual activity near the Breach.",
		"choices": ["Increase patrols (80 funds)", "Noted"]}

func _apply_naval(_d: Dictionary, c: int) -> String:
	if c == 0 and gs.funds >= 80.0:
		gs.funds -= 80.0
		gs.next_alert_time += 8.0
		return "Extra patrols bought some breathing room: the next landfall is delayed."
	return "The report was filed."

func _check_geopolitics() -> Dictionary:
	return {"_weight": 1.0}

func _card_geopolitics(_d: Dictionary) -> Dictionary:
	var topic: String = ["who pays for the Coastal Wall", "the PPDC funding share",
		"Jaeger deployments in disputed waters", "sharing kaiju research"].pick_random()
	return {"title": "PACIFIC SUMMIT", "text": "Pacific nations are deadlocked over %s. Both sides want the PPDC's backing." % topic,
		"choices": ["Back the coastal nations", "Back the big donors", "Stay neutral"]}

func _apply_geopolitics(_d: Dictionary, c: int) -> String:
	match c:
		0:
			gs.confidence = minf(gs.confidence + 3.0, 100.0)
			gs.funds -= 100.0
			return "The coastal nations are grateful (confidence +3); the donors cut 100 funds."
		1:
			gs.funds += 150.0
			gs.confidence = maxf(gs.confidence - 3.0, 0.0)
			return "The donors pay up (+150), but coastal cities feel abandoned (confidence -3)."
		_:
			return "The PPDC stays out of it."

func _check_politics() -> Dictionary:
	if gs.ready_jaegers().is_empty():
		return {}
	return {"j": gs.ready_jaegers().pick_random().name}

func _card_politics(d: Dictionary) -> Dictionary:
	var country: String = ["Japan", "Australia", "the Philippines", "New Zealand", "Indonesia"].pick_random()
	return {"title": "ELECTION", "text": "A candidate in %s's election promises to cut PPDC funding. A public appearance by %s might help." % [country, d.j],
		"choices": ["Send %s to a rally (60 funds)" % d.j, "Stay out of politics"]}

func _apply_politics(d: Dictionary, c: int) -> String:
	if c == 0 and gs.funds >= 60.0:
		gs.funds -= 60.0
		gs.confidence = minf(gs.confidence + 4.0, 100.0)
		for j in gs.jaegers:
			if j.name == d.j:
				for p in j.pilots:
					p.shift_mood(5.0)
					p.log_event(_day(), "Appeared at a public rally.")
		return "%s's appearance drew huge crowds (confidence +4)." % d.j
	gs.confidence = maxf(gs.confidence - 1.0, 0.0)
	return "The PPDC kept its distance. The candidate gained ground."
