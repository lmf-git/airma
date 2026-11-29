class_name Campaign
extends Node
## The campaign: a run of scripted missions, played in order.
##
## A mission is a script (`CampaignMission`) that reads like a screenplay:
## lines of radio, an objective, the wait for the player to get somewhere or
## for a room to be cleared, the next objective. Underneath it is the game's
## own fighting: a street fight with nobody put down but what the script puts
## down (`CqbMatch.scripted`), a tank, the gunship's guns, a jet.
##
## This node runs one mission. It owns the screens (`CampaignHud`), keeps the
## checkpoint the player comes back to, ticks the script, and decides when it
## is over. It is freed with the mission (`MatchSweep.clear_mission`).

signal tick(dt: float)

## In playing order. `kind` says what it is built on:
##   foot      on foot in a town, with a squad
##   armour    crewing a vehicle through a town
##   gunship   on the guns of an AC-130 over a town, covering a squad
##   air       a jet, over the valley
const MISSIONS := [
	{"id": "first_light", "title": "FIRST LIGHT", "kind": "foot", "vehicle": "foot",
		"town": 0, "weather": "dusk", "kit": ["carbine", "law"],
		"when": "Day 1 — 05:12", "who": "Cpl. Reyes, 2nd Recon Platoon",
		"script": "res://scripts/game/missions/first_light.gd",
		"blurb": "Into the town on foot before the sun is up. Take the market, silence the AA gun that is keeping our aircraft out, and hold for the counterattack."},
	{"id": "iron_road", "title": "IRON ROAD", "kind": "armour", "vehicle": "veh:m1a2",
		"town": 2, "weather": "overcast", "kit": ["carbine", "smg"],
		"when": "Day 1 — 11:40", "who": "Sgt. Okonkwo, Hammer 3 (M1A2)",
		"script": "res://scripts/game/missions/iron_road.gd",
		"blurb": "Lead the armour up the main road. Their tanks are dug in at the far end, and every alley has a man with a rocket in it."},
	{"id": "night_watch", "title": "NIGHT WATCH", "kind": "gunship", "vehicle": "foot",
		"town": 3, "weather": "dusk", "kit": ["carbine", "smg"],
		"when": "Day 1 — 19:55", "who": "TV operator, Wraith 2-1 (AC-130J)",
		"script": "res://scripts/game/missions/night_watch.gd",
		"blurb": "Overhead in the gunship. A recon team is on foot in the town below and has to get out of it. Keep them alive — and know which dots are ours."},
	{"id": "hammerfall", "title": "HAMMERFALL", "kind": "air", "vehicle": "a10",
		"town": -1, "weather": "scattered", "kit": [],
		"when": "Day 2 — 06:30", "who": "Capt. Lindqvist, Hog 1 (A-10C)",
		"script": "res://scripts/game/missions/hammerfall.gd",
		"blurb": "The ground war needs the sky. Take down the SAM belt and the radar north of the field, break up the armour at the depot, and deal with whatever comes up to meet you."},
	{"id": "last_stand", "title": "LAST STAND", "kind": "foot", "vehicle": "foot",
		"town": 1, "weather": "overcast", "kit": ["carbine", "law"],
		"when": "Day 3 — 16:05", "who": "Cpl. Reyes, 2nd Recon Platoon",
		"script": "res://scripts/game/missions/last_stand.gd",
		"blurb": "Everything they have left is coming for the city. Hold the square until the convoy is out, then fight your way to the extraction."},
]

const DIFFICULTIES := ["RECRUIT", "REGULAR", "HARDENED", "VETERAN"]
## What the other side's rounds do, how well they are aimed, and how many
## times you come back from the last checkpoint (-1: as often as it takes).
const DIFF_DMG := [0.32, 0.6, 0.9, 1.25]
const DIFF_SKILL := [0.75, 1.0, 1.15, 1.3]
const DIFF_LIVES := [-1, -1, 3, 0]

const SAVE := "user://campaign.cfg"

## The mission LAUNCH starts, and the difficulty it is played at.
static var pick := 0
static var difficulty := 1

## m:ss
static func clock(secs: float) -> String:
	var t: int = maxi(ceili(secs), 0)
	return "%d:%02d" % [floori(t / 60.0), t % 60]

static func mission_of(i: int) -> Dictionary:
	return MISSIONS[clampi(i, 0, MISSIONS.size() - 1)]

static func vehicle_of(i: int) -> String:
	return String(mission_of(i)["vehicle"])

## How many missions are open: the first, and one past the last one finished.
static func unlocked() -> int:
	var cf := ConfigFile.new()
	if cf.load(SAVE) != OK:
		return 1
	return clampi(int(cf.get_value("progress", "unlocked", 1)), 1, MISSIONS.size())

static func best_of(i: int) -> Dictionary:
	var cf := ConfigFile.new()
	if cf.load(SAVE) != OK:
		return {}
	return cf.get_value("best", String(mission_of(i)["id"]), {})

static func _record(i: int, secs: float, diff: int) -> void:
	var cf := ConfigFile.new()
	cf.load(SAVE)
	var open: int = int(cf.get_value("progress", "unlocked", 1))
	cf.set_value("progress", "unlocked", clampi(maxi(open, i + 2), 1, MISSIONS.size()))
	var key := String(mission_of(i)["id"])
	var was: Dictionary = cf.get_value("best", key, {})
	if was.is_empty() or diff > int(was.get("diff", -1)) \
			or (diff == int(was.get("diff", -1)) and secs < float(was.get("secs", 1e9))):
		cf.set_value("best", key, {"secs": secs, "diff": diff})
	cf.save(SAVE)

# ------------------------------------------------------------------ the run
var world: World
var index := 0
var spec: Dictionary = {}
var script_obj: CampaignMission = null
var hud: CampaignHud = null
var over := false
var won := false
var elapsed := 0.0
var deaths := 0
var lives := -1
var kills := 0
## Where the player comes back after he is killed, and which way he faces.
var checkpoint := Vector3.ZERO
var checkpoint_yaw := 0.0
## Things that end the mission the moment they are true: [Callable, reason].
var _fail_when: Array = []
var _prev_weather := ""
var _cleanup: Array = []

func begin(w: World, i: int) -> void:
	world = w
	index = clampi(i, 0, MISSIONS.size() - 1)
	spec = mission_of(index)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# Always BLUE, always the western side's kit: this is somebody's story.
	CqbMatch.offline_side = 0
	CqbMatch.side_settled = true
	CqbMatch.enemy_dmg = float(DIFF_DMG[difficulty])
	CqbMatch.enemy_skill = float(DIFF_SKILL[difficulty])
	CqbMatch.campaign_kit = (spec["kit"] as Array).duplicate()
	lives = int(DIFF_LIVES[difficulty])
	var sites: Array = world.scenery.sites if is_instance_valid(world.scenery) else []
	if int(spec["town"]) >= 0 and not sites.is_empty():
		CqbMatch.town = int(spec["town"]) % sites.size()
	_prev_weather = String(Sim.weather)
	world.set_weather(String(spec["weather"]))
	match String(spec["kind"]):
		"foot", "gunship":
			world.street_fight.setup_cqb("cqb", true)
		"armour":
			world.street_fight.setup_cqb("ground", true)
		"air":
			_setup_air()
	hud = CampaignHud.new()
	hud.name = "CampaignHud"
	hud.campaign = self
	world.hud.get_parent().add_child(hud)
	hud.title_card(String(spec["title"]), [String(spec["when"]), town_name(), String(spec["who"])])
	mark_checkpoint()
	var sc: Script = load(String(spec["script"]))
	script_obj = sc.new()
	script_obj.c = self
	script_obj.world = world
	script_obj.fight = world.cqb
	# not awaited: it runs alongside, a tick at a time
	script_obj.run()

func town_name() -> String:
	if String(spec["kind"]) == "air":
		return "The northern valley"
	if is_instance_valid(world.cqb) and not world.cqb.site.is_empty():
		return String(world.cqb.site.get("name", "Unknown"))
	return "Unknown"

## Airborne south of the field heading north, the way a strike starts.
func _setup_air() -> void:
	var p := world.player
	p.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-4.0)), Vector3(-500.0, 3200.0, 6500.0))
	p.linear_velocity = -p.global_transform.basis.z * world._entry_speed(230.0)
	p.gear_down = false
	p.gear_anim = 0.0
	p.throttle = 0.8
	p.power = 0.8
	world._reset_interp.call_deferred(p)
	world.mode = GameMode.new()
	world.mode.name = "GameMode"
	world.add_child(world.mode)
	world.mode.start("campaign")
	world.hud.mode = world.mode

## Put away whatever this mission set that outlives a node: the weather.
func shut() -> void:
	over = true
	if _prev_weather != "" and is_instance_valid(world):
		world.set_weather(_prev_weather)
	for n in _cleanup:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_cleanup.clear()
	if is_instance_valid(hud):
		hud.queue_free()

## Something the script made that the sweep would not find: freed with it.
func own(n: Node) -> void:
	_cleanup.append(n)

func _process(dt: float) -> void:
	if _end_in > 0.0:
		_end_in -= dt
		if _end_in <= 0.0:
			_end_screen()
	if over:
		return
	elapsed += dt
	for f in _fail_when:
		if (f[0] as Callable).call():
			fail(String(f[1]))
			return
	tick.emit(dt)

# ---------------------------------------------------------------- the player
## Where the player is, in whatever he is in.
func me() -> Node3D:
	if is_instance_valid(world.tank):
		return world.tank
	if world.on_foot and is_instance_valid(world.walker):
		return world.walker
	if is_instance_valid(world.player):
		return world.player
	return null

func mark_checkpoint() -> void:
	var m := me()
	if m == null:
		return
	checkpoint = m.global_position
	if is_instance_valid(world.walker) and m == world.walker:
		checkpoint_yaw = world.walker.yaw
	if is_instance_valid(hud) and elapsed > 1.0:
		hud.flash("CHECKPOINT")

## The player has been killed on foot. Back to the checkpoint, unless that
## was the last life the difficulty allows.
func player_died() -> void:
	deaths += 1
	if over:
		return
	if lives == 0 or (lives > 0 and deaths > lives):
		fail("You were killed in action.")
		return
	if is_instance_valid(hud):
		var left := "" if lives < 0 else "  —  %d left" % (lives - deaths + 1)
		hud.flash("KIA — BACK TO THE LAST CHECKPOINT" + left)

## Asked by the crew as he is put back on his feet.
func respawns() -> bool:
	return not over

func fail_when(cond: Callable, reason: String) -> void:
	_fail_when.append([cond, reason])

func clear_fail_conditions() -> void:
	_fail_when.clear()

# ------------------------------------------------------------------- the end
func win() -> void:
	if over:
		return
	over = true
	won = true
	_record(index, elapsed, difficulty)
	if is_instance_valid(world.cqb):
		kills = maxi(kills, world.cqb.kills)
	Sim.report("MISSION COMPLETE — %s" % String(spec["title"]), Sim.Ev.GOOD)
	if is_instance_valid(hud):
		hud.flash("MISSION COMPLETE")
	_end_in = 3.0

func fail(reason: String) -> void:
	if over:
		return
	over = true
	won = false
	_reason = reason
	Sim.report("MISSION FAILED — %s" % reason, Sim.Ev.BAD)
	if is_instance_valid(hud):
		hud.flash("MISSION FAILED")
	_end_in = 2.0

var _end_in := -1.0
var _reason := ""

func _end_screen() -> void:
	var ok := won
	var reason := _reason
	if not is_instance_valid(hud):
		return
	if is_instance_valid(world.cqb):
		kills = maxi(kills, world.cqb.kills)
	var lines: Array = [
		"Time  %s" % Campaign.clock(elapsed),
		"Kills  %d" % kills,
		"Deaths  %d" % deaths,
		"Difficulty  %s" % String(DIFFICULTIES[difficulty]),
	]
	var next_ok: bool = ok and index + 1 < MISSIONS.size()
	Sim.menu_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.end_screen(ok, String(spec["title"]), reason, lines, next_ok,
		index + 1 >= MISSIONS.size() and ok)

## From the end screen.
func play(i: int) -> void:
	Campaign.pick = clampi(i, 0, MISSIONS.size() - 1)
	Sim.menu_open = false
	if is_instance_valid(world.menu):
		world.menu.sync_campaign()
	world._start.call_deferred(Campaign.vehicle_of(Campaign.pick), "campaign")

func to_hangar() -> void:
	Sim.menu_open = false
	if is_instance_valid(hud):
		hud.close_end()
	if is_instance_valid(world.menu):
		world.menu.sync_campaign()
	world.controls.pause()
	world.controls.pause_to_hangar()
