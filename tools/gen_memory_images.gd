extends SceneTree

# Draws placeholder memory images into res://memories/. They are blocky silhouettes meant to
# be replaced with real art; the flash shader tints everything drift blue, so greyscale is fine.
# Run: godot --headless --path . --script res://tools/gen_memory_images.gd

const W := 320
const H := 180
const OUT := "res://memories/"

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_save(_kaiju_city(), "kaiju_attack_city.png")
	_save(_home_family(), "family_home.png")
	_save(_academy(), "academy_simulator.png")
	_save(_rescue_boat(), "rescue_boat_breach.png")
	quit()

func _save(img: Image, file: String) -> void:
	img.save_png(OUT + file)
	print("wrote ", OUT + file)

func _sky(img: Image, top: Color, bottom: Color) -> void:
	for y in H:
		img.fill_rect(Rect2i(0, y, W, 1), top.lerp(bottom, float(y) / H))

func _circle(img: Image, c: Vector2, r: float, col: Color) -> void:
	for y in range(int(c.y - r), int(c.y + r) + 1):
		for x in range(int(c.x - r), int(c.x + r) + 1):
			if x >= 0 and y >= 0 and x < W and y < H and Vector2(x, y).distance_to(c) <= r:
				img.set_pixel(x, y, col)

func _tri(img: Image, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	var lo := Vector2(minf(a.x, minf(b.x, c.x)), minf(a.y, minf(b.y, c.y)))
	var hi := Vector2(maxf(a.x, maxf(b.x, c.x)), maxf(a.y, maxf(b.y, c.y)))
	for y in range(int(lo.y), int(hi.y) + 1):
		for x in range(int(lo.x), int(hi.x) + 1):
			if x < 0 or y < 0 or x >= W or y >= H:
				continue
			var p := Vector2(x, y)
			var d1 := (p - b).cross(a - b)
			var d2 := (p - c).cross(b - c)
			var d3 := (p - a).cross(c - a)
			if not ((d1 < 0 or d2 < 0 or d3 < 0) and (d1 > 0 or d2 > 0 or d3 > 0)):
				img.set_pixel(x, y, col)

func _rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h).intersection(Rect2i(0, 0, W, H)), col)

func _person(img: Image, x: int, ground: int, h: int, col: Color) -> void:
	_circle(img, Vector2(x, ground - h + h * 0.12), h * 0.12, col)
	_rect(img, x - int(h * 0.12), ground - h + int(h * 0.24), int(h * 0.24), int(h * 0.45), col)
	_rect(img, x - int(h * 0.1), ground - int(h * 0.32), int(h * 0.08), int(h * 0.32), col)
	_rect(img, x + int(h * 0.02), ground - int(h * 0.32), int(h * 0.08), int(h * 0.32), col)

func _kaiju_city() -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	_sky(img, Color(0.08, 0.08, 0.1), Color(0.55, 0.45, 0.4))
	var dark := Color(0.04, 0.04, 0.05)
	# Kaiju behind the skyline
	_circle(img, Vector2(205, 95), 42, Color(0.12, 0.12, 0.13))
	_circle(img, Vector2(240, 52), 20, Color(0.12, 0.12, 0.13))
	for k in 6:
		_tri(img, Vector2(178 + k * 11, 62 - k * 3), Vector2(186 + k * 11, 40 - k * 4), Vector2(192 + k * 11, 64 - k * 3), Color(0.12, 0.12, 0.13))
	_circle(img, Vector2(247, 49), 3, Color(1, 1, 1))
	# Skyline
	var x := 0
	var seed := 7
	while x < W:
		seed = (seed * 1103515245 + 12345) % 2147483648
		var bw := 14 + seed % 22
		var bh := 30 + (seed / 7) % 60
		_rect(img, x, H - bh, bw, bh, dark)
		for wy in range(H - bh + 6, H - 6, 9):
			for wx in range(x + 3, x + bw - 3, 6):
				if (wx + wy + seed) % 5 == 0:
					_rect(img, wx, wy, 2, 3, Color(0.85, 0.8, 0.6))
		x += bw + 2
	# Fire glow along the street
	for y in range(H - 20, H):
		var a := float(y - (H - 20)) / 20.0
		for xx in W:
			img.set_pixel(xx, y, img.get_pixel(xx, y).lerp(Color(1, 0.85, 0.6), a * 0.45))
	return img

func _home_family() -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	_sky(img, Color(0.7, 0.72, 0.75), Color(0.95, 0.9, 0.8))
	_circle(img, Vector2(250, 40), 18, Color(1, 1, 0.95))
	_rect(img, 0, 140, W, 40, Color(0.35, 0.38, 0.32))
	# House
	_rect(img, 60, 90, 90, 50, Color(0.2, 0.2, 0.22))
	_tri(img, Vector2(52, 92), Vector2(105, 55), Vector2(158, 92), Color(0.12, 0.12, 0.13))
	_rect(img, 75, 102, 18, 16, Color(0.95, 0.9, 0.7))
	_rect(img, 118, 110, 16, 30, Color(0.1, 0.1, 0.1))
	# Family holding hands
	var fig := Color(0.08, 0.08, 0.09)
	_person(img, 190, 150, 44, fig)
	_person(img, 212, 150, 26, fig)
	_person(img, 234, 150, 40, fig)
	_rect(img, 196, 125, 34, 3, fig)
	return img

func _academy() -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	_sky(img, Color(0.05, 0.05, 0.06), Color(0.2, 0.2, 0.22))
	# Floor grid in perspective
	for k in 12:
		var y := 120 + k * k / 2
		_rect(img, 0, y, W, 1, Color(0.4, 0.4, 0.45))
	for k in range(-8, 9):
		for y in range(120, H):
			var xx := 160 + int(k * 6 * (1.0 + (y - 120) / 12.0))
			if xx >= 0 and xx < W:
				img.set_pixel(xx, y, Color(0.4, 0.4, 0.45))
	# Spotlight cones
	_tri(img, Vector2(100, 0), Vector2(60, 140), Vector2(140, 140), Color(0.35, 0.35, 0.38))
	_tri(img, Vector2(220, 0), Vector2(180, 140), Vector2(260, 140), Color(0.35, 0.35, 0.38))
	# Jaeger on the gantry
	var j := Color(0.07, 0.07, 0.08)
	_rect(img, 140, 40, 40, 50, j)
	_rect(img, 150, 24, 20, 16, j)
	_rect(img, 153, 30, 14, 3, Color(1, 1, 1))
	_rect(img, 122, 44, 16, 46, j)
	_rect(img, 182, 44, 16, 46, j)
	_rect(img, 144, 90, 13, 40, j)
	_rect(img, 163, 90, 13, 40, j)
	# Two cadets watching
	_person(img, 70, 170, 34, Color(0.02, 0.02, 0.02))
	_person(img, 88, 170, 30, Color(0.02, 0.02, 0.02))
	return img

func _rescue_boat() -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	_sky(img, Color(0.25, 0.27, 0.3), Color(0.55, 0.58, 0.6))
	# Sea with chop
	for y in range(110, H):
		for x in W:
			var v := 0.18 + 0.06 * sin(x * 0.15 + y * 0.9) + 0.03 * sin(x * 0.05 - y * 0.3)
			img.set_pixel(x, y, Color(v, v + 0.02, v + 0.04))
	# Breach glow on the horizon
	_circle(img, Vector2(250, 112), 26, Color(0.85, 0.9, 1.0))
	_rect(img, 200, 112, 110, 3, Color(1, 1, 1))
	# Boat
	var b := Color(0.06, 0.06, 0.07)
	_tri(img, Vector2(40, 132), Vector2(150, 132), Vector2(132, 148), b)
	_rect(img, 40, 132, 92, 16, b)
	_rect(img, 80, 112, 30, 20, b)
	_rect(img, 95, 96, 3, 16, b)
	# People hauling survivors aboard
	_person(img, 60, 132, 20, b)
	_person(img, 125, 132, 18, b)
	_circle(img, Vector2(160, 140), 5, b)
	return img
