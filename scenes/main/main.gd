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


func _on_game_requested(leader_ids: Array, human_flags: Array, seed_v: int) -> void:
	flow = NWFlow.new()
	flow.start(leader_ids, human_flags, seed_v)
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
	var panel := VBoxContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_theme_constant_override("separation", 12)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.08)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(bg)
	var l1 := Label.new()
	l1.text = "PASS THE DEVICE TO"
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l1.add_theme_font_size_override("font_size", 14)
	panel.add_child(l1)
	var l2 := Label.new()
	l2.text = name.to_upper()
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l2.add_theme_font_size_override("font_size", 28)
	l2.add_theme_color_override("font_color", Color(0.2, 0.9, 0.3))
	panel.add_child(l2)
	var l3 := Label.new()
	l3.text = "Everyone else: look away! Plans are secret until the Global Monitor."
	l3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l3.add_theme_font_size_override("font_size", 10)
	l3.modulate = Color(1, 1, 1, 0.6)
	panel.add_child(l3)
	var btn := Button.new()
	btn.text = "I AM %s — READY" % name.to_upper()
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(_on_pass_ready)
	panel.add_child(btn)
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