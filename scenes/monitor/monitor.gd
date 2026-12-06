extends Control
## Grey-box Global Monitor: plays the resolver's event list as a ticker log.
## Click anywhere to fast-forward; CONTINUE returns to planning.
signal playback_done

var flow: NWFlow
var idx := 0
var accum := 0.0
var speed := 0.30
var done := false
var log_box: VBoxContainer
var scroll: ScrollContainer
var continue_btn: Button
var hint: Label


func setup(p_flow: NWFlow) -> void:
	flow = p_flow
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	margin.add_child(vbox)
	var title := Label.new()
	var resolved_turn := flow.state.turn if flow.state.game_over else flow.state.turn - 1
	title.text = "GLOBAL MONITOR — TURN %d RESOLUTION" % maxi(1, resolved_turn)
	title.add_theme_color_override("font_color", Color(0.2, 0.9, 0.3))
	title.add_theme_font_size_override("font_size", 14)
	vbox.add_child(title)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.gui_input.connect(_on_any_click)
	vbox.add_child(scroll)
	log_box = VBoxContainer.new()
	log_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_box.add_theme_constant_override("separation", 2)
	scroll.add_child(log_box)
	hint = Label.new()
	hint.text = "click to fast-forward"
	hint.add_theme_font_size_override("font_size", 9)
	hint.modulate = Color(1, 1, 1, 0.5)
	vbox.add_child(hint)
	continue_btn = Button.new()
	continue_btn.text = "CONTINUE ▶"
	continue_btn.visible = false
	continue_btn.pressed.connect(func(): playback_done.emit())
	vbox.add_child(continue_btn)


func _process(delta: float) -> void:
	if done:
		return
	accum += delta
	while accum >= speed and idx < flow.last_events.size():
		accum -= speed
		_append(flow.last_events[idx])
		idx += 1
	if idx >= flow.last_events.size():
		_finish()


func _gui_input(event: InputEvent) -> void:
	_on_any_click(event)


func _on_any_click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not done:
		while idx < flow.last_events.size():
			_append(flow.last_events[idx])
			idx += 1
		_finish()


func _finish() -> void:
	done = true
	hint.visible = false
	continue_btn.visible = true
	await get_tree().process_frame
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)


func _nm(i: int) -> String:
	return flow.state.defs.leader(flow.state.nations[i]["leader_id"])["screen_name"]


func _append(e: Dictionary) -> void:
	var l := Label.new()
	l.text = _format(e)
	l.add_theme_font_size_override("font_size", 10)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_color_override("font_color", _color(e["type"]))
	log_box.add_child(l)


func _color(t: String) -> Color:
	match t:
		"impact", "chain_impact", "city_destroyed", "eliminated", "game_over", "final_strike":
			return Color(1.0, 0.45, 0.3)
		"intercept", "build_ok", "defense_deployed":
			return Color(0.4, 0.9, 0.5)
		"propaganda", "disaster":
			return Color(0.5, 0.85, 1.0)
		"backfire", "stockpile_chain", "warhead_falloff", "wasted_carrier", "bomber_nullified":
			return Color(1.0, 0.8, 0.3)
		"quirk", "dome_city":
			return Color(0.9, 0.6, 1.0)
		_:
			return Color(0.75, 0.75, 0.75)


func _format(e: Dictionary) -> String:
	var t: String = e["type"]
	match t:
		"build_ok": return "%s builds a %s." % [_nm(e["nation"]), flow.state.defs.item(e["item"])["name"]]
		"build_fail": return "%s's factory fails to produce a %s." % [_nm(e["nation"]), flow.state.defs.item(e["item"])["name"]]
		"stockpile_distrust": return "%s is stockpiling — the world grows suspicious." % _nm(e["nation"])
		"empty_launch_distrust": return "%s keeps readying carriers without warheads. Allies are annoyed." % _nm(e["nation"])
		"ready": return "%s readies a %s on the pad." % [_nm(e["nation"]), flow.state.defs.item(e["item"])["name"]]
		"defense_deployed": return "%s deploys %s." % [_nm(e["nation"]), flow.state.defs.item(e["item"])["name"]]
		"launch": return "%s launches a %s (%s) at %s city %d!" % [_nm(e["from"]), flow.state.defs.item(e["carrier"])["name"], flow.state.defs.item(e["warhead"])["nickname"], _nm(e["to"]), e["city"] + 1]
		"intercept": return "%s's %s shoots down %s's %s!" % [_nm(e["to"]), flow.state.defs.item(e["defense"])["name"], _nm(e["from"]), flow.state.defs.item(e["carrier"])["name"]]
		"impact": return "IMPACT on %s city %d: %dM dead (%dM left)." % [_nm(e["to"]), e["city"] + 1, e["killed_m"], e["pop_after"]]
		"city_destroyed": return "%s city %d is a permanent crater (%s)." % [_nm(e["nation"]), e["city"] + 1, e["cause"]]
		"military_exercise": return "%s's %s hits a crater — a 'military exercise'." % [_nm(e["nation"]), e["kind"]]
		"wasted_carrier": return "%s wastes a readied %s." % [_nm(e["nation"]), flow.state.defs.item(e["item"])["name"]]
		"bomber_nullified": return "%s's bomber is nullified." % _nm(e["nation"])
		"propaganda": return "%s's propaganda lures %dM from %s city %d." % [_nm(e["from"]), e["migrated_m"], _nm(e["to"]), e["city"] + 1]
		"propaganda_fizzle": return "%s's propaganda campaign fizzles." % _nm(e["nation"])
		"backfire": return "%s's propaganda BACKFIRES!" % _nm(e["nation"])
		"disaster": return "%s hits %s city %d — %s." % [flow.state.defs.item(e["disaster"])["name"].to_upper(), _nm(e["nation"]), e["city"] + 1, _disaster_detail(e)]
		"warhead_falloff": return "%s's oversized warhead falls off before impact!" % _nm(e["from"])
		"stockpile_chain": return "%s's stockpile CHAIN-REACTS! Catastrophic for everyone!" % _nm(e["nation"])
		"chain_impact": return "Chain reaction hits %s city %d: %dM dead." % [_nm(e["nation"]), e["city"] + 1, e["killed_m"]]
		"final_strike": return "DYING %s fires a final %s at %s city %d!" % [_nm(e["from"]), flow.state.defs.item(e["warhead"])["nickname"], _nm(e["to"]), e["city"] + 1]
		"eliminated": return "☠ %s IS ELIMINATED. ☠" % _nm(e["nation"]).to_upper()
		"quirk": return _quirk_text(e)
		"dome_city": return "%s city %d becomes a DOMED CITY!" % [_nm(e["nation"]), e["city"] + 1]
		"pass": return "%s wastes time." % _nm(e["nation"])
		"invalid_action": return "%s fumbles their orders (%s)." % [_nm(e["nation"]), e["reason"]]
		"game_over": return "GAME OVER — %s" % ("NOBODY WINS. The Earth shatters." if e["winner"] == -1 else "%s WINS!" % _nm(e["winner"]).to_upper())
		_: return t


func _disaster_detail(e: Dictionary) -> String:
	if e.has("killed_m"):
		return "%dM dead" % e["killed_m"]
	if e.has("added_m"):
		return "+%dM" % e["added_m"]
	if e.has("moved_m"):
		return "%dM defect to %s" % [e["moved_m"], _nm(e["dest_nation"])]
	return "chaos"


func _quirk_text(e: Dictionary) -> String:
	match e["quirk"]:
		"family_crisis": return "%s has a family crisis (brother Bili again) — action cancelled!" % _nm(e["nation"])
		"attitude_reset": return "%s forgets everyone's attitude and starts negotiations anew." % _nm(e["nation"])
		"oversized_warhead": return "%s bolts a 100 MEGATON warhead onto the missile!" % _nm(e["nation"])
		"population_boom": return "%s has a population explosion: +%dM!" % [_nm(e["nation"]), e["added_m"]]
		_: return "%s: %s" % [_nm(e["nation"]), e["quirk"]]