extends Control
## Diplomacy Terminal in the original Amiga console style: metallic bezels, four
## corner leader monitors (caricature + happy face + affinity), green weapon panels
## with stock rows, central desert viewer with city sprites, cream message box,
## embossed NUCLEAR WAR logo = commit button. Planning logic unchanged from grey-box.
signal committed(action: Dictionary)

const FACE_NAMES := ["HOSTILE", "UNFRIENDLY", "NEUTRAL", "FRIENDLY", "BENEVOLENT"]
const MON_POS := [Vector2(6, 6), Vector2(508, 6), Vector2(6, 308), Vector2(508, 308)]

var flow: NWFlow
var me: int = -1
var viewing: int = -1
var planned: Dictionary = {}
var mode: String = "idle"            ## idle | pick_target
var target_purpose: String = ""      ## propaganda | load
var pending_warhead: String = ""

var turn_label: Label
var you_label: Label
var planned_label: Label
var viewer_title: Label
var city_btns: Array = []
var city_pops: Array = []
var own_btn: Button
var monitors: Dictionary = {}
var stock_rows: Dictionary = {}
var readied_label: Label
var status_label: Label
var quotes_cache: Dictionary = {}
var commit_btn: Button
var picker_panel: PanelContainer
var picker_hint: Label
var picker_scroll: ScrollContainer
var picker_box: VBoxContainer
var _picker_ids: Array = []
var _picker_kind: String = ""
var _tex := {}


func setup(p_flow: NWFlow, nation_idx: int) -> void:
	flow = p_flow
	me = nation_idx
	viewing = nation_idx
	_build()
	refresh()


func _s() -> NWState:
	return flow.state


func _name(i: int) -> String:
	return _s().defs.leader(_s().nations[i]["leader_id"])["screen_name"]


func _tex_of(n: String) -> Texture2D:
	if not _tex.has(n):
		var path := "res://assets/sprites/%s.png" % n
		_tex[n] = load(path) if ResourceLoader.exists(path) else null
	return _tex[n]


# --- style helpers --------------------------------------------------------

func _style(bg: Color, border: Color, bw: int = 2) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(bw)
	st.set_content_margin_all(2)
	return st


func _panel(pos: Vector2, size: Vector2, bg: Color, border: Color) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	p.add_theme_stylebox_override("panel", _style(bg, border))
	add_child(p)
	return p


func _label(parent: Node, pos: Vector2, size: Vector2, text: String, col: Color, fs: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.text = text
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", fs)
	parent.add_child(l)
	return l


func _button(parent: Node, pos: Vector2, size: Vector2, text: String, fs: int) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = size
	b.text = text
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_stylebox_override("normal", _style(Color(0.44, 0.47, 0.44), Color(0.75, 0.72, 0.75), 1))
	b.add_theme_stylebox_override("hover", _style(Color(0.55, 0.58, 0.55), Color(0.87, 0.87, 0.87), 1))
	b.add_theme_stylebox_override("pressed", _style(Color(0.3, 0.33, 0.3), Color(0.2, 0.2, 0.2), 1))
	b.add_theme_stylebox_override("disabled", _style(Color(0.35, 0.37, 0.35), Color(0.45, 0.45, 0.45), 1))
	b.add_theme_color_override("font_color", Color(0.05, 0.05, 0.05))
	b.pressed.connect(func(): NWAudio.play("click"))
	parent.add_child(b)
	return b


const GRAY3 := Color(0.44, 0.47, 0.44)
const GRAY5 := Color(0.69, 0.66, 0.69)
const GRAY6 := Color(0.87, 0.87, 0.87)
const GREEN0 := Color(0.0, 0.4, 0.19)
const GREEN2 := Color(0.09, 0.8, 0.33)
const YELLOW := Color(1.0, 0.87, 0.06)
const CREAM := Color(1.0, 0.94, 0.56)
const BLACK := Color(0, 0, 0)


func _build() -> void:
	# console background
	_panel(Vector2.ZERO, Vector2(640, 400), GRAY3, GRAY5)

	# --- embossed logo = commit (original: click the logo to end your turn) ---
	commit_btn = _button(self, Vector2(188, 6), Vector2(264, 44), "", 15)
	commit_btn.add_theme_stylebox_override("normal", _style(Color(0.55, 0.58, 0.55), GRAY6, 3))
	var logo := TextureRect.new()
	logo.position = Vector2(0, 6)
	logo.size = Vector2(264, 32)
	logo.texture = _tex_of("logo")
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	commit_btn.add_child(logo)
	commit_btn.tooltip_text = "End your turn and resolve (click the logo, like the original)"
	commit_btn.pressed.connect(_on_commit)

	# --- four corner monitors: tap anywhere to view that country; the face
	# button cycles your displayed attitude (name shown on the bottom strip) ---
	var slot := 0
	for j in _s().nations.size():
		if j == me:
			continue
		var pos: Vector2 = MON_POS[slot]
		slot += 1
		var mb := Button.new()
		mb.position = pos
		mb.size = Vector2(126, 86)
		mb.tooltip_text = "View this leader's country"
		mb.add_theme_stylebox_override("normal", _style(Color(0.35, 0.38, 0.35), GRAY5, 2))
		mb.add_theme_stylebox_override("hover", _style(Color(0.42, 0.45, 0.42), GRAY6, 2))
		mb.add_theme_stylebox_override("pressed", _style(Color(0.3, 0.33, 0.3), GRAY5, 2))
		mb.add_theme_stylebox_override("disabled", _style(Color(0.3, 0.32, 0.3), Color(0.45, 0.45, 0.45), 2))
		mb.pressed.connect(_on_view.bind(j))
		mb.pressed.connect(func(): NWAudio.play("click"))
		add_child(mb)
		var lid: String = _s().nations[j]["leader_id"]
		var port := TextureRect.new()
		port.position = Vector2(4, 4)
		port.size = Vector2(80, 64)
		port.texture = _tex_of("leader_" + lid)
		port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		port.stretch_mode = TextureRect.STRETCH_SCALE
		port.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mb.add_child(port)
		if port.texture == null:
			port.visible = false
			var fp := Panel.new()
			fp.position = Vector2(4, 4)
			fp.size = Vector2(80, 64)
			fp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fp.add_theme_stylebox_override("panel", _style(Color(0.56, 0.66, 0.94), GRAY5, 2))
			mb.add_child(fp)
			var fl := _label(mb, Vector2(4, 26), Vector2(80, 20), lid.to_upper(), BLACK, 9)
			fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fb := TextureButton.new()
		fb.position = Vector2(86, 2)
		fb.size = Vector2(38, 38)
		fb.texture_normal = _tex_of("face_2")
		fb.ignore_texture_size = true
		fb.stretch_mode = TextureButton.STRETCH_SCALE
		fb.tooltip_text = "Your displayed attitude (tap to cycle)"
		fb.pressed.connect(_on_face.bind(j))
		mb.add_child(fb)
		var al := _label(mb, Vector2(86, 42), Vector2(38, 18), "50", YELLOW, 12)
		al.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		al.mouse_filter = Control.MOUSE_FILTER_IGNORE
		al.tooltip_text = "Their true feeling toward you (0-99)"
		var att := _label(mb, Vector2(2, 70), Vector2(122, 14), "", YELLOW, 8)
		att.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		att.mouse_filter = Control.MOUSE_FILTER_IGNORE
		att.add_theme_stylebox_override("normal", _style(BLACK, BLACK, 0))
		monitors[j] = {"panel": mb, "face": fb, "aff": al, "port": port, "att": att}

	# --- left column: missiles + warheads ---
	_weapon_panel(Vector2(6, 100), Vector2(126, 40), "MISSILE",
		[_tex_of("missile_carnage"), _tex_of("missile_gravedigger"), _tex_of("missile_deathbringer"), _tex_of("missile_pacifier")])
	var y := 142
	for it in _s().defs.missiles:
		_stock_row(Vector2(6, y), it)
		y += 14
	_weapon_panel(Vector2(6, 200), Vector2(126, 40), "WARHEAD",
		[_tex_of("warhead_w10"), _tex_of("warhead_w20"), _tex_of("warhead_w50"), _tex_of("warhead_w100")])
	y = 242
	for it in _s().defs.warheads:
		_stock_row(Vector2(6, y), it)
		y += 14

	# --- right column: bombers + defenses + pad ---
	_weapon_panel(Vector2(508, 100), Vector2(126, 40), "BOMBERS",
		[_tex_of("bomber_np1"), _tex_of("bomber_gr2")])
	_stock_row(Vector2(508, 142), _s().defs.item("np1"))
	_stock_row(Vector2(508, 156), _s().defs.item("gr2"))
	_weapon_panel(Vector2(508, 172), Vector2(126, 44), "DEFENSE",
		[_tex_of("defense_laser"), _tex_of("defense_peacekeeper")])
	_stock_row(Vector2(508, 218), _s().defs.item("laser_net"))
	_stock_row(Vector2(508, 232), _s().defs.item("peacekeeper"))
	_panel(Vector2(508, 250), Vector2(126, 48), Color(0.2, 0.2, 0.2), GRAY5)
	readied_label = _label(self, Vector2(512, 254), Vector2(118, 40), "PAD: empty", CREAM, 9)
	readied_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# --- central viewer: sky, desert, cities ---
	_panel(Vector2(140, 64), Vector2(360, 188), Color(0.2, 0.2, 0.2), GRAY5)
	var sky := ColorRect.new()
	sky.position = Vector2(142, 80)
	sky.size = Vector2(356, 132)
	sky.color = Color(0.75, 0.87, 1.0)
	add_child(sky)
	var sun := TextureRect.new()
	sun.position = Vector2(452, 86)
	sun.size = Vector2(32, 32)
	sun.texture = _tex_of("sun")
	add_child(sun)
	var dunes := TextureRect.new()
	dunes.position = Vector2(142, 200)
	dunes.size = Vector2(356, 12)
	dunes.texture = _tex_of("dunes")
	dunes.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	dunes.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dunes.stretch_mode = TextureRect.STRETCH_TILE
	add_child(dunes)
	var ground := TextureRect.new()
	ground.position = Vector2(142, 212)
	ground.size = Vector2(356, 38)
	ground.texture = _tex_of("desert")
	ground.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	ground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ground.stretch_mode = TextureRect.STRETCH_TILE
	add_child(ground)
	viewer_title = _label(self, Vector2(144, 66), Vector2(250, 12), "", YELLOW, 9)
	own_btn = _button(self, Vector2(400, 64), Vector2(96, 16), "MY COUNTRY", 8)
	own_btn.pressed.connect(_on_view.bind(-1))
	for c in 5:
		var cb := TextureButton.new()
		cb.position = Vector2(146 + c * 70, 186)
		cb.size = Vector2(64, 48)
		cb.ignore_texture_size = true
		cb.stretch_mode = TextureButton.STRETCH_SCALE
		cb.pressed.connect(_on_city.bind(c))
		add_child(cb)
		city_btns.append(cb)
		var pl := _label(self, Vector2(146 + c * 70, 236), Vector2(64, 12), "", BLACK, 9)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		city_pops.append(pl)

	# --- cream message box ---
	var cream := Panel.new()
	cream.position = Vector2(140, 256)
	cream.size = Vector2(360, 44)
	cream.add_theme_stylebox_override("panel", _style(CREAM, Color(0.5, 0.45, 0.3), 2))
	add_child(cream)
	status_label = _label(cream, Vector2(4, 3), Vector2(352, 38), "", BLACK, 10)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# --- action bar ---
	var x := 140
	for a in ["BUILD", "PROPAGANDA", "DEFENSE", "READY", "LOAD", "PASS"]:
		var ab := _button(self, Vector2(x, 304), Vector2(58, 30), a, 8)
		ab.pressed.connect(_on_action.bind(a.to_lower()))
		x += 60

	# --- info plate ---
	_panel(Vector2(140, 340), Vector2(360, 54), BLACK, GRAY5)
	turn_label = _label(self, Vector2(146, 344), Vector2(80, 14), "", YELLOW, 10)
	you_label = _label(self, Vector2(230, 344), Vector2(264, 14), "", Color(0.2, 0.9, 0.3), 10)
	planned_label = _label(self, Vector2(146, 362), Vector2(348, 28), "", CREAM, 9)
	planned_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# --- floating picker over the viewer area ---
	picker_panel = PanelContainer.new()
	picker_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	picker_panel.offset_left = 140
	picker_panel.offset_right = -140
	picker_panel.offset_top = -280
	picker_panel.offset_bottom = -148
	picker_panel.visible = false
	picker_panel.add_theme_stylebox_override("panel", _style(Color(0.13, 0.13, 0.17), GREEN2, 2))
	add_child(picker_panel)
	var pbox := VBoxContainer.new()
	pbox.add_theme_constant_override("separation", 2)
	picker_panel.add_child(pbox)
	picker_hint = Label.new()
	picker_hint.add_theme_font_size_override("font_size", 9)
	picker_hint.add_theme_color_override("font_color", CREAM)
	pbox.add_child(picker_hint)
	picker_scroll = ScrollContainer.new()
	picker_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picker_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pbox.add_child(picker_scroll)
	picker_box = VBoxContainer.new()
	picker_box.add_theme_constant_override("separation", 2)
	picker_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker_scroll.add_child(picker_box)
	var cancel := Button.new()
	cancel.text = "cancel"
	cancel.add_theme_font_size_override("font_size", 9)
	cancel.pressed.connect(_close_picker)
	pbox.add_child(cancel)
	if NWUi.is_mobile():
		# full-screen modal picker: every item visible, no scroll gestures needed
		picker_panel.offset_top = -390
		picker_panel.offset_bottom = -10
		picker_hint.add_theme_font_size_override("font_size", 11)
		cancel.add_theme_font_size_override("font_size", 11)


func _weapon_panel(pos: Vector2, size: Vector2, title: String, textures: Array) -> void:
	_panel(pos, size, GREEN0, GREEN2)
	# even, centered distribution inside the icon zone (title strip reserved)
	var inner := size.x - 8.0
	var total := 0.0
	for t in textures:
		total += t.get_width()
	var n := textures.size()
	var gap := 4.0
	if n > 1:
		gap = clampf((inner - total) / (n - 1), 2.0, 10.0)
	var row := total + gap * (n - 1)
	var x := pos.x + (size.x - row) / 2.0
	var zb := pos.y + size.y - 13.0
	for t in textures:
		var tr := TextureRect.new()
		tr.position = Vector2(roundf(x), zb - t.get_height())
		tr.size = Vector2(t.get_width(), t.get_height())
		tr.texture = t
		add_child(tr)
		x += t.get_width() + gap
	_label(self, Vector2(pos.x + 2, pos.y + size.y - 12), Vector2(size.x - 4, 10), title, YELLOW, 8)


func _stock_row(pos: Vector2, it: Dictionary) -> void:
	var row := Panel.new()
	row.position = pos
	row.size = Vector2(126, 13)
	row.add_theme_stylebox_override("panel", _style(Color(0.55, 0.58, 0.55), Color(0.3, 0.33, 0.3), 1))
	add_child(row)
	var light := _label(row, Vector2(2, 0), Vector2(10, 12), "●", Color(0.8, 0.2, 0.2), 8)
	var nl := _label(row, Vector2(12, 0), Vector2(86, 12), it["name"], BLACK, 8)
	nl.clip_text = true
	var cl := _label(row, Vector2(98, 0), Vector2(24, 12), "x0", BLACK, 8)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stock_rows[it["id"]] = {"light": light, "count": cl}


# --- interaction (unchanged from grey-box) --------------------------------

func _on_view(j: int) -> void:
	viewing = me if j == -1 or j == viewing else j
	refresh()


func _on_face(j: int) -> void:
	var cur: int = _s().diplomacy.attitude[me][j]
	_s().diplomacy.set_face(me, j, (cur + 1) % 5)
	NWAudio.play("beep")
	refresh()


func _on_action(a: String) -> void:
	_close_picker()
	planned = {}
	mode = "idle"
	var n: Dictionary = _s().nations[me]
	match a:
		"build":
			var ids: Array = []
			for group in [_s().defs.missiles, _s().defs.bombers, _s().defs.warheads, _s().defs.defenses]:
				for it in group:
					ids.append(it["id"])
			_open_picker("BUILD: choose what to produce", ids, "build")
		"defense":
			var ids2: Array = _s().defs.defenses.filter(func(x): return _s().stock_count(n, x["id"]) > 0).map(func(x): return x["id"])
			if ids2.is_empty():
				_status("No defense systems in stockpile — build one first.")
			else:
				_open_picker("DEFENSE: deploy (intercepts THIS turn only)", ids2, "defense")
		"ready":
			var ids3: Array = []
			for group in [_s().defs.missiles, _s().defs.bombers]:
				for it in group:
					if _s().stock_count(n, it["id"]) > 0:
						ids3.append(it["id"])
			if ids3.is_empty():
				_status("No carriers in stockpile — build missiles/bombers first.")
			else:
				_open_picker("READY: put a carrier on the pad", ids3, "ready")
		"load":
			var r: Dictionary = n["readied"]
			if r.is_empty():
				_status("Nothing readied — READY a carrier first (strikes take 2 turns).")
			else:
				var remaining := int(_s().defs.item(r["item_id"])["max_payload_mt"]) - int(r["loaded_mt"])
				var ids4: Array = _s().defs.warheads.filter(func(w):
					return int(w["yield_mt"]) <= remaining and _s().stock_count(n, w["id"]) > 0).map(func(w): return w["id"])
				if ids4.is_empty():
					_status("No warhead fits / in stock.")
				else:
					_open_picker("LOAD: choose warhead, then click an enemy city", ids4, "load")
		"propaganda":
			mode = "pick_target"
			target_purpose = "propaganda"
			_status("PROPAGANDA: view an enemy leader, then click one of their cities.")
		"pass":
			planned = {"type": "pass"}
			_status("Planned: PASS (wasting time annoys everyone a little).")
	refresh()


func _open_picker(hint: String, ids: Array, kind: String) -> void:
	_picker_ids = ids
	_picker_kind = kind
	picker_hint.text = hint
	for c in picker_box.get_children():
		c.queue_free()
	var fs := 12 if NWUi.is_mobile() else 10
	var rh := 24 if NWUi.is_mobile() else 18
	for i in ids.size():
		var it := _s().defs.item(ids[i])
		var label: String = it["name"]
		if it.has("nickname"):
			label += " \"%s\"" % it["nickname"]
		if it.has("yield_mt"):
			label += "  (%d Mt)" % int(it["yield_mt"])
		elif it.has("max_payload_mt"):
			label += "  (≤%d Mt)" % int(it["max_payload_mt"])
		var b := Button.new()
		b.text = label
		b.custom_minimum_size = Vector2(0, rh)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", fs)
		b.add_theme_color_override("font_color", CREAM)
		b.add_theme_stylebox_override("normal", _style(Color(0.2, 0.22, 0.2), GREEN2, 1))
		b.add_theme_stylebox_override("hover", _style(Color(0.3, 0.33, 0.3), GREEN2, 1))
		b.add_theme_stylebox_override("pressed", _style(GREEN0, GREEN2, 1))
		b.pressed.connect(_on_pick.bind(i))
		picker_box.add_child(b)
	picker_scroll.scroll_vertical = 0
	picker_panel.visible = true


func _close_picker() -> void:
	picker_panel.visible = false
	if mode != "pick_target":
		mode = "idle"


func _on_pick(index: int) -> void:
	var id: String = _picker_ids[index]
	picker_panel.visible = false
	if _picker_kind == "load":
		pending_warhead = id
		mode = "pick_target"
		target_purpose = "load"
		_status("LOAD %s: view an enemy leader, then click their city." % _s().defs.item(id)["name"])
	else:
		planned = {"type": _picker_kind, "item": id}
		mode = "idle"
		_status("Planned: %s %s" % [_picker_kind.to_upper(), _s().defs.item(id)["name"]])
	refresh()


func _on_city(c: int) -> void:
	if mode != "pick_target" or viewing == me:
		return
	if int(_s().nations[viewing]["cities"][c]) <= 0:
		_status("That city is already a crater — pick a living city.")
		return
	if target_purpose == "propaganda":
		planned = {"type": "propaganda", "target_nation": viewing, "target_city": c}
		_status("Planned: PROPAGANDA → %s city %d" % [_name(viewing), c + 1])
	else:
		planned = {"type": "load", "item": pending_warhead, "target_nation": viewing, "target_city": c}
		_status("Planned: LAUNCH %s → %s city %d" % [_s().defs.item(pending_warhead)["name"], _name(viewing), c + 1])
	NWAudio.play("confirm")
	mode = "idle"
	refresh()


func _on_commit() -> void:
	if not planned.is_empty():
		NWAudio.play("confirm")
		committed.emit(planned)


func _status(msg: String) -> void:
	status_label.text = msg


# --- refresh -------------------------------------------------------------

func refresh() -> void:
	var s := _s()
	turn_label.text = "TURN %d" % s.turn
	you_label.text = "YOU: %s" % _name(me).to_upper()
	for j in monitors:
		var m: Dictionary = monitors[j]
		var alive: bool = s.nations[j]["alive"]
		m["panel"].disabled = not alive
		m["face"].texture_normal = _tex_of("face_%d" % int(s.diplomacy.attitude[me][j]))
		m["face"].disabled = not alive
		m["face"].tooltip_text = "Your attitude: %s (tap to cycle)" % FACE_NAMES[int(s.diplomacy.attitude[me][j])]
		m["att"].text = ("† " if not alive else "") + FACE_NAMES[int(s.diplomacy.attitude[me][j])]
		m["aff"].text = str(int(s.diplomacy.affinity[j][me])) if alive else "—"
		m["port"].modulate = Color.WHITE if alive else Color(0.4, 0.4, 0.4)
	var vn: Dictionary = s.nations[viewing]
	viewer_title.text = ("MY COUNTRY: %s" % _name(viewing)) if viewing == me else ("VIEWING: %s" % _name(viewing))
	own_btn.visible = viewing != me
	for c in city_btns.size():
		var cb: TextureButton = city_btns[c]
		var p := int(vn["cities"][c])
		var size := s.city_size_name(vn, c)
		var sprite: String = {"crater": "city_crater", "tent": "city_tent", "hut": "city_hut",
			"cottage": "city_cottage", "mansion": "city_mansion", "metropolis": "city_metropolis",
			"domed": "city_dome"}[size]
		cb.texture_normal = _tex_of(sprite)
		cb.disabled = p <= 0
		cb.modulate = Color(1, 0.55, 0.45) if (mode == "pick_target" and viewing != me and p > 0) else Color.WHITE
		city_pops[c].text = "%dM" % p
	for id in stock_rows:
		var count := s.stock_count(s.nations[me], id)
		stock_rows[id]["count"].text = "x%d" % count
		stock_rows[id]["light"].add_theme_color_override("font_color", Color(0.1, 0.7, 0.2) if count > 0 else Color(0.8, 0.2, 0.2))
	var r: Dictionary = s.nations[me]["readied"]
	if r.is_empty():
		readied_label.text = "PAD: empty"
	else:
		readied_label.text = "PAD: %s (%d/%d Mt)" % [s.defs.item(r["item_id"])["name"], int(r["loaded_mt"]), int(s.defs.item(r["item_id"])["max_payload_mt"])]
	commit_btn.disabled = planned.is_empty()
	if planned.is_empty():
		planned_label.text = ("Targeting: click an enemy city." if mode == "pick_target" else "No action planned yet.")
	else:
		planned_label.text = "PLANNED: %s" % _plan_text(planned)
	if planned.is_empty() and mode == "idle":
		if viewing != me:
			var lines: Array = _quotes().get(s.nations[viewing]["leader_id"], ["..."])
			_status("%s: \"%s\"" % [_name(viewing), lines[(s.turn + viewing) % lines.size()]])
		else:
			_status("Choose ONE action, set your attitudes, then click the NUCLEAR WAR logo.")


func _plan_text(a: Dictionary) -> String:
	var s := _s()
	match a["type"]:
		"build":
			return "BUILD %s" % s.defs.item(a["item"])["name"]
		"ready":
			return "READY %s for loading" % s.defs.item(a["item"])["name"]
		"defense":
			return "DEPLOY %s" % s.defs.item(a["item"])["name"]
		"load":
			return "LOAD %s onto readied carrier, strike %s city %d" % [
				s.defs.item(a["item"])["name"], _name(a["target_nation"]), int(a["target_city"]) + 1]
		"propaganda":
			return "PROPAGANDA against %s city %d" % [_name(a["target_nation"]), int(a["target_city"]) + 1]
		"pass":
			return "PASS (wasting time)"
		_:
			return str(a["type"]).to_upper()


func _quotes() -> Dictionary:
	if quotes_cache.is_empty():
		var f := FileAccess.open("res://data/catchphrases.json", FileAccess.READ)
		if f:
			quotes_cache = JSON.parse_string(f.get_as_text())
	return quotes_cache