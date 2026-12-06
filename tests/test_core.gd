extends SceneTree
## Headless core tests. Run:  godot --headless --path . -s tests/test_core.gd
## Exit code 0 = all pass. No engine nodes involved — core is pure logic.

const Defs = preload("res://core/defs.gd")
const State = preload("res://core/game_state.gd")
const Resolver = preload("res://core/turn_resolver.gd")
const Rng = preload("res://core/rng.gd")

var checks := 0
var failures: Array = []


func _init() -> void:
	test_defs()
	test_new_game()
	test_build_chance_formula()
	test_build_and_stockpile_penalty()
	test_strike_flow()
	test_defenses()
	test_bomber_multirun_and_nullify()
	test_wasted_missile()
	test_propaganda_success()
	test_propaganda_backfire()
	test_military_exercise()
	test_final_strike()
	test_all_dead_nobody_wins()
	test_betrayal_mirror()
	test_affinity_decay()
	test_farmer_crisis()
	test_khadaffy_oversize()
	test_dome_city()
	test_hotseat_five_humans()
	test_determinism()
	test_fuzz_random_games()
	print("\n=== %d checks, %d failures ===" % [checks, failures.size()])
	for f in failures:
		print("FAIL: ", f)
	quit(1 if not failures.is_empty() else 0)


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)


func make_game(seed_v: int = 42, leaders: Array = ["raygun", "castro", "mao", "farmer", "ghanji"],
		humans: Array = [true, false, false, false, false], tune: Dictionary = {}) -> State:
	var defs = Defs.load_all()
	for k in tune:
		defs.tuning[k] = tune[k]
	return State.new_game(defs, seed_v, leaders, humans)


func types(events: Array) -> Array:
	return events.map(func(e): return e["type"])


func find(events: Array, type: String) -> Array:
	return events.filter(func(e): return e["type"] == type)


func give(s: State, i: int, item: String, count: int = 1) -> void:
	s.stock_add(s.nations[i], item, count)


# --- tests ---------------------------------------------------------------

func test_defs() -> void:
	var d = Defs.load_all()
	ok(d.leaders.size() == 10, "defs: 10 leaders")
	ok(d.warheads.size() == 4 and d.missiles.size() == 4, "defs: 4+4 warheads/missiles")
	ok(d.bombers.size() == 2 and d.defenses.size() == 2, "defs: 2+2 bombers/defenses")
	ok(d.disasters.size() == 9, "defs: 9 disasters")
	ok(d.kind_of("pacifier") == "missile" and d.kind_of("gr2") == "bomber", "defs: kind_of")
	ok(d.item("w100")["nickname"] == "Buster", "defs: lookup")
	ok(d.leader("ghanji")["parody_of"] == "Mahatma Gandhi", "defs: ghanji = Gandhi")


func test_new_game() -> void:
	var s = make_game()
	ok(s.nations.size() == 5, "new: 5 nations")
	for n in s.nations:
		ok(n["cities"].size() == 5 and s.total_pop(n) == 25, "new: 5 cities x 5M")
	ok(s.diplomacy.affinity[0][1] == 50 and s.diplomacy.attitude[0][1] == 2, "new: neutral")


func test_build_chance_formula() -> void:
	var d = Defs.load_all()
	var full = Resolver.build_chance(d, 5, 1)
	var one = Resolver.build_chance(d, 1, 1)
	var big = Resolver.build_chance(d, 5, 4)
	ok(full > one, "build: fewer cities -> lower chance")
	ok(big < full, "build: higher tier -> lower chance")
	ok(Resolver.build_chance(d, 0, 1) >= d.tf("build_min_chance"), "build: floor clamp")


func test_build_and_stockpile_penalty() -> void:
	var s = make_game(1, ["raygun", "castro", "mao", "farmer", "ghanji"], [true, false, false, false, false],
		{"build_base_chance": 1.0, "build_max_chance": 1.0, "farmer_crisis_chance": 0.0, "aff_decay_per_turn": 0})
	var ev = Resolver.resolve_turn(s, {0: {"type": "build", "item": "carnage"}})
	ok(find(ev, "build_ok").size() == 1 and s.stock_count(s.nations[0], "carnage") == 1, "build: success")
	ev = Resolver.resolve_turn(s, {0: {"type": "build", "item": "w10"}})
	ok(find(ev, "stockpile_distrust").size() == 1, "build: 2x build -> stockpile distrust")
	ok(s.diplomacy.affinity[1][0] == 45, "build: others -5 (got %d)" % s.diplomacy.affinity[1][0])
	s.defs.tuning["build_base_chance"] = 0.0
	s.defs.tuning["build_min_chance"] = 0.0
	ev = Resolver.resolve_turn(s, {0: {"type": "build", "item": "w10"}})
	ok(find(ev, "build_fail").size() == 1, "build: failure possible")


func test_strike_flow() -> void:
	var s = make_game(2, ["raygun", "castro", "mao", "farmer", "ghanji"], [true, false, false, false, false],
		{"damage_min_mult": 1.0, "damage_max_mult": 1.0, "aff_decay_per_turn": 0})
	give(s, 0, "carnage")
	give(s, 0, "w10")
	var ev = Resolver.resolve_turn(s, {0: {"type": "ready", "item": "carnage"}})
	ok(find(ev, "ready").size() == 1 and s.nations[0]["readied"]["item_id"] == "carnage", "strike: ready")
	ev = Resolver.resolve_turn(s, {0: {"type": "load", "item": "w10", "target_nation": 1, "target_city": 0}})
	ok(find(ev, "launch").size() == 1, "strike: launch")
	var impacts = find(ev, "impact")
	ok(impacts.size() == 1 and impacts[0]["killed_m"] == 2, "strike: base kill 2M at mult 1")
	ok(s.nations[1]["cities"][0] == 3, "strike: target city 5->3")
	ok(s.nations[0]["readied"].is_empty() and s.stock_count(s.nations[0], "carnage") == 0, "strike: missile consumed")


func test_defenses() -> void:
	# MANUAL: a defense intercepts during the turn it is deployed — so it must be
	# deployed on the SAME turn the enemy's warhead arrives (predict the attack).
	var s = make_game(3, ["raygun", "castro", "mao", "farmer", "ghanji"], [true, false, false, false, false],
		{"damage_min_mult": 1.0, "damage_max_mult": 1.0, "aff_decay_per_turn": 0})
	give(s, 0, "carnage")
	give(s, 0, "w10")
	give(s, 1, "laser_net")
	Resolver.resolve_turn(s, {0: {"type": "ready", "item": "carnage"}})
	var ev = Resolver.resolve_turn(s, {
		0: {"type": "load", "item": "w10", "target_nation": 1, "target_city": 0},
		1: {"type": "defense", "item": "laser_net"}})
	ok(find(ev, "intercept").size() == 1 and find(ev, "impact").is_empty(), "defense: laser stops missile")
	ok(s.nations[1]["cities"][0] == 5, "defense: no damage")
	# Bomber gets through Laser Net...
	give(s, 0, "np1")
	give(s, 0, "w10")
	give(s, 1, "laser_net")
	Resolver.resolve_turn(s, {0: {"type": "ready", "item": "np1"}})
	ev = Resolver.resolve_turn(s, {
		0: {"type": "load", "item": "w10", "target_nation": 1, "target_city": 0},
		1: {"type": "defense", "item": "laser_net"}})
	ok(find(ev, "impact").size() == 1, "defense: laser does NOT stop bomber")
	# ...but Peacekeeper does.
	give(s, 0, "np1")
	give(s, 0, "w10")
	give(s, 1, "peacekeeper")
	Resolver.resolve_turn(s, {0: {"type": "ready", "item": "np1"}})
	ev = Resolver.resolve_turn(s, {
		0: {"type": "load", "item": "w10", "target_nation": 1, "target_city": 0},
		1: {"type": "defense", "item": "peacekeeper"}})
	ok(find(ev, "intercept").size() == 1, "defense: peacekeeper stops bomber")


func test_bomber_multirun_and_nullify() -> void:
	var s = make_game(4, ["raygun", "castro", "mao", "farmer", "ghanji"], [true, false, false, false, false],
		{"damage_min_mult": 1.0, "damage_max_mult": 1.0})
	give(s, 0, "gr2")
	for w in ["w50", "w20", "w20", "w10"]:
		give(s, 0, w)
	Resolver.resolve_turn(s, {0: {"type": "ready", "item": "gr2"}})
	var loads := 0
	for w in ["w50", "w20", "w20", "w10"]:
		var ev = Resolver.resolve_turn(s, {0: {"type": "load", "item": w, "target_nation": 1, "target_city": 1}})
		loads += find(ev, "launch").size()
	ok(loads == 4, "bomber: 4 bombing runs (got %d)" % loads)
	ok(s.nations[0]["readied"].is_empty(), "bomber: nullified at capacity")
	ok(s.stock_count(s.nations[0], "gr2") == 0, "bomber: gone from arsenal")
	# Non-warhead action nullifies a deployed bomber.
	give(s, 0, "np1")
	give(s, 0, "w10")
	give(s, 0, "carnage")
	Resolver.resolve_turn(s, {0: {"type": "ready", "item": "np1"}})
	Resolver.resolve_turn(s, {0: {"type": "load", "item": "w10", "target_nation": 1, "target_city": 2}})
	var ev = Resolver.resolve_turn(s, {0: {"type": "build", "item": "carnage"}})
	ok(find(ev, "bomber_nullified").size() == 1 and s.nations[0]["readied"].is_empty(), "bomber: non-warhead action nullifies")


func test_wasted_missile() -> void:
	var s = make_game(5)
	give(s, 0, "carnage")
	give(s, 0, "w10")
	Resolver.resolve_turn(s, {0: {"type": "ready", "item": "carnage"}})
	var ev = Resolver.resolve_turn(s, {0: {"type": "build", "item": "w10"}})
	ok(find(ev, "wasted_carrier").size() == 1 and s.nations[0]["readied"].is_empty(), "wasted: readied missile lost on other action")


func test_propaganda_success() -> void:
	var s = make_game(6, ["raygun", "castro", "mao", "farmer", "ghanji"], [true, false, false, false, false],
		{"propaganda_success_chance": 1.0, "propaganda_backfire_chance": 0.0,
		 "propaganda_min_m": 3, "propaganda_max_m": 3, "aff_decay_per_turn": 0})
	var ev = Resolver.resolve_turn(s, {0: {"type": "propaganda", "target_nation": 1, "target_city": 0}})
	var p = find(ev, "propaganda")
	ok(p.size() == 1 and p[0]["migrated_m"] == 3, "propaganda: 3M migrate")
	ok(s.nations[1]["cities"][0] == 2 and s.total_pop(s.nations[0]) == 28, "propaganda: populations moved")
	ok(s.diplomacy.affinity[1][0] == 40, "propaganda: target annoyed (-10)")
	# Ghanji boost: 3 * 1.5 = 4.5 -> 5 (rounded), capped by city pop.
	var s2 = make_game(7, ["ghanji", "castro", "mao", "farmer", "raygun"], [true, false, false, false, false],
		{"propaganda_success_chance": 1.0, "propaganda_backfire_chance": 0.0,
		 "propaganda_min_m": 3, "propaganda_max_m": 3, "aff_decay_per_turn": 0})
	ev = Resolver.resolve_turn(s2, {0: {"type": "propaganda", "target_nation": 1, "target_city": 0}})
	ok(find(ev, "propaganda")[0]["migrated_m"] == 5, "propaganda: ghanji 1.5x boost")
	# Draining a city to zero craters it.
	var s3 = make_game(8, ["raygun", "castro", "mao", "farmer", "ghanji"], [true, false, false, false, false],
		{"propaganda_success_chance": 1.0, "propaganda_backfire_chance": 0.0,
		 "propaganda_min_m": 10, "propaganda_max_m": 10})
	ev = Resolver.resolve_turn(s3, {0: {"type": "propaganda", "target_nation": 1, "target_city": 0}})
	ok(find(ev, "city_destroyed").size() == 1 and s3.nations[1]["cities"][0] == 0, "propaganda: drained city craters")


func test_propaganda_backfire() -> void:
	var s = make_game(9, ["raygun", "castro", "mao", "farmer", "ghanji"], [true, false, false, false, false],
		{"propaganda_success_chance": 0.0, "propaganda_backfire_chance": 1.0})
	var ev = Resolver.resolve_turn(s, {0: {"type": "propaganda", "target_nation": 1, "target_city": 0}})
	ok(find(ev, "backfire").size() == 1, "propaganda: backfire event")
	ok(find(ev, "disaster").size() == 1, "propaganda: backfire triggers a disaster")


func test_military_exercise() -> void:
	var s = make_game(10, ["raygun", "castro", "mao", "farmer", "ghanji"], [true, false, false, false, false],
		{"damage_min_mult": 1.0, "damage_max_mult": 1.0})
	for i in [0, 1]:
		give(s, i, "pacifier")
		give(s, i, "w100")
	Resolver.resolve_turn(s, {0: {"type": "ready", "item": "pacifier"}, 1: {"type": "ready", "item": "pacifier"}})
	var ev = Resolver.resolve_turn(s, {
		0: {"type": "load", "item": "w100", "target_nation": 2, "target_city": 0},
		1: {"type": "load", "item": "w100", "target_nation": 2, "target_city": 0}})
	ok(find(ev, "impact").size() == 1, "exercise: first strike hits")
	ok(find(ev, "military_exercise").size() == 1, "exercise: second strike wasted")


func test_final_strike() -> void:
	var s = make_game(11, ["raygun", "castro", "mao", "farmer", "ghanji"], [true, false, false, false, false],
		{"damage_min_mult": 1.0, "damage_max_mult": 1.0,
		 "raygun_reset_chance": 0.0, "mao_boom_chance": 0.0, "farmer_crisis_chance": 0.0})
	s.nations[0]["cities"] = [1, 0, 0, 0, 0]
	give(s, 0, "pacifier", 2)
	give(s, 0, "w100", 2)
	give(s, 1, "carnage")
	give(s, 1, "w10")
	s.diplomacy.affinity[0][1] = 10  # most hated
	s.diplomacy.affinity[0][2] = 20
	Resolver.resolve_turn(s, {1: {"type": "ready", "item": "carnage"}})
	var ev = Resolver.resolve_turn(s, {1: {"type": "load", "item": "w10", "target_nation": 0, "target_city": 0}})
	ok(find(ev, "eliminated").size() == 1 and not s.nations[0]["alive"], "final: nation eliminated")
	var fs = find(ev, "final_strike")
	ok(fs.size() == 2, "final: 2 combos -> 2 targets (got %d)" % fs.size())
	ok(fs[0]["to"] == 1 and fs[1]["to"] == 2, "final: most-hated first")
	ok(s.nations[3]["cities"][0] == 5 and s.nations[4]["cities"][0] == 5, "final: others untouched")


func test_all_dead_nobody_wins() -> void:
	var s = make_game(12, ["raygun", "castro"], [true, false],
		{"damage_min_mult": 1.0, "damage_max_mult": 1.0})
	for i in [0, 1]:
		s.nations[i]["cities"] = [1, 0, 0, 0, 0]
		give(s, i, "pacifier")
		give(s, i, "w10")
	Resolver.resolve_turn(s, {0: {"type": "ready", "item": "pacifier"}, 1: {"type": "ready", "item": "pacifier"}})
	var ev = Resolver.resolve_turn(s, {
		0: {"type": "load", "item": "w10", "target_nation": 1, "target_city": 0},
		1: {"type": "load", "item": "w10", "target_nation": 0, "target_city": 0}})
	ok(s.game_over and s.winner == -1, "all dead: nobody wins")
	ok(find(ev, "game_over").size() == 1, "all dead: game_over event")


func test_affinity_decay() -> void:
	# ASSUMPTION knob: grudges cool toward 50 each turn (keeps coalitions from being permanent).
	var s = make_game(21, ["raygun", "castro", "mao", "farmer", "ghanji"], [true, false, false, false, false],
		{"aff_decay_per_turn": 3, "aff_waste_time_delta": 0, "face_reactions": {}})
	s.diplomacy.affinity[1][0] = 20
	s.diplomacy.affinity[0][1] = 90
	Resolver.resolve_turn(s, {0: {"type": "pass"}})
	ok(s.diplomacy.affinity[1][0] == 23, "decay: hate 20 -> 23 (got %d)" % s.diplomacy.affinity[1][0])
	ok(s.diplomacy.affinity[0][1] == 87, "decay: love 90 -> 87 (got %d)" % s.diplomacy.affinity[0][1])
	s.diplomacy.affinity[1][0] = 50
	Resolver.resolve_turn(s, {0: {"type": "pass"}})
	ok(s.diplomacy.affinity[1][0] == 50, "decay: neutral stays neutral")


func test_betrayal_mirror() -> void:
	var s = make_game(13, ["raygun", "castro", "mao", "farmer", "ghanji"], [true, false, false, false, false],
		{"damage_min_mult": 1.0, "damage_max_mult": 1.0, "aff_decay_per_turn": 0})
	give(s, 0, "carnage")
	give(s, 0, "w10")
	s.diplomacy.affinity[1][0] = 90
	Resolver.resolve_turn(s, {0: {"type": "ready", "item": "carnage"}})
	Resolver.resolve_turn(s, {0: {"type": "load", "item": "w10", "target_nation": 1, "target_city": 0}})
	ok(s.diplomacy.affinity[1][0] == 10, "betrayal: love 90 mirrors to hate 10 (got %d)" % s.diplomacy.affinity[1][0])


func test_farmer_crisis() -> void:
	var s = make_game(14, ["farmer", "castro", "mao", "raygun", "ghanji"], [true, false, false, false, false],
		{"farmer_crisis_chance": 1.0, "build_base_chance": 1.0,
		 "raygun_reset_chance": 0.0, "mao_boom_chance": 0.0})
	var ev = Resolver.resolve_turn(s, {0: {"type": "build", "item": "carnage"}})
	var q = find(ev, "quirk")
	ok(q.size() == 1 and q[0]["quirk"] == "family_crisis", "farmer: crisis event")
	ok(s.stock_count(s.nations[0], "carnage") == 0 and find(ev, "pass").filter(func(e): return e["nation"] == 0).size() == 1, "farmer: action cancelled")


func test_khadaffy_oversize() -> void:
	var s = make_game(15, ["khadaffy", "castro", "mao", "farmer", "ghanji"], [true, false, false, false, false],
		{"khadaffy_oversize_chance": 1.0, "khadaffy_falloff_chance": 0.0,
		 "damage_min_mult": 1.0, "damage_max_mult": 1.0})
	give(s, 0, "carnage")
	give(s, 0, "w10")
	Resolver.resolve_turn(s, {0: {"type": "ready", "item": "carnage"}})
	var ev = Resolver.resolve_turn(s, {0: {"type": "load", "item": "w10", "target_nation": 1, "target_city": 0}})
	ok(find(ev, "launch")[0]["warhead"] == "w100", "khadaffy: 100Mt on a Carnage")
	ok(s.nations[1]["cities"][0] == 0, "khadaffy: city obliterated")
	# Falloff: dud, no damage.
	var s2 = make_game(16, ["khadaffy", "castro", "mao", "farmer", "ghanji"], [true, false, false, false, false],
		{"khadaffy_oversize_chance": 1.0, "khadaffy_falloff_chance": 1.0})
	give(s2, 0, "carnage")
	give(s2, 0, "w10")
	Resolver.resolve_turn(s2, {0: {"type": "ready", "item": "carnage"}})
	ev = Resolver.resolve_turn(s2, {0: {"type": "load", "item": "w10", "target_nation": 1, "target_city": 0}})
	ok(find(ev, "warhead_falloff").size() == 1 and s2.nations[1]["cities"][0] == 5, "khadaffy: warhead falls off")


func test_dome_city() -> void:
	var s = make_game(17, ["raygun", "castro", "mao", "farmer", "ghanji"], [true, false, false, false, false],
		{"dome_city_threshold_m": 30})
	s.nations[0]["cities"][0] = 30
	var ev = Resolver.resolve_turn(s, {})
	ok(find(ev, "dome_city").size() == 1 and s.nations[0]["domed"][0], "dome: threshold triggers")
	ok(s.city_size_name(s.nations[0], 0) == "domed", "dome: size name")


func test_hotseat_five_humans() -> void:
	var s = make_game(18, ["raygun", "castro", "mao", "farmer", "ghanji"], [true, true, true, true, true],
		{"build_base_chance": 1.0, "build_max_chance": 1.0, "farmer_crisis_chance": 0.0, "aff_decay_per_turn": 0})
	for i in 5:
		ok(s.nations[i]["is_human"], "hotseat: nation %d human" % i)
	for t in 5:
		var acts := {}
		for i in 5:
			acts[i] = {"type": "build", "item": "w10"}
		Resolver.resolve_turn(s, acts)
	ok(s.turn == 6, "hotseat: 5 turns resolved")
	for n in s.nations:
		ok(s.stock_count(n, "w10") == 5, "hotseat: all 5 humans built")


func test_determinism() -> void:
	var script: Array = []
	var acts_seq: Array = [
		{0: {"type": "build", "item": "carnage"}, 1: {"type": "build", "item": "w10"}},
		{0: {"type": "ready", "item": "carnage"}, 1: {"type": "propaganda", "target_nation": 0, "target_city": 0}},
		{0: {"type": "load", "item": "w10", "target_nation": 1, "target_city": 0}, 2: {"type": "build", "item": "laser_net"}},
		{1: {"type": "defense", "item": "laser_net"}, 3: {"type": "propaganda", "target_nation": 2, "target_city": 1}},
		{},
	]
	var runs: Array = []
	for r in 2:
		var s = make_game(1234)
		# give deterministic starting stockpiles so the script is valid
		give(s, 0, "carnage")
		give(s, 0, "w10")
		give(s, 1, "w10")
		give(s, 2, "laser_net")
		give(s, 1, "laser_net")
		var all_events: Array = []
		for acts in acts_seq:
			all_events.append_array(Resolver.resolve_turn(s, acts))
		runs.append(JSON.stringify({"events": all_events, "state": s.to_dict()}))
	ok(runs[0] == runs[1], "determinism: identical seed+actions -> identical replay")
	ok(runs[0].length() > 100, "determinism: replay non-trivial")


func test_fuzz_random_games() -> void:
	# Random (but legal-ish) policies, 20 seeded games; invariants must hold every turn.
	var leader_pool := ["raygun", "satcher", "castro", "khadaffy", "kookamamie", "mao", "farmer", "tricky_dick", "gorbecheef", "ghanji"]
	var item_pool := ["carnage", "gravedigger", "deathbringer", "pacifier", "np1", "gr2", "w10", "w20", "w50", "w100", "laser_net", "peacekeeper"]
	var games_finished := 0
	for g in 20:
		var s = make_game(1000 + g, leader_pool.slice(0, 5), [true, false, false, false, false])
		var fr = Rng.new(7000 + g)
		for t in 300:
			if s.game_over:
				games_finished += 1
				break
			var acts := {}
			for i in s.living_nations():
				var n: Dictionary = s.nations[i]
				var roll := fr.roll()
				if roll < 0.35:
					acts[i] = {"type": "build", "item": fr.pick(item_pool)}
				elif roll < 0.5 and not n["readied"].is_empty() and s.stock_count(n, "w10") > 0:
					var targets := s.living_nations().filter(func(x): return x != i)
					var tn: Dictionary = s.nations[fr.pick(targets)]
					acts[i] = {"type": "load", "item": "w10", "target_nation": tn["idx"], "target_city": fr.pick(s.living_cities(tn))}
				elif roll < 0.65:
					var targets2 := s.living_nations().filter(func(x): return x != i)
					if targets2.is_empty():
						acts[i] = {"type": "pass"}
					else:
						var tn2: Dictionary = s.nations[fr.pick(targets2)]
						acts[i] = {"type": "propaganda", "target_nation": tn2["idx"], "target_city": fr.pick(s.living_cities(tn2))}
				elif roll < 0.8:
					var carriers := ["carnage", "gravedigger", "np1"].filter(func(x): return s.stock_count(n, x) > 0)
					acts[i] = {"type": "ready", "item": fr.pick(carriers)} if not carriers.is_empty() else {"type": "pass"}
				else:
					acts[i] = {"type": "pass"}
			Resolver.resolve_turn(s, acts)
			for n in s.nations:
				for p in n["cities"]:
					if int(p) < 0:
						failures.append("fuzz game %d turn %d: negative population" % [g, t])
				if n["alive"] != (s.total_pop(n) > 0):
					failures.append("fuzz game %d turn %d: alive flag inconsistent" % [g, t])
			checks += 1
	ok(games_finished >= 10, "fuzz: most random games reach an ending (%d/20)" % games_finished)