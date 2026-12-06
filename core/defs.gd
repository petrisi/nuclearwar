class_name NWDefs
extends RefCounted
## Loads and validates all data-driven definitions (leaders, weapons, disasters, tuning).
## Nothing in core/ hardcodes game content — it all comes from res://data/*.json.

var leaders: Array = []
var warheads: Array = []
var missiles: Array = []
var bombers: Array = []
var defenses: Array = []
var disasters: Array = []
var tuning: Dictionary = {}
var ai: Dictionary = {}

var _by_id: Dictionary = {}


static func load_all(data_dir: String = "res://data") -> NWDefs:
	var d := NWDefs.new()
	d.leaders = _read_json(data_dir + "/leaders.json")
	var weapons: Dictionary = _read_json(data_dir + "/weapons.json")
	d.warheads = weapons.get("warheads", [])
	d.missiles = weapons.get("missiles", [])
	d.bombers = weapons.get("bombers", [])
	d.defenses = weapons.get("defenses", [])
	d.disasters = _read_json(data_dir + "/disasters.json").get("disasters", [])
	d.tuning = _read_json(data_dir + "/tuning.json")
	d.ai = _read_json(data_dir + "/ai.json")
	for group in [d.leaders, d.warheads, d.missiles, d.bombers, d.defenses, d.disasters]:
		for item in group:
			d._by_id[item["id"]] = item
	d._validate()
	return d


static func _read_json(path: String):
	var text := FileAccess.get_file_as_string(path)
	assert(text != "", "NWDefs: cannot read " + path)
	var parsed = JSON.parse_string(text)
	assert(parsed != null, "NWDefs: invalid JSON in " + path)
	return parsed


func _validate() -> void:
	assert(leaders.size() == 10, "expected 10 leaders")
	assert(warheads.size() == 4 and missiles.size() == 4, "expected 4 warheads + 4 missiles")
	assert(bombers.size() == 2 and defenses.size() == 2, "expected 2 bombers + 2 defenses")
	assert(disasters.size() == 9, "expected 9 disasters")
	for l in leaders:
		assert(l["personality"] in ["standard", "pacifist", "liar", "chaotic", "warmonger"])
	for p in ["standard", "pacifist", "liar", "chaotic", "warmonger"]:
		assert(ai.get("personalities", {}).has(p), "ai.json missing personality " + p)


func item(id: String) -> Dictionary:
	return _by_id.get(id, {})


func leader(id: String) -> Dictionary:
	return _by_id.get(id, {})


func kind_of(id: String) -> String:
	for w in warheads:
		if w["id"] == id:
			return "warhead"
	for m in missiles:
		if m["id"] == id:
			return "missile"
	for b in bombers:
		if b["id"] == id:
			return "bomber"
	for d in defenses:
		if d["id"] == id:
			return "defense"
	return ""


func t(key: String, default = null):
	return tuning.get(key, default)


func ti(key: String, default: int = 0) -> int:
	return int(tuning.get(key, default))


func tf(key: String, default: float = 0.0) -> float:
	return float(tuning.get(key, default))