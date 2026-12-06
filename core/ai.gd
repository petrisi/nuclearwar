class_name NWAI
extends RefCounted
## The five personality AIs (Standard / Pacifist / Liar / Chaotic / Warmonger) plus
## leader quirks. Produces the SAME action dicts as human players. Parameters live in
## data/ai.json (assumptions, tuned by tests/sim_balance.gd). Uses state.rng only →
## deterministic. Also sets the nation's displayed happy faces each turn (diplomacy).
##
## Manual basis:
##  - Standard: reciprocates; attacks the hated.
##  - Pacifist: propaganda-first; nukes only when cornered or thoroughly angered.
##  - Liar: smiles at you, then strikes; sometimes tells the truth.
##  - Chaotic: random targets, including friends; random faces.
##  - Warmonger: nukes early and often; hostile faces at targets.
##  - Ghanji (no_first_nuke): NEVER launches; propaganda specialist.
##  - Castro (courts_strong): flatters the strongest. Gorbecheef (false_friend):
##    extra-benevolent face at his victim. Satcher (violence_fits): random bloodbaths.
##  - Raygun (nap_cranky): grumpy turns lash out at random targets.


static func params(s: NWState, i: int) -> Dictionary:
	return s.defs.ai["personalities"][s.personality(s.nations[i])]


static func choose(s: NWState, i: int) -> Dictionary:
	var n: Dictionary = s.nations[i]
	var r: NWRng = s.rng
	var p: Dictionary = params(s, i).duplicate()
	var enemies: Array = s.living_nations().filter(func(x): return x != i)
	if enemies.is_empty():
		return {"type": "pass"}

	# --- quirk mood modifiers ---
	var qc: Dictionary = s.defs.ai.get("quirk_chances", {})
	var bloodbath := s.has_quirk(n, "violence_fits") and r.chance(float(qc.get("violence_fits", 0.15)))
	var cranky := s.has_quirk(n, "nap_cranky") and r.chance(float(qc.get("nap_cranky", 0.2)))
	if bloodbath:
		p["launch"] = 1.0
		p["target"] = "strongest"
		p["faces"] = "war"
	if cranky:
		p["target"] = "random"

	var target: int = _pick_target(s, i, p, enemies)
	_set_faces(s, i, p, target, enemies)

	# --- 1. defend first if an enemy carrier is readied (public pad) ---
	# (before launching: a nation that sees incoming fire may turtle instead)
	var threatened := false
	for j in enemies:
		if not s.nations[j]["readied"].is_empty():
			threatened = true
			break
	if threatened:
		var defs_avail: Array = s.defs.defenses.filter(func(x): return s.stock_count(n, x["id"]) > 0)
		if not defs_avail.is_empty() and r.chance(float(p["defense"])):
			defs_avail.sort_custom(func(a, b): return int(a["tier"]) > int(b["tier"]))
			return {"type": "defense", "item": defs_avail[0]["id"]}

	# --- 2. finish a readied carrier (or hesitate and waste it) ---
	var readied: Dictionary = n["readied"]
	if not readied.is_empty():
		var remaining := int(s.defs.item(readied["item_id"])["max_payload_mt"]) - int(readied["loaded_mt"])
		var fitting: Array = s.defs.warheads.filter(func(w):
			return int(w["yield_mt"]) <= remaining and s.stock_count(n, w["id"]) > 0)
		if not fitting.is_empty():
			var may_launch: bool = r.chance(float(p["launch"]))
			if s.has_quirk(n, "no_first_nuke"):
				may_launch = false
			elif s.personality(n) == "pacifist" and not _cornered(s, i, p):
				may_launch = false
			if may_launch:
				fitting.sort_custom(func(a, b): return int(a["yield_mt"]) > int(b["yield_mt"]))
				var wh: Dictionary = fitting[0] if s.personality(n) != "chaotic" else r.pick(fitting)
				return {"type": "load", "item": wh["id"], "target_nation": target,
					"target_city": _target_city(s, target, p)}
		# else: fall through — the carrier is wasted this turn (pacifist hesitation,
		# or simply no warhead in stock).

	# --- 3. propaganda ---
	if r.chance(float(p["propaganda"])):
		return {"type": "propaganda", "target_nation": target, "target_city": _target_city(s, target, p)}

	# --- 4. complete the strike pipeline: ready a carrier when a warhead fits ---
	var carriers: Array = []
	for group in [s.defs.missiles, s.defs.bombers]:
		for it in group:
			if s.stock_count(n, it["id"]) > 0:
				carriers.append(it)
	if not carriers.is_empty() and not s.has_quirk(n, "no_first_nuke"):
		var max_cap := 0
		for c in carriers:
			max_cap = maxi(max_cap, int(c["max_payload_mt"]))
		var have_fitting := false
		for w in s.defs.warheads:
			if int(w["yield_mt"]) <= max_cap and s.stock_count(n, w["id"]) > 0:
				have_fitting = true
				break
		if have_fitting and r.chance(float(p.get("ready", 0.8))):
			# Warmonger hoards first: blitz once armed, provoked, or late enough.
			if s.personality(n) == "warmonger":
				var depth := 0
				for v in n["stockpile"].values():
					depth += int(v)
				var provoked := false
				for j in enemies:
					if int(s.diplomacy.affinity[i][j]) <= 30:
						provoked = true
				if not (provoked or depth >= int(p.get("blitz_stock", 6)) or s.turn >= int(p.get("blitz_turn", 12))):
					return {"type": "build", "item": _build_choice(s, n, r)}
			var pick_id: String = r.pick(carriers)["id"]
			if s.personality(n) == "warmonger":
				for c in carriers:  # warmonger prefers the biggest delivery system
					if int(c["max_payload_mt"]) > int(s.defs.item(pick_id)["max_payload_mt"]):
						pick_id = c["id"]
			return {"type": "ready", "item": pick_id}

	# --- 5. build pipeline ---
	if r.chance(float(p["build"])):
		return {"type": "build", "item": _build_choice(s, n, r)}

	# --- 6. fallback ---
	if r.chance(0.5):
		return {"type": "build", "item": _build_choice(s, n, r)}
	return {"type": "pass"}


static func _cornered(s: NWState, i: int, p: Dictionary) -> bool:
	if s.total_pop(s.nations[i]) <= int(p["cornered_pop"]):
		return true
	for j in s.living_nations():
		if j != i and int(s.diplomacy.affinity[i][j]) <= 10:
			return true
	return false


static func _pick_target(s: NWState, i: int, p: Dictionary, enemies: Array) -> int:
	var mode: String = p["target"]
	if mode == "random":
		return s.rng.pick(enemies)
	if mode == "strongest":
		var best := -1
		var best_pop := -1
		for j in enemies:
			if s.total_pop(s.nations[j]) > best_pop:
				best_pop = s.total_pop(s.nations[j])
				best = j
		return best
	if mode == "opportunist":
		if s.rng.chance(0.6):
			return _weakest(s, enemies)
		return s.rng.pick(enemies)
	if mode == "hated_weak":
		var soft: Array = enemies.filter(func(j): return int(s.diplomacy.affinity[i][j]) <= 50)
		return _weakest(s, soft) if not soft.is_empty() else _most_hated(s, i, enemies)
	return _most_hated(s, i, enemies)


static func _most_hated(s: NWState, i: int, enemies: Array) -> int:
	var best := -1
	var best_val := 1000
	for j in enemies:
		var a := int(s.diplomacy.affinity[i][j])
		if a < best_val or (a == best_val and s.total_pop(s.nations[j]) < s.total_pop(s.nations[best])):
			best_val = a
			best = j
	return best


static func _weakest(s: NWState, enemies: Array) -> int:
	var best := -1
	var best_pop := 1 << 30
	for j in enemies:
		if s.total_pop(s.nations[j]) < best_pop:
			best_pop = s.total_pop(s.nations[j])
			best = j
	return best


static func _target_city(s: NWState, j: int, p: Dictionary) -> int:
	var alive := s.living_cities(s.nations[j])
	if p["target"] == "random":
		return s.rng.pick(alive)
	var best := 0
	var best_pop := -1
	for c in alive:
		if int(s.nations[j]["cities"][c]) > best_pop:
			best_pop = int(s.nations[j]["cities"][c])
			best = c
	return best


static func _set_faces(s: NWState, i: int, p: Dictionary, target: int, enemies: Array) -> void:
	var mode: String = p["faces"]
	var n: Dictionary = s.nations[i]
	for j in enemies:
		var a := int(s.diplomacy.affinity[i][j])
		var face := 2
		match mode:
			"mirror":
				face = 4 if a >= 75 else (3 if a >= 60 else (0 if a <= 25 else (1 if a <= 40 else 2)))
			"peace":
				face = 0 if a <= 15 else (4 if s.rng.chance(0.5) else 3)
			"smile":
				face = 2 if s.rng.chance(0.15) else (4 if s.rng.chance(0.5) else 3)
			"random":
				face = s.rng.between(0, 4)
			"war":
				face = 0 if j == target else (1 if a <= 35 else (3 if a >= 65 else 2))
		s.diplomacy.set_face(i, j, face)
	# quirk face overrides
	if s.has_quirk(n, "courts_strong"):
		var strongest := -1
		var best_pop := -1
		for j in enemies:
			if s.total_pop(s.nations[j]) > best_pop:
				best_pop = s.total_pop(s.nations[j])
				strongest = j
		if strongest >= 0 and int(s.diplomacy.affinity[i][strongest]) > 20:
			s.diplomacy.set_face(i, strongest, 4)
	if s.has_quirk(n, "false_friend"):
		s.diplomacy.set_face(i, target, 4)
	if s.has_quirk(n, "random_aid") and s.rng.chance(float(s.defs.ai.get("quirk_chances", {}).get("random_aid", 0.2))):
		s.diplomacy.set_face(i, s.rng.pick(enemies), s.rng.between(0, 4))


static func _build_choice(s: NWState, n: Dictionary, r: NWRng) -> String:
	var i: int = n["idx"]
	if s.has_quirk(n, "no_first_nuke"):
		return r.pick(s.defs.defenses)["id"]  # Ghanji: deterrence only, never carriers
	# defensive industry is independent of the strike pipeline (which keeps stock lean)
	var def_build := float(params(s, n["idx"]).get("defense_build", 0.15))
	if r.chance(def_build):
		return r.pick(s.defs.defenses)["id"]
	var carriers: Array = []
	for group in [s.defs.missiles, s.defs.bombers]:
		for it in group:
			if s.stock_count(n, it["id"]) > 0:
				carriers.append(it)
	var warheads: Array = s.defs.warheads.filter(func(w): return s.stock_count(n, w["id"]) > 0)
	if carriers.is_empty():
		# no delivery systems: build a missile (smaller ones while weak)
		var pool: Array = s.defs.missiles
		if s.total_pop(n) < 15:
			pool = s.defs.missiles.slice(0, 2)
		return r.pick(pool)["id"]
	if warheads.is_empty():
		var max_cap := 0
		for c in carriers:
			max_cap = maxi(max_cap, int(c["max_payload_mt"]))
		var fitting: Array = s.defs.warheads.filter(func(w): return int(w["yield_mt"]) <= max_cap)
		return r.pick(fitting)["id"]
	# warheads exist but none fits any carrier in stock? build one that fits
	var max_cap2 := 0
	for c in carriers:
		max_cap2 = maxi(max_cap2, int(c["max_payload_mt"]))
	var fits: Array = warheads.filter(func(w): return int(w["yield_mt"]) <= max_cap2)
	if fits.is_empty():
		var fitting2: Array = s.defs.warheads.filter(func(w): return int(w["yield_mt"]) <= max_cap2)
		return r.pick(fitting2)["id"]
	if s.personality(n) == "pacifist":
		if r.chance(0.5):
			return r.pick(s.defs.defenses)["id"]
		return r.pick(s.defs.warheads)["id"]
	var roll := r.roll()
	if roll < 0.6:
		if s.personality(n) == "warmonger":
			var max_cap3 := 0
			for c in carriers:
				max_cap3 = maxi(max_cap3, int(c["max_payload_mt"]))
			var fit3: Array = s.defs.warheads.filter(func(w): return int(w["yield_mt"]) <= max_cap3)
			fit3.sort_custom(func(a, b): return int(a["yield_mt"]) > int(b["yield_mt"]))
			return fit3[0]["id"]  # warmonger: biggest bang that fits
		return r.pick(s.defs.warheads)["id"]
	return r.pick(carriers)["id"]