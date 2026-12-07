class_name NWUi
extends RefCounted
## Shared metallic-console UI helpers (original Amiga style: gray bezels, green
## panels, yellow on black nameplates, cream message boxes).

const GRAY1 := Color(0.25, 0.28, 0.25)
const GRAY3 := Color(0.44, 0.47, 0.44)
const GRAY4 := Color(0.55, 0.58, 0.55)
const GRAY5 := Color(0.69, 0.66, 0.69)
const GRAY6 := Color(0.87, 0.87, 0.87)
const GREEN0 := Color(0.0, 0.4, 0.19)
const GREEN2 := Color(0.09, 0.8, 0.33)
const YELLOW := Color(1.0, 0.87, 0.06)
const CREAM := Color(1.0, 0.94, 0.56)
const BLACK := Color(0, 0, 0)
const SKY := Color(0.75, 0.87, 1.0)

static var _texcache := {}


static func is_mobile() -> bool:
	return OS.has_feature("mobile")


static func tex(n: String) -> Texture2D:
	if not _texcache.has(n):
		var path := "res://assets/sprites/%s.png" % n
		_texcache[n] = load(path) if ResourceLoader.exists(path) else null
	return _texcache[n]


static func style(bg: Color, border: Color, bw: int = 2) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(bw)
	st.set_content_margin_all(2)
	return st


static func panel(parent: Node, pos: Vector2, size: Vector2, bg: Color, border: Color) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	p.add_theme_stylebox_override("panel", style(bg, border))
	parent.add_child(p)
	return p


static func label(parent: Node, pos: Vector2, size: Vector2, text: String, col: Color, fs: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.text = text
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", fs)
	parent.add_child(l)
	return l


static func button(parent: Node, pos: Vector2, size: Vector2, text: String, fs: int) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = size
	b.text = text
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_stylebox_override("normal", style(GRAY3, GRAY5, 1))
	b.add_theme_stylebox_override("hover", style(GRAY4, GRAY6, 1))
	b.add_theme_stylebox_override("pressed", style(GRAY1, GRAY1, 1))
	b.add_theme_stylebox_override("disabled", style(Color(0.35, 0.37, 0.35), Color(0.45, 0.45, 0.45), 1))
	b.add_theme_color_override("font_color", Color(0.05, 0.05, 0.05))
	b.pressed.connect(func(): NWAudio.play("click"))
	parent.add_child(b)
	return b


static func portrait(parent: Node, pos: Vector2, size: Vector2, leader_id: String) -> TextureRect:
	var tr := TextureRect.new()
	tr.position = pos
	tr.size = size
	tr.texture = tex("leader_" + leader_id)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)
	if tr.texture == null:
		tr.visible = false
		var fp := panel(parent, pos, size, Color(0.56, 0.66, 0.94), GRAY5)
		fp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := label(parent, pos + Vector2(0, size.y / 2 - 8), Vector2(size.x, 16), leader_id.to_upper(), BLACK, 9)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr