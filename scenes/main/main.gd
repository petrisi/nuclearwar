extends Control
## Router: leader select -> [pass screen -> diplomacy]* -> monitor -> game over.
## Owns the NWFlow; scenes stay loosely coupled via signals.

const LeaderSelect := preload("res://scenes/leader_select/leader_select.tscn")
const Diplomacy := preload("res://scenes/diplomacy/diplomacy.tscn")
const Monitor := preload("res://scenes/monitor/monitor.tscn")
const GameOver := preload("res://scenes/game_over/game_over.tscn")

var flow := NWFlow.new()
var holder: Control
var current_scene: Control


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.09, 0.11)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	holder = Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(holder)
	show_leader_select()


func _swap(node: Control) -> void:
	for c in holder.get_children():
		c.queue_free()
	holder.add_child(node)
	current_scene = node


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
	match flow.phase:
		"pass":
			_show_pass()
		"planning":
			var d := Diplomacy.instantiate()
			d.setup(flow, flow.current)
			d.committed.connect(_on_committed)
			_swap(d)
		"resolution":
			var m := Monitor.instantiate()
			m.setup(flow)
			m.playback_done.connect(_on_playback_done)
			_swap(m)
		"game_over":
			var g := GameOver.instantiate()
			g.setup(flow)
			g.restart_requested.connect(show_leader_select)
			_swap(g)


func _show_pass() -> void:
	var n: Dictionary = flow.state.nations[flow.current]
	var name: String = flow.state.defs.leader(n["leader_id"])["screen_name"]
	var panel := Control.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	NWUi.panel(panel, Vector2.ZERO, Vector2(640, 400), NWUi.GRAY3, NWUi.GRAY5)
	var logo := NWUi.label(panel, Vector2(170, 16), Vector2(300, 30), "NUCLEAR WAR", NWUi.GRAY6, 20)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_color_override("font_outline_color", NWUi.BLACK)
	logo.add_theme_constant_override("outline_size", 3)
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