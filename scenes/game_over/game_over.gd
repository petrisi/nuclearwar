extends Control
## Grey-box game over: winner (or nobody), score table, back to title.
signal restart_requested


func setup(flow: NWFlow) -> void:
	var s := flow.state
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var big := Label.new()
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.add_theme_font_size_override("font_size", 24)
	var sub := Label.new()
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 11)
	if s.winner == -1:
		big.text = "NOBODY WINS."
		big.add_theme_color_override("font_color", Color(1, 0.4, 0.3))
		sub.text = "The Earth shatters and explodes. No high score entries."
	else:
		var wn: Dictionary = s.nations[s.winner]
		var wname: String = s.defs.leader(wn["leader_id"])["screen_name"]
		big.text = "%s WINS!" % wname.to_upper()
		big.add_theme_color_override("font_color", Color(0.2, 0.9, 0.3))
		sub.text = "\"I won! I won!\" — the last leader jumps for joy in a radioactive wasteland." if not wn["is_human"] else "You survived the nuclear age. Congratulations?"
	vbox.add_child(big)
	vbox.add_child(sub)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 16)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(grid)
	for h in ["LEADER", "CITIES", "POPULATION", "SCORE"]:
		var hl := Label.new()
		hl.text = h
		hl.add_theme_font_size_override("font_size", 10)
		hl.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
		grid.add_child(hl)
	# ASSUMPTION: score = cities*10 + population (manual: both matter, formula unknown)
	var rows: Array = []
	for n in s.nations:
		var cities := s.living_cities(n).size()
		var pop := s.total_pop(n)
		rows.append({"name": s.defs.leader(n["leader_id"])["screen_name"], "cities": cities, "pop": pop, "score": cities * 10 + pop, "winner": int(n["idx"]) == s.winner})
	rows.sort_custom(func(a, b): return a["score"] > b["score"])
	for r in rows:
		for key in ["name", "cities", "pop", "score"]:
			var l := Label.new()
			l.text = str(r[key])
			l.add_theme_font_size_override("font_size", 11)
			if r["winner"]:
				l.add_theme_color_override("font_color", Color(0.2, 0.9, 0.3))
			grid.add_child(l)

	var btn := Button.new()
	btn.text = "BACK TO TITLE"
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(func(): restart_requested.emit())
	vbox.add_child(btn)