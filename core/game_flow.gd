class_name NWFlow
extends RefCounted
## Game flow controller (pure logic, UI-agnostic). Phases:
##   setup -> [pass -> planning]* -> resolution -> (pass... | game_over)
## Hotseat: living humans plan sequentially in nation-index order with a pass-the-device
## screen between them; AI nations' actions are generated at resolution time.

var state: NWState
var phase: String = "setup"
var pending: Dictionary = {}
var current: int = -1          ## nation idx currently planning (or -1)
var last_events: Array = []
var _queue: Array = []


func start(leader_ids: Array, human_flags: Array, seed_v: int) -> void:
	state = NWState.new_game(NWDefs.load_all(), seed_v, leader_ids, human_flags)
	begin_turn()


func begin_turn() -> void:
	pending.clear()
	_queue = []
	var total_humans := 0
	for n in state.nations:
		if n["is_human"]:
			total_humans += 1
	for i in state.living_nations():
		if state.nations[i]["is_human"]:
			_queue.append(i)
	if _queue.is_empty():
		_resolve()
	else:
		current = _queue[0]
		# Pass-the-device privacy screen only matters with 2+ humans.
		phase = "pass" if total_humans > 1 else "planning"


func ready_to_plan() -> void:
	assert(phase == "pass")
	phase = "planning"


func submit(action: Dictionary) -> void:
	assert(phase == "planning")
	pending[current] = action
	_queue.pop_front()
	if _queue.is_empty():
		_resolve()
	else:
		current = _queue[0]
		phase = "pass"


func _resolve() -> void:
	for i in state.living_nations():
		if not pending.has(i):
			pending[i] = NWRandomAI.choose(state, i)  # PLACEHOLDER until step 2b
	last_events = NWResolver.resolve_turn(state, pending)
	current = -1
	phase = "resolution"


func finish_resolution() -> void:
	assert(phase == "resolution")
	if state.game_over:
		phase = "game_over"
	else:
		begin_turn()


func humans_left_to_plan() -> int:
	return _queue.size()