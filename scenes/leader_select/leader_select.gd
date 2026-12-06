extends Control
## Leader select in original console style: metallic bezel, embossed logo,
## 10 caricature cards with yellow-on-black nameplates, hotseat slot list.
signal game_requested(leader_ids: Array, human_flags: Array, seed_v: int)

const MAX_SLOTS := 5

var defs: NWDefs
var slots: Array = []
var human: Array = []
var leader_btns: Dictionary = {}
var slot_rows: Array = []
var start_btn: Button


func _ready() -> void:
	defs = NWDefs.load_all()
	NWUi.panel(self, Vector2.ZERO, Vector2(640, 400), NWUi.GRAY3, NWUi.GRAY5)
	var title := NWUi.label(self, Vector2(170, 6), Vector2(300, 36), "NUCLEAR WAR", NWUi.GRAY6, 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", NWUi.BLACK)
	title.add_theme_constant_override("outline_size", 4)
	var sub := NWUi.label(self, Vector2(60, 48), Vector2(520, 14),
		"Click 2-5 leaders to fill the world. Toggle HUMAN / AI per slot (hotseat).", NWUi.CREAM, 9)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var i := 0
	for l in defs.leaders:
		var x := 10 + (i % 5) * 126
		var y := 70 + (i / 5) * 98
		NWUi.panel(self, Vector2(x, y), Vector2(120, 92), NWUi.GRAY4, NWUi.GRAY5)
		NWUi.portrait(self, Vector2(x + 20, y + 4), Vector2(80, 64), l["id"])
		var b := NWUi.button(self, Vector2(x + 2, y + 70), Vector2(116, 18), l["screen_name"], 8)
		b.toggle_mode = true
		b.add_theme_color_override("font_color", NWUi.YELLOW)
		b.add_theme_stylebox_override("normal", NWUi.style(NWUi.BLACK, NWUi.BLACK, 0))
		b.add_theme_stylebox_override("pressed", NWUi.style(NWUi.GREEN0, NWUi.GREEN2, 1))
		b.add_theme_stylebox_override("hover", NWUi.style(Color(0.15, 0.15, 0.15), NWUi.GRAY5, 1))
		b.tooltip_text = "%s — %s AI" % [l["parody_of"], l["personality"]]
		b.pressed.connect(_on_leader.bind(l["id"]))
		leader_btns[l["id"]] = b
		i += 1

	NWUi.panel(self, Vector2(10, 268), Vector2(620, 88), NWUi.BLACK, NWUi.GRAY5)
	for s in MAX_SLOTS:
		var y := 272 + s * 17
		var num := NWUi.label(self, Vector2(16, y), Vector2(18, 14), "%d." % (s + 1), NWUi.GRAY5, 10)
		var name_l := NWUi.label(self, Vector2(40, y), Vector2(420, 14), "— empty —", NWUi.YELLOW, 10)
		var hbtn := NWUi.button(self, Vector2(480, y - 1), Vector2(70, 15), "AI", 8)
		hbtn.pressed.connect(_on_human_toggle.bind(s))
		slot_rows.append({"name": name_l, "human": hbtn})
	start_btn = NWUi.button(self, Vector2(240, 362), Vector2(160, 28), "START THE WORLD", 12)
	start_btn.disabled = true
	start_btn.pressed.connect(_on_start)
	_refresh()


func _on_leader(id: String) -> void:
	if id in slots:
		var at := slots.find(id)
		slots.remove_at(at)
		human.remove_at(at)
	elif slots.size() < MAX_SLOTS:
		slots.append(id)
		human.append(slots.size() == 1)  # first slot defaults to human
	_refresh()


func _on_human_toggle(i: int) -> void:
	if i < human.size():
		human[i] = not human[i]
	_refresh()


func _on_start() -> void:
	if slots.size() >= 2:
		NWAudio.play("confirm")
		game_requested.emit(slots.duplicate(), human.duplicate(), randi())


func _refresh() -> void:
	for id in leader_btns:
		leader_btns[id].set_pressed_no_signal(id in slots)
	for i in MAX_SLOTS:
		var row: Dictionary = slot_rows[i]
		if i < slots.size():
			row["name"].text = defs.leader(slots[i])["screen_name"]
			row["human"].text = "HUMAN" if human[i] else "AI"
			row["human"].disabled = false
		else:
			row["name"].text = "— empty —"
			row["human"].text = "AI"
			row["human"].disabled = true
	start_btn.disabled = slots.size() < 2