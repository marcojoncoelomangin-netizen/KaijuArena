class_name Crew
extends Node

signal chatter(who: String, text: String, color: Color)

const EJECT_TIME := 3.0
const SIDE_LOCK_TIME := 5.0
const WANT_THRESHOLD := 0.5      # a pilot with a score above this wants out
const CHECK_INTERVAL := 1.0
const DIRE_HULL := 0.4           # autonomous decisions only happen below this hull fraction
const STRAIN_BASE := 3.0         # neural strain per second at middling proficiency
const STRAIN_MAX := 100.0

const LINES := {
	"want_out": {
		"loyal": ["Forgive me... we can't win this."],
		"fearful": ["We're going to die! I'm getting out!"],
		"heroic": ["Damn it... it's not worth both our lives. Ejecting."],
		"ambitious": ["This isn't worth dying for. I'm out."],
		"pragmatic": ["The numbers don't work. Ejecting while I can."],
		"default": ["I'm getting out of here."]},
	"object": {
		"loyal": ["We started this together. Stay with me!"],
		"fearful": ["Don't go! I can't do this alone!"],
		"heroic": ["Stay! We can finish this!"],
		"ambitious": ["Look at it, it's nearly dead. Stay!"],
		"pragmatic": ["Think. Leaving now is a mistake."],
		"default": ["Don't. Stay with me."]},
	"not_again": {"default": ["Not again... please, not again."]},
	"stay_loyal": {
		"loyal": ["I'm not leaving you. Not today."],
		"default": ["...Fine. We finish this together."]},
	"stay_glory": {
		"heroic": ["I'm not leaving until that thing is dead!"],
		"ambitious": ["Not a chance. This kill is mine."],
		"default": ["I'm finishing this."]},
	"comply": {
		"loyal": ["Copy... I'm sorry."],
		"fearful": ["Yes! Ejecting, ejecting!"],
		"heroic": ["...Understood. Ejecting."],
		"ambitious": ["Tch. Ejecting."],
		"pragmatic": ["Copy. Handing over controls."],
		"default": ["Copy. Ejecting."]},
	"forcing": {
		"loyal": ["I'm not losing you! Seat's going!"],
		"fearful": ["Forgive me, I have to!"],
		"heroic": ["You're getting out of here. That's an order!"],
		"ambitious": ["You're no use to me dead."],
		"pragmatic": ["Sorry. Ejecting you. Don't argue."],
		"default": ["Get out of the seat!"]},
	"saved_react": {
		"loyal": ["You didn't have to... thank you."],
		"default": ["...You saved my life."]},
	"overruled_react": {
		"heroic": ["You had no right!"],
		"ambitious": ["That was MY kill!"],
		"default": ["You took that fight away from me."]},
	"abandoned_react": {
		"loyal": ["You... left me?"],
		"fearful": ["Don't leave me alone in here!"],
		"heroic": ["Go. I'll finish it myself."],
		"ambitious": ["Fine. More glory for me."],
		"pragmatic": ["Understood. I have the controls."],
		"default": ["I've got it. I've got it."]},
	"stood_react": {
		"loyal": ["I knew you'd stay."],
		"default": ["...You stayed. Thanks."]},
	"overload": {
		"loyal": ["Together, then. All of it!"],
		"fearful": ["This is insane... okay, do it!"],
		"heroic": ["Everything we've got. Now!"],
		"ambitious": ["Push it past the limit!"],
		"pragmatic": ["Overriding safeties. Make it count."],
		"default": ["Overload engaged!"]},
	"blast": {"default": ["Reactor's going! Eject, eject!"]},
	"partner_down": {
		"loyal": ["No... no, no! Stay with me! ...I've got her. For you."],
		"fearful": ["They're not answering! I can't do this alone!"],
		"heroic": ["You'll be avenged. I swear it."],
		"ambitious": ["...Then I finish it alone."],
		"pragmatic": ["Partner's gone. Taking full neural load."],
		"default": ["They're gone... I have the controls."]},
}
var ejection_ok := true
var player
var jaeger: Jaeger
var pilots: Array[Pilot] = []
var both_ejected := false
# Per-pilot fight state (index 0 = left seat, 1 = right seat)
var fear := PackedFloat32Array([0.0, 0.0])
var cooldown := PackedFloat32Array([8.0, 8.0])
var insist := PackedFloat32Array([0.0, 0.0])
var refusal_time := PackedFloat32Array([-99.0, -99.0])
var refused: Array = [false, false]
var refusal_logged: Array = [false, false]

# Ejection state
var used := false                 # only one ejection per encounter
var ejecting_idx := -1
var ejected_idx := -1
var eject_timer := 0.0
var eject_cause := ""
var pending_hurt := 9.0
var lock_timer := 0.0

# Pilot deaths. A dead pilot leaves their seat like an ejection (ejected_idx);
# losing the last pilot leaves the Jaeger without anyone to fly it.
var killed: Array = [false, false]
var crew_lost := false

# Per-seat fight statistics for the battle summary (left seat = index 0)
var stats: Array = [
	{"swings": 0, "hits": 0, "damage": 0.0, "crits": 0, "peak_fear": 0.0},
	{"swings": 0, "hits": 0, "damage": 0.0, "crits": 0, "peak_fear": 0.0},
]
var weapon_uses: Array = [{}, {}]     # seat -> weapon id -> uses
var special_uses := 0
var special_damage := 0.0
var damage_taken := 0.0
var last_hit_seat := 0

# Solo state
var strain := 0.0
var peak_strain := 0.0
var overload_cd := 0.0

var clock := 0.0
var check_timer := CHECK_INTERVAL
var finished := false
var story: Array[String] = []     # events for the campaign log

func setup(p, jg: Jaeger) -> void:
	player = p
	jaeger = jg
	if jg != null and jg.pilots.size() == 2:
		for x in jg.pilots:
			pilots.append(x)
	else:
		pilots.append(Pilot.new())        # Quick Fight: temporary crew
		pilots.append(Pilot.new())
	for i in 2:
		fear[i] = _base_fear(i)
		cooldown[i] = randf_range(6.0, 10.0)
	ejection_ok = GameState.feature("ejection")
# ---------- Queries used by the player and HUD ----------
func solo() -> bool:
	return ejected_idx != -1

func active_pilots() -> Array:
	if ejected_idx == -1:
		return pilots
	return [pilots[1 - ejected_idx]]

func solo_pilot() -> Pilot:
	return pilots[1 - ejected_idx] if ejected_idx != -1 else null

func pair_drift() -> float:
	return jaeger.drift if jaeger != null else 72.0

# Which seat drives that arm: its own pilot, or the survivor when flying solo
func seat_for_side(side: String) -> int:
	var i := 0 if side == "left" else 1
	if ejected_idx == i:
		return 1 - i
	return i

func pilot_for_side(side: String) -> Pilot:
	return pilots[seat_for_side(side)]

# ---------- Fight statistics ----------
func record_use(side: String, weapon: String) -> void:
	if side == "special":
		special_uses += 1
		for i in seated():
			weapon_uses[i][weapon] = int(weapon_uses[i].get(weapon, 0)) + 1
		return
	var i := seat_for_side(side)
	stats[i].swings += 1
	weapon_uses[i][weapon] = int(weapon_uses[i].get(weapon, 0)) + 1

func record_hit(side: String, dmg: float) -> void:
	if side == "special":
		special_damage += dmg
		var seats := seated()
		for i in seats:
			stats[i].damage += dmg / float(seats.size())
		return
	var i := seat_for_side(side)
	stats[i].hits += 1
	stats[i].damage += dmg
	last_hit_seat = i

func record_crit() -> void:
	stats[last_hit_seat].crits += 1

func side_locked(side: String) -> bool:
	var i := 0 if side == "left" else 1
	return ejected_idx == i and lock_timer > 0.0

func _prof() -> float:
	var sp := solo_pilot()
	return sp.proficiency / 100.0 if sp != null else 1.0

func move_mult() -> float:
	var strain_pen := 1.0 - clampf((strain - 50.0) / 50.0, 0.0, 1.0) * 0.2
	if not solo() or _solo_master():
		return strain_pen
	return lerpf(0.65, 0.95, _prof()) * strain_pen
	
func damage_mult() -> float:
	return lerpf(0.6, 0.95, _prof()) if solo() and not _solo_master() else 1.0

func cooldown_mult() -> float:
	return lerpf(1.5, 1.05, _prof()) if solo() and not _solo_master() else 1.0

# Lone Wolf: the solo pilot flies without the usual penalties
func _solo_master() -> bool:
	var sp := solo_pilot()
	return sp != null and not sp.kia and sp.own_bonus("solo_mastery") > 0.0

func _hull_frac() -> float:
	var h: float = player.health
	var m: float = player.max_health
	return clampf(h / m, 0.0, 1.0)

func _kaiju_frac() -> float:
	var k = get_tree().get_first_node_in_group("kaiju")
	if k == null:
		return 1.0
	return clampf(float(k.health) / float(k.max_health), 0.0, 1.0)

func _base_fear(i: int) -> float:
	# Courage sets the floor; lingering fear and a low mood raise it before the fight even starts
	var p := pilots[i]
	return (100.0 - p.courage) * 0.4 + p.fear * 0.3 + maxf(50.0 - p.morale, 0.0) * 0.2

func _drift(amount: float) -> void:
	if jaeger != null:
		jaeger.drift = clampf(jaeger.drift + amount, 0.0, 100.0)

# ---------- Events from the player ----------
func on_hit(amount: float) -> void:
	damage_taken += amount
	for i in 2:
		var p := pilots[i]
		var mult := 1.3 if p.personality == "fearful" else 1.0
		var calm := 1.0 - minf(float(p.fights), 12.0) * 0.03      # experience steadies nerves
		var nerve := 1.0 - clampf(p.own_bonus("fear_resist"), 0.0, 0.9)
		fear[i] = minf(fear[i] + amount * 0.9 * mult * calm * nerve, 100.0)
		stats[i].peak_fear = maxf(float(stats[i].peak_fear), fear[i])

func on_punch_landed() -> void:
	for i in 2:
		fear[i] = maxf(fear[i] - (4.0 if pilots[i].personality == "heroic" else 2.0), 0.0)

# ---------- Decision scoring ----------
func _holds(i: int) -> Dictionary:
	var p := pilots[i]
	return {
		"loyal": p.loyalty / 100.0 * (0.25 + p.bond / 100.0 * 0.35),
		"glory": p.ambition / 100.0 * (1.0 - _kaiju_frac()) * 0.7
			+ (0.1 if p.personality == "heroic" else 0.0),
		"exp": minf(float(p.fights), 10.0) * 0.01 + (p.level - 1) * 0.03,
	}

# How badly pilot i wants to leave right now. Above WANT_THRESHOLD = wants out.
func want_score(i: int) -> float:
	var p := pilots[i]
	var h := _holds(i)
	var danger := clampf((0.5 - _hull_frac()) / 0.5, 0.0, 1.0)
	var s: float = danger + fear[i] / 100.0 * 0.5 + p.fatigue / 100.0 * 0.25 \
		- p.courage / 100.0 * 0.4 - float(h.loyal) - float(h.glory) - float(h.exp) \
		+ maxf(40.0 - p.morale, 0.0) / 100.0 * 0.4
	if p.personality == "pragmatic":
		s += 0.12
	return s

# ---------- Main loop ----------
func _physics_process(delta: float) -> void:
	if player == null or player.dead or Game.ending or Game.intro or crew_lost:
		return
	clock += delta
	for i in 2:
		cooldown[i] = maxf(cooldown[i] - delta, 0.0)
		fear[i] = move_toward(fear[i], _base_fear(i), 1.5 * delta)
		if clock - refusal_time[i] > 6.0:
			insist[i] = 0.0

	if ejecting_idx != -1:
		eject_timer -= delta
		if eject_timer <= 0.0:
			_complete_eject()
	if ejected_idx != -1:
		_tick_strain(delta)
	elif player.overload_active:
		_tick_overload_strain(delta)
	elif ejecting_idx == -1 and not used and ejection_ok:
		check_timer -= delta
		if check_timer <= 0.0:
			check_timer = CHECK_INTERVAL
			_autonomy()

func _tick_strain(delta: float) -> void:
	lock_timer = maxf(lock_timer - delta, 0.0)
	overload_cd = maxf(overload_cd - delta, 0.0)
	var sp := solo_pilot()
	var rate := STRAIN_BASE * lerpf(1.6, 0.35, _prof()) * (1.0 + sp.fatigue / 100.0 * 0.3) \
		* (1.0 - clampf(sp.own_bonus("strain_resist"), 0.0, 0.85))
	strain = minf(strain + rate * delta, STRAIN_MAX)
	peak_strain = maxf(peak_strain, strain)
	if strain >= STRAIN_MAX and overload_cd <= 0.0:
		strain = 65.0
		overload_cd = 6.0
		player._stun(1.5)
		chatter.emit("SYSTEM", "NEURAL OVERLOAD", Color(1.0, 0.3, 0.3))

# ---------- Autonomous decisions (deliberately rare) ----------
func _autonomy() -> void:
	if _hull_frac() > DIRE_HULL:
		return
	var order := [0, 1]
	order.shuffle()

	# 1) A pilot wants out
	for i in order:
		if cooldown[i] > 0.0:
			continue
		var s := want_score(i)
		if s >= WANT_THRESHOLD and randf() < 0.45:
			_propose_self_eject(i, s)
			return

	# 2) A loyal pilot overrules a partner who refused to leave
	if _hull_frac() <= 0.25:
		for i in order:
			var other: int = 1 - i
			var p := pilots[i]
			if refused[other] and cooldown[i] <= 0.0 and p.loyalty >= 55.0 \
					and p.courage >= 40.0 and p.bond >= 40.0 and randf() < 0.3:
				cooldown[i] = 30.0
				_say(i, _line("forcing", p))
				story.append("%s forced %s out of the Jaeger." % [p.name, pilots[other].name])
				_start_eject(other, "forced")
				return

func _propose_self_eject(i: int, s: float) -> void:
	var r := 1 - i
	var p := pilots[i]
	var q := pilots[r]
	cooldown[i] = 12.0
	_say(i, _line("want_out", p))

	# Partner already wants out too: no argument
	if want_score(r) >= WANT_THRESHOLD:
		pending_hurt = 4.0
		_start_eject(i, "self")
		return

	# Partner disagrees: does the plea work?
	var objection: float = q.loyalty / 100.0 * 0.35 + q.bond / 100.0 * 0.3 \
		+ q.courage / 100.0 * 0.15 + q.ambition / 100.0 * (1.0 - _kaiju_frac()) * 0.3 \
		- want_score(r) * 0.3 + randf_range(-0.08, 0.08)
	var burned := q.count_memories("abandoned") > 0
	if burned:
		objection += 0.1
	var resolve := 0.35 + (s - WANT_THRESHOLD) * 1.2 + fear[i] / 100.0 * 0.2
	_after(1.0, func(): _say(r, _line("not_again" if burned else "object", q)))

	if objection > resolve:
		cooldown[i] = 25.0
		_after(2.4, func(): _say(i, _line("stay_loyal", p)))
		_after(3.8, func(): _say(r, _line("stood_react", q)))
		q.remember("stood_by", p.name, 8.0)
		_drift(4.0)
		story.append("%s talked %s out of ejecting. They remember it." % [q.name, p.name])
	else:
		pending_hurt = 14.0
		_start_eject(i, "self")

# ---------- Player orders ----------
func order_eject(side: String) -> void:
	if player == null or player.dead or Game.ending:
		return
	if player.overload_active:
		chatter.emit("SYSTEM", "Ejection locked: reactor overload in progress.", Color(1.0, 0.4, 0.3))
		return
	if not ejection_ok:
		chatter.emit("SYSTEM", "Ejection systems not installed. Research them first.", Color(0.8, 0.8, 0.8))
		return
	if used or ejecting_idx != -1:
		chatter.emit("SYSTEM", "Ejection already used this encounter.", Color(0.7, 0.7, 0.7))
		return
	var i := 0 if side == "left" else 1
	var p := pilots[i]
	var h := _holds(i)
	var danger := clampf((0.6 - _hull_frac()) / 0.6, 0.0, 1.0)
	var resist: float = float(h.loyal) + float(h.glory)
	if p.personality == "pragmatic":
		resist -= 0.1
	var chance := clampf(0.95 - maxf(resist - 0.15, 0.0) * 1.6 + danger * 0.4 + insist[i], 0.05, 1.0)

	if randf() <= chance:
		_say(i, _line("comply", p), 0.3)
		pending_hurt = 4.0
		_start_eject(i, "order")
		return

	# The pilot resists. Giving the order again soon makes them more willing.
	refused[i] = true
	refusal_time[i] = clock
	insist[i] += 0.3
	var for_glory: bool = float(h.glory) > float(h.loyal)
	_say(i, _line("stay_glory" if for_glory else "stay_loyal", p), 0.3)
	if not refusal_logged[i]:
		refusal_logged[i] = true
		var q := pilots[1 - i]
		if for_glory:
			q.remember("reckless", p.name, -3.0)
			story.append("%s refused to eject, chasing glory. %s noticed." % [p.name, q.name])
		else:
			q.remember("stood_by", p.name, 6.0)
			_drift(3.0)
			story.append("%s refused to eject and stayed by %s." % [p.name, q.name])

# ---------- Ejection ----------
func _start_eject(i: int, cause: String) -> void:
	used = true
	ejecting_idx = i
	eject_timer = EJECT_TIME / (1.0 + pilots[i].own_bonus("eject_speed"))
	eject_cause = cause
	player.add_trauma(0.4)

func _complete_eject() -> void:
	var i := ejecting_idx
	var r := 1 - i
	var p := pilots[i]
	var q := pilots[r]
	ejecting_idx = -1
	ejected_idx = i
	lock_timer = SIDE_LOCK_TIME
	p.ejected = true

	match eject_cause:
		"self":
			q.remember("abandoned", p.name, -pending_hurt)
			_drift(-pending_hurt * 0.8)
			story.append("%s ejected on their own. %s remembers being left behind." % [p.name, q.name])
			_after(1.2, func(): _say(r, _line("abandoned_react", q)))
		"order":
			q.remember("abandoned", p.name, -4.0)
			_drift(-3.0)
			story.append("%s ejected on orders." % p.name)
			_after(1.2, func(): _say(r, _line("abandoned_react", q)))
		"forced":
			var robbed: bool = p.ambition > 65.0 and _kaiju_frac() < 0.35
			if robbed:
				p.remember("overruled", q.name, -8.0)
				_drift(-4.0)
				story.append("%s was forced out and resents it." % p.name)
				_after(1.4, func(): _say(i, _line("overruled_react", p)))
			else:
				p.remember("saved", q.name, 12.0)
				_drift(5.0)
				story.append("%s was saved by %s." % [p.name, q.name])
				_after(1.4, func(): _say(i, _line("saved_react", p)))

	_spawn_pod(i)
	player.add_trauma(0.9)
	player.apply_loadout()           # traits and solo penalties change now

func _spawn_pod(i: int) -> void:
	var pod := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.7
	s.height = 1.4
	s.radial_segments = 8
	s.rings = 4
	pod.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.8, 0.2)
	pod.material_override = m
	get_tree().current_scene.add_child(pod)
	var head: Node3D = player.head
	var side := -1.0 if i == 0 else 1.0
	pod.global_position = head.global_position + head.global_transform.basis.x * side * 2.0
	var tw := pod.create_tween()
	tw.tween_property(pod, "global_position:y", pod.global_position.y + 35.0, 1.8) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(pod.queue_free)
	Fx.splash(player.global_position, 0.8)

# ---------- End of fight ----------
func finish_fight(won: bool) -> void:
	if finished:
		return
	finished = true
	for p in pilots:
		p.fights += 1
		p.fatigue = minf(p.fatigue + 12.0 * (1.0 - clampf(p.own_bonus("fatigue_resist"), 0.0, 0.9)), 100.0)
	var sp := solo_pilot()
	if sp != null and not sp.kia:
		sp.fatigue = minf(sp.fatigue + peak_strain * 0.3, 100.0)
		sp.proficiency = minf(sp.proficiency + (6.0 if won else 3.0), 100.0)
		if won:
			sp.bond = minf(sp.bond + 3.0, 100.0)       # relief at being alive
		story.append("%s flew solo (peak strain %d%%)." % [sp.name, int(peak_strain)])
	elif ejecting_idx == -1 and won:
		for p in pilots:
			p.bond = minf(p.bond + 3.0, 100.0)         # fought it out together

# ---------- Helpers ----------
func _line(event: String, p: Pilot) -> String:
	var table: Dictionary = LINES[event]
	var arr: Array = table.get(p.personality, table["default"])
	return arr.pick_random()

func _say(i: int, text: String, delay := 0.0) -> void:
	var color := Color(0.5, 0.9, 1.0) if i == 0 else Color(1.0, 0.75, 0.4)
	var who: String = pilots[i].name
	if delay <= 0.0:
		chatter.emit(who, text, color)
	else:
		_after(delay, func(): chatter.emit(who, text, color))

# A timer that dies with this node, so a scene change can't leave a dangling callback
func _after(delay: float, fn: Callable) -> void:
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = maxf(delay, 0.01)
	add_child(t)
	t.timeout.connect(func():
		fn.call()
		t.queue_free())
	t.start()
# ---------- Reactor overload ----------
func begin_overload() -> void:
	_say(0, _line("overload", pilots[0]))
	_say(1, _line("overload", pilots[1]), 0.8)

# Poorly synced pilots destabilise the reactor faster
func overload_rate_mult() -> float:
	var d: float = jaeger.drift if jaeger != null else 60.0
	return lerpf(1.3, 0.9, clampf(d / 100.0, 0.0, 1.0))

func _tick_overload_strain(delta: float) -> void:
	overload_cd = maxf(overload_cd - delta, 0.0)
	var inst: float = player.instability
	strain = minf(strain + (1.0 + inst / 100.0 * 7.0) * delta, STRAIN_MAX)
	peak_strain = maxf(peak_strain, strain)
	if strain >= STRAIN_MAX and overload_cd <= 0.0:
		strain = 70.0
		overload_cd = 5.0
		player._stun(1.2)
		chatter.emit("SYSTEM", "NEURAL OVERLOAD", Color(1.0, 0.3, 0.3))

# Reactor breach: both pilots are thrown clear automatically
func eject_both() -> void:
	both_ejected = true
	used = true
	for p in pilots:
		p.ejected = true                 # the campaign uses this flag to decide who survives
		p.bond = minf(p.bond + 4.0, 100.0)
	_say(0, _line("blast", pilots[0]))
	_say(1, _line("blast", pilots[1]), 0.5)
	_spawn_pod(0)
	_spawn_pod(1)
	story.append("The reactor went critical. Both pilots were auto-ejected and survived.")

# ---------- Pilot death ----------
# Seats still occupied by a living pilot (an ejecting pilot is still aboard)
func seated() -> Array:
	var out := []
	if both_ejected or crew_lost:
		return out
	for i in 2:
		if i != ejected_idx and not killed[i]:
			out.append(i)
	return out

func kill_pilot(i: int) -> void:
	if killed[i] or crew_lost or not seated().has(i):
		return
	killed[i] = true
	var p := pilots[i]
	p.kia = true
	var r := 1 - i
	chatter.emit("MEDICAL", "%s: NO VITALS" % p.name.to_upper(), Color(1.0, 0.2, 0.2))
	player.add_trauma(0.8)

	# Any ejection in progress is aborted: someone has to stay and fly
	if ejecting_idx != -1:
		ejecting_idx = -1
		eject_timer = 0.0

	if ejected_idx == -1:
		# Like an ejection: the survivor carries the full neural load from now on
		used = true
		ejected_idx = i
		lock_timer = SIDE_LOCK_TIME
		var q := pilots[r]
		q.remember("lost_partner", p.name, 0.0)
		_drift(-6.0)
		story.append("%s was killed in the cockpit. %s fought on alone." % [p.name, q.name])
		_after(1.6, func():
			if not crew_lost:
				_say(r, _line("partner_down", q)))
		player.apply_loadout()
	else:
		crew_lost = true
		story.append("%s was killed in the cockpit. With no one left at the controls, the Jaeger went silent." % p.name)
		player.on_crew_lost()
