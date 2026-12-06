class_name NWState
extends RefCounted
## Complete mutable game state. Nations are plain Dictionaries so the whole state
## serializes to JSON (saves, replays, determinism hashes). Engine-independent.
##
## Nation dict:
##   idx, leader_id, is_human, cities: Array[int] (0 = permanent crater),
##   domed: Array[bool], stockpile: {item_id: count},
##   readied: {} | {kind, item_id, loaded_mt, warheads: Array[String]},
##   alive, last_action, consecutive_builds, consecutive_empty_launches

var defs: NWDefs
var rng: NWRng
var diplomacy: NWDiplomacy
var nations: Array = []
var turn: int = 1
var game_over: bool = false
var winner: int = -2  ## -2 ongoing, -1 nobody won (all dead), >=0 winning nation idx
var seed_value: int = 0


static func new_game(p_defs: NWDefs, p_seed: int, leader_ids: Array, human_flags: Array) -> NWState:
	assert(leader_ids.size() >= 2 and leader_ids.size() <= 5, "2..5 nations")
	assert(leader_ids.size() == human_flags.size())
	var s := NWState.new()
	s.defs = p_defs
	s.seed_value = p_seed
	s.rng = NWRng.new(p_seed)
	s.diplomacy = NWDiplomacy.new(leader_ids.size())
	var cities_n: int = p_defs.ti("start_cities", 5)
	var pop: int = p_defs.ti("start_pop_per_city_m", 5)
	for i in leader_ids.size():
		var cities: Array = []
		var domed: Array = []
		for c in cities_n:
			cities.append(pop)
			domed.append(false)
		s.nations.append({
			"idx": i, "leader_id": leader_ids[i], "is_human": bool(human_flags[i]),
			"cities": cities, "domed": domed, "stockpile": {}, "readied": {},
			"alive": true, "last_action": "", "consecutive_builds": 0,
			"consecutive_empty_launches": 0,
		})
	return s


func nation(i: int) -> Dictionary:
	return nations[i]


func living_nations() -> Array:
	var out: Array = []
	for n in nations:
		if n["alive"]:
			out.append(n["idx"])
	return out


func living_cities(n: Dictionary) -> Array:
	var out: Array = []
	for c in n["cities"].size():
		if int(n["cities"][c]) > 0:
			out.append(c)
	return out


func total_pop(n: Dictionary) -> int:
	var total := 0
	for p in n["cities"]:
		total += int(p)
	return total


func stock_count(n: Dictionary, item_id: String) -> int:
	return int(n["stockpile"].get(item_id, 0))


func stock_add(n: Dictionary, item_id: String, amount: int = 1) -> void:
	n["stockpile"][item_id] = stock_count(n, item_id) + amount
	if int(n["stockpile"][item_id]) <= 0:
		n["stockpile"].erase(item_id)


func stock_total_yield_mt(n: Dictionary) -> int:
	var total := 0
	for id in n["stockpile"]:
		var it := defs.item(id)
		if defs.kind_of(id) == "warhead":
			total += int(it["yield_mt"]) * int(n["stockpile"][id])
	return total


## Add population to a random living city (ASSUMPTION: original's distribution unknown).
## Returns the city index, or -1 if nation has no living cities.
func add_pop(n: Dictionary, amount: int) -> int:
	var alive := living_cities(n)
	if alive.is_empty() or amount <= 0:
		return -1
	var c: int = rng.pick(alive)
	n["cities"][c] = int(n["cities"][c]) + amount
	return c


## Damage a city; returns millions actually killed. City at 0 becomes a permanent crater.
func damage_city(n: Dictionary, city: int, amount: int) -> int:
	var pop := int(n["cities"][city])
	var killed: int = mini(pop, maxi(0, amount))
	n["cities"][city] = pop - killed
	return killed


func city_size_name(n: Dictionary, city: int) -> String:
	var p := int(n["cities"][city])
	if p <= 0:
		return "crater"
	if n["domed"][city]:
		return "domed"
	if p < 5:
		return "tent"
	if p < 10:
		return "hut"
	if p < 20:
		return "cottage"
	if p < 30:
		return "mansion"
	return "metropolis"


func has_quirk(n: Dictionary, quirk: String) -> bool:
	return quirk in defs.leader(n["leader_id"]).get("quirks", [])


func personality(n: Dictionary) -> String:
	return defs.leader(n["leader_id"])["personality"]


func to_dict() -> Dictionary:
	return {
		"seed": seed_value, "turn": turn, "game_over": game_over, "winner": winner,
		"nations": nations.duplicate(true), "diplomacy": diplomacy.to_dict(),
	}


func snapshot_json() -> String:
	return JSON.stringify(to_dict())