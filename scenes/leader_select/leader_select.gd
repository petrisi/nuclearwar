extends Control
## Grey-box leader select: click leaders to fill up to 5 slots, toggle HUMAN/AI per slot.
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
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "NUCLEAR WAR"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(0.2, 0.9, 0.3))
	title.add_theme_font_size_override("font_size", 26)
	vbox.add_child(title)
	var sub := Label.new()
	sub.text = "Click 2-5 leaders to fill the world. Toggle HUMAN / AI per slot (hotseat)."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 10)
	vbox.add_child(sub)

	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	vbox.add_child(grid)
	for l in defs.leaders:
		var b := Button.new()
		b.toggle_mode = true
		b.text = "%s\n(%s)" % [l["screen_name"], l["personality"]]
		b.add_theme_font_size_override("font_size", 10)
		b.custom_minimum_size = Vector2(118, 44)
		b.pressed.connect(_on_leader.bind(l["id"]))
		grid.add_child(b)
		leader_btns[l["id"]] = b

	var slots_label := Label.new()
	slots_label.text = "SLOTS"
	slots_label.add_theme_font_size_override("font_size", 10)
	vbox.add_child(slots_label)
	for i in MAX_SLOTS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var num := Label.new()
		num.text = "%d." % (i + 1)
		num.custom_minimum_size = Vector2(18, 0)
		row.add_child(num)
		var name_l := Label.new()
		name_l.text = "— empty —"
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_l)
		var hbtn := Button.new()
		hbtn.text = "AI"
		hbtn.custom_minimum_size = Vector2(70, 0)
		hbtn.add_theme_font_size_override("font_size", 10)
		hbtn.pressed.connect(_on_human_toggle.bind(i))
		row.add_child(hbtn)
		vbox.add_child(row)
		slot_rows.append({"name": name_l, "human": hbtn})

	start_btn = Button.new()
	start_btn.text = "START THE WORLD"
	start_btn.disabled = true
	start_btn.pressed.connect(_on_start)
	vbox.add_child(start_btn)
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