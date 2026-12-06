extends SceneTree
## AI personality tests. Run: godot --headless --path . -s tests/test_ai.gd

const Defs = preload("res://core/defs.gd")
const State = preload("res://core/game_state.gd")
const Resolver = preload("res://core/turn_resolver.gd")
const AI = preload("res://core/ai.gd")

var checks := 0
var failures: Array = []


func _init() -> void:
	test_ghanji_never_launches()
	test_warmonger_outlaunches_pacifist()
	test_pacifist_outpropagandas_warmonger()
	test_liar_smiles_at_victim()
	test_chaotic_varies_targets()
	test_standard_mirror_faces()
	test_cornered_pacifist()
	test_defense_when_threatened()
	test_legality_and_determinism()
	print("\n=== %d checks, %d failures ===" % [checks, failures.size()])
	for f in failures:
		print("FAIL: ", f)
	quit(1 if not failures.is_empty() else 0)


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)


func make_game(seed_v: int, leaders: Array, ai_override: Dictionary = {}) -> State:
	var defs = Defs.load_all()
	for pers in ai_override:
		for k in ai_override[pers]:
			defs.ai["personalities"][pers][k] = ai_override[pers][k]
	var humans: Array = []
	for i in leaders.size():
		humans.append(false)
	return State.new_game(defs, seed_v, leaders, humans)


func run_game(s: State, max_turns: int = 250) -> Array:
	var all: Array = []
	while not s.game_over and s.turn <= max_turns:
		var acts := {}
		for i in s.living_nations():
			acts[i] = AI.choose(s, i)
		all.append_array(Resolver.resolve_turn(s, acts))
	return all


func count_by_personality(s: State, events: Array, type: String) -> Dictionary:
	var out := {}
	for e in events:
		if e["type"] == type and e.has("from"):
			var pers := s.personality(s.nations[e["from"]])
			out[pers] = int(out.get(pers, 0)) + 1
	return out


func test_ghanji_never_launches() -> void:
	var launches := 0
	for g in 20:
		var s = make_game(300 + g, ["ghanji", "raygun", "castro", "khadaffy", "tricky_dick"])
		var ev = run_game(s)
		for e in ev:
			if e["type"] in ["launch", "final_strike"] and e["from"] == 0:
				launches += 1
	ok(launches == 0, "ghanji: never launches nukes (got %d)" % launches)


func test_warmonger_outlaunches_pacifist() -> void:
	var warm := 0
	var paci := 0
	for g in 40:
		var s = make_game(400 + g, ["raygun", "farmer", "castro", "khadaffy", "tricky_dick"])
		var ev = run_game(s)
		var c = count_by_personality(s, ev, "launch")
		warm += int(c.get("warmonger", 0))
		paci += int(c.get("pacifist", 0))
	ok(warm > paci, "warmonger launches more (%d vs %d)" % [warm, paci])


func test_pacifist_outpropagandas_warmonger() -> void:
	var warm := 0
	var paci := 0
	for g in 40:
		var s = make_game(500 + g, ["raygun", "farmer", "castro", "khadaffy", "tricky_dick"])
		var ev = run_game(s)
		var c = count_by_personality(s, ev, "propaganda")
		warm += int(c.get("warmonger", 0))
		paci += int(c.get("pacifist", 0))
	ok(paci > warm, "pacifist propaganda more (%d vs %d)" % [paci, warm])


func test_liar_smiles_at_victim() -> void:
	# Gorbecheef's false_friend quirk guarantees a benevolent face at his victim.
	var s = make_game(600, ["gorbecheef", "castro", "mao", "farmer", "ghanji"], {"liar": {"launch": 1.0}})
	s.stock_add(s.nations[0], "w10")
	s.nations[0]["readied"] = {"kind": "missile", "item_id": "carnage", "loaded_mt": 0, "warheads": []}
	var act = AI.choose(s, 0)
	ok(act["type"] == "load", "liar: launches when readied")
	ok(int(s.diplomacy.attitude[0][act["target_nation"]]) >= 3, "liar: smiles at victim (face %d)" % int(s.diplomacy.attitude[0][act["target_nation"]]))


func test_chaotic_varies_targets() -> void:
	var s = make_game(601, ["khadaffy", "castro", "mao", "farmer", "ghanji"], {"chaotic": {"launch": 1.0}})
	for j in range(1, 5):
		s.diplomacy.affinity[0][j] = 80  # loves everyone... still attacks at random
	s.stock_add(s.nations[0], "w10", 50)
	var targets := {}
	for t in 50:
		s.nations[0]["readied"] = {"kind": "missile", "item_id": "carnage", "loaded_mt": 0, "warheads": []}
		var act = AI.choose(s, 0)
		if act["type"] == "load":
			targets[act["target_nation"]] = true
	ok(targets.size() >= 3, "chaotic: attacks various friends (%d distinct targets)" % targets.size())


func test_standard_mirror_faces() -> void:
	var s = make_game(602, ["castro", "raygun", "mao", "farmer", "ghanji"])
	s.diplomacy.affinity[0][1] = 90
	s.diplomacy.affinity[0][2] = 10
	AI.choose(s, 0)
	ok(int(s.diplomacy.attitude[0][1]) == 4, "standard: benevolent to friend")
	ok(int(s.diplomacy.attitude[0][2]) == 0, "standard: hostile to hated")


func test_cornered_pacifist() -> void:
	var s = make_game(603, ["farmer", "castro", "mao", "raygun", "ghanji"], {"pacifist": {"launch": 1.0, "propaganda": 0.0, "build": 0.0, "defense": 0.0}})
	s.stock_add(s.nations[0], "w10")
	s.nations[0]["readied"] = {"kind": "missile", "item_id": "carnage", "loaded_mt": 0, "warheads": []}
	var act = AI.choose(s, 0)
	ok(act["type"] != "load", "pacifist: hesitates at full strength")
	s.nations[0]["cities"] = [2, 2, 0, 0, 0]
	s.nations[0]["readied"] = {"kind": "missile", "item_id": "carnage", "loaded_mt": 0, "warheads": []}
	act = AI.choose(s, 0)
	ok(act["type"] == "load", "pacifist: cornered -> nukes")


func test_defense_when_threatened() -> void:
	var s = make_game(604, ["castro", "raygun", "mao", "farmer", "ghanji"],
		{"standard": {"defense": 1.0, "propaganda": 0.0, "build": 0.0}})
	s.stock_add(s.nations[0], "peacekeeper")
	s.nations[1]["readied"] = {"kind": "missile", "item_id": "carnage", "loaded_mt": 0, "warheads": []}
	var act = AI.choose(s, 0)
	ok(act["type"] == "defense" and act["item"] == "peacekeeper", "standard: defends when threatened")


func test_legality_and_determinism() -> void:
	var sets := [
		["raygun", "castro", "ghanji", "tricky_dick", "khadaffy"],
		["satcher", "mao", "farmer", "gorbecheef", "kookamamie"],
	]
	var invalid := 0
	for g in 30:
		var s = make_game(700 + g, sets[g % 2])
		var ev = run_game(s)
		for e in ev:
			if e["type"] == "invalid_action":
				invalid += 1
	ok(invalid == 0, "ai: all actions legal (%d invalid)" % invalid)
	var runs: Array = []
	for r in 2:
		var s = make_game(777, sets[0])
		var ev = run_game(s, 60)
		runs.append(JSON.stringify({"ev": ev, "state": s.to_dict()}))
	ok(runs[0] == runs[1], "ai: deterministic replays")