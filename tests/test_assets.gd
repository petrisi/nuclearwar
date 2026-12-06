extends SceneTree
## Asset integrity: every sprite/sfx/music file the scenes reference must exist
## and import. Run: godot --headless --path . -s tests/test_assets.gd

const Defs = preload("res://core/defs.gd")

var checks := 0
var failures: Array = []


func _init() -> void:
	var sprites := ["desert", "dunes", "sun", "logo", "icon",
		"arrow_r", "pad_ready", "pad_loaded", "loop_diagram", "intercept_diagram"]
	for i in 5:
		sprites.append("face_%d" % i)
	for c in ["tent", "hut", "cottage", "mansion", "metropolis", "crater", "dome"]:
		sprites.append("city_" + c)
	for m in ["carnage", "gravedigger", "deathbringer", "pacifier"]:
		sprites.append("missile_" + m)
	for w in ["w10", "w20", "w50", "w100"]:
		sprites.append("warhead_" + w)
	for b in ["np1", "gr2"]:
		sprites.append("bomber_" + b)
	for d in ["laser", "peacekeeper"]:
		sprites.append("defense_" + d)
	for f in 4:
		sprites.append("explosion_%d" % f)
	for e in 3:
		sprites.append("earth_%d" % e)
	var defs = Defs.load_all()
	for l in defs.leaders:
		sprites.append("leader_" + l["id"])
	for s in sprites:
		ok(ResourceLoader.exists("res://assets/sprites/%s.png" % s), "sprite missing: " + s)
	for n in NWAudio.SFX:
		ok(ResourceLoader.exists("res://assets/sfx/%s.wav" % n), "sfx missing: " + n)
	ok(ResourceLoader.exists("res://assets/music/title_march.wav"), "music missing")
	var quotes: Dictionary = JSON.parse_string(FileAccess.open("res://data/catchphrases.json", FileAccess.READ).get_as_text())
	for l in defs.leaders:
		ok(quotes.has(l["id"]) and quotes[l["id"]].size() >= 1, "catchphrase missing: " + l["id"])
	# sprites are saved at 2x: even dimensions keep integer scaling crisp
	for s in ["leader_raygun", "city_tent", "face_0"]:
		var t := load("res://assets/sprites/%s.png" % s) as Texture2D
		ok(t != null and int(t.get_width()) % 2 == 0 and int(t.get_height()) % 2 == 0, "2x size: " + s)
	print("\n=== %d checks, %d failures ===" % [checks, failures.size()])
	for f in failures:
		print("FAIL: ", f)
	quit(1 if not failures.is_empty() else 0)


func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)