extends Control
## Console bezel: fills whatever margin an odd aspect ratio leaves around the
## centered 640x400 game screen (mobile "expand" stretch). Procedural console
## furniture over a tiled gunmetal plate: embossed + hazard-trimmed screen
## opening, vent grilles, screws, data plates, trefoil/barcode plates and a
## blinking status LED. Decorations appear only when the margin is big enough;
## zero margins (desktop integer scaling) draw nothing at all.

const GAME := Vector2(640, 400)
const METAL := preload("res://assets/sprites/bezel_metal.png")
const SLOT := Color(0.13, 0.15, 0.13)

var game_rect := Rect2(Vector2.ZERO, GAME)
var _stripe: ImageTexture
var _blink := false
var _acc := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		for x in 8:
			img.set_pixel(x, y, NWUi.YELLOW if (x + y) % 8 < 4 else NWUi.BLACK)
	_stripe = ImageTexture.create_from_image(img)
	resized.connect(queue_redraw)


func _process(dt: float) -> void:
	if game_rect.position == Vector2.ZERO and game_rect.size == size:
		return  # no margins: nothing to animate
	_acc += dt
	if _acc >= 0.6:
		_acc = 0.0
		_blink = not _blink
		queue_redraw()


func _draw() -> void:
	var g := game_rect
	var l := g.position.x
	var t := g.position.y
	var r := size.x - g.end.x
	var b := size.y - g.end.y
	if l < 1 and t < 1 and r < 1 and b < 1:
		return
	# --- gunmetal base, tiled ---
	var y := 0.0
	while y < size.y:
		var x := 0.0
		while x < size.x:
			draw_texture_rect_region(METAL, Rect2(x, y, 128, 128), Rect2(0, 0, 256, 256))
			x += 128
		y += 128
	# --- hazard trim ring around the opening ---
	_stripe_band(Rect2(g.position.x - 10, g.position.y - 10, g.size.x + 20, 4))
	_stripe_band(Rect2(g.position.x - 10, g.end.y + 6, g.size.x + 20, 4))
	_stripe_band(Rect2(g.position.x - 10, g.position.y - 10, 4, g.size.y + 20))
	_stripe_band(Rect2(g.end.x + 6, g.position.y - 10, 4, g.size.y + 20))
	# --- embossed frame + recessed black seam ---
	draw_rect(g.grow(6), NWUi.GRAY4)
	draw_rect(Rect2(g.position.x - 6, g.position.y - 6, g.size.x + 12, 2), NWUi.GRAY6)
	draw_rect(Rect2(g.position.x - 6, g.position.y - 6, 2, g.size.y + 12), NWUi.GRAY6)
	draw_rect(Rect2(g.position.x - 6, g.end.y + 4, g.size.x + 12, 2), NWUi.GRAY1)
	draw_rect(Rect2(g.end.x + 4, g.position.y - 6, 2, g.size.y + 12), NWUi.GRAY1)
	draw_rect(g.grow(2), NWUi.BLACK)
	# --- margin furniture ---
	if l >= 14:
		_side(l, g, true)
	if r >= 14:
		_side(r, g, false)
	if t >= 10:
		_cap(t, g, true)
	if b >= 10:
		_cap(b, g, false)
	# --- screws at the frame corners ---
	for p in [Vector2(g.position.x - 16, g.position.y - 16), Vector2(g.end.x + 16, g.position.y - 16),
			Vector2(g.position.x - 16, g.end.y + 16), Vector2(g.end.x + 16, g.end.y + 16)]:
		if p.x >= 4 and p.y >= 4 and p.x <= size.x - 4 and p.y <= size.y - 4:
			_screw(p)


func _stripe_band(rect: Rect2) -> void:
	if rect.size.x <= 0 or rect.size.y <= 0:
		return
	var horiz := rect.size.x >= rect.size.y
	var n := int(ceil((rect.size.x if horiz else rect.size.y) / 8.0))
	for i in n:
		var dst := Rect2(rect.position.x + (i * 8 if horiz else 0), rect.position.y + (0 if horiz else i * 8),
			minf(8, rect.size.x - i * 8) if horiz else rect.size.x,
			rect.size.y if horiz else minf(8, rect.size.y - i * 8))
		draw_texture_rect_region(_stripe, dst, Rect2(0, 0, dst.size.x, dst.size.y))


func _side(w: float, g: Rect2, left: bool) -> void:
	var cx := (w / 2.0) if left else (size.x - w / 2.0)
	# vent grille column
	var vw := clampf(w - 24, 10, 36)
	var yy := g.position.y + 16
	while yy < g.end.y - 16:
		draw_rect(Rect2(cx - vw / 2, yy, vw, 3), SLOT)
		draw_rect(Rect2(cx - vw / 2, yy + 3, vw, 1), NWUi.GRAY1)
		yy += 7
	if w >= 64:
		var pw := w - 24
		var plates := ["NW-640", "GLOBAL", "COMMAND"] if left else ["SN 42-0815", "MK II", "EST 1990"]
		var py := g.position.y + 24
		for s in plates:
			_plate(Rect2(cx - pw / 2, py, pw, 14), s, 8)
			py += 18
		if left:
			_trefoil(Rect2(cx - 20, py + 4, 40, 40))
		else:
			_barcode(Rect2(cx - pw / 2, py + 4, pw, 24))
		# status LED column near the bottom
		var ly := g.end.y - 46
		for i in 3:
			var col := NWUi.GREEN2 if i < 2 else (Color(0.9, 0.2, 0.15) if _blink else Color(0.4, 0.1, 0.08))
			draw_rect(Rect2(cx - 2, ly, 4, 4), col)
			draw_rect(Rect2(cx - 2, ly, 1, 1), NWUi.GRAY6)
			ly += 10


func _cap(h: float, g: Rect2, top: bool) -> void:
	var cy := (h / 2.0) if top else (size.y - h / 2.0)
	# rib row
	var xx := g.position.x + 16
	var vh := clampf(h - 12, 3, 10)
	while xx < g.end.x - 16:
		draw_rect(Rect2(xx, cy - vh / 2, 3, vh), SLOT)
		draw_rect(Rect2(xx + 3, cy - vh / 2, 1, vh), NWUi.GRAY1)
		xx += 7
	if h >= 26:
		var pw := minf(g.size.x, size.x - 48)
		var text := "NUCLEAR WAR - GLOBAL COMMAND CONSOLE" if top else "SATIRICAL STRATEGIC COMMAND - HANDLE WITH CARE"
		_plate(Rect2(size.x / 2 - pw / 2, cy - 8, pw, 16), text, 9)


func _plate(rect: Rect2, text: String, fs: int) -> void:
	draw_rect(rect, NWUi.BLACK)
	draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 1), NWUi.GRAY1)
	var font := get_theme_default_font()
	draw_string(font, Vector2(rect.position.x, rect.position.y + rect.size.y / 2 + fs / 2 - 1),
		text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fs, NWUi.YELLOW)


func _screw(p: Vector2) -> void:
	draw_circle(p, 3, NWUi.GRAY5)
	draw_circle(p + Vector2(-1, -1), 1, NWUi.GRAY6)
	draw_line(p + Vector2(-2, 0), p + Vector2(2, 0), NWUi.GRAY1, 1)
	draw_line(p + Vector2(0, -2), p + Vector2(0, 2), NWUi.GRAY1, 1)


func _trefoil(rect: Rect2) -> void:
	draw_rect(rect, NWUi.BLACK)
	var c := rect.position + rect.size / 2
	for k in 3:
		var a0 := deg_to_rad(-90 + k * 120 - 30)
		var pts := PackedVector2Array()
		for i in 5:
			var a := a0 + deg_to_rad(60.0 * i / 4.0)
			pts.append(c + Vector2(cos(a), sin(a)) * 15)
		for i in 5:
			var a := a0 + deg_to_rad(60.0 * (4 - i) / 4.0)
			pts.append(c + Vector2(cos(a), sin(a)) * 6)
		draw_colored_polygon(pts, NWUi.YELLOW)
	draw_circle(c, 3, NWUi.YELLOW)


func _barcode(rect: Rect2) -> void:
	draw_rect(rect, NWUi.GRAY6)
	var x := rect.position.x + 3
	var i := 0
	while x < rect.end.x - 3:
		var bw := 1 + (i * 7) % 3
		if i % 2 == 0:
			draw_rect(Rect2(x, rect.position.y + 3, bw, rect.size.y - 6), NWUi.BLACK)
		x += bw + 1
		i += 1