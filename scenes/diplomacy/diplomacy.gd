extends Control
## Grey-box Diplomacy Terminal: leader monitors + happy-face diplomacy, city viewer,
## stockpile, one-action-per-turn planning, commit via the NUCLEAR WAR button.
signal committed(action: Dictionary)

const FACES := [">:(", ":(", ":|", ":)", ":D"]
const FACE_NAMES := ["HOSTILE", "UNFRIENDLY", "NEUTRAL", "FRIENDLY", "BENEVOLENT"]

var flow: NWFlow
var me: int = -1
var viewing: int = -1
var planned: Dictionary = {}
var mode: String = "idle"            ## idle | pick_target
var target_purpose: String = ""      ## propaganda | load
var pending_warhead: String = ""

var turn_label: Label
var you_label: Label
var viewer_title: Label
var city_btns: Array = []
var own_btn: Button
var monitors: Dictionary = {}
var stock_rows: Dictionary = {}
var readied_label: Label
var status_label: Label
var commit_btn: Button
var picker_panel: PanelContainer
var picker_hint: Label
var picker_list: ItemList
var _picker_ids: Array = []
var _picker_kind: String = ""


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


func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	margin.add_child(root)

	# --- top bar ---
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	turn_label = Label.new()
	turn_label.add_theme_font_size_override("font_size", 12)
	top.add_child(turn_label)
	you_label = Label.new()
	you_label.add_theme_color_override("font_color", Color(0.2, 0.9, 0.3))
	you_label.add_theme_font_size_override("font_size", 12)
	top.add_child(you_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	commit_btn = Button.new()
	commit_btn.text = "NUCLEAR WAR ▶"
	commit_btn.add_theme_color_override("font_color", Color(0.2, 0.9, 0.3))
	commit_btn.pressed.connect(_on_commit)
	top.add_child(commit_btn)
	root.add_child(top)

	# --- body: monitors | viewer | stockpile ---
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	root.add_child(body)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(185, 0)
	left.add_theme_constant_override("separation", 3)
	body.add_child(left)
	var ltitle := Label.new()
	ltitle.text = "WORLD LEADERS"
	ltitle.add_theme_font_size_override("font_size", 10)
	left.add_child(ltitle)
	for j in _s().nations.size():
		if j == me:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		var nb := Button.new()
		nb.flat = true
		nb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nb.add_theme_font_size_override("font_size", 10)
		nb.pressed.connect(_on_view.bind(j))
		row.add_child(nb)
		var fb := Button.new()
		fb.custom_minimum_size = Vector2(38, 0)
		fb.add_theme_font_size_override("font_size", 10)
		fb.tooltip_text = "Your displayed attitude (click to cycle)"
		fb.pressed.connect(_on_face.bind(j))
		row.add_child(fb)
		var al := Label.new()
		al.custom_minimum_size = Vector2(24, 0)
		al.add_theme_font_size_override("font_size", 10)
		al.tooltip_text = "Their true feeling toward you (0-99)"
		row.add_child(al)
		left.add_child(row)
		monitors[j] = {"name": nb, "face": fb, "aff": al}

	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override("separation", 3)
	body.add_child(center)
	viewer_title = Label.new()
	viewer_title.add_theme_font_size_override("font_size", 11)
	center.add_child(viewer_title)
	for c in 5:
		var cb := Button.new()
		cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cb.add_theme_font_size_override("font_size", 11)
		cb.custom_minimum_size = Vector2(0, 30)
		cb.pressed.connect(_on_city.bind(c))
		center.add_child(cb)
		city_btns.append(cb)
	own_btn = Button.new()
	own_btn.text = "◄ VIEW MY COUNTRY"
	own_btn.add_theme_font_size_override("font_size", 9)
	own_btn.pressed.connect(_on_view.bind(-1))
	center.add_child(own_btn)
	var cspacer := Control.new()
	cspacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_child(cspacer)

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(178, 0)
	right.add_theme_constant_override("separation", 1)
	body.add_child(right)
	var rtitle := Label.new()
	rtitle.text = "STOCKPILE"
	rtitle.add_theme_font_size_override("font_size", 10)
	right.add_child(rtitle)
	for group in [_s().defs.missiles, _s().defs.bombers, _s().defs.warheads, _s().defs.defenses]:
		for it in group:
			var row2 := HBoxContainer.new()
			row2.add_theme_constant_override("separation", 4)
			var light := Label.new()
			light.text = "●"
			light.add_theme_font_size_override("font_size", 9)
			row2.add_child(light)
			var nl := Label.new()
			nl.text = it["name"]
			nl.add_theme_font_size_override("font_size", 9)
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row2.add_child(nl)
			var cl := Label.new()
			cl.add_theme_font_size_override("font_size", 9)
			row2.add_child(cl)
			right.add_child(row2)
			stock_rows[it["id"]] = {"light": light, "count": cl}
	readied_label = Label.new()
	readied_label.add_theme_font_size_override("font_size", 9)
	readied_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	readied_label.custom_minimum_size = Vector2(0, 30)
	right.add_child(readied_label)

	# --- bottom: actions, picker, status ---
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 4)
	root.add_child(actions)
	for a in ["BUILD", "PROPAGANDA", "DEFENSE", "READY", "LOAD", "PASS"]:
		var ab := Button.new()
		ab.text = a
		ab.add_theme_font_size_override("font_size", 10)
		ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ab.pressed.connect(_on_action.bind(a.to_lower()))
		actions.add_child(ab)

	# Floating picker overlay: does not consume layout space (400px logical height).
	picker_panel = PanelContainer.new()
	picker_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	picker_panel.offset_left = 8
	picker_panel.offset_right = -8
	picker_panel.offset_top = -210
	picker_panel.offset_bottom = -66
	picker_panel.visible = false
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(0.13, 0.13, 0.17)
	pstyle.border_color = Color(0.2, 0.9, 0.3)
	pstyle.set_border_width_all(1)
	pstyle.set_content_margin_all(6)
	picker_panel.add_theme_stylebox_override("panel", pstyle)
	add_child(picker_panel)
	var pbox := VBoxContainer.new()
	pbox.add_theme_constant_override("separation", 2)
	picker_panel.add_child(pbox)
	picker_hint = Label.new()
	picker_hint.add_theme_font_size_override("font_size", 9)
	pbox.add_child(picker_hint)
	picker_list = ItemList.new()
	picker_list.custom_minimum_size = Vector2(0, 92)
	picker_list.add_theme_font_size_override("font_size", 10)
	picker_list.item_selected.connect(_on_pick)
	pbox.add_child(picker_list)
	var cancel := Button.new()
	cancel.text = "cancel"
	cancel.add_theme_font_size_override("font_size", 9)
	cancel.pressed.connect(_close_picker)
	pbox.add_child(cancel)

	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 10)
	status_label.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(0, 26)
	root.add_child(status_label)


# --- interaction ---------------------------------------------------------

func _on_view(j: int) -> void:
	viewing = me if j == -1 or j == viewing else j
	refresh()


func _on_face(j: int) -> void:
	var cur: int = _s().diplomacy.attitude[me][j]
	_s().diplomacy.set_face(me, j, (cur + 1) % 5)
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
	picker_list.clear()
	for id in ids:
		var it := _s().defs.item(id)
		var label: String = it["name"]
		if it.has("nickname"):
			label += " \"%s\"" % it["nickname"]
		if it.has("yield_mt"):
			label += "  (%d Mt)" % int(it["yield_mt"])
		elif it.has("max_payload_mt"):
			label += "  (≤%d Mt)" % int(it["max_payload_mt"])
		picker_list.add_item(label)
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
	mode = "idle"
	refresh()


func _on_commit() -> void:
	if not planned.is_empty():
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
		m["name"].text = ("† " if not alive else "") + _name(j)
		m["name"].disabled = not alive
		m["face"].text = FACES[int(s.diplomacy.attitude[me][j])]
		m["face"].disabled = not alive
		m["face"].tooltip_text = "Your attitude: %s (click to cycle)" % FACE_NAMES[int(s.diplomacy.attitude[me][j])]
		m["aff"].text = str(int(s.diplomacy.affinity[j][me])) if alive else "—"
	var vn: Dictionary = s.nations[viewing]
	viewer_title.text = ("MY COUNTRY: %s" % _name(viewing)) if viewing == me else ("VIEWING: %s" % _name(viewing))
	own_btn.visible = viewing != me
	for c in city_btns.size():
		var cb: Button = city_btns[c]
		var p := int(vn["cities"][c])
		var size := s.city_size_name(vn, c)
		var glyph: String = {"crater": " x ", "tent": " ^ ", "hut": " n ", "cottage": "[=]", "mansion": "[#]", "metropolis": "[##]", "domed": "(O)"}[size]
		cb.text = "%s  %-11s %3dM" % [glyph, size.to_upper(), p]
		cb.disabled = p <= 0
		cb.modulate = Color(1, 0.6, 0.5) if (mode == "pick_target" and viewing != me and p > 0) else Color.WHITE
	for id in stock_rows:
		var count := s.stock_count(s.nations[me], id)
		stock_rows[id]["count"].text = "x%d" % count
		stock_rows[id]["light"].add_theme_color_override("font_color", Color(0.2, 0.9, 0.3) if count > 0 else Color(0.8, 0.2, 0.2))
	var r: Dictionary = s.nations[me]["readied"]
	if r.is_empty():
		readied_label.text = "PAD: empty"
	else:
		readied_label.text = "PAD: %s (%d/%d Mt)" % [s.defs.item(r["item_id"])["name"], int(r["loaded_mt"]), int(s.defs.item(r["item_id"])["max_payload_mt"])]
	commit_btn.disabled = planned.is_empty()
	if planned.is_empty() and mode == "idle":
		_status("Choose ONE action, set your attitudes, then press NUCLEAR WAR.")