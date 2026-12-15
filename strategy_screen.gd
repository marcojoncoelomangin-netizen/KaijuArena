extends CanvasLayer

const WeatherScript = preload("res://weather.gd")

var hangar_jaeger: Jaeger = null
const SLOT_NAMES := {"weapon_l": "Left weapon [Q]", "weapon_r": "Right weapon [E]",
	"special": "Special", "legs": "Legs", "torso": "Torso", "reactor": "Reactor"}

var info: RichTextLabel
var db_selected := -1
var actions: VBoxContainer
var view := "command"
var selected_city := ""
var pv: PilotViews
var top_bar: HBoxContainer
var into: Container           # where _label/_button add (the action list, or a grid inside it)

func _ready() -> void:
	pv = PilotViews.new(self)
	Game.enter_menu()
	if not GameState.campaign_active:
		GameState.new_game()
	GameState.changed.connect(_refresh)

	var root := UiStyle.screen_root(self)
	UiStyle.backdrop(root).mouse_filter = Control.MOUSE_FILTER_IGNORE

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 5)
	root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 5)
	margin.add_child(outer)

	# Top bar: the numbers you check every turn
	var top := UiStyle.panel(UiStyle.PANEL, UiStyle.BORDER, 3.0)
	outer.add_child(top)
	top_bar = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 14)
	top.add_child(top_bar)

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 5)
	outer.add_child(row)

	# Left column: the map, with its own reserved space (nothing can overlap it)
	var map_frame := UiStyle.panel(UiStyle.PANEL_DEEP, UiStyle.BORDER_DIM, 2.0)
	map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(map_frame)
	var map := preload("res://map_view.gd").new()
	map.custom_minimum_size = Vector2(210, 0)
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map.city_clicked.connect(_on_city_clicked)
	map_frame.add_child(map)

	# Middle column: status readout
	var info_frame := UiStyle.panel()
	info_frame.custom_minimum_size = Vector2(178, 0)
	row.add_child(info_frame)
	info = RichTextLabel.new()
	info.bbcode_enabled = true
	info.scroll_active = true
	for k in ["normal_font_size", "bold_font_size"]:
		info.add_theme_font_size_override(k, UiStyle.SIZE_BODY - 1)
	info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_frame.add_child(info)

	# Right column: the current view's actions
	var act_frame := UiStyle.panel()
	act_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(act_frame)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	act_frame.add_child(scroll)

	actions = VBoxContainer.new()
	into = actions
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_theme_constant_override("separation", 4)
	scroll.add_child(actions)
	if not GameState.game_over: SaveGame.save()

	_refresh()

func _on_city_clicked(id: String) -> void:
	selected_city = id
	_refresh()

# Auto-resolved fights get the same recap screen as played ones, over the command screen
var recap_layer: CanvasLayer
func _show_recap() -> void:
	if recap_layer != null:
		return
	recap_layer = CanvasLayer.new()
	recap_layer.layer = 20
	add_child(recap_layer)
	var recap := BattleRecap.new()
	recap_layer.add_child(recap)
	recap.setup(GameState.last_summary, func():
		GameState.last_summary = {}
		recap_layer.queue_free()
		recap_layer = null
		_refresh())

func _set_view(v: String) -> void:
	db_selected = -1
	hangar_jaeger = null
	view = v
	_refresh()

func _refresh() -> void:
	var gs := GameState

	# ---------- Top bar ----------
	for c in top_bar.get_children():
		c.queue_free()
	top_bar.add_child(UiStyle.label("PPDC COMMAND", UiStyle.SIZE_HEADING, UiStyle.ACCENT))
	_stat("", gs.clock_text(), UiStyle.TEXT)
	_stat("Funds", str(int(gs.funds)), UiStyle.GOLD)
	_stat("Confidence", "%d%%" % int(gs.confidence),
		UiStyle.GOOD if gs.confidence >= 50.0 else (UiStyle.GOLD if gs.confidence >= 25.0 else UiStyle.BAD))
	var tl: float = gs.threat_level()
	_stat("Threat", "%s x%.2f" % [gs.threat_label(), tl],
		UiStyle.GOOD if tl < 1.2 else (UiStyle.GOLD if tl < 1.6 else UiStyle.BAD))
	_weather_stat()

	# ---------- Info panel ----------
	var t := ""
	t += _h("JAEGERS")
	for j in gs.jaegers:
		var dead: bool = j.status == Jaeger.Status.DESTROYED
		var sc := "#7dffb0" if j.status == Jaeger.Status.READY else ("#ff6a55" if dead else "#ffd866")
		t += "[b]%s[/b]  [color=%s]%s[/color]%s\n" % [j.name, sc, j.status_name(),
			" [color=#ffd866]RUSH[/color]" if j.rush else ""]
		if not dead:
			var hc := "#7dffb0" if j.hull >= 70.0 else ("#ffd866" if j.hull >= 35.0 else "#ff6a55")
			t += "[color=#9fb4c8]  hull [/color][color=%s]%d%%[/color][color=#9fb4c8]  %s[/color]" % [hc, int(j.hull), gs.domes[j.home].name.replace("Shatterdome ", "")]
			if j.status in [Jaeger.Status.DEPLOYING, Jaeger.Status.RETURNING, Jaeger.Status.REPAIRING, Jaeger.Status.TRANSFERRING]:
				t += "[color=#9fb4c8]  until %.0fh[/color]" % j.busy_until
			t += "\n"
			if j.part_missing() > 0.0:
				t += "[color=#9fb4c8]  %s[/color]%s\n" % [j.parts_short(), "  [color=#ff8a55]SCORCHED[/color]" if j.burnout > 0.0 else ""]
	if gs.pending_picks_total() > 0:
		t += "[color=#ffd866]Pilots have trait choices waiting![/color]\n"

	t += _h("ACTIVE KAIJU")
	if gs.open_alerts().is_empty():
		t += "[color=#9fb4c8]All quiet.[/color]\n"
	for a in gs.open_alerts():
		t += "[b]%s[/b] at %s  x%.2f\n" % [a.kaiju_name, a.city_name, gs.kaiju_power(a, gs.clock)]
		t += "[color=#9fb4c8]  response en route[/color]\n" if a.assigned != null else "[color=#ff6a55]  UNANSWERED[/color]\n"

	t += _h("DOMES")
	for id in gs.domes:
		var d: Dictionary = gs.domes[id]
		t += "%s  [color=#9fb4c8]fund %d, bay Lv%d[/color]\n" % [d.name, int(d.fund), d.bay]

	var eco := gs.eco
	t += _h("RESEARCH")
	if eco.current != "":
		t += "%s  [color=#9fb4c8]%d/%d pts[/color]\n" % [Economy.TECH[eco.current].name, int(eco.progress.get(eco.current, 0.0)),
			int(Economy.TECH[eco.current].cost)]
	else:
		t += "[color=#9fb4c8]Idle[/color]\n"
	var mats := []
	for m in eco.materials:
		if int(eco.materials[m]) > 0:
			mats.append("%d %s" % [int(eco.materials[m]), Economy.MATERIALS[m].name])
	if not mats.is_empty():
		t += "[color=#9fb4c8]Materials: %s[/color]\n" % ", ".join(mats)

	t += _h("LOG")
	for m in gs.messages.slice(0, 8):
		t += "[color=#c8d4e0]%s[/color]\n" % m
	info.text = t.strip_edges(true, false)

	# ---------- Action panel ----------
	for c in actions.get_children():
		c.queue_free()

	if gs.game_over:
		_label("GAME OVER\n" + gs.game_over_reason)
		_button("New Campaign", GameState.new_game)
		_button("Main Menu", Game.to_menu)
		return

	# A fight just ended, or a decision is waiting: these come before everything else
	if not gs.last_summary.is_empty():
		_show_recap()
	if not gs.events.queue.is_empty():
		pv.build_event()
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
		pv.build_roster()
		return
	if view == "pilot":
		pv.build_pilot()
		return
	if view == "activity":
		pv.build_activity()
		return
	if view == "recruit":
		pv.build_recruit()
		return
	_label("ORDERS")
	# Fights waiting to be resolved
	for j in gs.pending_fights():
		if j.target.get("scav", false):
			_label("%s is at the salvage site at %s%s." % [j.name, j.target.city_name,
				" (second kaiju!)" if j.target.attack else ""])
			_conditions(j.target)
			_button("Begin escort mission", gs.start_arena_fight.bind(j))
			_button("Auto-resolve escort", gs.auto_resolve_scav.bind(j))
			continue
		var power := gs.kaiju_power(j.target, gs.clock)
		_label("%s is at %s (kaiju x%.2f)" % [j.name, j.target.city_name, power])
		_conditions(j.target)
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
				_conditions(a)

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
	for j in gs.jaegers:
		if j.status == Jaeger.Status.ON_SITE:
			_label("%s is holding at the kill site. Decide on salvage before advancing time." % j.name)
	_label("OPERATIONS")
	var picks := gs.pending_picks_total()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	actions.add_child(grid)
	into = grid
	_button("Pilots%s" % (" (%d new!)" % picks if picks > 0 else ""), _set_view.bind("pilots"))
	_button("Hangar & Transfers", _set_view.bind("hangar"))
	_button("Shop", _set_view.bind("shop"))
	_button("Research", _set_view.bind("tech"))
	_button("Salvage", _set_view.bind("scav"))
	_button("Black Market", _set_view.bind("black"))
	_button("Domes & Repairs", _set_view.bind("domes"))
	_button("Kaiju Database", _set_view.bind("db"))
	_button("Save Game", _save_game)
	_button("Main Menu", Game.to_menu)
	into = actions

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
# Section titles are written in caps ("SHOP   Treasury: 600", "HISTORY\n..."): the caps words
# become a heading and the rest is body text. Everything else is plain body text.
func _label(text: String) -> void:
	var n := 0
	var first_line := text.get_slice("\n", 0)
	for w in first_line.split(" ", false):
		var bare := w.trim_suffix(":")
		if bare == "&" or (bare.length() >= 2 and bare == bare.to_upper() and bare != bare.to_lower() and bare[0] != "["):
			n += 1
		else:
			break
	if n == 0:
		into.add_child(UiStyle.para(text, UiStyle.SIZE_BODY, UiStyle.TEXT))
		return
	var head := " ".join(first_line.split(" ", false).slice(0, n))
	var shown := head.trim_suffix(":")
	var rest := text.substr(text.find(head) + head.length()).strip_edges()
	var first_in_view := actions.get_child_count() == 0 or _all_queued(actions)
	actions.add_child(UiStyle.heading(shown, UiStyle.SIZE_TITLE if first_in_view else UiStyle.SIZE_HEADING,
		UiStyle.ACCENT if first_in_view else UiStyle.HEADING))
	if rest != "":
		actions.add_child(UiStyle.para(rest, UiStyle.SIZE_BODY - 1, UiStyle.MUTED))

func _all_queued(n: Node) -> bool:
	for c in n.get_children():
		if not c.is_queued_for_deletion():
			return false
	return true

func _button(text: String, callback: Callable, disabled := false) -> void:
	var b := Button.new()
	b.text = text
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # long trait/activity text mustn't widen the column
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = disabled
	if callback.is_valid():
		b.pressed.connect(callback)
	into.add_child(b)

func _stat(name: String, value: String, color: Color) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	if name != "":
		h.add_child(UiStyle.label(name, UiStyle.SIZE_SMALL + 1, UiStyle.MUTED))
	h.add_child(UiStyle.label(value, UiStyle.SIZE_BODY, color))
	top_bar.add_child(h)

func _h(title: String) -> String:
	return "\n[font_size=%d][color=#8cc0eb]%s[/color][/font_size]\n" % [UiStyle.SIZE_HEADING, title]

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

# Battlefield and forecast for a mission (rolled once, then fixed until it is resolved)
func _conditions(m: Dictionary) -> void:
	BattleMaps.ensure(m)
	actions.add_child(UiStyle.para("Battlefield: %s   Weather: %s" % [BattleMaps.label_of(m.map),
		WeatherScript.forecast_text(m.weather)], UiStyle.SIZE_BODY - 1, _weather_color(m.weather)))

# Top-bar forecast for the newest open alert (each mission keeps its own weather)
func _weather_stat() -> void:
	var open: Array = GameState.open_alerts()
	if open.is_empty():
		_stat("Weather", "No alerts", UiStyle.MUTED)
		return
	var a: Dictionary = open.back()
	BattleMaps.ensure(a)
	_stat("Weather", "%s: %s" % [a.city_name, WeatherScript.label_of(a.weather)], _weather_color(a.weather))

func _weather_color(weather_id: String) -> Color:
	match weather_id:
		"clear": return UiStyle.MUTED
		"thunderstorm", "sea_storm": return UiStyle.BAD
		_: return UiStyle.GOLD
