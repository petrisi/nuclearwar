class_name NWRandomAI
extends RefCounted
## PLACEHOLDER AI (step 3 grey-box): random legal actions so the game loop is playable.
## Will be REPLACED in step 2b by the five personality AIs (Standard/Pacifist/Liar/
## Chaotic/Warmonger) with leader quirks. Uses state.rng → stays deterministic.


static func choose(s: NWState, i: int) -> Dictionary:
	var n: Dictionary = s.nations[i]
	var r: NWRng = s.rng
	var enemies: Array = s.living_nations().filter(func(x): return x != i)
	if enemies.is_empty():
		return {"type": "pass"}
	# Finish a readied carrier if possible.
	var readied: Dictionary = n["readied"]
	if not readied.is_empty():
		var remaining := int(s.defs.item(readied["item_id"])["max_payload_mt"]) - int(readied["loaded_mt"])
		var fitting: Array = s.defs.warheads.filter(func(w):
			return int(w["yield_mt"]) <= remaining and s.stock_count(n, w["id"]) > 0)
		if not fitting.is_empty() and r.chance(0.8):
			var tn: Dictionary = s.nations[r.pick(enemies)]
			return {"type": "load", "item": r.pick(fitting)["id"],
				"target_nation": tn["idx"], "target_city": r.pick(s.living_cities(tn))}
	var roll := r.roll()
	if roll < 0.40:
		var pool: Array = []
		for group in [s.defs.missiles, s.defs.bombers, s.defs.warheads, s.defs.defenses]:
			pool.append_array(group)
		return {"type": "build", "item": r.pick(pool)["id"]}
	if roll < 0.60:
		var carriers: Array = []
		for group in [s.defs.missiles, s.defs.bombers]:
			for it in group:
				if s.stock_count(n, it["id"]) > 0:
					carriers.append(it["id"])
		if not carriers.is_empty():
			return {"type": "ready", "item": r.pick(carriers)}
		return {"type": "build", "item": "carnage"}
	if roll < 0.80:
		var tn2: Dictionary = s.nations[r.pick(enemies)]
		return {"type": "propaganda", "target_nation": tn2["idx"], "target_city": r.pick(s.living_cities(tn2))}
	if roll < 0.90:
		var defs_avail: Array = s.defs.defenses.filter(func(x): return s.stock_count(n, x["id"]) > 0)
		if not defs_avail.is_empty():
			return {"type": "defense", "item": r.pick(defs_avail)["id"]}
	return {"type": "pass"}