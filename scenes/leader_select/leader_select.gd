extends Control
## Leader select in original console style: metallic bezel, embossed logo,
## 10 caricature cards with yellow-on-black nameplates, hotseat slot list.
signal game_requested(leader_ids: Array, human_flags: Array, seed_v: int)

const MAX_SLOTS := 5
const Tutorial := preload("res://scenes/tutorial/tutorial.tscn")

var defs: NWDefs
var slots: Array = []
var human: Array = []
var leader_btns: Dictionary = {}
var leader_plates: Dictionary = {}
var slot_rows: Array = []
var start_btn: Button
var tut: Control


func _ready() -> void:
	defs = NWDefs.load_all()
	NWUi.panel(self, Vector2.ZERO, Vector2(640, 400), NWUi.GRAY3, NWUi.GRAY5)
	var title := TextureRect.new()
	title.position = Vector2(188, 8)
	title.size = Vector2(264, 32)
	title.texture = NWUi.tex("logo")
	add_child(title)
	var sub := NWUi.label(self, Vector2(60, 48), Vector2(520, 14),
		"Click 2-5 leaders to fill the world. Toggle HUMAN / AI per slot (hotseat).", NWUi.CREAM, 9)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var i := 0
	for l in defs.leaders:
		var x := 10 + (i % 5) * 126
		var y := 70 + (i / 5) * 98
		# Whole card is one big toggle button (touch-friendly); portrait and
		# nameplate are non-interactive children.
		var card := Button.new()
		card.position = Vector2(x, y)
		card.size = Vector2(120, 92)
		card.toggle_mode = true
		card.tooltip_text = "%s — %s AI" % [l["parody_of"], l["personality"]]
		card.add_theme_stylebox_override("normal", NWUi.style(NWUi.GRAY4, NWUi.GRAY5, 2))
		card.add_theme_stylebox_override("hover", NWUi.style(Color(0.6, 0.63, 0.6), NWUi.GRAY6, 2))
		card.add_theme_stylebox_override("pressed", NWUi.style(NWUi.GRAY4, NWUi.GREEN2, 3))
		card.pressed.connect(_on_leader.bind(l["id"]))
		card.pressed.connect(func(): NWAudio.play("click"))
		add_child(card)
		NWUi.portrait(card, Vector2(20, 4), Vector2(80, 64), l["id"])
		var plate := Panel.new()
		plate.position = Vector2(2, 70)
		plate.size = Vector2(116, 18)
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_theme_stylebox_override("panel", NWUi.style(NWUi.BLACK, NWUi.BLACK, 0))
		card.add_child(plate)
		var nl := Label.new()
		nl.position = Vector2(2, 70)
		nl.size = Vector2(116, 18)
		nl.text = l["screen_name"]
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nl.add_theme_font_size_override("font_size", 8)
		nl.add_theme_color_override("font_color", NWUi.YELLOW)
		card.add_child(nl)
		leader_btns[l["id"]] = card
		leader_plates[l["id"]] = plate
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
	var tb := NWUi.button(self, Vector2(410, 362), Vector2(130, 28), "HOW TO PLAY", 12)
	tb.pressed.connect(open_tutorial)
	tut = Tutorial.instantiate()
	tut.visible = false
	add_child(tut)
	_refresh()


func open_tutorial() -> void:
	NWAudio.play("click")
	tut.open()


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
		var sel: bool = id in slots
		leader_btns[id].set_pressed_no_signal(sel)
		leader_plates[id].add_theme_stylebox_override("panel",
			NWUi.style(NWUi.GREEN0 if sel else NWUi.BLACK, NWUi.GREEN2 if sel else NWUi.BLACK, 1 if sel else 0))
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