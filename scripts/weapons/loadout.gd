class_name Loadout
extends RefCounted
## What the player takes up on his own aircraft, and on a launcher vehicle,
## chosen in the hangar and kept between sessions in user://loadouts.cfg.
##
## An aircraft's stations are its own (`JetSpec`): each can take any store
## made to be carried by an aircraft that it has the room and the lift for, or
## nothing at all. A launcher vehicle carries as many rounds as is chosen, from
## none to twice what it comes with. AI aircraft and vehicles keep their own.

const FILE := "user://loadouts.cfg"
## What can be hung on an aircraft at all.
const AIR := ["aim9", "aim120", "agm65", "agm84", "agm88", "agm114", "hydra", "gbu32",
	"cbu97", "b61", "b83"]
## What empties a station.
const NONE := ""

static var _jets := {}
static var _vehicles := {}
static var _loaded := false

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(FILE) != OK:
		return
	if cf.has_section("jets"):
		for id in cf.get_section_keys("jets"):
			_jets[id] = cf.get_value("jets", id, [])
	if cf.has_section("vehicles"):
		for id in cf.get_section_keys("vehicles"):
			_vehicles[id] = cf.get_value("vehicles", id, {})

static func _save() -> void:
	var cf := ConfigFile.new()
	for id in _jets:
		cf.set_value("jets", id, _jets[id])
	for id in _vehicles:
		cf.set_value("vehicles", id, _vehicles[id])
	cf.save(FILE)

# ------------------------------------------------------------------ aircraft
## Every station on aircraft `id`, in order: [bay id, bay kind, what it comes with].
static func stations(id: String) -> Array:
	var out: Array = []
	for bay in JetSpec.get_spec(id)["bays"]:
		for st in bay["stations"]:
			out.append([String(bay["id"]), String(bay["kind"]), String(st["weapon"])])
	return out

## What station `i` of aircraft `id` can carry: the store it comes with first,
## then anything it has the room and the lift for, then nothing.
static func options(id: String, i: int) -> Array:
	var sts: Array = stations(id)
	if i < 0 or i >= sts.size():
		return [NONE]
	var base: String = sts[i][2]
	var bs: Dictionary = WeaponSpec.get_spec(base)
	var internal: bool = String(sts[i][1]) == "internal"
	var lift: float = maxf(float(bs.get("mass", 100.0)) * 2.2, 200.0)
	var room: float = float(bs.get("length", 3.0)) * (1.05 if internal else 1.6)
	var wide: float = float(bs.get("dia", 0.3)) * 1.25 if internal \
		else maxf(float(bs.get("dia", 0.3)) * 2.0, 0.4)
	var out: Array = [base]
	for w in AIR:
		if w == base:
			continue
		var ws: Dictionary = WeaponSpec.get_spec(w)
		if float(ws.get("mass", 0.0)) <= lift and float(ws.get("length", 0.0)) <= room \
				and float(ws.get("dia", 0.0)) <= wide:
			out.append(w)
	out.append(NONE)
	return out

## What the player has chosen for aircraft `id`, station by station.
static func jet(id: String) -> Array:
	_load()
	var sts: Array = stations(id)
	var got: Array = _jets.get(id, [])
	var out: Array = []
	for i in sts.size():
		var w: String = String(got[i]) if i < got.size() else String(sts[i][2])
		out.append(w if options(id, i).has(w) else String(sts[i][2]))
	return out

static func set_station(id: String, i: int, w: String) -> void:
	var cur: Array = jet(id)
	if i < 0 or i >= cur.size():
		return
	cur[i] = w
	_jets[id] = cur
	_save()

## Every station back to what it comes with.
static func reset_jet(id: String) -> void:
	_load()
	_jets.erase(id)
	_save()

## What goes on the wire about the stores on aircraft `id`: this player's
## choice, station by station, so everyone else draws and counts the same
## ones. Empty for anything that is not an aircraft (on foot, a vehicle).
static func wire(id: String) -> Array:
	JetSpec.get_spec(id)
	if not JetSpec._table.has(id):
		return []
	return jet(id)

## `want` (another player's, off the wire) made safe for aircraft `id`: any
## station that names something it cannot carry keeps what it comes with.
static func checked(id: String, want: Array) -> Array:
	var sts: Array = stations(id)
	var out: Array = []
	for i in sts.size():
		var w: String = String(want[i]) if i < want.size() else String(sts[i][2])
		out.append(w if options(id, i).has(w) else String(sts[i][2]))
	return out

## Aircraft `spec` (its id `id`) with the player's stores on it: its own copy.
## A station chosen empty is taken off, pylon and all. `want` is somebody
## else's choice; empty means this player's own.
static func apply_jet(spec: Dictionary, id: String, want: Array = []) -> Dictionary:
	want = jet(id) if want.is_empty() else checked(id, want)
	var same := true
	var i := 0
	for bay in spec["bays"]:
		for st in bay["stations"]:
			if i < want.size() and String(want[i]) != String(st["weapon"]):
				same = false
			i += 1
	if same:
		return spec
	var out: Dictionary = spec.duplicate(true)
	i = 0
	for bay in out["bays"]:
		var keep: Array = []
		for st in bay["stations"]:
			var w: String = String(want[i]) if i < want.size() else String(st["weapon"])
			i += 1
			if w == NONE:
				continue
			st["weapon"] = w
			keep.append(st)
		bay["stations"] = keep
	return out

## A word for a store in the menu.
static func label(w: String) -> String:
	if w == NONE:
		return "— empty —"
	return String(WeaponSpec.get_spec(w).get("name", w))

# ------------------------------------------------------------------ vehicles
## What a vehicle kind carries that can be chosen: ["rounds" or "sam_rounds",
## how many it comes with], or empty for nothing.
static func vehicle_rounds(kind: String) -> Array:
	var kd: Dictionary = VehicleSpec.KINDS.get(kind, {})
	if kd.has("missile") and kd.has("rounds"):
		return ["rounds", int(kd["rounds"])]
	if int(kd.get("sam_rounds", 0)) > 0:
		return ["sam_rounds", int(kd["sam_rounds"])]
	return []

static func vehicle(kind: String) -> int:
	_load()
	var vr: Array = vehicle_rounds(kind)
	if vr.is_empty():
		return 0
	var d: Dictionary = _vehicles.get(kind, {})
	return clampi(int(d.get("rounds", vr[1])), 0, int(vr[1]) * 2)

static func set_vehicle(kind: String, n: int) -> void:
	_load()
	var vr: Array = vehicle_rounds(kind)
	if vr.is_empty():
		return
	_vehicles[kind] = {"rounds": clampi(n, 0, int(vr[1]) * 2)}
	_save()
