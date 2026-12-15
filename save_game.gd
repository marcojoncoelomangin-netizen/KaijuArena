class_name SaveGame
extends RefCounted

const PATH := "user://kaiju_campaign.save"
const VERSION := 2                 # 2: pair drift and relationships live on pilots

const JAEGER_FIELDS := ["name", "home", "strength", "height", "speed_stat", "illegal", "hull", "status",
	"pos", "from_pos", "dest_pos", "depart_time", "busy_until", "transfer_to", "kills", "rush",
	"repair_from", "repair_start", "repair_paid", "weapon_l", "weapon_r", "special",
	"mods", "parts", "repair_from_parts", "burnout"]
const PILOT_FIELDS := ["uid", "name", "xp", "level", "pending_picks", "personality", "courage", "loyalty",
	"ambition", "proficiency", "fatigue", "fights", "ejected", "morale", "fear", "kills", "backstory",
	"activity_day", "prestige", "prestige_unlocked", "partner_uid"]

static func exists() -> bool:
	return FileAccess.file_exists(PATH)

# ---------- Save ----------
static func save() -> bool:
	var gs := GameState
	if not gs.campaign_active or gs.arena_active:
		return false
	var jaegers := []
	for j in gs.jaegers:
		jaegers.append(_pack_jaeger(j))
	var reserve := []
	for p in gs.reserve_pilots:
		reserve.append(_pack_pilot(p))
	var alerts := []
	for a in gs.alerts:
		var d: Dictionary = a.duplicate()
		d.erase("genome")                       # re-linked from the database on load
		d["assigned"] = gs.jaegers.find(a.assigned) if a.assigned != null else -1
		alerts.append(d)
	var data := {
		"version": VERSION,
		"clock": gs.clock, "funds": gs.funds, "confidence": gs.confidence,
		"game_over": gs.game_over, "game_over_reason": gs.game_over_reason,
		"domes": gs.domes, "cities": gs.cities,
		"next_alert_time": gs.next_alert_time, "next_payday": gs.next_payday,
		"alert_counter": gs.alert_counter, "kaiju_counter": gs.kaiju_counter,
		"announced": gs.announced_species, "messages": Array(gs.messages),
		"kaiju_db": gs.kaiju_db,
		"jaegers": jaegers, "reserve": reserve, "alerts": alerts,
		"eco": _pack_eco(gs.eco),
		"recruits": gs.life.recruits.map(func(r): return {"pilot": _pack_pilot(r.pilot), "price": r.price, "tier": r.tier}),
		"next_recruit_refresh": gs.life.next_recruit_refresh,
		"events_queue": gs.events.queue.duplicate(true),
		"events_fired": gs.events.last_fired.duplicate(),
		"events_last": gs.events.last_any,
		"last_mission": gs.last_mission.duplicate(true),
	}
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_var(data)
	f.close()
	return true

static func _pack_pilot(p: Pilot) -> Dictionary:
	var d := {}
	for k in PILOT_FIELDS:
		d[k] = p.get(k)
	d["traits"] = Array(p.traits)
	d["memories"] = Array(p.memories).duplicate(true)
	d["history"] = Array(p.history)
	d["weapon_prof"] = p.weapon_prof.duplicate()
	d["relations"] = p.relations.duplicate(true)
	d["pick_offer"] = p.pick_offer.duplicate()
	d["prestige_offer"] = p.prestige_offer.duplicate()
	return d

static func _pack_jaeger(j: Jaeger) -> Dictionary:
	var d := {}
	for k in JAEGER_FIELDS:
		d[k] = j.get(k)
	var pilots := []
	for p in j.pilots:
		pilots.append(_pack_pilot(p))
	d["pilots"] = pilots
	d["target_kind"] = ""
	d["target_id"] = -1
	if j.target is Dictionary:
		d["target_kind"] = "site" if j.target.get("scav", false) else "alert"
		d["target_id"] = int(j.target.id)
	return d

static func _pack_site(s: Dictionary) -> Dictionary:
	var d: Dictionary = s.duplicate()
	d["assigned"] = GameState.jaegers.find(s.assigned) if s.assigned != null else -1
	return d

static func _pack_eco(e: Economy) -> Dictionary:
	var d := {"researched": e.researched, "progress": e.progress, "current": e.current,
		"inventory": e.inventory, "materials": e.materials, "crews": e.crews,
		"bm_mult": e.bm_mult, "site_counter": e.site_counter,
		"crew_counter": e.crew_counter, "day_count": e.day_count}
	var sites := []
	for s in e.sites:
		sites.append(_pack_site(s))
	d["sites"] = sites
	var shop := []
	for x in e.shop:
		shop.append({"j": _pack_jaeger(x.j), "price": x.price})
	d["shop"] = shop
	var black := []
	for x in e.black:
		var y: Dictionary = x.duplicate()
		if y.has("j"):
			y["j"] = _pack_jaeger(x.j)
		black.append(y)
	d["black"] = black
	var coms := []
	for c in e.commissions:
		var y2: Dictionary = c.duplicate()
		y2["j"] = _pack_jaeger(c.j)
		coms.append(y2)
	d["commissions"] = coms
	return d

# ---------- Load ----------
static func load_game() -> bool:
	if not exists():
		return false
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return false
	var data = f.get_var()
	f.close()
	var version := int(data.get("version", 0)) if typeof(data) == TYPE_DICTIONARY else 0
	if version < 1 or version > VERSION:
		return false

	var gs := GameState
	gs.clock = data.clock
	gs.funds = data.funds
	gs.confidence = data.confidence
	gs.game_over = data.game_over
	gs.game_over_reason = data.game_over_reason
	gs.domes = data.domes
	gs.cities = data.cities
	for k in gs.AREAS:                       # regions added after this save was made
		if not gs.cities.has(k):
			gs.cities[k] = gs.AREAS[k].duplicate(true)
	gs.next_alert_time = data.next_alert_time
	gs.next_payday = data.next_payday
	gs.alert_counter = data.alert_counter
	gs.kaiju_counter = data.kaiju_counter
	gs.announced_species = data.announced
	gs.messages.assign(data.messages)
	gs.kaiju_db = data.kaiju_db

	gs.jaegers.clear()
	for d in data.jaegers:
		gs.jaegers.append(_unpack_jaeger(d))
	gs.reserve_pilots.clear()
	for d in data.reserve:
		gs.reserve_pilots.append(_unpack_pilot(d))

	gs.alerts.clear()
	for d in data.alerts:
		var a: Dictionary = d
		a["genome"] = gs.kaiju_db.get(int(a.get("kid", -1)), {})
		var ai := int(a.get("assigned", -1))
		a["assigned"] = gs.jaegers[ai] if ai >= 0 and ai < gs.jaegers.size() else null
		gs.alerts.append(a)

	_unpack_eco(data.eco)

	gs.life.reset()
	gs.events.reset()
	gs.last_summary = {}
	gs.last_mission = data.get("last_mission", {})
	for r in data.get("recruits", []):
		gs.life.recruits.append({"pilot": _unpack_pilot(r.pilot), "price": float(r.price), "tier": str(r.tier)})
	gs.life.next_recruit_refresh = float(data.get("next_recruit_refresh", 0.0))
	gs.events.queue.assign(data.get("events_queue", []))
	gs.events.last_fired = data.get("events_fired", {})
	gs.events.last_any = float(data.get("events_last", -999.0))
	gs.life.refresh_recruits()

	# Re-link each Jaeger's target (an alert or a salvage site)
	for i in gs.jaegers.size():
		var td: Dictionary = data.jaegers[i]
		var tid := int(td.get("target_id", -1))
		if tid < 0:
			continue
		var pool: Array = gs.alerts if td.target_kind == "alert" else gs.eco.sites
		for x in pool:
			if int(x.id) == tid:
				gs.jaegers[i].target = x

	gs.campaign_active = true
	gs.arena_active = false
	gs.arena_scav = false
	gs.arena_jaeger = null
	gs.pending_report = {}
	gs.changed.emit()
	return true

static func _unpack_pilot(d: Dictionary) -> Pilot:
	var p := Pilot.new(d.name)
	for k in PILOT_FIELDS:
		if d.has(k):
			p.set(k, d[k])
	p.traits.assign(d.get("traits", []))
	p.memories.assign(d.get("memories", []))
	p.history.assign(d.get("history", []))
	if d.has("weapon_prof"):
		p.weapon_prof = d.weapon_prof
	p.relations = d.get("relations", {})
	p.pick_offer = d.get("pick_offer", [])
	p.prestige_offer = d.get("prestige_offer", [])
	if p.pending_picks > 0 and p.pick_offer.is_empty():
		p.roll_offer()                      # older saves had no offers
	return p

static func _unpack_jaeger(d: Dictionary) -> Jaeger:
	var j := Jaeger.new(d.name, d.home, d.strength, d.pos)
	for k in JAEGER_FIELDS:
		if d.has(k):
			j.set(k, d[k])
	j.pilots.clear()
	for pd in d.get("pilots", []):
		j.pilots.append(_unpack_pilot(pd))
	j.link_pilots()
	# Version 1 kept drift on the Jaeger and a single bond per pilot
	if d.has("drift"):
		j.drift = float(d.drift)
		var pds: Array = d.get("pilots", [])
		for i in mini(pds.size(), j.pilots.size()):
			if pds[i].has("bond"):
				j.pilots[i].bond = float(pds[i].bond)
	return j

static func _unpack_eco(d: Dictionary) -> void:
	var gs := GameState
	var e: Economy = gs.eco   # explicit: inference fails on a fresh import
	e.researched = d.researched
	e.progress = d.progress
	e.current = d.current
	e.inventory = d.inventory
	e.materials = d.materials
	e.crews = d.crews
	e.bm_mult = d.bm_mult
	e.site_counter = d.site_counter
	e.crew_counter = d.crew_counter
	e.day_count = d.day_count
	e.sites.clear()
	for sd in d.sites:
		var s: Dictionary = sd
		var si := int(s.get("assigned", -1))
		s["assigned"] = gs.jaegers[si] if si >= 0 and si < gs.jaegers.size() else null
		e.sites.append(s)
	e.shop.clear()
	for x in d.shop:
		e.shop.append({"j": _unpack_jaeger(x.j), "price": x.price})
	e.black.clear()
	for x in d.black:
		var y: Dictionary = x
		if y.has("j"):
			y["j"] = _unpack_jaeger(x.j)
		e.black.append(y)
	e.commissions.clear()
	for c in d.commissions:
		var y2: Dictionary = c
		y2["j"] = _unpack_jaeger(c.j)
		e.commissions.append(y2)
