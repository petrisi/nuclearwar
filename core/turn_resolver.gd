class_name NWResolver
extends RefCounted
## Simultaneous turn resolution. Takes committed actions (nation idx -> action dict)
## and mutates NWState, emitting an ordered event list that the Global Monitor scene
## plays back as animation. Deterministic: all randomness via state.rng, all iteration
## in nation-index order.
##
## Action dicts:
##   {type:"build",      item:<id>}
##   {type:"propaganda", target_nation:<idx>, target_city:<idx>}
##   {type:"defense",    item:<id>}
##   {type:"ready",      item:<carrier id>}
##   {type:"load",       item:<warhead id>, target_nation:<idx>, target_city:<idx>}
##   {type:"pass"}
##
## Resolution order (documented assumption where the manual is silent):
##   quirk cancels -> wasted readied carriers -> builds/readies/defenses ->
##   propaganda (snapshot-based) -> launches: intercepts then impacts ->
##   world disasters & Mao booms -> eliminations + Final Strikes (cascading) ->
##   affinity bookkeeping -> domed cities -> game-over check.

var s: NWState
var d: NWDefs
var events: Array = []

var _deployed_defense: Dictionary = {}  ## nation idx -> defense item id (this turn only)
var _launches: Array = []
var _attacks: Array = []  ## {from, to} pairs for affinity bookkeeping


static func resolve_turn(state: NWState, actions: Dictionary) -> Array:
	var r := NWResolver.new()
	r.s = state
	r.d = state.defs
	if not state.game_over:
		r._run(actions)
	return r.events


func _emit(type: String, data: Dictionary = {}) -> void:
	data["type"] = type
	events.append(data)


func _run(actions: Dictionary) -> void:
	var acts := _normalize(actions)
	_waste_unloaded_carriers(acts)
	var campaigns: Array = []
	for i in s.nations.size():
		var n: Dictionary = s.nations[i]
		if not n["alive"]:
			continue
		var a: Dictionary = acts[i]
		match a["type"]:
			"build":
				_do_build(n, a)
			"ready":
				_do_ready(n, a)
			"defense":
				_do_defense(n, a)
			"propaganda":
				campaigns.append({"from": i, "to": int(a["target_nation"]), "city": int(a["target_city"])})
			"load":
				_do_load(n, a)
			"pass":
				n["consecutive_builds"] = 0
				_emit("pass", {"nation": i})
		n["last_action"] = a["type"]
	_resolve_propaganda(campaigns)
	_resolve_launches()
	_world_disasters()
	_quirk_booms()
	_eliminations_and_final_strikes()
	_affinity_bookkeeping(acts)
	_dome_check()
	_game_over_check()


func _normalize(actions: Dictionary) -> Dictionary:
	var acts := {}
	for i in s.nations.size():
		var n: Dictionary = s.nations[i]
		if not n["alive"]:
			continue
		var a: Dictionary = actions.get(i, {"type": "pass"})
		# MANUAL: Jimi Farmer's family crises cancel any and all planned actions.
		if s.has_quirk(n, "family_crisis") and s.rng.chance(d.tf("farmer_crisis_chance", 0.15)):
			_emit("quirk", {"nation": i, "quirk": "family_crisis"})
			a = {"type": "pass"}
		# MANUAL: Ronnie Raygun occasionally forgets all attitudes and starts anew.
		if s.has_quirk(n, "attitude_reset") and s.rng.chance(d.tf("raygun_reset_chance", 0.05)):
			s.diplomacy.reset_row(i)
			_emit("quirk", {"nation": i, "quirk": "attitude_reset"})
		if not _valid(n, a):
			a = {"type": "pass"}
		acts[i] = a
	return acts


func _valid(n: Dictionary, a: Dictionary) -> bool:
	var i: int = n["idx"]
	var kind := d.kind_of(str(a.get("item", "")))
	match a["type"]:
		"build":
			if kind in ["missile", "bomber", "warhead", "defense"]:
				return true
		"defense":
			if kind == "defense" and s.stock_count(n, a["item"]) > 0:
				return true
		"ready":
			if kind in ["missile", "bomber"] and s.stock_count(n, a["item"]) > 0:
				return true
		"load":
			var r: Dictionary = n["readied"]
			if r.is_empty() or kind != "warhead" or s.stock_count(n, a["item"]) <= 0:
				_emit("invalid_action", {"nation": i, "reason": "no readied carrier or no warhead"})
				return false
			var remaining := int(d.item(r["item_id"])["max_payload_mt"]) - int(r["loaded_mt"])
			if int(d.item(a["item"])["yield_mt"]) > remaining:
				_emit("invalid_action", {"nation": i, "reason": "warhead exceeds payload"})
				return false
			var t := int(a["target_nation"])
			var tc := int(a.get("target_city", -1))
			if t == i or t < 0 or t >= s.nations.size() or not s.nations[t]["alive"] \
					or tc < 0 or tc >= s.nations[t]["cities"].size():
				_emit("invalid_action", {"nation": i, "reason": "bad target"})
				return false
			return true
		"propaganda":
			var t := int(a["target_nation"])
			var tc := int(a.get("target_city", -1))
			if t != i and t >= 0 and t < s.nations.size() and s.nations[t]["alive"] \
					and tc >= 0 and tc < s.nations[t]["cities"].size():
				return true
		"pass":
			return true
	_emit("invalid_action", {"nation": i, "reason": "unknown action or missing item"})
	return false


## MANUAL: a readied missile (or deployed bomber) is wasted/nullified if its owner
## takes any action other than loading a warhead.
func _waste_unloaded_carriers(acts: Dictionary) -> void:
	for i in acts:
		var n: Dictionary = s.nations[i]
		var r: Dictionary = n["readied"]
		if r.is_empty() or acts[i]["type"] == "load":
			continue
		if r["kind"] == "missile":
			_emit("wasted_carrier", {"nation": i, "item": r["item_id"]})
		else:
			_emit("bomber_nullified", {"nation": i, "item": r["item_id"]})
		n["readied"] = {}


## MANUAL: production scales with living city count (5 = peak, 1 = minimum);
## bigger items are harder. ASSUMPTION: exact curve, see data/tuning.json.
static func build_chance(d: NWDefs, living_cities: int, tier: int) -> float:
	var factors: Array = d.t("build_tier_factor", [1.0, 1.2, 1.5, 2.0])
	var chance := d.tf("build_base_chance", 0.9) * (float(living_cities) / 5.0) / float(factors[clampi(tier - 1, 0, factors.size() - 1)])
	return clampf(chance, d.tf("build_min_chance", 0.05), d.tf("build_max_chance", 0.99))


func _do_build(n: Dictionary, a: Dictionary) -> void:
	var i: int = n["idx"]
	var item := d.item(a["item"])
	var chance := build_chance(d, s.living_cities(n).size(), int(item["tier"]))
	if s.rng.chance(chance):
		s.stock_add(n, a["item"])
		_emit("build_ok", {"nation": i, "item": a["item"]})
	else:
		_emit("build_fail", {"nation": i, "item": a["item"]})
	# MANUAL: building twice in a row = stockpiling; all leaders distrust you.
	n["consecutive_builds"] = int(n["consecutive_builds"]) + 1
	if int(n["consecutive_builds"]) >= 2:
		for j in s.living_nations():
			if j != i:
				s.diplomacy.adjust(j, i, d.ti("aff_stockpile_delta", -5))
		_emit("stockpile_distrust", {"nation": i})


func _do_ready(n: Dictionary, a: Dictionary) -> void:
	var i: int = n["idx"]
	s.stock_add(n, a["item"], -1)
	n["readied"] = {"kind": d.kind_of(a["item"]), "item_id": a["item"], "loaded_mt": 0, "warheads": []}
	_emit("ready", {"nation": i, "item": a["item"]})
	# MANUAL: two carriers readied in a row (no warheads) annoy allies.
	if n["last_action"] == "ready":
		n["consecutive_empty_launches"] = int(n["consecutive_empty_launches"]) + 1
		if int(n["consecutive_empty_launches"]) >= 2:
			for j in s.living_nations():
				if j != i:
					s.diplomacy.adjust(j, i, d.ti("aff_empty_launch_delta", -5))
			_emit("empty_launch_distrust", {"nation": i})
	else:
		n["consecutive_empty_launches"] = 1
	n["consecutive_builds"] = 0


func _do_defense(n: Dictionary, a: Dictionary) -> void:
	var i: int = n["idx"]
	s.stock_add(n, a["item"], -1)
	_deployed_defense[i] = a["item"]
	_emit("defense_deployed", {"nation": i, "item": a["item"]})
	n["consecutive_builds"] = 0


func _do_load(n: Dictionary, a: Dictionary) -> void:
	var i: int = n["idx"]
	var r: Dictionary = n["readied"]
	var warhead_id: String = a["item"]
	# MANUAL: Khadaffy occasionally affixes a 100Mt warhead to ANY sized missile.
	var oversize_fired := false
	if r["kind"] == "missile" and s.has_quirk(n, "oversized_warhead") \
			and s.rng.chance(d.tf("khadaffy_oversize_chance", 0.15)):
		warhead_id = "w100"
		oversize_fired = true
		_emit("quirk", {"nation": i, "quirk": "oversized_warhead"})
	s.stock_add(n, a["item"], -1)
	var yield_mt: int = int(d.item(warhead_id)["yield_mt"])
	var falloff := oversize_fired and s.rng.chance(d.tf("khadaffy_falloff_chance", 0.3))
	_launches.append({
		"from": i, "to": int(a["target_nation"]), "city": int(a["target_city"]),
		"kind": r["kind"], "carrier": r["item_id"], "warhead": warhead_id,
		"yield_mt": yield_mt, "dud": falloff,
	})
	_emit("launch", {"from": i, "to": int(a["target_nation"]), "city": int(a["target_city"]),
		"kind": r["kind"], "carrier": r["item_id"], "warhead": warhead_id})
	if r["kind"] == "missile":
		n["readied"] = {}
	else:
		r["loaded_mt"] = int(r["loaded_mt"]) + yield_mt
		r["warheads"].append(warhead_id)
		# MANUAL: bomber nullified once capacity reached.
		if int(r["loaded_mt"]) >= int(d.item(r["item_id"])["max_payload_mt"]):
			_emit("bomber_nullified", {"nation": i, "item": r["item_id"], "reason": "capacity"})
			n["readied"] = {}
	n["consecutive_empty_launches"] = 0
	n["consecutive_builds"] = 0


func _resolve_propaganda(campaigns: Array) -> void:
	if campaigns.is_empty():
		return
	# Snapshot target populations so simultaneous campaigns don't depend on order.
	var snapshot: Array = []
	for c in campaigns:
		var tn: Dictionary = s.nations[c["to"]]
		snapshot.append(int(tn["cities"][c["city"]]))
	for k in campaigns.size():
		var c: Dictionary = campaigns[k]
		var i: int = c["from"]
		var n: Dictionary = s.nations[i]
		var tn: Dictionary = s.nations[c["to"]]
		if snapshot[k] <= 0:
			_emit("military_exercise", {"nation": i, "kind": "propaganda", "to": c["to"], "city": c["city"]})
			continue
		var roll := s.rng.roll()
		var p_success := d.tf("propaganda_success_chance", 0.6)
		var p_backfire := d.tf("propaganda_backfire_chance", 0.25)
		if roll < p_success:
			var amount: int = s.rng.between(d.ti("propaganda_min_m", 1), d.ti("propaganda_max_m", 10))
			if s.has_quirk(n, "propaganda_boost"):
				amount = int(round(amount * d.tf("ghanji_propaganda_mult", 1.5)))
			# Cap at CURRENT population: simultaneous campaigns may have drained it.
			if int(tn["cities"][c["city"]]) <= 0:
				_emit("military_exercise", {"nation": i, "kind": "propaganda", "to": c["to"], "city": c["city"]})
				continue
			amount = mini(amount, int(tn["cities"][c["city"]]))
			tn["cities"][c["city"]] = int(tn["cities"][c["city"]]) - amount
			var dest := s.add_pop(n, amount)
			_emit("propaganda", {"from": i, "to": c["to"], "city": c["city"], "migrated_m": amount, "dest_city": dest})
			if int(tn["cities"][c["city"]]) <= 0:
				_emit("city_destroyed", {"nation": c["to"], "city": c["city"], "cause": "propaganda"})
			s.diplomacy.adjust(c["to"], i, d.ti("aff_propaganda_delta", -10))
		elif roll < p_success + p_backfire:
			_emit("backfire", {"nation": i, "to": c["to"]})
			var pool: Array = d.disasters.filter(func(x): return x.get("backfire_victim", "") != "")
			var dis: Dictionary = s.rng.pick(pool)
			var victim := i
			match dis["backfire_victim"]:
				"target": victim = c["to"]
				"random_other":
					var others := s.living_nations().filter(func(x): return x != i)
					victim = s.rng.pick(others) if not others.is_empty() else i
			_apply_disaster(dis, victim)
		else:
			_emit("propaganda_fizzle", {"nation": i, "to": c["to"]})
		n["consecutive_builds"] = 0


func _resolve_launches() -> void:
	# MANUAL: defenses destroy all carriers they can during the turn deployed.
	var surviving: Array = []
	for l in _launches:
		var def_id: String = _deployed_defense.get(l["to"], "")
		if def_id != "" and l["kind"] in d.item(def_id)["stops"]:
			_emit("intercept", {"from": l["from"], "to": l["to"], "carrier": l["carrier"], "defense": def_id})
			continue
		surviving.append(l)
	for l in surviving:
		_impact(l)


func _impact(l: Dictionary) -> void:
	var tn: Dictionary = s.nations[l["to"]]
	var city: int = l["city"]
	_attacks.append({"from": l["from"], "to": l["to"]})
	if not tn["alive"] or int(tn["cities"][city]) <= 0:
		_emit("military_exercise", {"nation": l["from"], "kind": "strike", "to": l["to"], "city": city})
		return
	if l["dud"]:
		_emit("warhead_falloff", {"from": l["from"], "to": l["to"], "city": city})
		return
	var wh := d.item(l["warhead"])
	var kill: int = int(round(int(wh["base_kill_m"]) * s.rng.spread(d.tf("damage_min_mult", 1.0), d.tf("damage_max_mult", 2.0))))
	var killed := s.damage_city(tn, city, kill)
	_emit("impact", {"from": l["from"], "to": l["to"], "city": city, "warhead": l["warhead"], "killed_m": killed, "pop_after": int(tn["cities"][city])})
	if int(tn["cities"][city]) <= 0:
		_emit("city_destroyed", {"nation": l["to"], "city": city, "cause": "strike"})
	# MANUAL: Buster hitting a nuclear stockpile can be catastrophic for everyone.
	if l["warhead"] == "w100" and s.stock_total_yield_mt(tn) >= d.ti("stockpile_chain_threshold_mt", 100):
		_emit("stockpile_chain", {"nation": l["to"]})
		for j in s.living_nations():
			var nj: Dictionary = s.nations[j]
			var alive := s.living_cities(nj)
			if alive.is_empty():
				continue
			var c2: int = s.rng.pick(alive)
			var k2 := s.damage_city(nj, c2, d.ti("chain_splash_kill_m", 10))
			_emit("chain_impact", {"nation": j, "city": c2, "killed_m": k2})
			if int(nj["cities"][c2]) <= 0:
				_emit("city_destroyed", {"nation": j, "city": c2, "cause": "chain"})


func _world_disasters() -> void:
	if s.rng.chance(d.tf("world_disaster_chance_per_turn", 0.06)):
		var alive := s.living_nations()
		if alive.is_empty():
			return
		var victim: int = s.rng.pick(alive)
		var pool: Array = d.disasters.filter(func(x): return x.get("world", false))
		_apply_disaster(s.rng.pick(pool), victim)


func _quirk_booms() -> void:
	# MANUAL: Mao's reign is interrupted by rapid population increases.
	for n in s.nations:
		if n["alive"] and s.has_quirk(n, "population_boom") and s.rng.chance(d.tf("mao_boom_chance", 0.08)):
			var amount := s.rng.between(3, 10)
			var c := s.add_pop(n, amount)
			if c >= 0:
				_emit("quirk", {"nation": n["idx"], "quirk": "population_boom", "city": c, "added_m": amount})


func _apply_disaster(dis: Dictionary, victim: int) -> void:
	var n: Dictionary = s.nations[victim]
	var alive := s.living_cities(n)
	if alive.is_empty():
		return
	var city: int = s.rng.pick(alive)
	var amount := s.rng.between(int(dis["min_m"]), int(dis["max_m"]))
	var detail := {"disaster": dis["id"], "nation": victim, "city": city}
	match dis["effect"]:
		"destroy_city", "remove_city":
			detail["killed_m"] = s.damage_city(n, city, int(n["cities"][city]))
			_emit("disaster", detail)
			_emit("city_destroyed", {"nation": victim, "city": city, "cause": dis["id"]})
		"damage_city":
			detail["killed_m"] = s.damage_city(n, city, amount)
			_emit("disaster", detail)
			if int(n["cities"][city]) <= 0:
				_emit("city_destroyed", {"nation": victim, "city": city, "cause": dis["id"]})
		"add_pop":
			n["cities"][city] = int(n["cities"][city]) + amount
			detail["added_m"] = amount
			_emit("disaster", detail)
		"double_city":
			detail["added_m"] = int(n["cities"][city])
			n["cities"][city] = int(n["cities"][city]) * 2
			_emit("disaster", detail)
		"move_pop":
			amount = mini(amount, int(n["cities"][city]))
			var others := s.living_nations().filter(func(x): return x != victim)
			if others.is_empty() or amount <= 0:
				return
			var dest: int = s.rng.pick(others)
			n["cities"][city] = int(n["cities"][city]) - amount
			var dc := s.add_pop(s.nations[dest], amount)
			detail["moved_m"] = amount
			detail["dest_nation"] = dest
			detail["dest_city"] = dc
			_emit("disaster", detail)


## MANUAL: dying nations fire a Final Strike — best combos, one random living city in
## every surviving nation, most-hated first; excess arsenal wasted. Cascades if it kills.
func _eliminations_and_final_strikes() -> void:
	for _pass in s.nations.size():
		var newly_dead: Array = []
		for n in s.nations:
			if n["alive"] and s.total_pop(n) <= 0:
				newly_dead.append(int(n["idx"]))
		if newly_dead.is_empty():
			return
		for i in newly_dead:
			var n: Dictionary = s.nations[i]
			n["alive"] = false
			n["readied"] = {}
			_emit("eliminated", {"nation": i})
			var targets := s.living_nations()
			targets.sort_custom(func(a, b): return int(s.diplomacy.affinity[i][a]) < int(s.diplomacy.affinity[i][b]))
			for t in targets:
				var combo := _best_combo(n)
				if combo.is_empty():
					break
				var tn: Dictionary = s.nations[t]
				var alive := s.living_cities(tn)
				if alive.is_empty():
					continue
				var city: int = s.rng.pick(alive)
				_emit("final_strike", {"from": i, "to": t, "city": city, "carrier": combo["carrier"], "warhead": combo["warhead"]})
				_impact({"from": i, "to": t, "city": city, "kind": combo["kind"],
					"carrier": combo["carrier"], "warhead": combo["warhead"], "dud": false})


func _best_combo(n: Dictionary) -> Dictionary:
	var warheads := d.warheads.duplicate()
	warheads.sort_custom(func(a, b): return int(a["yield_mt"]) > int(b["yield_mt"]))
	for wh in warheads:
		if s.stock_count(n, wh["id"]) <= 0:
			continue
		var carriers: Array = []
		for m in d.missiles:
			if int(m["max_payload_mt"]) >= int(wh["yield_mt"]) and s.stock_count(n, m["id"]) > 0:
				carriers.append({"item": m, "kind": "missile"})
		for b in d.bombers:
			if int(b["max_payload_mt"]) >= int(wh["yield_mt"]) and s.stock_count(n, b["id"]) > 0:
				carriers.append({"item": b, "kind": "bomber"})
		if carriers.is_empty():
			continue
		carriers.sort_custom(func(a, b): return int(a["item"]["max_payload_mt"]) < int(b["item"]["max_payload_mt"]))
		var chosen: Dictionary = carriers[0]
		s.stock_add(n, wh["id"], -1)
		s.stock_add(n, chosen["item"]["id"], -1)
		return {"warhead": wh["id"], "carrier": chosen["item"]["id"], "kind": chosen["kind"]}
	return {}


func _affinity_bookkeeping(acts: Dictionary) -> void:
	# Attacks: betrayal mirrors a friend's love into equal hate (MANUAL).
	for a in _attacks:
		var t: int = a["to"]
		var f: int = a["from"]
		if t == f or not s.nations[t]["alive"] or not s.nations[f]["alive"]:
			continue
		var delta := d.ti("aff_attack_delta", -25)
		var charming := s.has_quirk(s.nations[f], "charming")
		if charming and d.t("aff_charming_halves_penalty", true):
			delta = int(delta / 2.0)
		if int(s.diplomacy.affinity[t][f]) > 50 and not charming:
			s.diplomacy.mirror_betrayal(t, f)
		else:
			s.diplomacy.adjust(t, f, delta)
	# Wasting time annoys everyone a little.
	for i in acts:
		if acts[i]["type"] == "pass":
			for j in s.living_nations():
				if j != i:
					s.diplomacy.adjust(j, i, d.ti("aff_waste_time_delta", -2))
	# Displayed-face drift, keyed by the FEELING leader's personality (ASSUMPTION table).
	var reactions: Dictionary = d.t("face_reactions", {})
	for i in s.living_nations():
		var pers := s.personality(s.nations[i])
		var table = reactions.get(pers, [0, 0, 0, 0, 0])
		for j in s.living_nations():
			if i == j:
				continue
			var face: int = int(s.diplomacy.attitude[j][i])
			var delta := 0
			if table is String:
				delta = s.rng.between(-3, 3)
			else:
				delta = int(table[face])
			s.diplomacy.adjust(i, j, delta)
	# ASSUMPTION: old grudges cool off — affinity relaxes toward neutral each turn
	# (the manual documents action deltas but no decay; without it, coalitions are permanent).
	var decay := d.ti("aff_decay_per_turn", 2)
	if decay > 0:
		for i in s.living_nations():
			for j in s.living_nations():
				if i == j:
					continue
				var a := int(s.diplomacy.affinity[i][j])
				if a > 50:
					s.diplomacy.adjust(i, j, -mini(decay, a - 50))
				elif a < 50:
					s.diplomacy.adjust(i, j, mini(decay, 50 - a))


func _dome_check() -> void:
	var threshold := d.ti("dome_city_threshold_m", 60)
	for n in s.nations:
		if not n["alive"]:
			continue
		for c in n["cities"].size():
			if int(n["cities"][c]) >= threshold and not n["domed"][c]:
				n["domed"][c] = true
				_emit("dome_city", {"nation": n["idx"], "city": c})


func _game_over_check() -> void:
	var alive := s.living_nations()
	if alive.size() <= 1:
		s.game_over = true
		s.winner = alive[0] if alive.size() == 1 else -1
		_emit("game_over", {"winner": s.winner})
	else:
		s.turn += 1