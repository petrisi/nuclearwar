extends Control
## HOW TO PLAY: four illustrated pages in console style. All imagery is our own
## (procedural diagrams + game sprites). Opened from the main menu overlay.
signal closed

const TITLES := [
	"THE GAME LOOP",
	"READYING A NUKE",
	"DEFENSE, PROPAGANDA & ATTITUDES",
	"HOTSEAT & CONTROLS",
]
const FACE_NAMES := ["HOSTILE", "UNFRIENDLY", "NEUTRAL", "FRIENDLY", "BENEVOLENT"]

var page := 0
var content: Control
var title_l: Label
var dots_l: Label
var prev_btn: Button
var next_btn: Button


func _ready() -> void:
	NWUi.panel(self, Vector2.ZERO, Vector2(640, 400), NWUi.GRAY3, NWUi.GRAY5)
	var logo := TextureRect.new()
	logo.position = Vector2(188, 6)
	logo.size = Vector2(264, 32)
	logo.texture = NWUi.tex("logo")
	add_child(logo)
	title_l = NWUi.label(self, Vector2(16, 44), Vector2(608, 16), "", NWUi.YELLOW, 12)
	NWUi.panel(self, Vector2(12, 62), Vector2(616, 292), NWUi.GRAY1, NWUi.GRAY5)
	content = Control.new()
	content.position = Vector2(12, 62)
	content.size = Vector2(616, 292)
	add_child(content)
	var back := NWUi.button(self, Vector2(16, 360), Vector2(120, 30), "BACK TO MENU", 10)
	back.pressed.connect(_on_back)
	prev_btn = NWUi.button(self, Vector2(250, 360), Vector2(80, 30), "◀ PREV", 10)
	prev_btn.pressed.connect(_on_prev)
	dots_l = NWUi.label(self, Vector2(338, 368), Vector2(64, 14), "", NWUi.CREAM, 10)
	dots_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	next_btn = NWUi.button(self, Vector2(410, 360), Vector2(80, 30), "NEXT ▶", 10)
	next_btn.pressed.connect(_on_next)
	show_page(0)


func open() -> void:
	visible = true
	show_page(0)


func _on_back() -> void:
	NWAudio.play("cancel")
	visible = false
	closed.emit()


func _on_prev() -> void:
	show_page(maxi(0, page - 1))


func _on_next() -> void:
	show_page(mini(TITLES.size() - 1, page + 1))


func show_page(p: int) -> void:
	page = p
	for c in content.get_children():
		c.queue_free()
	title_l.text = "HOW TO PLAY %d/%d — %s" % [p + 1, TITLES.size(), TITLES[p]]
	dots_l.text = "%d / %d" % [p + 1, TITLES.size()]
	prev_btn.disabled = p == 0
	next_btn.disabled = p == TITLES.size() - 1
	match p:
		0: _page_loop()
		1: _page_nuke()
		2: _page_diplomacy()
		3: _page_controls()


# --- helpers -------------------------------------------------------------
func _spr(n: String, x: float, y: float, w: float = 0, h: float = 0) -> TextureRect:
	var t := TextureRect.new()
	t.position = Vector2(x, y)
	t.texture = NWUi.tex(n)
	if w > 0:
		t.size = Vector2(w, h)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_SCALE
	content.add_child(t)
	return t


func _txt(x: float, y: float, w: float, h: float, s: String, col: Color = NWUi.CREAM, size: int = 9) -> Label:
	var l := NWUi.label(content, Vector2(x, y), Vector2(w, h), s, col, size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


# --- pages ---------------------------------------------------------------
func _page_loop() -> void:
	_spr("loop_diagram", 16, 12)
	_txt(16, 156, 300, 12, "PLAN  ->  RESOLVE  ->  NEXT TURN", NWUi.YELLOW, 9)
	_txt(330, 12, 274, 200,
		"Each turn every nation plans ONE secret action.\n\n" +
		"Hotseat: pass the device; a privacy screen hides each plan until the Global Monitor.\n\n" +
		"Commit by clicking the NUCLEAR WAR logo.\n\n" +
		"The monitor then resolves everything at once: builds & readies, propaganda, launches & intercepts, disasters & eliminations.",
		NWUi.CREAM, 9)
	_txt(16, 180, 590, 100,
		"Affinities shift after every turn and the next turn begins. Cities grow with population " +
		"(tent -> hut -> cottage -> mansion -> metropolis); a nuked city becomes a crater.\n" +
		"WIN: be the last nation standing. Final score = population + 10 per city.\n" +
		"If everybody dies, the Earth shatters and nobody wins.",
		NWUi.CREAM, 9)


func _page_nuke() -> void:
	_spr("missile_carnage", 28, 16)
	_spr("arrow_r", 72, 32)
	_spr("pad_ready", 108, 12)
	_spr("arrow_r", 168, 32)
	_spr("pad_loaded", 204, 12)
	_spr("warhead_w10", 258, 20)
	_spr("arrow_r", 316, 32)
	_spr("explosion_2", 348, 4, 128, 128)
	_txt(20, 140, 80, 40, "1 BUILD\nfactory roll", NWUi.YELLOW, 8)
	_txt(100, 140, 80, 40, "2 READY\nto the pad", NWUi.YELLOW, 8)
	_txt(196, 140, 110, 40, "3 LOAD warhead\n+ pick target city", NWUi.YELLOW, 8)
	_txt(348, 140, 120, 40, "4 MONITOR\nstrike resolves", NWUi.YELLOW, 8)
	_txt(16, 184, 590, 104,
		"BUILD a carrier (missile or bomber). The factory roll scales with your living cities; bigger items are harder.\n" +
		"READY it: the carrier moves to the launch pad (see the PAD readout).\n" +
		"LOAD a warhead (10/20/50/100 Mt) and click an enemy city: the strike fires in THIS turn's monitor.\n" +
		"WARNING: any action other than LOAD on the turn after READY wastes the carrier!\n" +
		"Intercepts happen before impacts: deployed defenses can stop your strike.",
		NWUi.CREAM, 9)


func _page_diplomacy() -> void:
	_spr("intercept_diagram", 16, 8)
	_txt(176, 8, 428, 64,
		"DEFENSE: deploy a system from stockpile; it intercepts incoming strikes THIS turn only. " +
		"Laser Net stops missiles; the Peacekeeper Mega Car stops missiles and bombers.",
		NWUi.CREAM, 9)
	_spr("face_4", 16, 88)
	_spr("arrow_r", 80, 104)
	_spr("city_tent", 112, 92)
	_txt(192, 88, 412, 64,
		"PROPAGANDA: target an enemy city. Success: 1-10M people migrate to your cities. " +
		"Backfire: a disaster hits you (or somebody else). Fizzle: nothing happens.",
		NWUi.CREAM, 9)
	for f in 5:
		_spr("face_%d" % f, 20 + f * 62, 168)
		_txt(16 + f * 62, 226, 60, 12, FACE_NAMES[f], NWUi.YELLOW, 7)
	_txt(16, 244, 590, 44,
		"Click the yellow face on a corner monitor to cycle your attitude. Affinities decay every turn; " +
		"consecutive builds make everyone distrust you. AI leaders hold grudges and gang up on aggressors.",
		NWUi.CREAM, 9)


func _page_controls() -> void:
	_spr("logo", 16, 10)
	_txt(300, 14, 300, 40, "Click the embossed logo to COMMIT your planned action.", NWUi.CREAM, 9)
	_txt(16, 60, 590, 220,
		"VIEW: click a corner portrait to inspect that leader's cities; MY COUNTRY returns to your own.\n\n" +
		"ATTITUDE: click the yellow face beside a portrait to cycle HOSTILE .. BENEVOLENT.\n\n" +
		"TARGET: after LOAD or PROPAGANDA, click an enemy city in the landscape viewer.\n\n" +
		"PASS: with 2+ humans a privacy screen hides each plan; only the monitor reveals them.\n\n" +
		"MONITOR: click anywhere to fast-forward the event ticker; CONTINUE returns to planning.\n\n" +
		"PAD: the right-hand box shows your readied carrier and its loaded megatons.",
		NWUi.CREAM, 9)