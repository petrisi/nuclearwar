extends SceneTree
## AI-vs-AI balance harness. Run: godot --headless --path . -s tests/sim_balance.gd
## Prints win rates / behavior stats per personality; exit 1 on hangs or illegal actions.

const Defs = preload("res://core/defs.gd")
const State = preload("res://core/game_state.gd")
const Resolver = preload("res://core/turn_resolver.gd")
const AI = preload("res://core/ai.gd")

const GAMES := 300
const SETS := [
	["raygun", "castro", "ghanji", "tricky_dick", "khadaffy"],
	["satcher", "mao", "farmer", "gorbecheef", "kookamamie"],
	["raygun", "mao", "farmer", "tricky_dick", "kookamamie"],
]


func _init() -> void:
	var wins := {}
	var leader_wins := {}
	var launches := {}
	var props := {}
	var alive_turns := {}
	var intercepted := {}
	var dealt := {}
	var received := {}
	var death_turns := {}
	var turns: Array = []
	var deaths_n := {}
	var def_acts := {}
	var saved := {}
	var nobody := 0
	var unfinished := 0
	var invalid := 0
	for g in GAMES:
		var defs = Defs.load_all()
		var leaders: Array = SETS[g % SETS.size()]
		var humans: Array = [false, false, false, false, false]
		var s = State.new_game(defs, 9000 + g, leaders, humans)
		while not s.game_over and s.turn <= 400:
			for i in s.living_nations():
				var pp := s.personality(s.nations[i])
				alive_turns[pp] = int(alive_turns.get(pp, 0)) + 1
			var acts := {}
			for i in s.living_nations():
				acts[i] = AI.choose(s, i)
				if acts[i].get("type", "") == "defense":
					var pd := s.personality(s.nations[i])
					def_acts[pd] = int(def_acts.get(pd, 0)) + 1
			for e in Resolver.resolve_turn(s, acts):
				if e["type"] == "invalid_action":
					invalid += 1
				if e["type"] in ["launch", "propaganda"] and e.has("from"):
					var pers := s.personality(s.nations[e["from"]])
					var bucket := launches if e["type"] == "launch" else props
					bucket[pers] = int(bucket.get(pers, 0)) + 1
				if e["type"] == "intercept":
					var pi := s.personality(s.nations[e["from"]])
					intercepted[pi] = int(intercepted.get(pi, 0)) + 1
					var pv := s.personality(s.nations[e["to"]])
					saved[pv] = int(saved.get(pv, 0)) + 1
				if e["type"] == "impact":
					var pf := s.personality(s.nations[e["from"]])
					var pt := s.personality(s.nations[e["to"]])
					dealt[pf] = int(dealt.get(pf, 0)) + int(e["killed_m"])
					received[pt] = int(received.get(pt, 0)) + int(e["killed_m"])
				if e["type"] == "eliminated":
					var pe := s.personality(s.nations[e["nation"]])
					death_turns[pe] = int(death_turns.get(pe, 0)) + s.turn
					deaths_n[pe] = int(deaths_n.get(pe, 0)) + 1
		if not s.game_over:
			unfinished += 1
			continue
		turns.append(s.turn)
		if s.winner == -1:
			nobody += 1
		else:
			var wp := s.personality(s.nations[s.winner])
			wins[wp] = int(wins.get(wp, 0)) + 1
			var wl: String = s.nations[s.winner]["leader_id"]
			leader_wins[wl] = int(leader_wins.get(wl, 0)) + 1
	var decided := GAMES - unfinished - nobody
	print("=== balance: %d games (%d sets rotating) ===" % [GAMES, SETS.size()])
	print("unfinished: %d   nobody-wins: %d (%.1f%%)   invalid actions: %d" % [unfinished, nobody, 100.0 * nobody / GAMES, invalid])
	var avg := 0.0
	for t in turns:
		avg += t
	var tmin := 0
	var tmax := 0
	if not turns.is_empty():
		tmin = turns.min()
		tmax = turns.max()
	print("avg game length: %.1f turns (min %d, max %d)" % [avg / maxf(1, turns.size()), tmin, tmax])
	print("%-10s %6s %7s %9s %10s" % ["personality", "wins", "win%", "launches", "propaganda"])
	for pers in ["standard", "pacifist", "liar", "chaotic", "warmonger"]:
		var w := int(wins.get(pers, 0))
		print("%-10s %6d %6.1f%% %9d %10d" % [pers, w, 100.0 * w / maxf(1, decided), int(launches.get(pers, 0)), int(props.get(pers, 0))])
		if decided > 0 and 100.0 * w / decided > 45.0:
			print("  WARNING: %s dominates (>45%% of decided games)" % pers)
	print("leader wins: ", leader_wins)
	print("%-10s %8s %8s %8s %8s %8s %8s" % ["pers", "launch/100", "intcpt%", "dealt/100", "recv/100", "deaths", "avgdeath"])
	for pers in ["standard", "pacifist", "liar", "chaotic", "warmonger"]:
		var at := maxf(1, int(alive_turns.get(pers, 0)))
		var dn := int(deaths_n.get(pers, 0))
		print("%-10s %8.1f %7.0f%% %8.1f %8.1f %8d %8.1f" % [
			pers, 100.0 * int(launches.get(pers, 0)) / at,
			100.0 * int(intercepted.get(pers, 0)) / maxf(1, int(launches.get(pers, 0))),
			100.0 * int(dealt.get(pers, 0)) / at, 100.0 * int(received.get(pers, 0)) / at,
			dn, float(int(death_turns.get(pers, 0))) / maxf(1, dn)])
		print("   def_acts/100: %.1f  intercepts_saved/100: %.1f" % [100.0 * int(def_acts.get(pers, 0)) / at, 100.0 * int(saved.get(pers, 0)) / at])
	quit(1 if (unfinished > 0 or invalid > 0) else 0)