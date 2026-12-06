extends SceneTree
## Headless flow tests. Run: godot --headless --path . -s tests/test_flow.gd

const Flow = preload("res://core/game_flow.gd")
const Resolver = preload("res://core/turn_resolver.gd")

var checks := 0
var failures: Array = []


func _init() -> void:
	test_hotseat_two_humans()
	test_all_ai_immediate_resolution()
	test_all_human_queue()
	test_dead_human_skipped()
	test_full_game_random_humans()
	test_attitudes_persist_through_flow()
	print("\n=== %d checks, %d failures ===" % [checks, failures.size()])
	for f in failures:
		print("FAIL: ", f)
	quit(1 if not failures.is_empty() else 0)


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)


func test_hotseat_two_humans() -> void:
	var f = Flow.new()
	f.start(["raygun", "castro", "mao", "farmer", "ghanji"], [true, true, false, false, false], 99)
	ok(f.phase == "pass" and f.current == 0, "flow: first human gets pass screen")
	f.ready_to_plan()
	ok(f.phase == "planning", "flow: planning phase")
	f.submit({"type": "build", "item": "w10"})
	ok(f.phase == "pass" and f.current == 1, "flow: pass screen for second human")
	ok(f.humans_left_to_plan() == 1, "flow: queue shrinks")
	f.ready_to_plan()
	f.submit({"type": "pass"})
	ok(f.phase == "resolution" and not f.last_events.is_empty(), "flow: resolution with events")
	ok(f.pending.size() == 5, "flow: AI filled the other 3 nations")
	f.finish_resolution()
	ok(f.phase == "pass" and f.state.turn == 2, "flow: turn 2 begins")


func test_all_ai_immediate_resolution() -> void:
	var f = Flow.new()
	f.start(["raygun", "castro", "mao", "farmer", "ghanji"], [false, false, false, false, false], 5)
	ok(f.phase == "resolution", "flow: all-AI resolves immediately")
	f.finish_resolution()
	# start() already resolved turn 1 (no humans to plan), so this is turn 3.
	ok(f.phase == "resolution" and f.state.turn == 3, "flow: all-AI keeps resolving")


func test_all_human_queue() -> void:
	var f = Flow.new()
	f.start(["raygun", "castro", "mao", "farmer", "ghanji"], [true, true, true, true, true], 7)
	var order: Array = []
	for i in 5:
		ok(f.phase == "pass", "flow: 5-human pass screen %d" % i)
		order.append(f.current)
		f.ready_to_plan()
		f.submit({"type": "pass"})
	ok(order == [0, 1, 2, 3, 4], "flow: humans plan in index order")
	ok(f.phase == "resolution", "flow: resolution after last human")


func test_dead_human_skipped() -> void:
	var f = Flow.new()
	f.start(["raygun", "castro", "mao", "farmer", "ghanji"], [true, true, false, false, false], 11)
	f.state.nations[0]["alive"] = false
	f.state.nations[0]["cities"] = [0, 0, 0, 0, 0]
	f.begin_turn()
	ok(f.current == 1, "flow: dead human skipped in queue")


func test_full_game_random_humans() -> void:
	for g in 5:
		var f = Flow.new()
		f.start(["raygun", "castro", "khadaffy", "mao", "ghanji"], [true, true, false, false, false], 500 + g)
		var steps := 0
		while f.phase != "game_over" and steps < 3000:
			steps += 1
			match f.phase:
				"pass":
					f.ready_to_plan()
				"planning":
					f.submit({"type": "build", "item": "w10"})
				"resolution":
					f.finish_resolution()
		ok(f.phase == "game_over", "flow: full game %d reaches game_over" % g)
		ok(f.state.winner >= -1 and f.state.winner < 5, "flow: valid winner %d" % f.state.winner)


func test_attitudes_persist_through_flow() -> void:
	var f = Flow.new()
	f.start(["raygun", "castro", "mao", "farmer", "ghanji"], [true, false, false, false, false], 21)
	ok(f.phase == "planning", "flow: single human skips pass screen")
	f.state.diplomacy.set_face(0, 1, 4)  # benevolent toward Castro
	f.submit({"type": "pass"})
	f.finish_resolution()
	ok(f.state.diplomacy.attitude[0][1] == 4, "flow: displayed face persists")