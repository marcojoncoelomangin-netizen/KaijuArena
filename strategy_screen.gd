extends CanvasLayer

var hangar_jaeger: Jaeger = null
const SLOT_NAMES := {"weapon_l": "Left weapon [Q]", "weapon_r": "Right weapon [E]",
	"special": "Special", "legs": "Legs", "torso": "Torso", "reactor": "Reactor"}

var info: RichTextLabel
var db_selected := -1
var actions: VBoxContainer
var view := "command"
var selected_city := ""
var pick_target: Pilot = null

func _ready() -> void:
	Game.enter_menu()
	if not GameState.campaign_active:
		GameState.new_game()
	GameState.changed.connect(_refresh)

	var root := Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.05, 0.08)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	margin.add_child(row)

	# Left column: the map, with its own reserved space (nothing can overlap it)
	var map := preload("res://map_view.gd").new()
	map.custom_minimum_size = Vector2(240, 0)
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map.city_clicked.connect(_on_city_clicked)
	row.add_child(map)

	# Right column: status text on top, buttons below
	var side_col := VBoxContainer.new()
	side_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_col.add_theme_constant_override("separation", 6)
	row.add_child(side_col)

	info = RichTextLabel.new()
	info.bbcode_enabled = true
	info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_col.add_child(info)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_col.add_child(scroll)

	actions = VBoxContainer.new()
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(actions)
	if not GameState.game_over: SaveGame.save()

	_refresh()

func _on_city_clicked(id: String) -> void:
	selected_city = id
	_refresh()

func _set_view(v: String) -> void:
	db_selected = -1
	hangar_jaeger = null
	view = v
	_refresh()

func _refresh() -> void:
	var gs := GameState

	# ---------- Info panel ----------
	var t := "[b]%s[/b]\n" % gs.clock_text()
	t += "Funds: %d    Confidence: %d%%\n\n" % [int(gs.funds), int(gs.confidence)]
	t += "Kaiju threat: %s (x%.2f)\n" % [gs.threat_label(), gs.threat_level()]

	t += "[b]JAEGERS[/b]\n"
	for j in gs.jaegers:
		t += "%s (%s) hull %d%%  [%s]%s" % [j.name, gs.domes[j.home].name, int(j.hull),
			j.status_name(), " RUSH" if j.rush else ""]
		if j.status in [Jaeger.Status.DEPLOYING, Jaeger.Status.RETURNING, Jaeger.Status.REPAIRING, Jaeger.Status.TRANSFERRING]:
			t += " until %.0fh" % j.busy_until
		t += "\n"
		if j.status != Jaeger.Status.DESTROYED and j.part_missing() > 0.0:
			t += "   %s%s\n" % [j.parts_short(), "  SCORCHED" if j.burnout > 0.0 else ""]
	if gs.pending_picks_total() > 0:
		t += "[color=yellow]Pilots have trait choices waiting![/color]\n"
	t += "\n[b]DOMES[/b]\n"
	for id in gs.domes:
		var d: Dictionary = gs.domes[id]
		t += "%s: fund %d, bay Lv%d\n" % [d.name, int(d.fund), d.bay]
	
	var eco := gs.eco
	t += "\n[b]RESEARCH[/b]\n"
	if eco.current != "":
		t += "%s: %d/%d pts\n" % [Economy.TECH[eco.current].name, int(eco.progress.get(eco.current, 0.0)),
			int(Economy.TECH[eco.current].cost)]
	else:
		t += "idle\n"
	var mats := []
	for m in eco.materials:
		if int(eco.materials[m]) > 0:
			mats.append("%d %s" % [int(eco.materials[m]), Economy.MATERIALS[m].name])
	if not mats.is_empty():
		t += "Materials: " + ", ".join(mats) + "\n"
		
	t += "\n[b]ACTIVE KAIJU[/b]\n"
	for a in gs.open_alerts():
		t += "%s at %s: power x%.2f" % [a.kaiju_name, a.city_name, gs.kaiju_power(a, gs.clock)]
		t += "  (response en route)\n" if a.assigned != null else "  (UNANSWERED)\n"

	t += "\n[b]LOG[/b]\n"
	for m in gs.messages.slice(0, 8):
		t += m + "\n"
	info.text = t

	# ---------- Action panel ----------
	for c in actions.get_children():
		c.queue_free()

	if gs.game_over:
		_label("GAME OVER\n" + gs.game_over_reason)
		_button("New Campaign", GameState.new_game)
		_button("Main Menu", Game.to_menu)
		return

	if view == "domes":
		_build_domes()
		return
	match view:
		"db":
			_build_db()
			return
		"hangar":
			_build_hangar()
			return
		"shop":
			_build_shop()
			return
		"tech":
			_build_tech()
			return
		"scav":
			_build_scav()
			return
		"black":
			_build_black()
			return
	if view == "pilots":
		_build_pilots()
		return
	if view == "pick":
		_build_pick()
		return
	# Fights waiting to be resolved
	for j in gs.pending_fights():
		if j.target.get("scav", false):
			_label("%s is at the salvage site at %s%s." % [j.name, j.target.city_name,
				" (second kaiju!)" if j.target.attack else ""])
			_button("Begin escort mission", gs.start_arena_fight.bind(j))
			_button("Auto-resolve escort", gs.auto_resolve_scav.bind(j))
			continue
		var power := gs.kaiju_power(j.target, gs.clock)
		_label("%s is at %s (kaiju x%.2f)" % [j.name, j.target.city_name, power])
		_button("Auto-resolve", gs.auto_resolve.bind(j))
		_button("Play fight", gs.start_arena_fight.bind(j))

	# Dispatching, only for the city clicked on the map
	if gs.pending_fights().is_empty():
		if selected_city == "":
			_label("Click a pulsing city on the map to respond.")
		else:
			var found := false
			for a in gs.open_alerts():
				if a.assigned != null or a.city != selected_city:
					continue
				found = true
				_label("Respond to %s at %s (%s):" % [a.kaiju_name, a.city_name,
					gs.AREA_TYPES[a.area_type].label])

				var options: Array = gs.ready_jaegers() + gs.scrambleable_jaegers()
				for j in options:
					var eta: float = gs.eta_hours(j, a)
					var label := "%s  ETA %.1fh  kaiju x%.2f" % [j.name, eta, gs.kaiju_power(a, gs.clock + eta)]
					if j.status != Jaeger.Status.READY:
						label = "%s [UNREPAIRED %d%%]  ETA %.1fh  kaiju x%.2f" % [
							j.name, int(gs.scramble_hull(j)), eta, gs.kaiju_power(a, gs.clock + eta)]
					_button(label, gs.dispatch.bind(j, a))
				if options.is_empty():
					_label("No Jaegers available.")

			if not found:
				if gs.cities.has(selected_city):
					_label("No unanswered kaiju at %s." % gs.cities[selected_city].name)
				else:
					_label("That site is clear. Click another city.")
		_button("Advance time", gs.advance)
	var picks := gs.pending_picks_total()
	_button("Pilots%s" % (" (%d new!)" % picks if picks > 0 else ""), _set_view.bind("pilots"))
	for j in gs.jaegers:
		if j.status == Jaeger.Status.ON_SITE:
			_label("%s is holding at the kill site. Decide on salvage before advancing time." % j.name)
	_button("Hangar & Transfers", _set_view.bind("hangar"))
	_button("Shop", _set_view.bind("shop"))
	_button("Research", _set_view.bind("tech"))
	_button("Salvage", _set_view.bind("scav"))
	_button("Black Market", _set_view.bind("black"))
	_button("Domes & Repairs", _set_view.bind("domes"))
	_button("Kaiju Database", _set_view.bind("db"))
	_button("Save Game", _save_game)
	_button("Main Menu", Game.to_menu)

# ---------- Domes and repairs view ----------
func _build_domes() -> void:
	var gs := GameState
	_label("DOMES & REPAIRS\nTreasury: %d" % int(gs.funds))

	for id in gs.domes:
		var d: Dictionary = gs.domes[id]
		_label("%s\nfund %d   bay Lv%d (%.1f hull/h)" % [d.name, int(d.fund), d.bay, d.repair_rate])
		var row := HBoxContainer.new()
		actions.add_child(row)
		for amt in [-100, -25, 25, 100]:
			var b := Button.new()
			b.text = "%+d" % amt
			b.pressed.connect(gs.transfer.bind(id, float(amt)))
			row.add_child(b)
		if d.bay < gs.MAX_BAY:
			_button("Upgrade bay (%d)" % int(gs.bay_cost(id)),
				gs.upgrade_bay.bind(id), d.fund < gs.bay_cost(id))

	_label("REPAIR QUEUE")
	var any := false
	for j in gs.jaegers:
		if j.status != Jaeger.Status.RETURNING and j.status != Jaeger.Status.AWAITING_FUNDS:
			continue
		any = true
		var home: Dictionary = gs.domes[j.home]
		_label("%s: needs %d, %s has %d (%.1fh)" % [
			j.name, int(gs.repair_cost(j)), home.name, int(home.fund), gs.repair_hours(j)])
		_button("Rush repair: %s" % ("ON" if j.rush else "off"), gs.toggle_rush.bind(j))
	if not any:
		_label("Nothing waiting for repairs.")

	_button("Back", _set_view.bind("command"))

# ---------- Hangar: stats, transfers, loadout ----------
func _build_hangar() -> void:
	var gs := GameState
	var eco := gs.eco
	if hangar_jaeger != null:
		_build_loadout()
		return
	_label("HANGAR")
	for j in gs.living_jaegers():
		_label("%s\n  Home: %s   [%s]\n  L: %s   R: %s   Special: %s" % [
			eco.jaeger_summary(j), gs.domes[j.home].name, j.status_name(),
			eco.item_name(j.weapon_l), eco.item_name(j.weapon_r), eco.item_name(j.special)])
		if j.status == Jaeger.Status.READY:
			_button("Equip: " + j.name, func(): hangar_jaeger = j; _refresh())
			for id in gs.domes:
				if id != j.home:
					var hrs: float = j.pos.distance_to(gs.domes[id].pos) / gs.travel_speed(j)
					_button("Transfer to %s (%.0fh)" % [gs.domes[id].name, hrs],
						eco.transfer_jaeger.bind(j, id))
	_button("Back", _set_view.bind("command"))

func _build_loadout() -> void:
	var eco := GameState.eco
	var j := hangar_jaeger
	if j == null or j.status != Jaeger.Status.READY:
		hangar_jaeger = null
		_build_hangar()
		return
	_label("LOADOUT: %s" % j.name)
	for slot in SLOT_NAMES:
		var empty := "fist" if slot.begins_with("weapon") else ""
		_label("%s: %s" % [SLOT_NAMES[slot], eco.item_name(j.get_slot(slot))])
		if j.get_slot(slot) != empty:
			_button("  Remove", eco.equip.bind(j, slot, empty))
		for id in eco.inventory:
			if int(eco.inventory[id]) > 0 and eco.fits(slot, id):
				_button("  Equip %s (x%d)" % [eco.item_name(id), int(eco.inventory[id])],
					eco.equip.bind(j, slot, id))
	_button("Done", func(): hangar_jaeger = null; _refresh())

# ---------- Shop ----------
func _build_shop() -> void:
	var gs := GameState
	var eco := gs.eco
	_label("SHOP   Treasury: %d" % int(gs.funds))

	_label("USED JAEGERS (restocked every 3 days)")
	for i in eco.shop.size():
		var e: Dictionary = eco.shop[i]
		_label(eco.jaeger_summary(e.j) + "\nPrice %d" % int(e.price))
		for id in gs.domes:
			_button("Buy -> %s" % gs.domes[id].name, eco.buy_stock.bind(i, id), gs.funds < float(e.price))

	_label("COMMISSION A NEW JAEGER")
	for tier in Economy.COMMISSIONS:
		var c: Dictionary = Economy.COMMISSIONS[tier]
		_label("%s: %d funds, %dh build, random stats (better quality = higher odds)" % [
			c.label, int(c.cost), int(c.hours)])
		for id in gs.domes:
			_button("Order -> %s" % gs.domes[id].name, eco.commission.bind(tier, id), gs.funds < float(c.cost))
	for c in eco.commissions:
		_label("In production: %s (ready in %.0fh)" % [Economy.COMMISSIONS[c.tier].label,
			float(c.arrive) - gs.clock])

	_label("GEAR (unlocked by research)")
	var any := false
	for id in Economy.ITEMS:
		var it: Dictionary = Economy.ITEMS[id]
		if not eco.has_tech(it.tech):
			continue
		any = true
		_label("%s  %d   (owned: %d)\n%s" % [it.name, int(it.price), int(eco.inventory.get(id, 0)), it.desc])
		_button("Buy " + it.name, eco.buy_gear.bind(id), gs.funds < float(it.price))
	if not any:
		_label("Nothing yet. Research weapons and parts first.")

	if eco.has_tech("salvage"):
		_label("SALVAGE CREWS (%d / %d)" % [eco.crews.size(), Economy.MAX_CREWS])
		_button("Hire a salvage crew (%d)" % int(Economy.CREW_COST), eco.hire_crew,
			eco.crews.size() >= Economy.MAX_CREWS or gs.funds < Economy.CREW_COST)
	_button("Back", _set_view.bind("command"))

# ---------- Research ----------
func _req_names(reqs: Array) -> String:
	var out := []
	for r in reqs:
		out.append(Economy.TECH[r].name)
	return ", ".join(out)

func _build_tech() -> void:
	var eco := GameState.eco
	_label("RESEARCH   (%.1f points/hour)" % Economy.RESEARCH_RATE)
	if eco.current != "":
		var cur: Dictionary = Economy.TECH[eco.current]
		_label("Current: %s\n%d / %d pts, about %.0fh left" % [cur.name,
			int(eco.progress.get(eco.current, 0.0)), int(cur.cost), eco.remaining() / Economy.RESEARCH_RATE])
		for m in Economy.MATERIALS:
			var n: int = int(eco.materials.get(m, 0))
			if n > 0:
				_button("Give 1 %s to scientists (+%d pts)  [have %d]" % [
					Economy.MATERIALS[m].name, int(Economy.MATERIALS[m].rp), n], eco.feed_scientists.bind(m, 1))
	else:
		_label("No active research. Pick a project below.")
	for id in Economy.TECH:
		var t: Dictionary = Economy.TECH[id]
		if eco.researched.has(id):
			_label("[DONE] %s" % t.name)
		elif eco.can_research(id):
			_label("%s  (%d pts)\n%s" % [t.name, int(t.cost), t.desc])
			_button("In progress" if eco.current == id else "Research", eco.start_research.bind(id),
				eco.current == id)
		else:
			_label("[LOCKED] %s: needs %s" % [t.name, _req_names(t.req)])
	_button("Back", _set_view.bind("command"))

# ---------- Salvage ----------
func _build_scav() -> void:
	var gs := GameState
	var eco := gs.eco
	_label("SALVAGE OPERATIONS")
	if eco.crews.is_empty():
		_label("No salvage crews. Research Salvage Operations, then hire a crew in the Shop.")
	for c in eco.crews:
		_label("%s: %s" % [c.name, eco.crew_status(c)])

	var crew = eco.first_ready_crew()
	var any := false
	for s in eco.sites:
		if s.state != "open":
			continue
		any = true
		_label("%s remains at %s (%s)\nSite expires in %.0fh" % [s.kaiju_name, s.city_name,
			gs.AREA_TYPES[s.area_type].label, float(s.expires) - gs.clock])
		if crew == null:
			_label("No crew available.")
			continue
		_button("Send %s alone (%d%% risk of a second attack)" % [crew.name,
			int(Economy.SECOND_ATTACK_CHANCE * 100.0)], eco.launch_crew_only.bind(s, crew))
		for j in gs.jaegers:
			if j.status == Jaeger.Status.ON_SITE and j.pos == s.pos:
				_button("Escort with %s (on site, starts now)" % j.name, eco.launch_escorted.bind(s, crew, j))
			elif j.status == Jaeger.Status.READY:
				_button("Escort with %s (arrives in %.1fh)" % [j.name, gs.eta_hours(j, s)],
					eco.launch_escorted.bind(s, crew, j))
	if not any:
		_label("No salvage sites. Win a fight to leave remains behind.")
	_button("Back", _set_view.bind("command"))

# ---------- Black market ----------
func _build_black() -> void:
	var gs := GameState
	var eco := gs.eco
	_label("BLACK MARKET   Treasury: %d   (today's price factor x%.2f)" % [int(gs.funds), eco.bm_mult])

	_label("SELL MATERIALS")
	var any := false
	for m in Economy.MATERIALS:
		var n: int = int(eco.materials.get(m, 0))
		if n <= 0:
			continue
		any = true
		_button("Sell 1 %s (%d)  [have %d]" % [Economy.MATERIALS[m].name, int(eco.sell_price(m)), n],
			eco.sell_material.bind(m, 1))
		if n > 1:
			_button("  Sell all %d (%d)" % [n, int(eco.sell_price(m) * n)], eco.sell_material.bind(m, n))
	if not any:
		_label("Nothing to sell.")

	_label("FOR SALE (no questions asked)")
	for i in eco.black.size():
		var e: Dictionary = eco.black[i]
		var price: float = float(e.base) * eco.bm_mult
		if e.kind == "jaeger":
			_label(eco.jaeger_summary(e.j) + "\nPrice %d" % int(price))
			for id in gs.domes:
				_button("Buy -> %s" % gs.domes[id].name, eco.buy_black.bind(i, id), gs.funds < price)
		else:
			_label("%s  Price %d\n%s" % [Economy.ITEMS[e.id].name, int(price), Economy.ITEMS[e.id].desc])
			_button("Buy", eco.buy_black.bind(i, ""), gs.funds < price)

	_label("RETROFIT")
	var shown := false
	for j in gs.living_jaegers():
		if j.illegal:
			shown = true
			_button("Retrofit %s (%d): licenses it, +6 power" % [j.name, int(Economy.RETROFIT_COST)],
				eco.retrofit.bind(j), gs.funds < Economy.RETROFIT_COST)
	if not shown:
		_label("No unlicensed Jaegers.")
	_button("Back", _set_view.bind("command"))

# ---------- UI helpers ----------
func _label(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	actions.add_child(l)

func _button(text: String, callback: Callable, disabled := false) -> void:
	var b := Button.new()
	b.text = text
	b.disabled = disabled
	if callback.is_valid():
		b.pressed.connect(callback)
	actions.add_child(b)
# ---------- Pilots view ----------
func _build_pilots() -> void:
	var gs := GameState
	_label("PILOTS & DRIFT")
	for j in gs.living_jaegers():
		var sync := "SYNCED" if j.drift >= Jaeger.DRIFT_FULL else "low drift"
		_label("%s\nDrift %d%% (%s)" % [j.name, int(j.drift), sync])
		for p in j.pilots:
			_pilot_block(p)
		for id in j.trait_ids():
			var s: float = j.trait_strength(id)
			_label("  Active: %s x%.2f" % [Pilot.TRAITS[id].name, s])
	if not gs.reserve_pilots.is_empty():
		_label("RESERVE PILOTS (survivors)")
		for p in gs.reserve_pilots:
			_pilot_block(p)
	_button("Back", _set_view.bind("command"))

func _pilot_block(p: Pilot) -> void:
	var names := []
	for id in p.traits:
		names.append(Pilot.TRAITS[id].name)
	var traits_text: String = ", ".join(names) if not names.is_empty() else "no traits"
	var xp_text: String = "MAX" if p.level >= Pilot.MAX_LEVEL else "%d/%d XP" % [int(p.xp), int(p.xp_needed())]
	var t := "  %s  Lv%d (%s)  [%s]\n" % [p.name, p.level, xp_text, p.personality_name()]
	t += "  Courage %d  Loyalty %d  Ambition %d\n" % [int(p.courage), int(p.loyalty), int(p.ambition)]
	t += "  Solo proficiency %d   Fatigue %d%%   Fights %d\n" % [int(p.proficiency), int(p.fatigue), p.fights]
	t += "  Feels: %s toward partner (bond %d)\n" % [p.mood(), int(p.bond)]
	if p.last_memory_text() != "":
		t += "  Remembers: %s\n" % p.last_memory_text()
	t += "  Traits: " + traits_text
	_label(t)
	if p.pending_picks > 0:
		_button("Choose trait: %s (%d)" % [p.name, p.pending_picks], _start_pick.bind(p))

func _start_pick(p: Pilot) -> void:
	pick_target = p
	view = "pick"
	_refresh()

func _build_pick() -> void:
	var p := pick_target
	if p == null or p.pending_picks <= 0:
		view = "pilots"
		_build_pilots()
		return

	# Find the partner so we can tell the player what a shared trait would do
	var partner: Pilot = null
	for j in GameState.jaegers:
		if j.pilots.has(p):
			for q in j.pilots:
				if q != p:
					partner = q

	_label("Choose a trait for %s" % p.name)
	for id in Pilot.TRAITS:
		if p.traits.has(id):
			continue
		var note := "Only you: half strength until your partner has it too."
		if partner != null and partner.traits.has(id):
			note = "Your partner has it: full strength if drift is %d+." % int(Jaeger.DRIFT_FULL)
		_label("%s\n%s\n%s" % [Pilot.TRAITS[id].name, Pilot.describe(id), note])
		_button("Take " + Pilot.TRAITS[id].name, _take_trait.bind(p, id))
	_button("Cancel", _set_view.bind("pilots"))

func _take_trait(p: Pilot, id: String) -> void:
	view = "pilots"
	pick_target = null
	GameState.pick_trait(p, id)
	_refresh()	
func _save_game() -> void:
	if SaveGame.save():
		GameState._log("Game saved.")
	else:
		GameState._log("Save failed.")
	GameState.changed.emit()

func _build_db() -> void:
	var gs := GameState
	_label("KAIJU DATABASE\nGlobal threat: %s (x%.2f)" % [gs.threat_label(), gs.threat_level()])
	if db_selected != -1 and gs.kaiju_db.has(db_selected):
		_db_detail(gs.kaiju_db[db_selected])
		_button("Back to list", func(): db_selected = -1; _refresh())
		_button("Back", _set_view.bind("command"))
		return
	var ids: Array = gs.kaiju_db.keys()
	ids.sort()
	if ids.is_empty():
		_label("No kaiju on record yet.")
	for id in ids:
		var g: Dictionary = gs.kaiju_db[id]
		_button("%s %s [%s]" % [g.designation, g.name, str(g.status).to_upper()],
			func(): db_selected = id; _refresh())
	var names := []
	for sid in gs.announced_species:
		names.append(KaijuGenome.SPECIES[sid].label)
	_label("Species detected: " + ", ".join(names))
	_button("Back", _set_view.bind("command"))

func _db_detail(g: Dictionary) -> void:
	var known: bool = int(g.encounters) > 0
	var sp: Dictionary = KaijuGenome.SPECIES[g.species]
	var t := "%s \"%s\"  [%s]\nSpecies: %s\n" % [g.designation, g.name, str(g.status).to_upper(), sp.label]
	t += "Temperament: %s\n" % (KaijuGenome.PERSONALITIES[g.personality].label if known else "unknown")
	t += "Threat estimate: %s\n" % KaijuEvolution.threat_estimate(g, known)
	t += "Encounters %d   Escapes %d   Jaegers destroyed %d\n" % [int(g.encounters), int(g.escapes), int(g.kills)]
	if g.status == "escaped":
		t += "Health: %d%%   Last seen at %s. Whereabouts unknown.\n" % [
			int(float(g.health_frac) * 100.0), GameState.cities.get(g.area, {"name": "?"}).name]
	_label(t)

	var obs := ", ".join(g.observed) if not g.observed.is_empty() else "none observed"
	var unseen: int = maxi(g.attacks.size() + g.specials.size() - g.observed.size(), 0)
	_label("Known abilities: %s%s" % [obs, "   (+%d unseen)" % unseen if unseen > 0 and known else ""])

	if g.mutations.is_empty():
		_label("Mutations: none")
	else:
		var m := "Mutations:"
		for id in g.mutations:
			m += "\n  %s: %s" % [KaijuEvolution.MUTATIONS[id].name, KaijuEvolution.MUTATIONS[id].desc]
		_label(m)
	if not g.injuries.is_empty():
		var inj := "Injuries:"
		for id in g.injuries:
			inj += "\n  %s (heals in about %dh)" % [KaijuEvolution.INJURIES[id].name, int(g.injuries[id])]
		_label(inj)
	if known:
		_label("Adaptations: " + KaijuEvolution.resist_text(g))
		var hist := "History:"
		for line in g.history.slice(maxi(g.history.size() - 6, 0)):
			hist += "\n  " + line
		_label(hist)
