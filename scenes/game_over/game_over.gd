extends Control
## Game over in console style: earth sprite (shattered if nobody wins), winner
## banner, score table on a black plate, back to title.
signal restart_requested


func setup(flow: NWFlow) -> void:
	var s := flow.state
	NWUi.panel(self, Vector2.ZERO, Vector2(640, 400), NWUi.GRAY3, NWUi.GRAY5)
	var earth := TextureRect.new()
	earth.position = Vector2(272, 8)
	earth.size = Vector2(96, 96)
	earth.texture = NWUi.tex("earth_2" if s.winner == -1 else "earth_0")
	add_child(earth)

	var big := NWUi.label(self, Vector2(60, 108), Vector2(520, 30), "", NWUi.YELLOW, 24)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := NWUi.label(self, Vector2(60, 140), Vector2(520, 28), "", NWUi.CREAM, 10)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if s.winner == -1:
		big.text = "NOBODY WINS."
		big.add_theme_color_override("font_color", Color(1, 0.4, 0.3))
		sub.text = "The Earth shatters and explodes. No high score entries."
		NWAudio.play("earth_boom")
	else:
		var wn: Dictionary = s.nations[s.winner]
		var wname: String = s.defs.leader(wn["leader_id"])["screen_name"]
		big.text = "%s WINS!" % wname.to_upper()
		sub.text = "\"I won! I won!\" — the last leader jumps for joy in a radioactive wasteland." if not wn["is_human"] else "You survived the nuclear age. Congratulations?"
		NWAudio.play("fanfare")

	NWUi.panel(self, Vector2(120, 176), Vector2(400, 150), NWUi.BLACK, NWUi.GRAY5)
	var cols := [130, 320, 380, 450]
	var heads := ["LEADER", "CITIES", "POP", "SCORE"]
	for k in 4:
		NWUi.label(self, Vector2(cols[k], 182), Vector2(180 if k == 0 else 60, 14), heads[k], NWUi.GRAY5, 9)
	# ASSUMPTION: score = cities*10 + population (manual: both matter, formula unknown)
	var rows: Array = []
	for n in s.nations:
		var cities := s.living_cities(n).size()
		var pop := s.total_pop(n)
		rows.append({"name": s.defs.leader(n["leader_id"])["screen_name"], "cities": cities, "pop": pop, "score": cities * 10 + pop, "winner": int(n["idx"]) == s.winner})
	rows.sort_custom(func(a, b): return a["score"] > b["score"])
	for r in rows.size():
		var row: Dictionary = rows[r]
		var col: Color = Color(0.2, 0.9, 0.3) if row["winner"] else NWUi.CREAM
		for k in 4:
			var key: String = ["name", "cities", "pop", "score"][k]
			NWUi.label(self, Vector2(cols[k], 200 + r * 18), Vector2(180 if k == 0 else 60, 14), str(row[key]), col, 10)

	var btn := NWUi.button(self, Vector2(250, 340), Vector2(140, 28), "BACK TO TITLE", 11)
	btn.pressed.connect(_on_restart)


func _on_restart() -> void:
	restart_requested.emit()