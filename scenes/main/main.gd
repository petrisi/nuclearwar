extends Control
## Router: leader select -> [pass screen -> diplomacy]* -> monitor -> game over.
## Owns the NWFlow; scenes stay loosely coupled via signals.

const LeaderSelect := preload("res://scenes/leader_select/leader_select.tscn")
const Diplomacy := preload("res://scenes/diplomacy/diplomacy.tscn")
const Monitor := preload("res://scenes/monitor/monitor.tscn")
const GameOver := preload("res://scenes/game_over/game_over.tscn")
const Bezel := preload("res://scenes/bezel.gd")
const GAME := Vector2(640, 400)

var flow := NWFlow.new()
var holder: Control
var bezel: Control
var current_scene: Control
var autoplay := false
var shot_dir := ""
var shot_idx := 0
var pending_shot := false
var shot_wait := 0


func _ready() -> void:
	get_tree().quit_on_go_back = false  # Android back: we show a quit-confirm instead
	bezel = Bezel.new()
	bezel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bezel)
	holder = Control.new()
	holder.clip_contents = true
	add_child(holder)
	resized.connect(_layout)
	_layout()
	for a in OS.get_cmdline_user_args():
		if a == "autoplay":
			autoplay = true
		elif a.begins_with("shotdir="):
			shot_dir = a.substr(8)
	if autoplay:
		# Demo / exported-build selftest: two hotseat humans on autopilot + three AIs.
		_on_game_requested(["raygun", "satcher", "castro", "khadaffy", "ghanji"],
			[true, true, false, false, false], 42)
	else:
		show_leader_select()
		if "tutorial" in OS.get_cmdline_user_args():
			current_scene.open_tutorial()


func _process(_dt: float) -> void:
	if pending_shot:
		pending_shot = false
		shot_wait = 2  # let the new scene draw before grabbing the viewport
	elif shot_wait > 0:
		shot_wait -= 1
		if shot_wait == 0:
			var img := get_viewport().get_texture().get_image()
			if img != null and not img.is_empty():
				var corner := img.get_pixel(8, 8)
				if corner == Color(0, 0, 0, 0) or corner == Color(0, 0, 0, 1):
					shot_wait = 1  # viewport not drawn yet (shader compile); retry
				else:
					img.save_png("%s/phase_%02d.png" % [shot_dir, shot_idx])
					shot_idx += 1


func _layout() -> void:
	# Center the fixed 640x400 console; the bezel paints whatever margin the
	# device aspect ratio leaves around it (mobile "expand" stretch).
	holder.size = GAME
	holder.position = ((size - GAME) / 2.0).floor()
	bezel.game_rect = Rect2(holder.position, GAME)
	bezel.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_confirm_quit()


func _confirm_quit() -> void:
	if has_node("QuitDialog"):
		return
	var d := ConfirmationDialog.new()
	d.name = "QuitDialog"
	d.title = "Quit Nuclear War?"
	d.dialog_text = "Quit to Android? The current game will be lost."
	d.ok_button_text = "QUIT"
	d.cancel_button_text = "KEEP PLAYING"
	d.min_size = Vector2i(380, 110)
	d.add_theme_font_size_override("font_size", 13)
	d.confirmed.connect(func(): get_tree().quit())
	add_child(d)
	d.popup_centered()


func _swap(node: Control) -> void:
	for c in holder.get_children():
		c.queue_free()
	holder.add_child(node)
	current_scene = node
	if shot_dir != "":
		pending_shot = true


func show_leader_select() -> void:
	flow = NWFlow.new()
	var ls := LeaderSelect.instantiate()
	ls.game_requested.connect(_on_game_requested)
	_swap(ls)
	NWAudio.music(true)


func _on_game_requested(leader_ids: Array, human_flags: Array, seed_v: int) -> void:
	flow = NWFlow.new()
	flow.start(leader_ids, human_flags, seed_v)
	NWAudio.music(false)
	_next_phase()


func _next_phase() -> void:
	if autoplay:
		print("PHASE %s turn=%d" % [flow.phase, flow.state.turn])
	match flow.phase:
		"pass":
			_show_pass()
			if autoplay:
				get_tree().create_timer(0.15).timeout.connect(_auto_pass)
		"planning":
			var d := Diplomacy.instantiate()
			d.setup(flow, flow.current)
			d.committed.connect(_on_committed)
			_swap(d)
			if autoplay:
				get_tree().create_timer(0.25).timeout.connect(_auto_plan)
		"resolution":
			var m := Monitor.instantiate()
			m.setup(flow)
			if autoplay:
				m.speed = 0.02
				m.auto_continue = true
			m.playback_done.connect(_on_playback_done)
			_swap(m)
		"game_over":
			var g := GameOver.instantiate()
			g.setup(flow)
			if autoplay:
				print("AUTOPLAY DONE turn=%d winner=%d" % [flow.state.turn, flow.state.winner])
				get_tree().create_timer(0.5).timeout.connect(_autoplay_quit)
			else:
				g.restart_requested.connect(show_leader_select)
			_swap(g)


func _autoplay_quit() -> void:
	NWAudio.stop_all()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()


func _auto_pass() -> void:
	if flow.phase == "pass":
		_on_pass_ready()


func _auto_plan() -> void:
	if flow.phase == "planning":
		var a = NWAI.choose(flow.state, flow.current)
		_on_committed(a if a != null else {"type": "pass"})


func _show_pass() -> void:
	var n: Dictionary = flow.state.nations[flow.current]
	var name: String = flow.state.defs.leader(n["leader_id"])["screen_name"]
	var panel := Control.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	NWUi.panel(panel, Vector2.ZERO, Vector2(640, 400), NWUi.GRAY3, NWUi.GRAY5)
	var logo := TextureRect.new()
	logo.position = Vector2(188, 14)
	logo.size = Vector2(264, 32)
	logo.texture = NWUi.tex("logo")
	panel.add_child(logo)
	NWUi.portrait(panel, Vector2(240, 60), Vector2(160, 128), n["leader_id"])
	var l1 := NWUi.label(panel, Vector2(60, 200), Vector2(520, 16), "PASS THE DEVICE TO", NWUi.CREAM, 12)
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var l2 := NWUi.label(panel, Vector2(60, 220), Vector2(520, 32), name.to_upper(), NWUi.YELLOW, 26)
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var l3 := NWUi.label(panel, Vector2(60, 260), Vector2(520, 14),
		"Everyone else: look away! Plans are secret until the Global Monitor.", NWUi.CREAM, 9)
	l3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var quotes: Dictionary = {}
	var qf := FileAccess.open("res://data/catchphrases.json", FileAccess.READ)
	if qf:
		quotes = JSON.parse_string(qf.get_as_text())
	var lines: Array = quotes.get(n["leader_id"], ["..."])
	var l4 := NWUi.label(panel, Vector2(80, 278), Vector2(480, 14),
		"\"%s\"" % lines[randi() % lines.size()], NWUi.GRAY6, 9)
	l4.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var btn := NWUi.button(panel, Vector2(200, 300), Vector2(240, 30), "I AM %s — READY" % name.to_upper(), 11)
	btn.pressed.connect(_on_pass_ready)
	_swap(panel)


func _on_pass_ready() -> void:
	flow.ready_to_plan()
	_next_phase()


func _on_committed(action: Dictionary) -> void:
	flow.submit(action)
	_next_phase()


func _on_playback_done() -> void:
	flow.finish_resolution()
	_next_phase()