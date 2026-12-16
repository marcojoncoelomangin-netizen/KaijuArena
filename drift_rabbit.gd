class_name DriftRabbit
extends Node

# "Chasing the rabbit": a pilot latches onto a memory mid-fight. It starts as flickers of the
# memory on their half of the view, deepens into a bleed that slows the Jaeger, and if nobody
# pulls them back they are lost in it and their side of the Jaeger stops answering.
# The partner pulls them back by holding X; close pairs do it faster.
#
# Memory images: any png/jpg/webp in res://memories/. A file whose name shares a word with the
# pilot's backstory or past job (e.g. "firefighter_blaze.png") is preferred for that pilot.

const MEMORY_DIR := "res://memories/"
const CHECK := 1.0
const BLEED_AT := 35.0
const LOST_AT := 70.0
const LOST_LIMIT := 5.0            # seconds lost before it does lasting harm
const COOLDOWN := 22.0
const PULL_KEY := KEY_X
const STAGE_NAMES := ["", "FLICKER", "BLEED", "LOST"]

var player
var crew: Crew
var layer: CanvasLayer
var halves: Array = []             # TextureRect per seat
var mats: Array = []
var depth := [0.0, 0.0]            # 0-100: how far into the memory
var lost_t := [0.0, 0.0]
var cd := [14.0, 14.0]             # grace period at the start of a fight
var peak := [0, 0]                 # deepest stage reached this episode
var flash_t := [0.0, 0.0]          # cosmetic flashes (drift start)
var flash_s := [0.0, 0.0]
var check_t := CHECK
var t := 0.0

func setup(p, c: Crew) -> void:
	player = p
	crew = c
	add_to_group("drift_rabbit")
	layer = CanvasLayer.new()
	layer.layer = 31                   # above the drift blue of the deploy intro
	add_child(layer)
	var shader := load("res://memory_flash.gdshader") as Shader
	for i in 2:
		var r := TextureRect.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		r.anchor_left = 0.0 if i == 0 else 0.5
		r.anchor_right = 0.5 if i == 0 else 1.0
		r.anchor_bottom = 1.0
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("inner_left", 0.0 if i == 0 else 1.0)
		r.material = m
		r.visible = false
		layer.add_child(r)
		halves.append(r)
		mats.append(m)

# ---------- Memory images ----------
static func memory_paths() -> Array:
	var out := []
	var d := DirAccess.open(MEMORY_DIR)
	if d == null:
		return out
	for f in d.get_files():
		var f2: String = f.trim_suffix(".import").trim_suffix(".remap")   # exports only list these
		if f2.get_extension().to_lower() in ["png", "jpg", "jpeg", "webp"] and not out.has(MEMORY_DIR + f2):
			out.append(MEMORY_DIR + f2)
	return out

static func pick_image(p: Pilot) -> Texture2D:
	var paths := memory_paths()
	if paths.is_empty():
		return null
	var words := (p.backstory + " " + p.occupation).to_lower()
	var matches := paths.filter(func(path: String) -> bool:
		for w in path.get_file().get_basename().to_lower().split("_"):
			if w.length() > 3 and words.contains(w):
				return true
		return false)
	return load((matches if not matches.is_empty() else paths).pick_random()) as Texture2D

func _set_image(i: int) -> void:
	halves[i].texture = pick_image(crew.pilots[i])

## Brief cosmetic flash of a pilot's memory (used while the drift initialises).
func flash(i: int, duration := 0.2, strength := 0.55) -> void:
	_set_image(i)
	flash_t[i] = duration
	flash_s[i] = strength

# ---------- Episodes ----------
func stage(i: int) -> int:
	if depth[i] <= 0.0:
		return 0
	if depth[i] < BLEED_AT:
		return 1
	return 2 if depth[i] < LOST_AT else 3

func _process(delta: float) -> void:
	if player == null or crew == null:
		return
	t += delta
	var active: bool = not (player.dead or Game.ending or Game.intro or crew.solo()
		or crew.both_ejected or crew.crew_lost or crew.ejecting_idx != -1)
	for i in 2:
		cd[i] = maxf(cd[i] - delta, 0.0)
		flash_t[i] = maxf(flash_t[i] - delta, 0.0)
	if active:
		check_t -= delta
		if check_t <= 0.0:
			check_t = CHECK
			for i in 2:
				if depth[i] <= 0.0 and cd[i] <= 0.0 and depth[1 - i] <= 0.0 and randf() < trigger_chance(i):
					start(i)
		for i in 2:
			if depth[i] > 0.0:
				_tick(i, delta)
	else:
		for i in 2:
			if depth[i] > 0.0:
				_end(i, false)
	_sync_crew()
	_draw()

## Fear, low drift and low morale open the door; brave, steady pilots rarely wander.
func trigger_chance(i: int) -> float:
	var p: Pilot = crew.pilots[i]
	var risk := clampf((60.0 - crew.pair_drift()) / 60.0, 0.0, 1.0) * 0.5 \
		+ crew.fear[i] / 100.0 * 0.6 \
		+ clampf((45.0 - p.morale) / 45.0, 0.0, 1.0) * 0.3 \
		+ p.fear / 100.0 * 0.3 \
		- p.own_bonus("fear_resist") * 0.3
	if risk < 0.25:
		return 0.0
	return risk * 0.05

func start(i: int) -> void:
	var p: Pilot = crew.pilots[i]
	depth[i] = 1.0
	lost_t[i] = 0.0
	peak[i] = 1
	_set_image(i)
	crew.chatter.emit("DRIFT", "%s is chasing the rabbit. Hold [X] to pull them back." % p.name,
		Color(1.0, 0.7, 0.3))

func _pull_rate(i: int) -> float:
	var p: Pilot = crew.pilots[i]
	var partner: Pilot = crew.pilots[1 - i]
	var rate := 42.0 + partner.affinity(p) * 0.25
	match p.relation_kind(partner):
		"sibling", "married":
			rate += 15.0
		"dating", "friend":
			rate += 8.0
	return rate

func _tick(i: int, delta: float) -> void:
	var p: Pilot = crew.pilots[i]
	var before := stage(i)
	var grow := 6.0 + crew.fear[i] * 0.12 + maxf(55.0 - crew.pair_drift(), 0.0) * 0.15
	if depth[i] < BLEED_AT:
		grow -= p.courage * 0.08        # a steady pilot can shake off a flicker alone
	if Input.is_physical_key_pressed(PULL_KEY):
		depth[i] -= _pull_rate(i) * delta
	else:
		depth[i] += grow * delta
	depth[i] = clampf(depth[i], 0.0, 100.0)
	if depth[i] <= 0.0:
		_end(i, Input.is_physical_key_pressed(PULL_KEY))
		return
	var now := stage(i)
	peak[i] = maxi(peak[i], now)
	if now > before:
		if now == 2:
			crew.chatter.emit("DRIFT", "%s is bleeding into the drift. The Jaeger is slowing." % p.name, Color(1.0, 0.55, 0.25))
		elif now == 3:
			crew.chatter.emit("DRIFT", "%s IS LOST IN THE MEMORY. %s side offline." % [p.name.to_upper(), "LEFT" if i == 0 else "RIGHT"],
				Color(1.0, 0.35, 0.25))
	if now == 3:
		lost_t[i] += delta
		if lost_t[i] >= LOST_LIMIT:
			_harm(i)

func _end(i: int, pulled: bool) -> void:
	var p: Pilot = crew.pilots[i]
	var partner: Pilot = crew.pilots[1 - i]
	if pulled and peak[i] >= 2:
		crew.chatter.emit("DRIFT", "%s pulled %s back." % [partner.name, p.name], Color(0.6, 0.9, 1.0))
		Pilot.bond_change(p, partner, 2.0)
		Pilot.add_shared_memory(p, partner, "%s pulled %s back from the rabbit." % [partner.name, p.name])
	elif peak[i] >= 1 and depth[i] <= 0.0:
		crew.chatter.emit("DRIFT", "%s shook it off." % p.name, Color(0.6, 0.9, 1.0))
	depth[i] = 0.0
	lost_t[i] = 0.0
	peak[i] = 0
	cd[i] = COOLDOWN

func _harm(i: int) -> void:
	var p: Pilot = crew.pilots[i]
	crew.chatter.emit("DRIFT", "%s came out of it with a nosebleed. Drift took a hit." % p.name, Color(1.0, 0.3, 0.3))
	p.scare(15.0)
	p.shift_mood(-8.0)
	crew._drift(-6.0)
	player._stun(1.2)
	if GameState.life != null:
		p.log_event(GameState.life.day(), "Got lost chasing the rabbit mid-fight.")
	depth[i] = 0.0
	_end(i, false)

func _sync_crew() -> void:
	var slow := 1.0
	for i in 2:
		crew.rabbit_depth[i] = depth[i]
		crew.rabbit_lost[i] = stage(i) == 3
		if stage(i) == 2:
			slow = minf(slow, 0.85)
		elif stage(i) == 3:
			slow = minf(slow, 0.6)
	crew.rabbit_slow = slow

# ---------- Visuals ----------
func _draw() -> void:
	for i in 2:
		var s := 0.0
		var stat := 0.2
		match stage(i):
			1:
				s = 0.16 + (0.3 if randf() < 0.06 else 0.0)     # flickers in and out
				stat = 0.3
			2:
				s = 0.42 + 0.12 * sin(t * 9.0 + i) + (0.2 if randf() < 0.08 else 0.0)
				stat = 0.55
			3:
				s = 0.82 + 0.08 * sin(t * 4.0)
				stat = 0.75
		if flash_t[i] > 0.0:
			s = maxf(s, flash_s[i])
		halves[i].visible = s > 0.01 and halves[i].texture != null
		mats[i].set_shader_parameter("strength", clampf(s, 0.0, 1.0))
		mats[i].set_shader_parameter("static_amt", stat)
