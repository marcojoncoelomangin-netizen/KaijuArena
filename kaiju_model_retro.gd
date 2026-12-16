class_name KaijuRetro
extends RefCounted

# Direction prototype (stage 1): heavier, blockier, spookier kaiju bodies.
# Two takes share this file:
#   "bruiser" (brute plan)    - hunched knuckle-walker: huge shoulders and forearms, head sunk
#                               between them, slab dorsal plates, cold blue glow.
#   "titan"   (armoured plan) - upright rubber-suit monster: column legs, heavy dragging tail,
#                               three rows of jagged dorsal plates, hot red seams in the hide.
# Same contract as KaijuModel.build: body space (feet at y = -7, facing -Z), same rig pivot
# names and metadata, returns weak-point anchors. Uses KaijuModel's primitive helpers.

const GROUND := -7.0

static func take_of(plan: String) -> String:
	match plan:
		"brute": return "bruiser"
		"armoured": return "titan"
	return ""

static func build(body: MeshInstance3D, tail_pivot: Node3D, g: Dictionary, plan: String) -> Array:
	var lseed := KaijuModel.look_seed(g)
	var rng := RandomNumberGenerator.new()
	rng.seed = lseed
	var pal := _palette(rng, take_of(plan))
	var spots: Array = _bruiser(body, tail_pivot, g, rng, pal, lseed) if plan == "brute" \
		else _titan(body, tail_pivot, g, rng, pal, lseed)
	body.set_meta("mats", [pal.body, pal.belly, pal.dark, pal.plate, pal.spine, pal.bone, pal.fin])
	body.set_meta("eye_mat", pal.eye)
	body.set_meta("plan", plan)
	return spots

# ---------------------------------------------------------------- Take A: Bruiser
static func _bruiser(body: Node3D, tail_pivot: Node3D, g: Dictionary, rng: RandomNumberGenerator,
		pal: Dictionary, lseed: int) -> Array:
	var rig := {}
	var bulk := rng.randf_range(0.95, 1.08)
	var l := deg_to_rad(rng.randf_range(34.0, 42.0))
	var up := Vector3(0, cos(l), -sin(l))
	var front := Vector3(0, -sin(l), -cos(l))
	var back := -front
	var tilt := Basis(Vector3.RIGHT, -l)
	var tlen := 5.4
	var pelvis := Vector3(0, -1.4, 0.8)
	var chest := pelvis + up * tlen
	var n_root := KaijuModel._pivot(body, "root", pelvis, rig)
	var n_torso := KaijuModel._pivot(n_root, "torso", pelvis, rig)

	# Barrel torso, a wide yoke of shoulder mass, and a hump that the head sinks under.
	KaijuModel._box(n_torso, Vector3(5.4, tlen + 1.0, 4.2) * bulk, pelvis + up * tlen * 0.5, Vector3.ZERO, pal.body, tilt)
	KaijuModel._box(n_torso, Vector3(8.2, 3.4, 4.8) * bulk, chest - up * 0.7, Vector3.ZERO, pal.body, tilt)
	KaijuModel._box(n_torso, Vector3(5.6, 2.6, 3.0) * bulk, chest - up * 1.0 + back * 2.2, Vector3.ZERO, pal.dark, tilt)
	KaijuModel._box(n_torso, Vector3(4.0, 3.6, 1.0), pelvis + up * 2.2 + front * 2.1 * bulk, Vector3.ZERO, pal.belly, tilt)
	# Chest plates, slightly crooked so the hide reads as grown rather than built.
	var fr := KaijuModel._frng(lseed, "retro_chest")
	for i in 3:
		var c := pelvis + up * (2.4 + i * 1.15) + front * 2.35 * bulk
		KaijuModel._box(n_torso, Vector3(4.6 - i * 0.3, 0.9, 0.5), c, Vector3.ZERO, pal.plate,
			tilt * Basis(Vector3.FORWARD, deg_to_rad(fr.randf_range(-5, 5))))
	_seam(n_torso, pelvis + up * 3.0 + front * 2.65 * bulk, Vector3(0.22, 2.6, 0.12), tilt, pal.glow)

	# ---- Legs: short, bowed and thick ----
	var knees: Array = []
	for s in [-1.0, 1.0]:
		var side := "_l" if s < 0.0 else "_r"
		var hip := Vector3(s * 2.5, -1.7, 0.9)
		var knee := Vector3(s * 3.2, -4.3, -0.5)
		var foot := Vector3(s * 3.1, GROUND + 0.6, 0.3)
		var hp := KaijuModel._pivot(n_root, "hip" + side, hip, rig)
		_blk(hp, hip, knee, 3.0 * bulk, 3.2 * bulk, pal.body)
		KaijuModel._box(hp, Vector3(3.2, 1.6, 0.5), hip.lerp(knee, 0.5) + Vector3(s * 0.4, 0, -1.6), Vector3(0.3, 0, 0), pal.plate)
		var kp := KaijuModel._pivot(hp, "knee" + side, knee, rig)
		knees.append(kp)
		_blk(kp, knee, foot, 2.5 * bulk, 2.7 * bulk, pal.dark)
		KaijuModel._box(kp, Vector3(2.2, 1.3, 0.6), knee + Vector3(0, 0, -1.3), Vector3(-0.2, 0, 0), pal.plate)
		var fp := KaijuModel._pivot(kp, "foot" + side, foot + Vector3(0, -0.5, 0), rig)
		KaijuModel._box(fp, Vector3(3.4, 1.2, 4.2), foot + Vector3(0, -0.1, -0.6), Vector3.ZERO, pal.dark)
		for t in 3:
			var tb := foot + Vector3((t - 1.0) * 1.0, -0.3, -2.5)
			KaijuModel._spike(fp, tb, tb + Vector3(0, -0.2, -1.1), 0.35, pal.bone)

	# ---- Arms: the main mass. Forearms are bigger than upper arms, fists rest on the ground ----
	var shoulders: Array = []
	var sh_p: Array = []
	for s in [-1.0, 1.0]:
		var side := "_l" if s < 0.0 else "_r"
		var sh := chest - up * 0.4 + Vector3(s * 4.3 * bulk, 0.3, 0)
		var el := sh + Vector3(s * 2.0, -2.8, -0.6)
		var hd := Vector3(s * 6.4 * bulk, GROUND + 1.4, el.z - 2.6)
		var shp := KaijuModel._pivot(n_torso, "shoulder" + side, sh, rig)
		var elp := KaijuModel._pivot(shp, "elbow" + side, el, rig)
		sh_p.append(shp)
		shoulders.append(sh)
		KaijuModel._box(shp, Vector3(3.4, 3.0, 3.6) * bulk, sh + Vector3(s * 0.3, 0.2, 0), Vector3.ZERO, pal.body)
		# Stacked shoulder plates, each tipped a little further out.
		for i in 3:
			KaijuModel._box(shp, Vector3(3.8 - i * 0.5, 0.6, 3.9 - i * 0.4), sh + Vector3(s * (0.6 + i * 0.5), 1.6 - i * 0.55, 0),
				Vector3(0, 0, s * deg_to_rad(-20.0 - i * 12.0)), pal.plate)
		_blk(shp, sh, el, 2.3 * bulk, 2.5 * bulk, pal.body)
		_blk(elp, el, hd, 2.7 * bulk, 2.8 * bulk, pal.dark)
		var fdir := (hd - el).normalized()
		for i in 3:
			var c := el.lerp(hd, 0.2 + i * 0.25) + Vector3(s * 0.4, 0.3, 1.7 * bulk)
			KaijuModel._box(elp, Vector3(3.0, 1.2, 0.5), c, Vector3.ZERO, pal.plate, KaijuModel._basis_along(fdir))
		KaijuModel._spike(elp, el + Vector3(s * 0.4, 0, 1.0), el + Vector3(s * 0.9, 0.5, 3.4), 0.55, pal.bone)
		KaijuModel._box(elp, Vector3(3.1, 2.6, 3.2) * bulk, hd, Vector3.ZERO, pal.dark)
		for k in 3:
			var kb := hd + Vector3((k - 1.0) * 1.0, 0.7, -1.7 * bulk)
			KaijuModel._box(elp, Vector3(0.8, 0.8, 0.6), kb, Vector3.ZERO, pal.bone)
		_seam(elp, el.lerp(hd, 0.5) + Vector3(s * 1.72 * bulk, 0, 0), Vector3(0.1, 2.0, 0.2), KaijuModel._basis_along(fdir), pal.glow)

	# ---- Neck and head: sunk low between the shoulders, wide and flat ----
	var head := chest + Vector3(0, 0.5, -2.7)
	var hs := Vector3(3.3, 1.9, 3.4) * rng.randf_range(0.95, 1.06)
	var n_neck := KaijuModel._pivot(n_torso, "neck", chest, rig)
	var n_head := KaijuModel._pivot(n_neck, "head", head, rig)
	var n_jaw := KaijuModel._pivot(n_head, "jaw", head + Vector3(0, -hs.y * 0.4, hs.z * 0.35), rig)
	_blk(n_neck, chest, head + Vector3(0, 0, 0.8), 3.4, 3.0, pal.body)
	KaijuModel._box(n_head, hs, head, Vector3(deg_to_rad(4.0), 0, 0), pal.body)
	# Low swept-back crest instead of a heavy brow: three bone blades off the back of the skull.
	for i in 3:
		var cb := head + Vector3((i - 1.0) * hs.x * 0.3, hs.y * 0.5, hs.z * 0.1)
		KaijuModel._spike(n_head, cb, cb + Vector3((i - 1.0) * 0.6, 0.9 - absf(i - 1.0) * 0.3, 2.6), 0.45, pal.bone)
	for s in [-1.0, 1.0]:
		KaijuModel._spike(n_head, head + Vector3(s * hs.x * 0.62, hs.y * 0.55, 0.6),
			head + Vector3(s * hs.x * 0.95, hs.y * 0.7, 2.4), 0.35, pal.bone)
	_face(n_head, n_jaw, head, hs, pal, 2, true)
	# Smaller swept-back fans behind the jaw, so they frame the head without hiding the hump.
	for s in [-1.0, 1.0]:
		_fan(n_head, head + Vector3(s * hs.x * 0.5, hs.y * 0.2, hs.z * 0.3), s, 6, 5.6, 10.0, 110.0, 50.0, pal)

	# ---- Dorsal slabs from hump to tail root ----
	var dr := KaijuModel._frng(lseed, "retro_dorsal")
	for i in 6:
		var t := 0.15 + i * 0.16
		var c := pelvis + up * tlen * t + back * 2.4 * bulk
		var h := dr.randf_range(2.2, 3.4) * (1.0 - absf(t - 0.6) * 0.6)
		KaijuModel._box(n_torso, Vector3(0.45, h, 1.5), c + back * h * 0.45, Vector3.ZERO, pal.spine,
			tilt * Basis(Vector3.RIGHT, deg_to_rad(-35.0)) * Basis(Vector3.FORWARD, deg_to_rad(dr.randf_range(-8, 8))))
		if i % 2 == 1:
			_seam(n_torso, c + back * 0.05, Vector3(0.7, 0.15, 0.7), tilt, pal.glow)
	if KaijuModel.has_feature(g, "spines"):
		for s in [-1.0, 1.0]:
			for i in 3:
				var c := chest - up * (1.4 + i * 1.3) + back * 1.8 + Vector3(s * 2.2, 0, 0)
				KaijuModel._spike(n_torso, c, c + back * 1.6 + Vector3(s * 0.8, 0.4, 0), 0.35, pal.spine)

	# ---- Tail: short and heavy ----
	var tsegs := _tail(tail_pivot, rig, Vector3(0, -1.2, 2.6), 2, 7.0, 2.6, 1.6, pal, KaijuModel.has_feature(g, "club"))

	rig["tail"] = tsegs
	body.set_meta("mouth", head + Vector3(0, -hs.y * 0.3, -hs.z * 0.55))
	body.set_meta("rig", rig)
	return [
		KaijuModel._anchor(n_head, head + Vector3(0, hs.y * 0.55, -hs.z * 0.2)),
		KaijuModel._anchor(n_torso, pelvis + up * tlen * 0.6 + front * 2.7),
		KaijuModel._anchor(sh_p[0], shoulders[0] + Vector3(-2.0, -1.2, 0)),
		KaijuModel._anchor(sh_p[1], shoulders[1] + Vector3(2.0, -1.2, 0)),
		KaijuModel._anchor(tsegs[0], Vector3(0, 1.6, 0.8)),
		KaijuModel._anchor(n_torso, pelvis + up * 1.0 + front * 2.6),
	]

# ---------------------------------------------------------------- Take B: Titan
static func _titan(body: Node3D, tail_pivot: Node3D, g: Dictionary, rng: RandomNumberGenerator,
		pal: Dictionary, lseed: int) -> Array:
	var rig := {}
	var bulk := rng.randf_range(0.96, 1.06)
	var l := deg_to_rad(rng.randf_range(10.0, 16.0))
	var up := Vector3(0, cos(l), -sin(l))
	var front := Vector3(0, -sin(l), -cos(l))
	var back := -front
	var tilt := Basis(Vector3.RIGHT, -l)
	var tlen := 6.0
	var pelvis := Vector3(0, -1.6, 0.6)
	var chest := pelvis + up * tlen
	var n_root := KaijuModel._pivot(body, "root", pelvis, rig)
	var n_torso := KaijuModel._pivot(n_root, "torso", pelvis, rig)

	# Pear-shaped trunk: wide hips and belly, narrower chest.
	KaijuModel._box(n_torso, Vector3(6.2, 3.6, 5.0) * bulk, pelvis + up * 1.2, Vector3.ZERO, pal.body, tilt)
	KaijuModel._box(n_torso, Vector3(5.2, 4.2, 4.4) * bulk, pelvis + up * 4.0, Vector3.ZERO, pal.body, tilt)
	KaijuModel._box(n_torso, Vector3(3.8, 5.0, 0.9), pelvis + up * 2.8 + front * 2.3 * bulk, Vector3.ZERO, pal.belly, tilt)
	# Belly bands: segmented like a rubber suit's chest, with red-hot cracks breaking through.
	var cr := KaijuModel._frng(lseed, "retro_cracks")
	for i in 5:
		var c := pelvis + up * (0.8 + i * 1.0) + front * 2.75 * bulk
		KaijuModel._box(n_torso, Vector3(3.6 - absf(i - 2.0) * 0.3, 0.7, 0.4), c, Vector3.ZERO, pal.plate, tilt)
		if i < 4:
			for k in 2:
				var off := Vector3(cr.randf_range(-1.2, 1.2), 0, 0)
				_seam(n_torso, c + up * 0.5 + off - front * 0.05, Vector3(cr.randf_range(0.6, 1.4), 0.14, 0.3),
					tilt * Basis(Vector3.FORWARD, deg_to_rad(cr.randf_range(-25, 25))), pal.glow)
	_lumps(n_torso, KaijuModel._frng(lseed, "retro_lumps"), pelvis, up, tlen, 2.6 * bulk, tilt, pal, 14)

	# ---- Legs: massive columns ----
	for s in [-1.0, 1.0]:
		var side := "_l" if s < 0.0 else "_r"
		var hip := Vector3(s * 2.5, -2.0, 0.6)
		var knee := Vector3(s * 2.9, -4.6, -0.5)
		var foot := Vector3(s * 2.9, GROUND + 0.6, 0.2)
		var hp := KaijuModel._pivot(n_root, "hip" + side, hip, rig)
		_blk(hp, hip + Vector3(0, 0.6, 0), knee, 3.9 * bulk, 4.2 * bulk, pal.body)
		_seam(hp, hip.lerp(knee, 0.5) + Vector3(s * 1.98 * bulk, 0, 0), Vector3(0.12, 1.8, 0.2), Basis(), pal.glow)
		var kp := KaijuModel._pivot(hp, "knee" + side, knee, rig)
		_blk(kp, knee, foot, 3.1 * bulk, 3.2 * bulk, pal.dark)
		var fp := KaijuModel._pivot(kp, "foot" + side, foot + Vector3(0, -0.5, 0), rig)
		KaijuModel._box(fp, Vector3(3.8, 1.3, 4.4), foot + Vector3(0, -0.1, -0.5), Vector3.ZERO, pal.dark)
		for t in 4:
			var tb := foot + Vector3((t - 1.5) * 0.9, -0.3, -2.7)
			KaijuModel._spike(fp, tb, tb + Vector3(0, -0.25, -0.9), 0.3, pal.bone)

	# ---- Arms: short and thick, held forward with hooked claws ----
	var shoulders: Array = []
	var sh_p: Array = []
	for s in [-1.0, 1.0]:
		var side := "_l" if s < 0.0 else "_r"
		var sh := chest - up * 1.2 + Vector3(s * 3.0 * bulk, 0, 0)
		var el := sh + Vector3(s * 0.6, -2.2, -0.4)
		var hd := el + Vector3(-s * 0.2, -0.4, -2.6)
		var shp := KaijuModel._pivot(n_torso, "shoulder" + side, sh, rig)
		var elp := KaijuModel._pivot(shp, "elbow" + side, el, rig)
		sh_p.append(shp)
		shoulders.append(sh)
		KaijuModel._box(shp, Vector3(2.4, 2.4, 2.6), sh, Vector3.ZERO, pal.body)
		_blk(shp, sh, el, 1.8, 1.9, pal.body)
		_blk(elp, el, hd, 2.1, 2.0, pal.dark)
		KaijuModel._box(elp, Vector3(1.8, 1.4, 1.5), hd, Vector3.ZERO, pal.dark)
		for k in 4:
			var kb := hd + Vector3((k - 1.5) * 0.45, -0.3, -0.6)
			KaijuModel._spike(elp, kb, kb + Vector3(0, -1.1, -0.6), 0.2, pal.bone)

	# ---- Neck and head: thick neck rising out of the plates, small cruel head ----
	var head := chest + Vector3(0, 0.3, -2.6)
	head.y = minf(head.y, 6.0)
	var hs := Vector3(2.4, 1.7, 3.6) * rng.randf_range(0.95, 1.06)
	var n_neck := KaijuModel._pivot(n_torso, "neck", chest - up * 0.5, rig)
	var n_head := KaijuModel._pivot(n_neck, "head", head, rig)
	var n_jaw := KaijuModel._pivot(n_head, "jaw", head + Vector3(0, -hs.y * 0.4, hs.z * 0.35), rig)
	_blk(n_neck, chest - up * 1.0, head + Vector3(0, -0.3, 1.0), 3.4, 3.6, pal.body)
	KaijuModel._box(n_head, hs, head, Vector3(deg_to_rad(6.0), 0, 0), pal.body)
	KaijuModel._box(n_head, Vector3(hs.x * 0.7, hs.y * 0.6, hs.z * 0.5), head + Vector3(0, -0.1, -hs.z * 0.6), Vector3(deg_to_rad(8.0), 0, 0), pal.body)
	_face(n_head, n_jaw, head, hs, pal, 1, false)
	# Trespasser-style fans: big ribbed fins flaring back and out from each side of the skull.
	for s in [-1.0, 1.0]:
		_fan(n_head, head + Vector3(s * hs.x * 0.45, hs.y * 0.3, hs.z * 0.3), s, 7, 6.8, 5.0, 115.0, 28.0, pal)
	if KaijuModel.has_feature(g, "horns"):
		for s in [-1.0, 1.0]:
			KaijuModel._spike(n_head, head + Vector3(s * hs.x * 0.4, hs.y * 0.45, 0.4), head + Vector3(s * hs.x * 0.6, hs.y * 1.2, 2.0), 0.3, pal.bone)

	# ---- Three rows of jagged dorsal plates, neck to tail root ----
	var dr := KaijuModel._frng(lseed, "retro_dorsal")
	for row in [-1, 0, 1]:
		var count := 7 if row == 0 else 5
		for i in count:
			var t := 0.1 + float(i) / count * 0.95
			var size := (1.0 - absf(t - 0.6) * 0.9) * (1.0 if row == 0 else 0.6)
			var h := dr.randf_range(2.6, 3.8) * size
			var c := pelvis + up * tlen * t + back * 2.4 * bulk + Vector3(row * 1.1, 0, 0)
			_plate(n_torso, c, h, back, tilt, row, dr, pal)
			if row == 0 and i % 2 == 0:
				_seam(n_torso, c + back * 0.1, Vector3(0.6, 0.4, 1.6), tilt, pal.glow)
	for i in 3:
		var c := chest - up * (0.2 - i * 0.6) + back * 1.6 + Vector3(0, 0.6, 0.2)
		_plate(n_neck, c, 1.4 - i * 0.2, back, tilt, 0, dr, pal)

	# ---- Tail: long, heavy, dragging, plated along the top ----
	var tsegs := _tail(tail_pivot, rig, Vector3(0, -1.6, 2.6), 3, 12.0, 3.2, 1.2, pal, KaijuModel.has_feature(g, "club"))
	var tr := KaijuModel._frng(lseed, "retro_tail")
	for i in tsegs.size():
		var a: Vector3 = KaijuModel._rest_of(tsegs[i])
		var b: Vector3 = KaijuModel._rest_of(tsegs[i + 1]) if i + 1 < tsegs.size() else a + Vector3(0, -1.0, 4.0)
		for k in 2:
			var c := a.lerp(b, 0.25 + k * 0.5) + Vector3(0, 1.5 - i * 0.4, 0)
			_plate(tsegs[i], c, tr.randf_range(1.2, 1.8) * (1.0 - i * 0.25), Vector3.UP, Basis(), 0, tr, pal)

	rig["tail"] = tsegs
	body.set_meta("mouth", head + Vector3(0, -hs.y * 0.3, -hs.z * 0.85))
	body.set_meta("rig", rig)
	return [
		KaijuModel._anchor(n_head, head + Vector3(0, hs.y * 0.55, -hs.z * 0.2)),
		KaijuModel._anchor(n_torso, pelvis + up * tlen * 0.6 + front * 2.9),
		KaijuModel._anchor(sh_p[0], shoulders[0] + Vector3(-1.4, -0.8, 0)),
		KaijuModel._anchor(sh_p[1], shoulders[1] + Vector3(1.4, -0.8, 0)),
		KaijuModel._anchor(tsegs[0], Vector3(0, 2.0, 0.8)),
		KaijuModel._anchor(rig["knee_r"], Vector3(2.9, -4.2, -2.2)),
	]

# ---------------------------------------------------------------- Shared parts
# Small, deep-set glowing eyes (several per side for the bruiser), a low brow line,
# and a heavy underbite jaw with tusks. No big cartoon brow.
static func _face(n_head: Node3D, n_jaw: Node3D, c: Vector3, hs: Vector3, pal: Dictionary, eyes: int, tusks: bool) -> void:
	var fz := c.z - hs.z * 0.5
	for s in [-1.0, 1.0]:
		for e in eyes:
			var p := Vector3(c.x + s * (hs.x * 0.3 + e * 0.45), c.y + hs.y * 0.12 - e * 0.32, fz - 0.02)
			KaijuModel._box(n_head, Vector3(0.7, 0.42, 0.3), p + Vector3(0, 0, 0.1), Vector3.ZERO, pal.dark)
			KaijuModel._box(n_head, Vector3(0.42, 0.16, 0.12), p, Vector3(0, 0, s * deg_to_rad(-14.0)), pal.eye)
		# Low brow ledge, thin enough not to dominate the face.
		KaijuModel._box(n_head, Vector3(hs.x * 0.42, 0.28, 0.6), Vector3(c.x + s * hs.x * 0.27, c.y + hs.y * 0.33, fz + 0.05),
			Vector3(deg_to_rad(-10.0), 0, s * deg_to_rad(-8.0)), pal.dark)
	# Mouth: dark slot with a faint glow deep inside.
	KaijuModel._box(n_head, Vector3(hs.x * 0.8, hs.y * 0.3, 0.4), c + Vector3(0, -hs.y * 0.32, -hs.z * 0.48), Vector3.ZERO, pal.dark)
	KaijuModel._box(n_head, Vector3(hs.x * 0.5, hs.y * 0.08, 0.2), c + Vector3(0, -hs.y * 0.32, -hs.z * 0.46), Vector3.ZERO, pal.glow)
	KaijuModel._box(n_jaw, Vector3(hs.x * 1.05, hs.y * 0.45, hs.z * 0.95), c + Vector3(0, -hs.y * 0.6, -hs.z * 0.08), Vector3(deg_to_rad(6.0), 0, 0), pal.dark)
	for i in 6:
		var x := lerpf(-hs.x * 0.4, hs.x * 0.4, i / 5.0)
		var b := c + Vector3(x, -hs.y * 0.42, -hs.z * 0.53)
		KaijuModel._spike(n_jaw, b, b + Vector3(0, 0.35 + (i % 2) * 0.25, -0.05), 0.12, pal.bone)
	if tusks:
		for s in [-1.0, 1.0]:
			var b := c + Vector3(s * hs.x * 0.5, -hs.y * 0.5, -hs.z * 0.5)
			KaijuModel._spike(n_jaw, b, b + Vector3(s * 0.3, 1.5, -0.4), 0.3, pal.bone)

# Fan fin: bone ribs radiating from one base point, back and up-and-out to side s, with
# webbing panels between them. Ribs sweep from a_min (straight back) to a_max (flared out);
# tilt raises the flare direction from sideways (0) toward straight up (90), so the fan
# stands up like a sail instead of lying flat. The flared ribs are shortest, like a hand fan.
static func _fan(parent: Node3D, base: Vector3, s: float, ribs: int, length: float,
		a_min: float, a_max: float, tilt: float, pal: Dictionary) -> void:
	var flare := Vector3(s * cos(deg_to_rad(tilt)), sin(deg_to_rad(tilt)), 0.0)
	var dirs: Array = []
	var lens: Array = []
	for i in ribs:
		var a := deg_to_rad(lerpf(a_min, a_max, float(i) / (ribs - 1)))
		dirs.append((Vector3.BACK * cos(a) + flare * sin(a)).normalized())
		lens.append(length * (1.0 - 0.4 * pow(float(i) / (ribs - 1), 1.5)))
	for i in ribs:
		var d: Vector3 = dirs[i]
		var ln: float = lens[i]
		KaijuModel._limb(parent, base, base + d * ln * 0.85, 0.24, pal.bone)
		KaijuModel._spike(parent, base + d * ln * 0.8, base + d * ln * 1.12, 0.26, pal.bone)
		if i == ribs - 1:
			continue
		var d2: Vector3 = dirs[i + 1]
		var ln2: float = minf(ln, lens[i + 1])
		var y := (d + d2).normalized()
		var x := d.cross(d2).normalized()
		var z := x.cross(y)
		var width := (d - d2).length() * ln2
		# Web panel widens toward the rim: two stacked slabs.
		KaijuModel._box(parent, Vector3(0.22, ln2 * 0.45, width * 0.3), base + y * ln2 * 0.25, Vector3.ZERO, pal.fin, Basis(x, y, z))
		KaijuModel._box(parent, Vector3(0.22, ln2 * 0.5, width * 0.72), base + y * ln2 * 0.66, Vector3.ZERO, pal.fin, Basis(x, y, z))
	# Glowing slit along the fan root.
	_seam(parent, base + dirs[ribs / 2] * 0.8, Vector3(0.3, 1.4, 0.3), KaijuModel._basis_along(dirs[ribs / 2]), pal.glow)

# Jagged slab plate: a tall thin box plus a spike tip, leaning back along the spine.
static func _plate(parent: Node3D, c: Vector3, h: float, out: Vector3, tilt: Basis, row: int,
		r: RandomNumberGenerator, pal: Dictionary) -> void:
	var lean := tilt * Basis(Vector3.RIGHT, deg_to_rad(-30.0)) * Basis(Vector3.FORWARD, deg_to_rad(row * -18.0 + r.randf_range(-6, 6)))
	var dir := lean.y
	KaijuModel._box(parent, Vector3(0.4, h, h * 0.75), c + dir * h * 0.4, Vector3.ZERO, pal.spine, lean)
	KaijuModel._spike(parent, c + dir * h * 0.8, c + dir * (h * 1.25) + lean.z * h * 0.3, h * 0.22, pal.spine)

# Raised keloid lumps scattered over the torso.
static func _lumps(parent: Node3D, r: RandomNumberGenerator, pelvis: Vector3, up: Vector3, tlen: float,
		rad: float, tilt: Basis, pal: Dictionary, count: int) -> void:
	for i in count:
		var a := r.randf_range(-PI * 0.75, PI * 0.75)
		var t := r.randf_range(0.1, 0.9)
		var p := pelvis + up * tlen * t + tilt * Vector3(sin(a) * rad, 0, -cos(a) * rad * 0.9)
		var s := r.randf_range(0.5, 1.1)
		KaijuModel._box(parent, Vector3(s, s * 0.7, s * 0.4) * 1.2, p, Vector3(r.randf(), r.randf(), r.randf()), pal.dark)

static func _seam(parent: Node3D, pos: Vector3, size: Vector3, basis: Basis, mat: Material) -> void:
	KaijuModel._box(parent, size, pos, Vector3.ZERO, mat, basis)

# Box limb from a to b, w wide and d deep.
static func _blk(parent: Node3D, a: Vector3, b: Vector3, w: float, d: float, mat: Material) -> void:
	var dir := b - a
	var basis := KaijuModel._basis_along(dir)
	# Keep the box faces square to the body instead of the arbitrary roll from the quaternion.
	var y := dir.normalized()
	var z := Vector3.BACK - y * y.dot(Vector3.BACK)
	if z.length() > 0.01:
		z = z.normalized()
		basis = Basis(y.cross(z), y, z)
	KaijuModel._box(parent, Vector3(w, dir.length() + minf(w, d) * 0.5, d), (a + b) * 0.5, Vector3.ZERO, mat, basis)

static func _tail(tail_pivot: Node3D, rig: Dictionary, root: Vector3, n: int, length: float, r0: float, r1: float,
		pal: Dictionary, club: bool) -> Array:
	tail_pivot.position = root
	tail_pivot.rotation = Vector3.ZERO
	var drop := clampf(root.y - GROUND - 1.0, 0.5, 6.0)
	var pts: Array = [Vector3(0, 0, -0.5)]
	for i in range(1, n + 1):
		var t := float(i) / n
		pts.append(Vector3(0, -drop * sin(t * PI * 0.5), length * t))
	var segs: Array = []
	for i in n:
		segs.append(KaijuModel._pivot(tail_pivot if i == 0 else segs[i - 1], "tail_%d" % i, pts[i], rig))
		var r := lerpf(r0, r1, float(i) / maxf(n - 1, 1))
		_blk(segs[i], pts[i], pts[i + 1], r, r * 0.9, pal.body if i == 0 else pal.dark)
	if club:
		var tip: Vector3 = pts[n]
		KaijuModel._box(segs[n - 1], Vector3(r1 * 1.7, r1 * 1.4, r1 * 1.9), tip, Vector3(0, deg_to_rad(45.0), 0), pal.plate)
		for s in [-1.0, 1.0]:
			KaijuModel._spike(segs[n - 1], tip + Vector3(s * r1, 0, 0), tip + Vector3(s * (r1 + 1.4), 0.3, 0.4), 0.35, pal.bone)
	return segs

# Darker, dirtier hides than the current set. Bruiser glows cold kaiju-blue, titan glows red-hot.
static func _palette(rng: RandomNumberGenerator, take: String) -> Dictionary:
	var h := rng.randf_range(0.22, 0.34) if take == "bruiser" else rng.randf_range(0.02, 0.08)
	var s := rng.randf_range(0.16, 0.28) if take == "bruiser" else rng.randf_range(0.10, 0.22)
	var v := rng.randf_range(0.13, 0.19)
	var glow_c := Color(0.25, 0.85, 1.0) if take == "bruiser" else Color(1.0, 0.25, 0.06)
	var eye_c := Color(0.15, 0.75, 1.0) if take == "bruiser" else Color(1.0, 0.18, 0.04)
	var grime := {"blotch": 0.45, "rim_strength": 0.18}
	return {
		"body": KaijuModel._mat(Color.from_hsv(h, s, v), grime),
		"belly": KaijuModel._mat(Color.from_hsv(h + 0.03, s * 0.6, v * 1.5), grime),
		"dark": KaijuModel._mat(Color.from_hsv(h, s * 1.1, v * 0.6), grime),
		"plate": KaijuModel._mat(Color.from_hsv(h + 0.05, s * 0.5, v * 1.9), grime),
		"spine": KaijuModel._mat(Color.from_hsv(h, s * 0.4, v * 1.3), grime),
		"bone": KaijuModel._mat(Color.from_hsv(0.11, 0.18, 0.55), grime),
		# Fan membrane: a touch of the glow colour bleeding through, so fins read against fog.
		"fin": KaijuModel._mat(Color.from_hsv(h, s * 0.8, v * 1.2).lerp(glow_c, 0.08),
			{"blotch": 0.55, "rim_strength": 0.5, "rim_color": glow_c, "emission_color": glow_c, "emission_energy": 0.15}),
		"glow": KaijuModel._mat(glow_c * 0.4, {"emission_color": glow_c, "emission_energy": 2.4, "rim_strength": 0.0, "blotch": 0.0}),
		"eye": KaijuModel._mat(eye_c * 0.4, {"emission_color": eye_c, "emission_energy": 3.0, "rim_strength": 0.0, "blotch": 0.0}),
	}
