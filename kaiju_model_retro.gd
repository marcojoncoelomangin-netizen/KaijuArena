class_name KaijuRetro
extends RefCounted

# Direction prototype (stage 1): heavier, blockier, spookier kaiju bodies.
# Three takes share this file:
#   "bruiser" (brute plan)    - hunched knuckle-walker: huge shoulders and forearms, head sunk
#                               between them, slab dorsal plates, cold blue glow.
#   "titan"   (armoured plan) - upright rubber-suit monster: column legs, heavy dragging tail,
#                               three rows of jagged dorsal plates, hot red seams in the hide.
#   "reaver"  (aquatic plan)  - crouched hammerhead stalker: one huge solid crescent crest,
#                               long hooked-claw arms, bent legs, faint yellow cracks.
#   "scythe"  (fast plan)     - hooded quadruped: shell hood over the face, chin blade, one
#                               huge scythe horn off the shoulders, spurred sickle-clawed limbs.
#   "ghoul"   (spitter plan)  - lesser kaiju, about two-thirds size: low splayed crawler, huge
#                               fanged maw, spined back, long tail, blue glowing throat and ribs.
# Same contract as KaijuModel.build: body space (feet at y = -7, facing -Z), same rig pivot
# names and metadata, returns weak-point anchors. Uses KaijuModel's primitive helpers.

const GROUND := -7.0

static func take_of(plan: String) -> String:
	match plan:
		"brute": return "bruiser"
		"armoured": return "titan"
		"aquatic": return "reaver"
		"fast": return "scythe"
		"spitter": return "ghoul"
	return ""

static func build(body: MeshInstance3D, tail_pivot: Node3D, g: Dictionary, plan: String) -> Array:
	var lseed := KaijuModel.look_seed(g)
	var rng := RandomNumberGenerator.new()
	rng.seed = lseed
	var pal := _palette(rng, take_of(plan))
	var spots: Array
	match plan:
		"brute": spots = _bruiser(body, tail_pivot, g, rng, pal, lseed)
		"aquatic": spots = _reaver(body, tail_pivot, g, rng, pal, lseed)
		"fast": spots = _scythe(body, tail_pivot, g, rng, pal, lseed)
		"spitter": spots = _ghoul(body, tail_pivot, g, rng, pal, lseed)
		_: spots = _titan(body, tail_pivot, g, rng, pal, lseed)
	body.set_meta("mats", [pal.body, pal.belly, pal.dark, pal.plate, pal.spine, pal.bone])
	body.set_meta("eye_mat", pal.eye)
	body.set_meta("glow_mat", pal.glow)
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

# ---------------------------------------------------------------- Take C: Reaver
static func _reaver(body: Node3D, tail_pivot: Node3D, g: Dictionary, rng: RandomNumberGenerator,
		pal: Dictionary, lseed: int) -> Array:
	var rig := {}
	var bulk := rng.randf_range(0.95, 1.06)
	var l := deg_to_rad(rng.randf_range(44.0, 52.0))
	var up := Vector3(0, cos(l), -sin(l))
	var front := Vector3(0, -sin(l), -cos(l))
	var back := -front
	var tilt := Basis(Vector3.RIGHT, -l)
	var tlen := 6.2
	var pelvis := Vector3(0, -1.2, 2.0)
	var chest := pelvis + up * tlen
	var n_root := KaijuModel._pivot(body, "root", pelvis, rig)
	var n_torso := KaijuModel._pivot(n_root, "torso", pelvis, rig)

	# Narrow waist widening into a huge hunched shoulder wedge.
	KaijuModel._box(n_torso, Vector3(4.6, 3.8, 4.0) * bulk, pelvis + up * 1.4, Vector3.ZERO, pal.body, tilt)
	KaijuModel._box(n_torso, Vector3(6.4, 3.6, 4.8) * bulk, pelvis + up * 3.8, Vector3.ZERO, pal.body, tilt)
	KaijuModel._box(n_torso, Vector3(8.6, 3.0, 5.4) * bulk, chest - up * 0.9, Vector3.ZERO, pal.body, tilt)
	KaijuModel._box(n_torso, Vector3(5.0, 2.6, 3.0) * bulk, chest - up * 0.4 + back * 2.6 * bulk, Vector3.ZERO, pal.dark, tilt)
	KaijuModel._box(n_torso, Vector3(3.4, 4.4, 0.8), pelvis + up * 2.4 + front * 2.1 * bulk, Vector3.ZERO, pal.belly, tilt)
	_lumps(n_torso, KaijuModel._frng(lseed, "retro_lumps"), pelvis, up, tlen, 2.8 * bulk, tilt, pal, 16)
	# Knobbly ridge down the spine rather than tall plates, so the crest owns the silhouette.
	var dr := KaijuModel._frng(lseed, "retro_dorsal")
	for i in 7:
		var c := pelvis + up * tlen * (0.1 + i * 0.13) + back * 2.5 * bulk
		var k := dr.randf_range(0.7, 1.2)
		KaijuModel._box(n_torso, Vector3(1.0, 0.9, 1.2) * k, c, Vector3.ZERO, pal.spine,
			tilt * Basis(Vector3.RIGHT, deg_to_rad(-25.0 + dr.randf_range(-10, 10))))

	# Faint yellow cracks scattered over the shoulders and back.
	var cr := KaijuModel._frng(lseed, "retro_cracks")
	var faces := [[front, Vector3.RIGHT, 2.4, 2.5], [Vector3.LEFT, front, 3.2, 1.8],
		[Vector3.RIGHT, front, 3.2, 1.8], [back, Vector3.RIGHT, 2.4, 2.5]]
	for i in 10:
		var f: Array = faces[cr.randi() % faces.size()]
		var nrm: Vector3 = f[0]
		var lat: Vector3 = f[1]
		var start := pelvis + up * cr.randf_range(2.6, 4.8) + nrm * (float(f[2]) * bulk + 0.04) \
			+ lat * cr.randf_range(-float(f[3]), float(f[3])) * bulk
		var dir := (up * (1.0 if cr.randf() < 0.5 else -1.0) + lat * cr.randf_range(-0.5, 0.5)).normalized()
		_crack(n_torso, start, dir, lat, 3, 0.7, cr, pal.glow)

	# ---- Legs: crouched and digitigrade, coiled to spring ----
	for s in [-1.0, 1.0]:
		var side := "_l" if s < 0.0 else "_r"
		var hip := Vector3(s * 2.4, -1.6, 2.0)
		var knee := Vector3(s * 3.4, -3.2, -0.6)
		var ankle := Vector3(s * 3.3, -5.4, 1.8)
		var foot := Vector3(s * 3.3, GROUND + 0.55, 0.8)
		var hp := KaijuModel._pivot(n_root, "hip" + side, hip, rig)
		_blk(hp, hip, knee, 3.0 * bulk, 3.3 * bulk, pal.body)
		var kp := KaijuModel._pivot(hp, "knee" + side, knee, rig)
		_blk(kp, knee, ankle, 2.2 * bulk, 2.4 * bulk, pal.dark)
		_crack(kp, knee.lerp(ankle, 0.2) + Vector3(s * 1.15 * bulk, 0, 0), (ankle - knee).normalized(), Vector3.FORWARD, 2, 0.8, cr, pal.glow)
		var ap := KaijuModel._pivot(kp, "ankle" + side, ankle, rig)
		_blk(ap, ankle, foot, 1.8 * bulk, 2.0 * bulk, pal.dark)
		var fp := KaijuModel._pivot(ap, "foot" + side, foot + Vector3(0, -0.5, 0), rig)
		KaijuModel._box(fp, Vector3(3.0, 1.0, 3.8), foot + Vector3(0, -0.1, -0.8), Vector3.ZERO, pal.dark)
		for t in 3:
			_hook(fp, foot + Vector3((t - 1.0) * 0.9, 0.1, -2.6), Vector3.FORWARD, 1.6, 0.32, pal.bone)

	# ---- Arms: long, heavy, planted forward on big hooked claws ----
	var shoulders: Array = []
	var sh_p: Array = []
	for s in [-1.0, 1.0]:
		var side := "_l" if s < 0.0 else "_r"
		var sh := chest - up * 0.5 + Vector3(s * 4.2 * bulk, 0.2, 0)
		var el := sh + Vector3(s * 3.4, -2.4, -0.9)
		var hd := Vector3(s * 4.4 * bulk, GROUND + 1.2, el.z - 3.2)
		var shp := KaijuModel._pivot(n_torso, "shoulder" + side, sh, rig)
		var elp := KaijuModel._pivot(shp, "elbow" + side, el, rig)
		sh_p.append(shp)
		shoulders.append(sh)
		KaijuModel._box(shp, Vector3(3.4, 3.2, 3.6) * bulk, sh, Vector3.ZERO, pal.body)
		for i in 2:
			KaijuModel._box(shp, Vector3(3.6 - i * 0.6, 0.6, 3.8 - i * 0.5), sh + Vector3(s * (0.5 + i * 0.6), 1.5 - i * 0.6, 0),
				Vector3(0, 0, s * deg_to_rad(-22.0 - i * 14.0)), pal.plate)
		_blk(shp, sh, el, 2.6 * bulk, 2.8 * bulk, pal.body)
		_blk(elp, el, el.lerp(hd, 0.55), 2.7 * bulk, 2.8 * bulk, pal.dark)
		_blk(elp, el.lerp(hd, 0.5), hd, 2.0 * bulk, 2.1 * bulk, pal.dark)
		_crack(elp, el.lerp(hd, 0.15) + Vector3(s * 1.25 * bulk, 0, 0), (hd - el).normalized(), Vector3.UP, 3, 0.8, cr, pal.glow)
		KaijuModel._box(elp, Vector3(2.6, 1.6, 2.4), hd, Vector3.ZERO, pal.dark)
		for k in 3:
			_hook(elp, hd + Vector3((k - 1.0) * 0.85, 0.2, -1.0), Vector3(s * (k - 1.0) * 0.25, 0, -1).normalized(), 2.6, 0.42, pal.bone)

	# ---- Neck and head: slung low and forward of the shoulders ----
	var head := chest + Vector3(0, 0.4, -4.5)
	var hs := Vector3(2.8, 2.1, 3.8) * rng.randf_range(0.95, 1.05)
	var n_neck := KaijuModel._pivot(n_torso, "neck", chest, rig)
	var n_head := KaijuModel._pivot(n_neck, "head", head, rig)
	var n_jaw := KaijuModel._pivot(n_head, "jaw", head + Vector3(0, -hs.y * 0.4, hs.z * 0.35), rig)
	_blk(n_neck, chest, head + Vector3(0, 0, 1.2), 3.8, 3.6, pal.body)
	KaijuModel._box(n_head, hs, head, Vector3(deg_to_rad(8.0), 0, 0), pal.body)
	KaijuModel._box(n_head, Vector3(hs.x * 0.75, hs.y * 0.55, hs.z * 0.45), head + Vector3(0, -0.2, -hs.z * 0.6), Vector3(deg_to_rad(10.0), 0, 0), pal.body)
	_face(n_head, n_jaw, head, hs, pal, 1, false)
	for s in [-1.0, 1.0]:
		var hb := head + Vector3(s * hs.x * 0.22, hs.y * 0.5, -hs.z * 0.25)
		KaijuModel._spike(n_head, hb, hb + Vector3(s * 0.2, 1.1, 0.5), 0.3, pal.bone)
	# The hammerhead crest: one solid crescent standing up behind the skull, tips swept up and out.
	var cb := Basis(Vector3.RIGHT, deg_to_rad(28.0))
	var cbase := head + Vector3(0, hs.y * 0.4, hs.z * 0.45)
	var cw := hs.x * 2.6
	_crest(n_head, cbase, cb, cw, 6.4, 0.8, 3.2, 0.6, pal.body)
	_crest(n_head, cbase + cb * Vector3(0, -0.15, 0.35), cb, cw * 0.95, 6.0, 0.9, 3.1, 0.4, pal.dark)
	for s in [-1.0, 1.0]:
		var p := cbase + cb * Vector3(s * cw * 0.45, 0.6, -0.34)
		_crack(n_head, p, cb * Vector3(s * 0.6, 0.8, 0).normalized(), cb * Vector3(-0.8, 0.6, 0), 3, 0.7, cr, pal.glow)

	# ---- Tail ----
	var tsegs := _tail(tail_pivot, rig, Vector3(0, -1.2, 3.6), 3, 9.0, 2.4, 0.9, pal, KaijuModel.has_feature(g, "club"))

	rig["tail"] = tsegs
	body.set_meta("mouth", head + Vector3(0, -hs.y * 0.3, -hs.z * 0.85))
	body.set_meta("rig", rig)
	return [
		KaijuModel._anchor(n_head, head + Vector3(0, hs.y * 0.55, -hs.z * 0.2)),
		KaijuModel._anchor(n_torso, pelvis + up * tlen * 0.6 + front * 2.8),
		KaijuModel._anchor(sh_p[0], shoulders[0] + Vector3(-2.0, -1.4, 0)),
		KaijuModel._anchor(sh_p[1], shoulders[1] + Vector3(2.0, -1.4, 0)),
		KaijuModel._anchor(tsegs[0], Vector3(0, 2.0, 0.8)),
		KaijuModel._anchor(n_neck, chest + Vector3(-2.0, 0.0, -1.2)),     # gills
	]

# ---------------------------------------------------------------- Take D: Scythe
static func _scythe(body: Node3D, tail_pivot: Node3D, g: Dictionary, rng: RandomNumberGenerator,
		pal: Dictionary, lseed: int) -> Array:
	var rig := {}
	var bulk := rng.randf_range(0.95, 1.05)
	var l := deg_to_rad(rng.randf_range(58.0, 64.0))
	var up := Vector3(0, cos(l), -sin(l))
	var front := Vector3(0, -sin(l), -cos(l))
	var back := -front
	var tilt := Basis(Vector3.RIGHT, -l)
	var tlen := 7.0
	var pelvis := Vector3(0, -0.6, 3.4)
	var chest := pelvis + up * tlen
	var n_root := KaijuModel._pivot(body, "root", pelvis, rig)
	var n_torso := KaijuModel._pivot(n_root, "torso", pelvis, rig)

	# Lean hindquarters rising into a big humped shoulder block.
	KaijuModel._box(n_torso, Vector3(4.0, 3.4, 3.6) * bulk, pelvis + up * 1.2, Vector3.ZERO, pal.body, tilt)
	KaijuModel._box(n_torso, Vector3(5.2, 3.4, 4.4) * bulk, pelvis + up * 3.6, Vector3.ZERO, pal.body, tilt)
	KaijuModel._box(n_torso, Vector3(6.8, 3.2, 5.6) * bulk, chest - up * 0.9, Vector3.ZERO, pal.body, tilt)
	KaijuModel._box(n_torso, Vector3(4.6, 2.0, 2.4) * bulk, chest - up * 1.4 + back * 2.6 * bulk, Vector3.ZERO, pal.dark, tilt)
	KaijuModel._box(n_torso, Vector3(2.8, 4.8, 0.8), pelvis + up * 2.8 + front * 2.0 * bulk, Vector3.ZERO, pal.belly, tilt)
	_lumps(n_torso, KaijuModel._frng(lseed, "retro_lumps"), pelvis, up, tlen, 2.4 * bulk, tilt, pal, 12)

	# The scythe: one huge curved horn rising off the hump and sweeping back over the body,
	# with a smaller one behind it and a pair of hooks splaying off the shoulders.
	var hump := chest - up * 1.2 + back * 2.4 * bulk
	_sickle(n_torso, hump, _profile(180.0), 6.5, 0.0, 115.0, 3.0, 0.08, 0.9, pal.plate)
	_sickle(n_torso, hump + up * -2.8 + back * 0.4, _profile(180.0), 3.4, 0.0, 110.0, 1.8, 0.1, 0.7, pal.plate)
	for s in [-1.0, 1.0]:
		var hb := chest - up * 1.0 + Vector3(s * 2.6 * bulk, 0, 0) + back * 1.8 * bulk
		_sickle(n_torso, hb, _profile(180.0 - s * 30.0, s * 30.0), 2.6, 0.0, 100.0, 1.2, 0.1, 0.5, pal.plate)
	# Back-raked spikes down the spine to the tail.
	for i in 3:
		var c := pelvis + up * (0.6 + i * 1.3) + back * 2.0 * bulk
		_sickle(n_torso, c, _profile(180.0), 1.6 - i * 0.2, 0.0, 70.0, 0.8, 0.1, 0.4, pal.bone)

	# Faint ochre veins over hump and flanks.
	var cr := KaijuModel._frng(lseed, "retro_cracks")
	var faces := [[Vector3.LEFT, front, 2.6, 1.6], [Vector3.RIGHT, front, 2.6, 1.6], [back, Vector3.RIGHT, 2.2, 2.0]]
	for i in 8:
		var f: Array = faces[cr.randi() % faces.size()]
		var nrm: Vector3 = f[0]
		var lat: Vector3 = f[1]
		var start := pelvis + up * cr.randf_range(2.4, 5.4) + nrm * (float(f[2]) * bulk + 0.04) \
			+ lat * cr.randf_range(-float(f[3]), float(f[3])) * bulk
		var dir := (up * (1.0 if cr.randf() < 0.5 else -1.0) + lat * cr.randf_range(-0.5, 0.5)).normalized()
		_crack(n_torso, start, dir, lat, 3, 0.7, cr, pal.glow)

	# ---- Hind legs: thin, sharply bent, heel spurs ----
	for s in [-1.0, 1.0]:
		var side := "_l" if s < 0.0 else "_r"
		var hip := Vector3(s * 2.2, -0.8, 3.6)
		var knee := Vector3(s * 3.0, -2.8, 0.8)
		var ankle := Vector3(s * 3.0, -4.8, 4.0)
		var foot := Vector3(s * 3.0, GROUND + 0.5, 2.6)
		var hp := KaijuModel._pivot(n_root, "hip" + side, hip, rig)
		KaijuModel._box(hp, Vector3(2.8, 2.8, 3.2) * bulk, hip, Vector3.ZERO, pal.body)
		_blk(hp, hip, knee, 2.4 * bulk, 2.6 * bulk, pal.body)
		var kp := KaijuModel._pivot(hp, "knee" + side, knee, rig)
		_blk(kp, knee, ankle, 1.5 * bulk, 1.6 * bulk, pal.dark)
		var ap := KaijuModel._pivot(kp, "ankle" + side, ankle, rig)
		_blk(ap, ankle, foot, 1.3 * bulk, 1.4 * bulk, pal.dark)
		_sickle(ap, ankle + Vector3(0, 0.2, 0.3), _profile(180.0), 1.6, -20.0, 60.0, 0.7, 0.1, 0.35, pal.bone)
		var fp := KaijuModel._pivot(ap, "foot" + side, foot + Vector3(0, -0.5, 0), rig)
		KaijuModel._box(fp, Vector3(2.2, 0.8, 2.8), foot + Vector3(0, -0.1, -0.6), Vector3.ZERO, pal.dark)
		for t in 3:
			_hook(fp, foot + Vector3((t - 1.0) * 0.7, 0.0, -2.0), Vector3.FORWARD, 1.3, 0.24, pal.bone)

	# ---- Arms: long and spindly, elbows bowed out, forearm blades, big sickle claws ----
	var shoulders: Array = []
	var sh_p: Array = []
	for s in [-1.0, 1.0]:
		var side := "_l" if s < 0.0 else "_r"
		var sh := chest - up * 0.8 + Vector3(s * 3.4 * bulk, -0.4, 0)
		var el := sh + Vector3(s * 2.6, -3.6, 0.4)
		var hd := Vector3(s * 4.0 * bulk, GROUND + 1.0, el.z - 4.4)
		var shp := KaijuModel._pivot(n_torso, "shoulder" + side, sh, rig)
		var elp := KaijuModel._pivot(shp, "elbow" + side, el, rig)
		sh_p.append(shp)
		shoulders.append(sh)
		KaijuModel._box(shp, Vector3(2.8, 2.8, 3.2) * bulk, sh, Vector3.ZERO, pal.body)
		_blk(shp, sh, el, 1.8 * bulk, 2.0 * bulk, pal.body)
		_blk(elp, el, hd, 1.4 * bulk, 1.5 * bulk, pal.dark)
		# Blade off the back of the elbow, raking up and back.
		_sickle(elp, el + Vector3(s * 0.3, 0.2, 0.4), _profile(180.0 - s * 10.0), 2.0, -30.0, 60.0, 0.9, 0.1, 0.4, pal.bone)
		KaijuModel._box(elp, Vector3(1.8, 1.2, 1.8), hd, Vector3.ZERO, pal.dark)
		for k in 2:
			var cb := hd + Vector3(s * (k - 0.5) * 0.9, 0.3, -0.6)
			_sickle(elp, cb, _profile(-s * (k - 0.5) * 20.0), 1.8, 90.0, -40.0, 0.6, 0.1, 0.32, pal.bone)

	# ---- Head: slung low under a heavy shell hood ----
	var head := chest + Vector3(0, 0.8, -4.2)
	var hs := Vector3(2.4, 1.8, 3.4) * rng.randf_range(0.95, 1.05)
	var n_neck := KaijuModel._pivot(n_torso, "neck", chest, rig)
	var n_head := KaijuModel._pivot(n_neck, "head", head, rig)
	var n_jaw := KaijuModel._pivot(n_head, "jaw", head + Vector3(0, -hs.y * 0.4, hs.z * 0.35), rig)
	_blk(n_neck, chest - up * 0.6, head + Vector3(0, 0.2, 1.2), 3.0, 2.8, pal.body)
	KaijuModel._box(n_head, hs, head, Vector3(deg_to_rad(10.0), 0, 0), pal.body)
	KaijuModel._box(n_head, Vector3(hs.x * 0.7, hs.y * 0.5, hs.z * 0.45), head + Vector3(0, -0.3, -hs.z * 0.6), Vector3(deg_to_rad(12.0), 0, 0), pal.body)
	_face(n_head, n_jaw, head, hs, pal, 1, false)
	# Hood: a thick shell arching from behind the skull, forward over it and down past the eyes.
	var hood := head + Vector3(0, hs.y * 0.35, hs.z * 0.75)
	_sickle(n_head, hood, _profile(), 2.6, 165.0, 15.0, 1.1, 0.7, hs.x * 1.7, pal.plate)
	_sickle(n_head, hood + Vector3(0, 0.3, 0.3), _profile(), 2.9, 160.0, 50.0, 0.8, 0.3, hs.x * 0.5, pal.spine)
	# Chin blade hanging under the jaw, curving back.
	_sickle(n_jaw, head + Vector3(0, -hs.y * 0.8, -hs.z * 0.3), _profile(), 2.4, 0.0, -100.0, 1.2, 0.1, 0.6, pal.bone)
	# Row of gill pits along each cheek.
	for s in [-1.0, 1.0]:
		for i in 4:
			KaijuModel._box(n_head, Vector3(0.12, 0.26, 0.26), head + Vector3(s * (hs.x * 0.5 + 0.02), -hs.y * 0.05 - i * 0.3, -0.4 + i * 0.5),
				Vector3.ZERO, pal.dark)

	# ---- Tail: short, ending in rear spikes ----
	var tsegs := _tail(tail_pivot, rig, Vector3(0, -0.6, 5.0), 3, 7.0, 2.0, 0.7, pal, KaijuModel.has_feature(g, "club"))

	rig["tail"] = tsegs
	body.set_meta("mouth", head + Vector3(0, -hs.y * 0.3, -hs.z * 0.85))
	body.set_meta("rig", rig)
	return [
		KaijuModel._anchor(n_head, head + Vector3(0, hs.y * 0.55, -hs.z * 0.2)),
		KaijuModel._anchor(n_torso, pelvis + up * tlen * 0.6 + front * 2.6),
		KaijuModel._anchor(sh_p[0], shoulders[0] + Vector3(-1.6, -1.2, 0)),
		KaijuModel._anchor(sh_p[1], shoulders[1] + Vector3(1.6, -1.2, 0)),
		KaijuModel._anchor(tsegs[0], Vector3(0, 1.8, 0.8)),
		KaijuModel._anchor(rig["hip_l"], Vector3(-3.8, -0.8, 3.6)),     # hip joint
	]

# ---------------------------------------------------------------- Take E: Ghoul
# A lesser kaiju: built at roughly two-thirds the size of the others, low and long.
static func _ghoul(body: Node3D, tail_pivot: Node3D, g: Dictionary, rng: RandomNumberGenerator,
		pal: Dictionary, lseed: int) -> Array:
	var rig := {}
	var bulk := rng.randf_range(0.95, 1.05)
	var l := deg_to_rad(rng.randf_range(80.0, 86.0))
	var up := Vector3(0, cos(l), -sin(l))
	var front := Vector3(0, -sin(l), -cos(l))
	var back := -front
	var tilt := Basis(Vector3.RIGHT, -l)
	var tlen := 5.0
	var pelvis := Vector3(0, -3.2, 2.6)
	var chest := pelvis + up * tlen
	var n_root := KaijuModel._pivot(body, "root", pelvis, rig)
	var n_torso := KaijuModel._pivot(n_root, "torso", pelvis, rig)

	# Long low barrel: hips, ribcage, then a deep chest that carries the glow.
	KaijuModel._box(n_torso, Vector3(3.0, 2.8, 2.2) * bulk, pelvis + up * 0.8, Vector3.ZERO, pal.body, tilt)
	KaijuModel._box(n_torso, Vector3(3.4, 3.2, 2.4) * bulk, pelvis + up * 2.6, Vector3.ZERO, pal.body, tilt)
	KaijuModel._box(n_torso, Vector3(3.8, 3.4, 2.6) * bulk, chest - up * 0.6, Vector3.ZERO, pal.body, tilt)
	# Exposed ribs: dark slats wrapping the flanks with glow showing between them.
	for i in 5:
		var c := pelvis + up * (1.4 + i * 0.7)
		for s in [-1.0, 1.0]:
			KaijuModel._box(n_torso, Vector3(0.3, 0.32, 2.8), c + Vector3(s * 1.75 * bulk, 0, 0), Vector3.ZERO, pal.dark,
				tilt * Basis(Vector3.FORWARD, s * deg_to_rad(8.0)))
		for s in [-1.0, 1.0]:
			KaijuModel._box(n_torso, Vector3(0.12, 0.22, 2.2), c + up * 0.35 + Vector3(s * 1.78 * bulk, 0, 0), Vector3.ZERO, pal.glow, tilt)
	# Glowing throat and chest plates underneath.
	KaijuModel._box(n_torso, Vector3(2.6, 2.4, 0.3), chest - up * 0.6 + front * 1.42 * bulk, Vector3.ZERO, pal.glow, tilt)
	for i in 3:
		KaijuModel._box(n_torso, Vector3(2.8 - i * 0.3, 0.3, 0.5), chest - up * (1.6 + i * 0.7) + front * 1.3 * bulk,
			Vector3.ZERO, pal.dark, tilt)
	# Spined back: two staggered rows of short raked spikes.
	var dr := KaijuModel._frng(lseed, "retro_dorsal")
	for i in 9:
		var c := pelvis + up * (0.4 + i * 0.55) + back * 1.4 * bulk + Vector3((0.4 if i % 2 == 0 else -0.4), 0, 0)
		var h := dr.randf_range(0.8, 1.3) * (1.3 if i > 5 else 1.0)
		KaijuModel._spike(n_torso, c, c + Vector3(0, h, 0.6 * h), 0.28, pal.bone)

	# Pale veins.
	var cr := KaijuModel._frng(lseed, "retro_cracks")
	for i in 6:
		var s := -1.0 if i % 2 == 0 else 1.0
		var start := pelvis + up * cr.randf_range(0.6, 4.4) + Vector3(s * (1.9 * bulk + 0.04), cr.randf_range(-0.6, 0.6), 0)
		_crack(n_torso, start, (up * (1.0 if cr.randf() < 0.5 else -1.0)).normalized(), Vector3.UP, 3, 0.6, cr, pal.glow)

	# ---- Legs: splayed, elbows and knees out, low to the ground ----
	for s in [-1.0, 1.0]:
		var side := "_l" if s < 0.0 else "_r"
		var hip := Vector3(s * 1.6, -3.4, 2.8)
		var knee := Vector3(s * 3.4, -3.4, 1.4)
		var ankle := Vector3(s * 3.6, -5.6, 3.4)
		var foot := Vector3(s * 3.8, GROUND + 0.4, 2.6)
		var hp := KaijuModel._pivot(n_root, "hip" + side, hip, rig)
		_blk(hp, hip, knee, 1.7 * bulk, 1.9 * bulk, pal.body)
		var kp := KaijuModel._pivot(hp, "knee" + side, knee, rig)
		_blk(kp, knee, ankle, 1.2 * bulk, 1.3 * bulk, pal.dark)
		var ap := KaijuModel._pivot(kp, "ankle" + side, ankle, rig)
		_blk(ap, ankle, foot, 1.0 * bulk, 1.1 * bulk, pal.dark)
		var fp := KaijuModel._pivot(ap, "foot" + side, foot + Vector3(0, -0.4, 0), rig)
		KaijuModel._box(fp, Vector3(1.8, 0.6, 2.0), foot + Vector3(0, -0.1, -0.5), Vector3.ZERO, pal.dark)
		for t in 3:
			_hook(fp, foot + Vector3((t - 1.0) * 0.6, 0.0, -1.4), Vector3(s * (t - 1.0) * 0.3, 0, -1).normalized(), 1.0, 0.18, pal.bone)

	var shoulders: Array = []
	var sh_p: Array = []
	for s in [-1.0, 1.0]:
		var side := "_l" if s < 0.0 else "_r"
		var sh := chest - up * 0.8 + Vector3(s * 1.9 * bulk, -0.6, 0)
		var el := sh + Vector3(s * 2.0, -0.4, 0.2)
		var hd := Vector3(s * 3.8 * bulk, GROUND + 0.6, el.z - 2.0)
		var shp := KaijuModel._pivot(n_torso, "shoulder" + side, sh, rig)
		var elp := KaijuModel._pivot(shp, "elbow" + side, el, rig)
		sh_p.append(shp)
		shoulders.append(sh)
		KaijuModel._box(shp, Vector3(2.0, 2.0, 2.2) * bulk, sh, Vector3.ZERO, pal.body)
		_blk(shp, sh, el, 1.5 * bulk, 1.6 * bulk, pal.body)
		_blk(elp, el, hd, 1.1 * bulk, 1.2 * bulk, pal.dark)
		KaijuModel._spike(elp, el, el + Vector3(s * 0.4, 0.9, 0.9), 0.25, pal.bone)
		KaijuModel._box(elp, Vector3(1.4, 0.7, 1.5), hd, Vector3.ZERO, pal.dark)
		for k in 3:
			_hook(elp, hd + Vector3((k - 1.0) * 0.5, 0.1, -0.7), Vector3(s * (k - 1.0) * 0.35, 0, -1).normalized(), 1.2, 0.2, pal.bone)

	# ---- Head: big blunt skull that is mostly mouth ----
	var head := chest + Vector3(0, 0.9, -2.4)
	var hs := Vector3(3.0, 2.0, 2.8) * rng.randf_range(0.95, 1.05)
	var n_neck := KaijuModel._pivot(n_torso, "neck", chest, rig)
	var n_head := KaijuModel._pivot(n_neck, "head", head, rig)
	var n_jaw := KaijuModel._pivot(n_head, "jaw", head + Vector3(0, -hs.y * 0.45, hs.z * 0.35), rig)
	_blk(n_neck, chest - up * 0.4, head + Vector3(0, -0.2, 0.8), 2.6, 2.4, pal.body)
	# Domed cranium: a stack of boxes narrowing upward, raised over a wide upper jaw.
	KaijuModel._box(n_head, hs, head, Vector3(deg_to_rad(-6.0), 0, 0), pal.body)
	KaijuModel._box(n_head, Vector3(hs.x * 0.8, hs.y * 0.6, hs.z * 0.8), head + Vector3(0, hs.y * 0.55, 0.2), Vector3(deg_to_rad(-10.0), 0, 0), pal.body)
	KaijuModel._box(n_head, Vector3(hs.x * 0.5, hs.y * 0.3, hs.z * 0.55), head + Vector3(0, hs.y * 0.9, 0.4), Vector3(deg_to_rad(-14.0), 0, 0), pal.dark)
	for s in [-1.0, 1.0]:
		# Sunken pale eyes high on the sides of the dome, and swept-back horn nubs behind them.
		var ep := head + Vector3(s * hs.x * 0.42, hs.y * 0.45, -hs.z * 0.3)
		KaijuModel._box(n_head, Vector3(0.7, 0.6, 0.7), ep, Vector3.ZERO, pal.dark)
		KaijuModel._box(n_head, Vector3(0.3, 0.3, 0.3), ep + Vector3(s * 0.25, 0, -0.25), Vector3.ZERO, pal.eye)
		var hb := head + Vector3(s * hs.x * 0.35, hs.y * 0.7, hs.z * 0.3)
		KaijuModel._spike(n_head, hb, hb + Vector3(s * 0.5, 1.6, 1.0), 0.4, pal.dark)
	# Mouth: dark gullet with the throat glow deep inside, ringed by a fence of fangs.
	var mz := head.z - hs.z * 0.5
	KaijuModel._box(n_head, Vector3(hs.x * 0.85, hs.y * 0.5, hs.z * 0.8), head + Vector3(0, -hs.y * 0.45, -hs.z * 0.05), Vector3.ZERO, pal.dark)
	KaijuModel._box(n_head, Vector3(hs.x * 0.6, hs.y * 0.4, 0.3), head + Vector3(0, -hs.y * 0.55, -hs.z * 0.1), Vector3.ZERO, pal.glow)
	for i in 7:
		var x := lerpf(-hs.x * 0.42, hs.x * 0.42, i / 6.0)
		var b := Vector3(x, head.y - hs.y * 0.45, mz - 0.05)
		KaijuModel._spike(n_head, b, b + Vector3(0, -0.6 - (i % 2) * 0.5, -0.1), 0.16, pal.bone)
	for s in [-1.0, 1.0]:
		for i in 3:
			var b := Vector3(head.x + s * hs.x * 0.45, head.y - hs.y * 0.45, mz + 0.5 + i * 0.6)
			KaijuModel._spike(n_head, b, b + Vector3(0, -0.6, 0), 0.14, pal.bone)
	# Lower jaw hangs open: a heavy wedge rotated down, with upturned fangs.
	var jc := head + Vector3(0, -hs.y * 0.95, -hs.z * 0.05)
	var jb := Basis(Vector3.RIGHT, deg_to_rad(40.0))
	KaijuModel._box(n_jaw, Vector3(hs.x * 0.95, hs.y * 0.45, hs.z * 0.95), jc, Vector3.ZERO, pal.dark, jb)
	for i in 7:
		var x := lerpf(-hs.x * 0.4, hs.x * 0.4, i / 6.0)
		var b := jc + jb * Vector3(x, hs.y * 0.2, -hs.z * 0.45)
		KaijuModel._spike(n_jaw, b, b + jb * Vector3(0, 0.5 + (i % 2) * 0.5, -0.1), 0.15, pal.bone)

	# ---- Tail: long and whippy, spined along the top ----
	var troot := Vector3(0, -3.0, 4.2)
	var tlen2 := 11.0
	var tsegs := _tail(tail_pivot, rig, troot, 4, tlen2, 1.6, 0.45, pal, false)
	var drop := clampf(troot.y - GROUND - 1.0, 0.5, 6.0)
	for i in 4:
		for j in 2:
			var t := (i + 0.25 + j * 0.5) / 4.0
			var p := Vector3(0, -drop * sin(t * PI * 0.5), tlen2 * t)
			var r := lerpf(1.6, 0.45, t)
			KaijuModel._spike(tsegs[i], p + Vector3(0, r * 0.4, 0), p + Vector3(0, r * 0.4 + 0.9 * (1.0 - t * 0.5), 0.5), 0.2, pal.bone)
	var tip := Vector3(0, -drop, tlen2)
	KaijuModel._spike(tsegs[3], tip, tip + Vector3(0, 0.4, 1.8), 0.3, pal.bone)

	rig["tail"] = tsegs
	body.set_meta("mouth", head + Vector3(0, -hs.y * 0.5, -hs.z * 0.55))
	body.set_meta("rig", rig)
	return [
		KaijuModel._anchor(n_head, head + Vector3(0, hs.y * 0.9, -hs.z * 0.1)),
		KaijuModel._anchor(n_torso, chest - up * 0.5 + front * 1.4),
		KaijuModel._anchor(sh_p[0], shoulders[0] + Vector3(-1.2, -0.4, 0)),
		KaijuModel._anchor(sh_p[1], shoulders[1] + Vector3(1.2, -0.4, 0)),
		KaijuModel._anchor(tsegs[0], Vector3(0, 1.4, 0.8)),
		KaijuModel._anchor(n_head, head + Vector3(0, -hs.y * 0.9, -hs.z * 0.3)),     # throat sac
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

# Crescent plate extruded from a 2D outline in its own X-Y plane: the bottom edge sags by
# `sag` at the centre and rises to `tips` at x = +-w; the concave top edge sits `depth` above
# it in the middle and meets it at the tips, so they come to points.
static func _crest(parent: Node3D, pos: Vector3, basis: Basis, w: float, tips: float, sag: float,
		depth: float, thick: float, mat: Material) -> void:
	var n := 12
	var outline := PackedVector2Array()
	for i in n + 1:
		var u := -1.0 + 2.0 * i / n
		outline.append(Vector2(w * u, tips * pow(u, 4) - sag * (1.0 - u * u)))
	for i in range(n - 1, 0, -1):
		var u := -1.0 + 2.0 * i / n
		var yb := tips * pow(u, 4) - sag * (1.0 - u * u)
		outline.append(Vector2(w * u, yb + depth * pow(1.0 - u * u, 0.7)))
	_extrude(parent, outline, thick, pos, basis, mat)

# Curved tapering blade in its own X-Y plane, starting at the local origin: follows an arc of
# radius r from angle a0 to a1 (degrees, either direction), width w0 at the base narrowing to
# w0 * tip at the end. Hoods, horns, chin blades and spurs are all this shape.
static func _sickle(parent: Node3D, pos: Vector3, basis: Basis, r: float, a0: float, a1: float,
		w0: float, tip: float, thick: float, mat: Material) -> void:
	var n := 12
	var c := -r * Vector2(cos(deg_to_rad(a0)), sin(deg_to_rad(a0)))
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in n + 1:
		var f := float(i) / n
		var a := deg_to_rad(lerpf(a0, a1, f))
		var d := Vector2(cos(a), sin(a))
		var hw := w0 * lerpf(1.0, tip, pow(f, 1.3)) * 0.5
		outer.append(c + d * (r + hw))
		inner.append(c + d * (r - hw))
	inner.reverse()
	_extrude(parent, outer + inner, thick, pos, basis, mat)

# Side-profile basis for _sickle: local X points forward (-Z), local Y up, extruded along X.
# yaw splays it outward, roll leans it sideways.
static func _profile(yaw := 0.0, roll := 0.0) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(90.0 + yaw)) * Basis(Vector3.RIGHT, deg_to_rad(roll))

static func _extrude(parent: Node3D, outline: PackedVector2Array, thick: float, pos: Vector3, basis: Basis,
		mat: Material) -> void:
	var tris := Geometry2D.triangulate_polygon(outline)
	if tris.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var hz := thick * 0.5
	for z in [-hz, hz]:
		for k in range(0, tris.size(), 3):
			var a := outline[tris[k]]
			var b := outline[tris[k + 1]]
			var c := outline[tris[k + 2]]
			_tri2(st, Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(c.x, c.y, z))
	for i in outline.size():
		var p := outline[i]
		var q := outline[(i + 1) % outline.size()]
		_tri2(st, Vector3(p.x, p.y, -hz), Vector3(q.x, q.y, -hz), Vector3(q.x, q.y, hz))
		_tri2(st, Vector3(p.x, p.y, -hz), Vector3(q.x, q.y, hz), Vector3(p.x, p.y, hz))
	st.generate_normals()
	KaijuModel._add(parent, st.commit(), mat, pos, basis)

# Both windings, so the plate renders whichever way the outline was triangulated.
static func _tri2(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	for v in [a, b, c, a, c, b]:
		st.add_vertex(v)

# Hooked claw: a short shaft along fwd that bends down into a point.
static func _hook(parent: Node3D, base: Vector3, fwd: Vector3, length: float, r: float, mat: Material) -> void:
	var mid := base + fwd * length * 0.55 + Vector3(0, length * 0.18, 0)
	KaijuModel._limb(parent, base, mid, r, mat)
	KaijuModel._spike(parent, mid, mid + fwd * length * 0.3 + Vector3(0, -length * 0.6, 0), r * 1.05, mat)

# Thin glowing crack: a few jittered segments from start along dir, wandering along side.
static func _crack(parent: Node3D, start: Vector3, dir: Vector3, side: Vector3, segs: int, seg_len: float,
		r: RandomNumberGenerator, mat: Material) -> void:
	var p := start
	for i in segs:
		var q := p + dir * seg_len + side * r.randf_range(-0.6, 0.6) * seg_len
		KaijuModel._box(parent, Vector3(0.1, (q - p).length() + 0.1, 0.1), (p + q) * 0.5, Vector3.ZERO, mat,
			KaijuModel._basis_along(q - p))
		p = q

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

# Darker, dirtier hides than the current set; each take has its own glow colour.
static func _palette(rng: RandomNumberGenerator, take: String) -> Dictionary:
	# [hue range, saturation range, glow, eye, glow energy]
	var looks := {
		"bruiser": [Vector2(0.22, 0.34), Vector2(0.16, 0.28), Color(0.25, 0.85, 1.0), Color(0.15, 0.75, 1.0), 2.4],
		"titan": [Vector2(0.02, 0.08), Vector2(0.10, 0.22), Color(1.0, 0.25, 0.06), Color(1.0, 0.18, 0.04), 2.4],
		# Wet slate grey with faint sickly-yellow cracks, like old lava under the hide.
		"reaver": [Vector2(0.52, 0.6), Vector2(0.04, 0.10), Color(0.95, 0.75, 0.3), Color(1.0, 0.6, 0.1), 0.8],
		# Blue-grey slate, faint ochre veins, pale cold eyes.
		"scythe": [Vector2(0.58, 0.64), Vector2(0.10, 0.16), Color(0.9, 0.7, 0.35), Color(0.75, 0.9, 1.0), 0.6],
		# Deep navy with cold blue bioluminescence in the throat, ribs and veins.
		"ghoul": [Vector2(0.6, 0.65), Vector2(0.3, 0.42), Color(0.3, 0.7, 1.0), Color(0.8, 0.95, 1.0), 2.2],
	}
	var lk: Array = looks.get(take, looks.titan)
	var h := rng.randf_range(lk[0].x, lk[0].y)
	var s := rng.randf_range(lk[1].x, lk[1].y)
	var v := rng.randf_range(0.13, 0.19)
	var glow_c: Color = lk[2]
	var eye_c: Color = lk[3]
	var grime := {"blotch": 0.45, "rim_strength": 0.18}
	return {
		"body": KaijuModel._mat(Color.from_hsv(h, s, v), grime),
		"belly": KaijuModel._mat(Color.from_hsv(h + 0.03, s * 0.6, v * 1.5), grime),
		"dark": KaijuModel._mat(Color.from_hsv(h, s * 1.1, v * 0.6), grime),
		"plate": KaijuModel._mat(Color.from_hsv(h + 0.05, s * 0.5, v * 1.9), grime),
		"spine": KaijuModel._mat(Color.from_hsv(h, s * 0.4, v * 1.3), grime),
		"bone": KaijuModel._mat(Color.from_hsv(0.11, 0.18, 0.55), grime),
		"glow": KaijuModel._mat(glow_c * 0.4, {"emission_color": glow_c, "emission_energy": lk[4], "rim_strength": 0.0, "blotch": 0.0}),
		"eye": KaijuModel._mat(eye_c * 0.4, {"emission_color": eye_c, "emission_energy": 3.0, "rim_strength": 0.0, "blotch": 0.0}),
	}
