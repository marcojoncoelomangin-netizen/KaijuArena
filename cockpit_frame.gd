class_name CockpitFrame
extends CanvasLayer

# Conn-pod framing drawn over the first-person view: struts, glass glints, per-pilot trims
# (left seat red, right seat blue), indicator lights, and sparks/cracks when the head is hit.
# Lives outside the HUD so it stays up while the deploy intro hides the HUD.

const LEFT_COL := Color(1.0, 0.55, 0.5)
const RIGHT_COL := Color(0.55, 0.82, 1.0)
const METAL := Color(0.045, 0.05, 0.06)
const METAL_EDGE := Color(0.16, 0.17, 0.19)
const SPARK_GRAVITY := 420.0
const MAX_SPARKS := 160

var power := 1.0                  # 0-1: trims and lights come online with the drift
var head := 1.0                   # head condition 0-1, from the HUD
var seat_dark := [0.0, 0.0]       # 0-1 per side, dims that side's trims when a seat empties
var canvas: Control
var sparks: Array = []            # {p, v, life, max}
var cracks: Array = []            # PackedVector2Array polylines in 0-1 screen space
var t := 0.0

func _ready() -> void:
	layer = 0                     # above the 3D view, under the HUD text and the PSX pass
	add_to_group("cockpit_frame")
	canvas = Control.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.draw.connect(_draw_frame)

func _process(delta: float) -> void:
	t += delta
	var i := sparks.size() - 1
	while i >= 0:
		var s: Dictionary = sparks[i]
		s.life -= delta
		if s.life <= 0.0:
			sparks.remove_at(i)
		else:
			s.v.y += SPARK_GRAVITY * delta
			s.p += s.v * delta
		i -= 1
	# A badly damaged head keeps spitting the odd spark
	if head < 0.35 and randf() < delta * lerpf(0.6, 2.5, 1.0 - head / 0.35):
		burst(randi_range(4, 9))
	canvas.queue_redraw()

## Spray of sparks from a conduit near the top of the pod. strength ~ number of sparks.
func burst(count: int, origin := Vector2(-1, -1)) -> void:
	if canvas == null:
		return
	var sz := canvas.size
	if origin.x < 0.0:
		var left := randf() < 0.5
		var k := randf()
		# Somewhere along the inner edge of a top strut
		var a := Vector2(sz.x * 0.20, 0.0) if left else Vector2(sz.x * 0.80, 0.0)
		var b := Vector2(sz.x * 0.055, sz.y * 0.20) if left else Vector2(sz.x * 0.945, sz.y * 0.20)
		origin = a.lerp(b, k)
	for n in count:
		if sparks.size() >= MAX_SPARKS:
			break
		var ang := randf_range(-PI * 0.15, PI * 1.15)          # mostly outward and down
		var speed := randf_range(120.0, 340.0)
		var life := randf_range(0.35, 0.9)
		sparks.append({"p": origin, "v": Vector2(cos(ang), sin(ang)) * speed, "life": life, "max": life})

## The canopy cracks once the head crosses into the critical band.
func crack(count := 2) -> void:
	for n in count:
		var corner := [Vector2(0.08, 0.1), Vector2(0.92, 0.1), Vector2(0.12, 0.85), Vector2(0.88, 0.85)].pick_random() as Vector2
		var line := PackedVector2Array([corner])
		var p := corner
		var dir := (Vector2(0.5, 0.45) - corner).normalized().rotated(randf_range(-0.6, 0.6))
		for seg in randi_range(4, 7):
			p += dir * randf_range(0.025, 0.06)
			dir = dir.rotated(randf_range(-0.7, 0.7))
			line.append(p)
		cracks.append(line)

func _side_col(right: bool) -> Color:
	var c := RIGHT_COL if right else LEFT_COL
	c.a = power * (1.0 - float(seat_dark[1 if right else 0]))
	return c

func _draw_frame() -> void:
	var w := canvas.size.x
	var h := canvas.size.y
	var c := canvas

	# Struts and dash lip
	var tl := PackedVector2Array([Vector2(0, 0), Vector2(w * 0.20, 0), Vector2(w * 0.055, h * 0.20), Vector2(0, h * 0.27)])
	var tr := PackedVector2Array([Vector2(w, 0), Vector2(w * 0.80, 0), Vector2(w * 0.945, h * 0.20), Vector2(w, h * 0.27)])
	var pl := PackedVector2Array([Vector2(0, h * 0.27), Vector2(w * 0.018, h * 0.36), Vector2(w * 0.018, h * 0.80), Vector2(0, h * 0.88)])
	var pr := PackedVector2Array([Vector2(w, h * 0.27), Vector2(w * 0.982, h * 0.36), Vector2(w * 0.982, h * 0.80), Vector2(w, h * 0.88)])
	var dash := PackedVector2Array([Vector2(0, h), Vector2(0, h * 0.955), Vector2(w * 0.12, h * 0.935),
		Vector2(w * 0.88, h * 0.935), Vector2(w, h * 0.955), Vector2(w, h)])
	for poly in [tl, tr, pl, pr, dash]:
		c.draw_colored_polygon(poly, METAL)
	c.draw_polyline(PackedVector2Array([Vector2(w * 0.20, 0), Vector2(w * 0.055, h * 0.20), Vector2(0, h * 0.27)]), METAL_EDGE, 1.0)
	c.draw_polyline(PackedVector2Array([Vector2(w * 0.80, 0), Vector2(w * 0.945, h * 0.20), Vector2(w, h * 0.27)]), METAL_EDGE, 1.0)

	# Per-seat trims just inside the strut edges
	var lc := _side_col(false)
	var rc := _side_col(true)
	c.draw_polyline(PackedVector2Array([Vector2(w * 0.205, 2), Vector2(w * 0.062, h * 0.205), Vector2(w * 0.022, h * 0.36), Vector2(w * 0.022, h * 0.80)]), lc * Color(1, 1, 1, 0.55), 1.0)
	c.draw_polyline(PackedVector2Array([Vector2(w * 0.795, 2), Vector2(w * 0.938, h * 0.205), Vector2(w * 0.978, h * 0.36), Vector2(w * 0.978, h * 0.80)]), rc * Color(1, 1, 1, 0.55), 1.0)
	c.draw_line(Vector2(w * 0.12, h * 0.935), Vector2(w * 0.5, h * 0.935), lc * Color(1, 1, 1, 0.45), 1.0)
	c.draw_line(Vector2(w * 0.5, h * 0.935), Vector2(w * 0.88, h * 0.935), rc * Color(1, 1, 1, 0.45), 1.0)

	# Indicator lights on the top struts, coming on one by one with power
	for side in 2:
		var right := side == 1
		var col := rc if right else lc
		for k in 4:
			var u := 0.18 + k * 0.17
			var x := lerpf(w * 0.20, w * 0.055, u) if not right else lerpf(w * 0.80, w * 0.945, u)
			var y := lerpf(0.0, h * 0.20, u) - 7.0
			var lit := power * 4.0 > float(k) + 0.5
			var blink := 0.55 + 0.45 * sin(t * (2.0 + k * 0.7) + k + side * 1.3)
			var lamp := col * Color(1, 1, 1, blink) if lit else Color(0.12, 0.12, 0.14)
			c.draw_rect(Rect2(x + (-10.0 if not right else 4.0), y, 5, 3), lamp)

	# Glass glints
	var glint := Color(1, 1, 1, 0.045)
	c.draw_line(Vector2(w * 0.30, 0), Vector2(w * 0.37, h * 0.09), glint, 2.0)
	c.draw_line(Vector2(w * 0.33, 0), Vector2(w * 0.385, h * 0.07), glint, 1.0)
	c.draw_line(Vector2(w * 0.66, h * 0.92), Vector2(w * 0.70, h * 0.86), glint, 1.0)

	# Faint hex lattice along the edges of the glass
	var hc := Color(lc.r, lc.g, lc.b, 0.07 * lc.a)
	var hcr := Color(rc.r, rc.g, rc.b, 0.07 * rc.a)
	var r := 9.0
	for row in int(h / (r * 1.5)) + 1:
		for col_i in 3:
			var cx := r * 1.732 * (col_i + (0.5 if row % 2 == 1 else 0.0)) + w * 0.03
			var cy := row * r * 1.5 + h * 0.28
			if cy > h * 0.86:
				continue
			_hex(Vector2(cx, cy), r, hc)
			_hex(Vector2(w - cx, cy), r, hcr)

	# Targeting brackets around the centre, one colour per seat
	var cx2 := w * 0.5
	var cy2 := h * 0.5
	var bx := 46.0
	var by := 30.0
	var bl := 9.0
	var lb := lc * Color(1, 1, 1, 0.5)
	var rb := rc * Color(1, 1, 1, 0.5)
	c.draw_polyline(PackedVector2Array([Vector2(cx2 - bx, cy2 - by + bl), Vector2(cx2 - bx, cy2 - by), Vector2(cx2 - bx + bl, cy2 - by)]), lb, 1.0)
	c.draw_polyline(PackedVector2Array([Vector2(cx2 - bx, cy2 + by - bl), Vector2(cx2 - bx, cy2 + by), Vector2(cx2 - bx + bl, cy2 + by)]), lb, 1.0)
	c.draw_polyline(PackedVector2Array([Vector2(cx2 + bx, cy2 - by + bl), Vector2(cx2 + bx, cy2 - by), Vector2(cx2 + bx - bl, cy2 - by)]), rb, 1.0)
	c.draw_polyline(PackedVector2Array([Vector2(cx2 + bx, cy2 + by - bl), Vector2(cx2 + bx, cy2 + by), Vector2(cx2 + bx - bl, cy2 + by)]), rb, 1.0)

	# Canopy cracks
	for line in cracks:
		var px := PackedVector2Array()
		for q in line:
			px.append(Vector2(q.x * w, q.y * h))
		c.draw_polyline(px, Color(0, 0, 0, 0.55), 3.0)
		c.draw_polyline(px, Color(0.9, 0.95, 1.0, 0.7), 1.0)

	# Sparks: hot streaks cooling from white to red, with a glowing head
	for s in sparks:
		var f: float = s.life / s.max
		var col2 := Color(1.0, 0.45, 0.1).lerp(Color(1.0, 0.95, 0.7), f)
		col2.a = clampf(f * 1.8, 0.0, 1.0)
		c.draw_line(s.p, s.p - s.v * 0.06, col2, 2.0)
		c.draw_rect(Rect2(s.p - Vector2(1.5, 1.5), Vector2(3, 3)), Color(1.0, 1.0, 0.85, col2.a))

func _hex(center: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 7:
		var a := PI / 6.0 + TAU * i / 6.0
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	canvas.draw_polyline(pts, col, 1.0)
