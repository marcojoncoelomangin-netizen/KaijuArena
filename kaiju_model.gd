class_name KaijuModel
extends RefCounted

# Builds a kaiju body out of primitives from its stored genome.
# Space: the body node's local space, origin at the centre of the collision capsule,
# feet at y = -7, facing -Z. The tail is built under the tail pivot so sweeps swing it.
# Everything is derived from g.look_seed (or a hash of the stored identity for old saves),
# so a kaiju looks the same every time it turns up. Mutations only ever add parts.
# Rig: parts hang off Node3D pivots (root > hips/knees/ankles, torso > shoulders/elbows,
# neck > head > jaw, tail pivot > tail_0..n) so KaijuAnimator can move them. Pivots rest
# with identity rotation; parts are authored in body space and offset by the pivot's rest.

const GROUND := -7.0
const SHADER := preload("res://kaiju_1.gdshader")

# Species -> body plan. Plans set the silhouette; abilities and mutations add features on top.
const PLAN_OF := {
	"brute": "brute", "colossus": "armoured", "leviathan": "aquatic",
	"stalker": "fast", "wraith": "fast", "spitter": "spitter",
}
const PLAN_LABEL := {
	"brute": "Brute", "armoured": "Armoured", "aquatic": "Aquatic", "fast": "Fast", "spitter": "Spitter",
}

# Ranges are (min, max). lean = forward tilt of the torso in degrees, hang = how low the arms reach.
const PLANS := {
	"brute": {"torso_r": Vector2(2.8, 3.3), "torso_len": Vector2(4.5, 5.5), "lean": Vector2(15, 28),
		"hip_y": Vector2(-2.6, -1.9), "hip_w": 1.8, "leg_r": Vector2(1.25, 1.5), "digi": false,
		"arm_r": Vector2(1.1, 1.35), "arm_len": Vector2(6.0, 7.2), "hang": 0.8, "hand_r": Vector2(1.15, 1.4),
		"claws": 2, "claw_len": Vector2(0.7, 1.0), "neck_len": Vector2(0.4, 0.9), "neck_r": 1.7,
		"heads": ["block", "block", "dome"], "head": [Vector3(2.9, 2.4, 3.2), Vector3(3.4, 2.8, 3.8)],
		"tail_len": Vector2(6.0, 8.0), "tail_r": 1.3, "tail_segs": 2, "tail_drop": 0.75,
		"hues": ["green", "green", "grey", "blue"]},
	"armoured": {"torso_r": Vector2(3.1, 3.5), "torso_len": Vector2(4.4, 5.0), "lean": Vector2(6, 14),
		"hip_y": Vector2(-2.4, -1.9), "hip_w": 2.0, "leg_r": Vector2(1.55, 1.8), "digi": false,
		"arm_r": Vector2(1.3, 1.55), "arm_len": Vector2(5.0, 6.0), "hang": 0.5, "hand_r": Vector2(1.2, 1.4),
		"claws": 2, "claw_len": Vector2(0.6, 0.9), "neck_len": Vector2(0.9, 1.3), "neck_r": 1.6,
		"heads": ["block", "wedge"], "head": [Vector3(2.4, 2.0, 2.8), Vector3(2.8, 2.3, 3.2)],
		"tail_len": Vector2(6.0, 7.5), "tail_r": 1.5, "tail_segs": 2, "tail_drop": 0.7,
		"hues": ["grey", "grey", "blue", "green"]},
	"aquatic": {"torso_r": Vector2(2.4, 2.8), "torso_len": Vector2(6.0, 7.2), "lean": Vector2(40, 52),
		"hip_y": Vector2(-3.2, -2.5), "hip_w": 1.6, "leg_r": Vector2(1.0, 1.2), "digi": false,
		"arm_r": Vector2(0.8, 1.0), "arm_len": Vector2(4.0, 5.0), "hang": 0.3, "hand_r": Vector2(0.7, 0.85),
		"claws": 2, "claw_len": Vector2(0.8, 1.1), "neck_len": Vector2(0.4, 0.9), "neck_r": 1.6,
		"heads": ["long"], "head": [Vector3(2.0, 1.8, 4.6), Vector3(2.4, 2.1, 5.6)],
		"tail_len": Vector2(10.0, 13.0), "tail_r": 1.6, "tail_segs": 3, "tail_drop": 0.55,
		"hues": ["blue", "blue", "green", "grey"]},
	"fast": {"torso_r": Vector2(1.7, 2.1), "torso_len": Vector2(5.0, 6.0), "lean": Vector2(45, 58),
		"hip_y": Vector2(-1.0, -0.2), "hip_w": 1.3, "leg_r": Vector2(0.7, 0.9), "digi": true,
		"arm_r": Vector2(0.55, 0.7), "arm_len": Vector2(6.0, 7.5), "hang": 0.2, "hand_r": Vector2(0.55, 0.7),
		"claws": 3, "claw_len": Vector2(1.6, 2.4), "neck_len": Vector2(1.6, 2.4), "neck_r": 0.9,
		"heads": ["wedge", "long"], "head": [Vector3(1.6, 1.4, 3.2), Vector3(2.0, 1.7, 4.0)],
		"tail_len": Vector2(9.0, 12.0), "tail_r": 0.9, "tail_segs": 3, "tail_drop": 0.2,
		"hues": ["green", "blue", "grey"]},
	"spitter": {"torso_r": Vector2(2.4, 2.8), "torso_len": Vector2(4.5, 5.4), "lean": Vector2(18, 30),
		"hip_y": Vector2(-2.2, -1.5), "hip_w": 1.6, "leg_r": Vector2(1.0, 1.2), "digi": true,
		"arm_r": Vector2(0.8, 1.0), "arm_len": Vector2(4.5, 5.5), "hang": 0.4, "hand_r": Vector2(0.75, 0.9),
		"claws": 3, "claw_len": Vector2(1.0, 1.4), "neck_len": Vector2(2.2, 3.0), "neck_r": 1.1,
		"heads": ["dome", "wedge"], "head": [Vector3(2.0, 1.8, 2.8), Vector3(2.4, 2.1, 3.4)],
		"tail_len": Vector2(7.0, 9.0), "tail_r": 1.1, "tail_segs": 2, "tail_drop": 0.6,
		"hues": ["green", "green", "blue"]},
}

static func plan_of(g: Dictionary) -> String:
	return PLAN_OF.get(str(g.get("species", "")), "brute")

static func plan_label(g: Dictionary) -> String:
	return PLAN_LABEL[plan_of(g)]

# Older saves have no look_seed; their stored designation + name + species is just as stable.
static func look_seed(g: Dictionary) -> int:
	if g.has("look_seed"):
		return int(g.look_seed)
	return hash("%s|%s|%s" % [g.get("designation", ""), g.get("name", ""), g.get("species", "")])

static func has_feature(g: Dictionary, feature: String) -> bool:
	var specials: Array = g.get("specials", [])
	var muts: Array = g.get("mutations", [])
	var attacks: Array = g.get("attacks", [])
	match feature:
		"spines": return specials.has("spines") or muts.has("spined")
		"plates": return plan_of(g) == "armoured" or muts.has("carapace")
		"fins": return plan_of(g) == "aquatic" or muts.has("aquatic")
		"sac": return plan_of(g) == "spitter" or attacks.has("spit")
		"horns": return attacks.has("charge")
		"club": return attacks.has("sweep")
		"fists": return attacks.has("slam")
		"nodules": return specials.has("regen")
	return false

# ---------- Build ----------
# Clears the placeholder meshes and builds the creature. Returns weak-point positions in
# body space, each sitting on the body part it belongs to.
static func build(body: MeshInstance3D, tail_pivot: Node3D, g: Dictionary) -> Array:
	body.mesh = null
	for c in body.get_children():
		c.queue_free()
		body.remove_child(c)
	for c in tail_pivot.get_children():
		c.queue_free()
		tail_pivot.remove_child(c)

	var lseed := look_seed(g)
	var plan := plan_of(g)
	var pl: Dictionary = PLANS[plan]
	var muts: Array = g.get("mutations", [])
	var rng := RandomNumberGenerator.new()
	rng.seed = lseed

	# Base draws always happen in this order so the core look never shifts.
	var bulk := rng.randf_range(0.9, 1.1)
	var limb := rng.randf_range(0.9, 1.12)
	var p := {
		"torso_r": _rv(rng, pl.torso_r) * bulk, "torso_len": _rv(rng, pl.torso_len),
		"lean": deg_to_rad(_rv(rng, pl.lean)), "hip_y": _rv(rng, pl.hip_y),
		"leg_r": _rv(rng, pl.leg_r) * bulk, "arm_r": _rv(rng, pl.arm_r) * bulk,
		"arm_len": _rv(rng, pl.arm_len) * limb, "hand_r": _rv(rng, pl.hand_r),
		"claw_len": _rv(rng, pl.claw_len), "neck_len": _rv(rng, pl.neck_len),
		"head_shape": pl.heads[rng.randi() % pl.heads.size()],
		"head": Vector3(rng.randf(), rng.randf(), rng.randf()),
		"tail_len": _rv(rng, pl.tail_len), "tail_r": float(pl.tail_r) * bulk,
	}
	p.head = Vector3(lerpf(pl.head[0].x, pl.head[1].x, p.head.x), lerpf(pl.head[0].y, pl.head[1].y, p.head.y),
		lerpf(pl.head[0].z, pl.head[1].z, p.head.z))
	if g.get("species", "") == "wraith":       # gaunter, longer-armed, more hunched stalker
		p.torso_r *= 0.88
		p.arm_len *= 1.15
		p.lean += deg_to_rad(6.0)
	if muts.has("thick_hide"):
		for k in ["torso_r", "leg_r", "arm_r"]:
			p[k] *= 1.1
	if muts.has("swift"):
		p.leg_r *= 0.92
	if muts.has("feral"):
		p.claw_len *= 1.25
	if has_feature(g, "fists") and plan != "brute" and plan != "armoured":
		p.hand_r *= 1.3
		p.arm_r *= 1.12
	var pal := _palette(rng, pl, g)

	# ---- Torso ----
	var l: float = p.lean
	var up := Vector3(0, cos(l), -sin(l))          # along the spine
	var front := Vector3(0, -sin(l), -cos(l))      # out of the chest
	var back := -front
	var tr: float = p.torso_r
	var pelvis := Vector3(0, float(p.hip_y) + 0.3, 0)
	var chest: Vector3 = pelvis + up * float(p.torso_len)
	var rig := {}
	var n_root := _pivot(body, "root", pelvis, rig)
	var n_torso := _pivot(n_root, "torso", pelvis, rig)
	_limb(n_torso, pelvis, chest, tr, pal.body)
	_limb(n_torso, pelvis + up * 0.6 + front * tr * 0.35, chest - up * 0.4 + front * tr * 0.35, tr * 0.75, pal.belly)

	# ---- Legs ----
	var hip_w: float = pl.hip_w * bulk
	var lr: float = p.leg_r
	var knees_p: Array = []
	var hips_p: Array = []
	for s in [-1.0, 1.0]:
		var side := "_l" if s < 0.0 else "_r"
		var hip := Vector3(s * hip_w, float(p.hip_y), 0.3)
		var foot := Vector3(s * (hip_w + 0.2), GROUND + 0.5, -0.4)
		var hp := _pivot(n_root, "hip" + side, hip, rig)
		var last: Node3D
		if pl.digi:
			var knee := hip.lerp(foot, 0.35) + Vector3(0, 0, -1.7)
			var ankle := foot + Vector3(0, (hip.y - foot.y) * 0.3, 1.4)
			_limb(hp, hip, knee, lr * 1.15, pal.body)
			var kp := _pivot(hp, "knee" + side, knee, rig)
			_limb(kp, knee, ankle, lr * 0.8, pal.dark)
			last = _pivot(kp, "ankle" + side, ankle, rig)
			knees_p.append(kp)
			_limb(last, ankle, foot, lr * 0.65, pal.dark)
			_spike(last, foot + Vector3(0, 0.1, -lr * 1.4), foot + Vector3(0, 0.9, -lr * 1.4 - p.claw_len * 0.6), 0.25, pal.spine)
		else:
			var knee := hip.lerp(foot, 0.5) + Vector3(0, 0, -0.9)
			_limb(hp, hip, knee, lr * 1.1, pal.body)
			last = _pivot(hp, "knee" + side, knee, rig)
			knees_p.append(last)
			_limb(last, knee, foot, lr, pal.dark)
		_box(last, Vector3(lr * 1.9, 0.9, lr * 3.0), foot + Vector3(0, -0.05, -lr * 0.5), Vector3.ZERO, pal.dark)
		_pivot(last, "foot" + side, foot + Vector3(0, -0.5, 0), rig)
		hips_p.append(hp)

	# ---- Arms ----
	var ar: float = p.arm_r
	var hang: float = pl.hang
	var shoulders: Array = []
	var elbows: Array = []
	var hands: Array = []
	var sh_p: Array = []
	var el_p: Array = []
	var upper: float = p.arm_len * 0.48
	var fore: float = p.arm_len * 0.52
	for s in [-1.0, 1.0]:
		var sh: Vector3 = chest - up * 0.7 + Vector3(s * tr * 0.9, 0, 0)
		var el: Vector3 = sh + Vector3(s * 0.35, -0.85, -0.45).normalized() * upper
		var fdir := Vector3(0, -0.55, -0.85).lerp(Vector3(0, -0.95, -0.3), hang).normalized()
		var hd: Vector3 = el + fdir * fore
		hd.y = maxf(hd.y, GROUND + float(p.hand_r) + 0.2)
		var side := "_l" if s < 0.0 else "_r"
		var shp := _pivot(n_torso, "shoulder" + side, sh, rig)
		var elp := _pivot(shp, "elbow" + side, el, rig)
		sh_p.append(shp)
		el_p.append(elp)
		_limb(shp, sh, el, ar, pal.body)
		_limb(elp, el, hd, ar * 0.9, pal.dark)
		var hr: float = p.hand_r
		if plan == "brute" or plan == "armoured" or has_feature(g, "fists"):
			_box(elp, Vector3(hr * 1.6, hr * 1.5, hr * 1.7), hd, Vector3.ZERO, pal.dark)
		else:
			_sphere(elp, hr, hd, Vector3(1, 0.8, 1.2), pal.dark)
		for i in int(pl.claws):
			var off := Vector3(s * (float(i) - (pl.claws - 1) * 0.5) * hr * 0.6, -hr * 0.4, -hr * 0.6)
			_spike(elp, hd + off, hd + off + Vector3(0, -0.35, -1.0).normalized() * float(p.claw_len), 0.22 + hr * 0.08, pal.spine)
		shoulders.append(sh)
		elbows.append(el)
		hands.append(hd)

	# ---- Neck & head ----
	var hs: Vector3 = p.head
	var head: Vector3 = chest + Vector3(0, p.neck_len * 0.55 + hs.y * 0.3, -(p.neck_len * 0.8 + hs.z * 0.35))
	head.y = minf(head.y, 6.8 - hs.y * 0.5)
	var neck_r: float = float(pl.neck_r) * bulk
	var n_neck := _pivot(n_torso, "neck", chest, rig)
	var n_head := _pivot(n_neck, "head", head, rig)
	var n_jaw := _pivot(n_head, "jaw", head + Vector3(0, -hs.y * 0.35, hs.z * 0.3), rig)
	_limb(n_neck, chest, head + Vector3(0, -hs.y * 0.1, hs.z * 0.2), neck_r, pal.body)
	var snout := _head(n_head, n_jaw, head, hs, str(p.head_shape), plan, pal)

	# ---- Tail (built in tail-pivot space) ----
	var root := Vector3(0, float(p.hip_y) + 0.4, tr * 0.55)
	tail_pivot.position = root
	tail_pivot.rotation = Vector3.ZERO
	var n: int = pl.tail_segs
	var drop: float = clampf(root.y - GROUND - 1.2, 0.5, 6.0) * float(pl.tail_drop)
	var tpts: Array = [Vector3(0, 0, -0.5)]
	for i in range(1, n + 1):
		var t := float(i) / n
		tpts.append(Vector3(0, -drop * sin(t * PI * 0.5), p.tail_len * t))
	var tsegs: Array = []
	for i in n:
		tsegs.append(_pivot(tail_pivot if i == 0 else tsegs[i - 1], "tail_%d" % i, tpts[i], rig))
		var r: float = p.tail_r * (1.0 - 0.55 * float(i) / n)
		_limb(tsegs[i], tpts[i], tpts[i + 1], r, pal.body if i == 0 else pal.dark)
	var t_end: Node3D = tsegs[n - 1]
	var tip: Vector3 = tpts[n]
	var tip_r: float = p.tail_r * 0.45

	# ---------- Features (each has its own RNG so adding one never changes another) ----------
	if has_feature(g, "plates"):
		var fr := _frng(lseed, "plates")
		var count := 4 if plan == "armoured" else 3
		for i in count:
			var t := lerpf(0.15, 0.8, float(i) / maxf(count - 1, 1))
			var c: Vector3 = pelvis + up * p.torso_len * t + back * (tr * 0.85)
			_box(n_torso, Vector3(tr * 1.9, p.torso_len / count * 1.25, 0.7), c, Vector3(-l + deg_to_rad(fr.randf_range(-6, 6)), 0, 0), pal.plate)
		for s in [0, 1]:
			var sv := -1.0 if s == 0 else 1.0
			_box(sh_p[s], Vector3(ar * 2.0, 0.6, ar * 2.2), shoulders[s] + Vector3(sv * ar * 0.6, ar * 0.7, 0), Vector3(0, 0, sv * deg_to_rad(-25.0)), pal.plate)
		if plan == "armoured":
			_box(n_torso, Vector3(tr * 1.5, p.torso_len * 0.55, 0.6), pelvis + up * p.torso_len * 0.6 + front * tr * 0.95, Vector3(-l, 0, 0), pal.plate)
			for s in [0, 1]:
				var fa: Vector3 = (elbows[s] + hands[s]) * 0.5
				_box(el_p[s], Vector3(ar * 2.2, (hands[s] - elbows[s]).length() * 0.8, ar * 2.2), fa, Vector3.ZERO, pal.plate, _basis_along(hands[s] - elbows[s]))
				var sv := -1.0 if s == 0 else 1.0
				var knee := Vector3(sv * hip_w, lerpf(float(p.hip_y), GROUND, 0.5), -0.9 - lr * 1.1)
				_box(knees_p[s], Vector3(lr * 1.8, lr * 1.6, 0.6), knee, Vector3(deg_to_rad(-10), 0, 0), pal.plate)
			# Tail armour bands
			for i in n:
				var tc: Vector3 = (tpts[i] + tpts[i + 1]) * 0.5
				var r: float = p.tail_r * (1.0 - 0.55 * float(i) / n)
				_box(tsegs[i], Vector3(r * 2.3, 0.5, r * 1.6), tc + Vector3(0, r * 0.9, 0), Vector3.ZERO, pal.plate)

	if has_feature(g, "spines"):
		var fr := _frng(lseed, "spines")
		var big := fr.randf_range(2.0, 3.0) * (1.15 if plan == "brute" or plan == "armoured" else 1.0)
		var count := fr.randi_range(5, 7)
		for i in count:
			var t := lerpf(0.1, 1.05, float(i) / (count - 1))
			var base: Vector3 = pelvis + up * p.torso_len * t + back * (tr * (1.0 if has_feature(g, "plates") else 0.85))
			var length: float = big * (0.6 + 0.5 * sin(t * PI * 0.9))
			var dir := (back * 0.85 + up * 0.15 + Vector3(0, 0.25, 0)).normalized()
			_spike(n_torso, base, base + dir * length, 0.3 + length * 0.14, pal.spine)
		for s in [0, 1]:
			var sv := -1.0 if s == 0 else 1.0
			_spike(sh_p[s], shoulders[s] + Vector3(sv * ar * 0.7, ar * 0.6, 0), shoulders[s] + Vector3(sv * (ar + big * 0.6), ar + big * 0.6, 0.3), 0.35, pal.spine)
			var fa: Vector3 = elbows[s].lerp(hands[s], 0.35)
			_spike(el_p[s], fa, fa + Vector3(sv * 0.5, 0.4, 1.0).normalized() * big * 0.6, 0.3, pal.spine)
		for i in n:
			var tc: Vector3 = (tpts[i] + tpts[i + 1]) * 0.5
			var r: float = p.tail_r * (1.0 - 0.55 * float(i) / n)
			_spike(tsegs[i], tc + Vector3(0, r * 0.8, 0), tc + Vector3(0, r + big * 0.6, big * 0.3), 0.3, pal.spine)

	if has_feature(g, "fins"):
		var fr := _frng(lseed, "fins")
		var h := fr.randf_range(2.2, 3.2)
		if has_feature(g, "spines"):
			# Spines already run down the back, so the dorsal fin goes on the tail root
			_fin(tsegs[0], tpts[1] * 0.45 + Vector3(0, p.tail_r * 0.8, 0), p.tail_len * 0.4, h * 0.8, Vector3.ZERO, pal.fin)
		else:
			var mid: Vector3 = pelvis + up * p.torso_len * 0.55 + back * tr * 0.8
			_fin(n_torso, mid, p.torso_len * 0.75, h, Vector3(-l, 0, 0), pal.fin)
		for s in [0, 1]:
			var sv := -1.0 if s == 0 else 1.0
			var fa: Vector3 = elbows[s].lerp(hands[s], 0.5)
			_fin(el_p[s], fa + Vector3(sv * ar * 0.8, 0, 0.4), fore * 0.6, h * 0.5, Vector3(0, 0, sv * deg_to_rad(70.0)), pal.fin)
		if plan == "aquatic":
			# Horizontal tail fluke and a pair of gill slits on each side of the neck
			var pm := PrismMesh.new()
			pm.size = Vector3(p.tail_r * 4.5, 2.6, 0.35)
			_add(t_end, pm, pal.fin, tip + Vector3(0, 0, 0.9), Basis.from_euler(Vector3(deg_to_rad(-90.0), 0, 0)))
			for s in [-1.0, 1.0]:
				for k in 2:
					var gp: Vector3 = chest + Vector3(s * neck_r * 0.95, 0.2 - k * 0.6, -0.4 - k * 0.2)
					_box(n_neck, Vector3(0.2, 0.25, 1.2), gp, Vector3(0, 0, 0), pal.dark)

	if has_feature(g, "sac"):
		var sr := hs.x * (0.55 if plan == "spitter" else 0.38)
		_sphere(n_head, sr, head + Vector3(0, -hs.y * 0.55 - sr * 0.4, hs.z * 0.05), Vector3(1.0, 0.85, 1.15), pal.sac)
		if plan == "spitter":
			# Neck frill fanning out behind the head
			for i in 3:
				var a := deg_to_rad(-40.0 + 40.0 * i)
				var fp: Vector3 = head + Vector3(sin(a) * hs.x * 0.6, hs.y * 0.3 + cos(a) * 0.4, hs.z * 0.35)
				_fin(n_head, fp, 1.6, 2.2, Vector3(deg_to_rad(-20.0), deg_to_rad(90.0), -a), pal.fin)

	if has_feature(g, "horns"):
		var fr := _frng(lseed, "horns")
		var hl := fr.randf_range(1.6, 2.6)
		var top := head + Vector3(0, hs.y * 0.45, -hs.z * 0.1)
		if plan == "aquatic":
			_spike(n_head, snout, snout + Vector3(0, -0.1, -1).normalized() * hl * 1.3, 0.4, pal.spine)   # rostrum
		elif plan == "fast" or plan == "spitter":
			_spike(n_head, snout + Vector3(0, hs.y * 0.3, 0.4), snout + Vector3(0, hs.y * 0.3 + hl * 0.6, -hl * 0.5), 0.35, pal.spine)
		else:
			for s in [-1.0, 1.0]:
				var b := top + Vector3(s * hs.x * 0.35, 0, 0)
				_spike(n_head, b, b + Vector3(s * 0.5, 0.6, -1.0).normalized() * hl, 0.5, pal.spine)
			_box(n_head, Vector3(hs.x * 0.9, 0.5, hs.z * 0.5), top + Vector3(0, 0.1, -hs.z * 0.15), Vector3(deg_to_rad(-12.0), 0, 0), pal.plate)

	if has_feature(g, "club"):
		if plan == "aquatic":
			pass                                       # the fluke is the sweeping surface
		elif has_feature(g, "plates") or has_feature(g, "spines"):
			_box(t_end, Vector3.ONE * tip_r * 2.8, tip, Vector3(0, deg_to_rad(45.0), 0), pal.plate)
			for s in [-1.0, 1.0]:
				_spike(t_end, tip + Vector3(s * tip_r, 0, 0), tip + Vector3(s * (tip_r + 1.2), 0.3, 0.4), 0.3, pal.spine)
		else:
			_sphere(t_end, tip_r * 1.6, tip, Vector3(1.0, 0.85, 1.3), pal.dark)

	if has_feature(g, "nodules"):
		for i in 3:
			var t := 0.3 + 0.25 * i
			for s in [-1.0, 1.0]:
				if (i + int(s > 0)) % 2 == 0:
					continue
				_sphere(n_torso, 0.4, pelvis + up * p.torso_len * t + Vector3(s * tr * 0.95, 0, 0), Vector3.ONE, pal.glow)

	if muts.has("heat_scales"):
		for i in 3:
			var c: Vector3 = pelvis + up * p.torso_len * (0.35 + 0.2 * i) + front * (tr * 1.0)
			_box(n_torso, Vector3(tr * 1.0, 0.8, 0.4), c, Vector3(-l, 0, 0), pal.plate)

	# ---- Weak points, each on the part it names ----
	# Anchor nodes on the pivots, so each weak point moves with its part.
	var spots: Array = [
		_anchor(n_head, head + Vector3(0, hs.y * 0.55, -hs.z * 0.15)),                       # skull / eyes
		_anchor(n_torso, pelvis + up * p.torso_len * 0.6 + front * (tr + 0.2)),               # chest
		_anchor(sh_p[0], shoulders[0] + Vector3(-(ar + 0.2), -ar * 0.6, 0)),                  # left shoulder joint
		_anchor(sh_p[1], shoulders[1] + Vector3(ar + 0.2, -ar * 0.6, 0)),                     # right shoulder joint
		_anchor(tsegs[0], Vector3(0, p.tail_r + 0.3, 0.8)),                                  # tail root (tail space)
	]
	match plan:
		"spitter":
			var sr := hs.x * 0.55
			spots.append(_anchor(n_head, head + Vector3(0, -hs.y * 0.55 - sr * 0.4, hs.z * 0.05 - sr * 1.1)))   # throat sac
		"aquatic":
			spots.append(_anchor(n_neck, chest + Vector3(-(neck_r + 0.2), 0.0, -0.4)))                          # gills
		"armoured":
			spots.append(_anchor(knees_p[1], Vector3(hip_w, lerpf(float(p.hip_y), GROUND, 0.5) + lr * 1.3, -0.4 - lr * 1.1)))   # knee joint above the plate
		"fast":
			spots.append(_anchor(hips_p[0], Vector3(-(hip_w + p.leg_r * 1.2 + 0.2), float(p.hip_y), 0.3)))     # hip joint
		_:
			spots.append(_anchor(n_torso, pelvis + up * p.torso_len * 0.15 + front * (tr + 0.2)))              # gut
	rig["tail"] = tsegs
	body.set_meta("plan", plan)
	body.set_meta("mouth", snout)
	body.set_meta("rig", rig)
	return spots

# ---------- Head ----------
# Returns the front tip of the snout.
# Lower-jaw parts go on the jaw pivot so the mouth can open.
static func _head(body: Node3D, jaw: Node3D, c: Vector3, hs: Vector3, shape: String, plan: String, pal: Dictionary) -> Vector3:
	var tip := c + Vector3(0, -hs.y * 0.1, -hs.z * 0.85)
	match shape:
		"block":
			_box(body, hs, c, Vector3.ZERO, pal.body)
			_box(body, Vector3(hs.x * 0.75, hs.y * 0.5, hs.z * 0.5), c + Vector3(0, -hs.y * 0.1, -hs.z * 0.6), Vector3.ZERO, pal.body)
			_box(jaw, Vector3(hs.x * 0.85, hs.y * 0.3, hs.z * 0.85), c + Vector3(0, -hs.y * 0.55, -hs.z * 0.3), Vector3(deg_to_rad(10.0), 0, 0), pal.dark)
			if plan == "brute":
				_box(body, Vector3(hs.x * 1.1, hs.y * 0.22, hs.z * 0.3), c + Vector3(0, hs.y * 0.38, -hs.z * 0.42), Vector3.ZERO, pal.dark)
		"wedge":
			_box(body, Vector3(hs.x, hs.y, hs.z * 0.55), c + Vector3(0, 0, hs.z * 0.15), Vector3.ZERO, pal.body)
			_box(body, Vector3(hs.x * 0.6, hs.y * 0.55, hs.z * 0.65), c + Vector3(0, -hs.y * 0.05, -hs.z * 0.45), Vector3(deg_to_rad(-6.0), 0, 0), pal.body)
			_box(jaw, Vector3(hs.x * 0.55, hs.y * 0.2, hs.z * 0.7), c + Vector3(0, -hs.y * 0.45, -hs.z * 0.3), Vector3(deg_to_rad(12.0), 0, 0), pal.dark)
		"dome":
			_sphere(body, hs.x * 0.55, c + Vector3(0, hs.y * 0.1, hs.z * 0.05), Vector3(1.0, hs.y / hs.x, 1.1), pal.body)
			_limb(body, c + Vector3(0, -hs.y * 0.1, -hs.z * 0.1), c + Vector3(0, -hs.y * 0.15, -hs.z * 0.6), hs.y * 0.32, pal.body)
			_box(jaw, Vector3(hs.x * 0.6, hs.y * 0.2, hs.z * 0.65), c + Vector3(0, -hs.y * 0.45, -hs.z * 0.3), Vector3(deg_to_rad(14.0), 0, 0), pal.dark)
		_:   # long
			_limb(body, c + Vector3(0, 0, hs.z * 0.25), c + Vector3(0, -hs.y * 0.15, -hs.z * 0.35), hs.x * 0.5, pal.body)
			_limb(jaw, c + Vector3(0, -hs.y * 0.4, hs.z * 0.1), c + Vector3(0, -hs.y * 0.45, -hs.z * 0.35), hs.x * 0.3, pal.dark)
			tip = c + Vector3(0, -hs.y * 0.15, -hs.z * 0.35 - hs.x * 0.5)
	for s in [-1.0, 1.0]:
		_sphere(body, maxf(hs.x * 0.11, 0.22), c + Vector3(s * hs.x * 0.47, hs.y * 0.2, -hs.z * 0.3), Vector3.ONE, pal.eye)
	return tip

# ---------- Colours: shades of green, grey and blue only ----------
static func _palette(rng: RandomNumberGenerator, pl: Dictionary, g: Dictionary) -> Dictionary:
	var fam: String = pl.hues[rng.randi() % pl.hues.size()]
	var h: float
	var s: float
	match fam:
		"green":
			h = rng.randf_range(0.24, 0.42)
			s = rng.randf_range(0.3, 0.65)
		"blue":
			h = rng.randf_range(0.5, 0.63)
			s = rng.randf_range(0.3, 0.6)
		_:
			h = rng.randf_range(0.3, 0.6)
			s = rng.randf_range(0.04, 0.14)
	var v := rng.randf_range(0.3, 0.58)
	var accent_v := rng.randf_range(0.0, 1.0)
	var plate_v := clampf(v * 1.15 + 0.12, 0.42, 0.78)
	if (g.get("mutations", []) as Array).has("mirror_hide"):
		plate_v = 0.9
	return {
		"body": _mat(Color.from_hsv(h, s, v)),
		"belly": _mat(Color.from_hsv(h + 0.02, s * 0.55, minf(v * 1.3 + 0.12, 0.85))),
		"dark": _mat(Color.from_hsv(h, minf(s * 1.1, 0.75), v * 0.62)),
		"plate": _mat(Color.from_hsv(h + 0.04, s * 0.35, plate_v)),
		"spine": _mat(Color.from_hsv(h, s * 0.3, lerpf(0.7, 0.9, accent_v))),
		"fin": _mat(Color.from_hsv(minf(h + 0.05, 0.63), minf(s * 1.15, 0.75), minf(v * 1.15, 0.8))),
		"sac": _mat(Color.from_hsv(clampf(h - 0.04, 0.24, 0.63), minf(s + 0.2, 0.8), minf(v * 1.45 + 0.1, 0.9))),
		"glow": _glow(Color.from_hsv(0.48, 0.45, 1.0)),
		"eye": _glow(Color.from_hsv(0.55, 0.35, 1.0)),
	}

static func _mat(c: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("base_color", c)
	m.set_shader_parameter("use_texture", false)
	m.set_shader_parameter("snap_grid", 160.0)
	m.set_shader_parameter("color_levels", 24.0)
	return m

static func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m

# ---------- Primitive helpers (low-poly to match the retro look and keep counts cheap) ----------
static func _rv(rng: RandomNumberGenerator, v: Vector2) -> float:
	return rng.randf_range(v.x, v.y)

static func _frng(lseed: int, feature: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%d:%s" % [lseed, feature])
	return r

static func _basis_along(dir: Vector3) -> Basis:
	var d := dir.normalized()
	if d.is_equal_approx(Vector3.UP):
		return Basis()
	if d.is_equal_approx(Vector3.DOWN):
		return Basis(Vector3.RIGHT, PI)
	return Basis(Quaternion(Vector3.UP, d))

# Pivot at a rest position given in the same space as its parts; registered in rig by name.
static func _pivot(parent: Node3D, pname: String, rest: Vector3, rig: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = pname
	n.set_meta("rest", rest)
	n.position = rest - _rest_of(parent)
	parent.add_child(n)
	rig[pname] = n
	return n

static func _anchor(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos - _rest_of(parent)
	parent.add_child(n)
	return n

static func _rest_of(n: Node3D) -> Vector3:
	return n.get_meta("rest", Vector3.ZERO)

static func _add(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, basis: Basis) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = Transform3D(basis, pos - _rest_of(parent))
	parent.add_child(mi)
	return mi

# Capsule whose cap centres sit on a and b
static func _limb(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = (b - a).length() + r * 2.0
	cm.radial_segments = 10
	cm.rings = 2
	_add(parent, cm, mat, (a + b) * 0.5, _basis_along(b - a))

# Cone from base to tip
static func _spike(parent: Node3D, base: Vector3, tip: Vector3, r: float, mat: Material) -> void:
	var cy := CylinderMesh.new()
	cy.top_radius = 0.0
	cy.bottom_radius = r
	cy.height = (tip - base).length()
	cy.radial_segments = 6
	cy.rings = 1
	_add(parent, cy, mat, (base + tip) * 0.5, _basis_along(tip - base))

static func _box(parent: Node3D, size: Vector3, pos: Vector3, rot: Vector3, mat: Material, basis := Basis()) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	_add(parent, bm, mat, pos, basis if basis != Basis() else Basis.from_euler(rot))

static func _sphere(parent: Node3D, r: float, pos: Vector3, squash: Vector3, mat: Material) -> void:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 5
	_add(parent, sm, mat, pos, Basis.from_scale(squash))

# Thin swept-back triangle, its length running along local Z
static func _fin(parent: Node3D, pos: Vector3, length: float, height: float, rot: Vector3, mat: Material) -> void:
	var pm := PrismMesh.new()
	pm.size = Vector3(length, height, 0.3)
	pm.left_to_right = 0.25
	_add(parent, pm, mat, pos + Basis.from_euler(rot) * Vector3(0, height * 0.4, 0), Basis.from_euler(rot) * Basis(Vector3.UP, PI * 0.5))
