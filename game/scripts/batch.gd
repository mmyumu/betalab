extends RefCounted

# Whole grams on this balance. The fictional marker concentration is in
# ng/g (numerically equal to µg/kg); every transfer carries its own mass.
const TARGET := 10
const CAPACITY := 20
const SCOOP := 6
const LEVELS := [[32.0,140.0,58.0],[112.0,76.0,193.0],[11.0,41.0,28.0]]
const FRUIT_G := [186,212,164]
var intake_flags: Array[String] = []
var lot := 0
var received := false
var early := false
var bare := false
var unweighed := false
var incomplete := false
var uneven := false
var spilled := 0
var spilled_ng := 0.0
var recovered := false
var loaded: Array[int] = [0,0,0]
var reserve := 0
var reserve_ng := 0.0
var jar := 0
var stored_grams := 0
var spoon := 0
var tube := 0
var discarded := 0
var jar_ng := 0.0
var spoon_ng := 0.0
var tube_ng := 0.0
var discarded_ng := 0.0
# Only material that has crossed from a solid into the pulp is available
# to a scoop. Each piece keeps the time it has actually spent grinding.
var solids := []
var progress := 0.0
var homogeneity := 1.0
var closed := false
var tared := false
var recorded := false
var submitted := false
var weighed := 0

func weighing_label() -> String:
	return "%d g nets" % weighed if recorded else "Non pesé"

func expected() -> float:
	var ng := 0.0
	for i in 3: ng += FRUIT_G[i]*LEVELS[lot][i]
	return ng/562.0

func loaded_mass() -> int:
	return loaded[0]+loaded[1]+loaded[2]

func note_cut(board: bool) -> void:
	early = early or not received
	bare = bare or not board

func add(index: int, grams: int) -> void:
	early = early or not received
	loaded[index] += grams
	jar += grams
	jar_ng += grams*LEVELS[lot][index]
	solids.append({"index":index,"grams":grams,"remaining":1.0})
	update_progress()

func pulp_mass() -> float:
	var mass := float(jar)
	for part in solids: mass -= part.grams*part.remaining
	return maxf(0,mass)

func pulp_marker() -> float:
	var ng := jar_ng
	for part in solids: ng -= part.grams*part.remaining*LEVELS[lot][part.index]
	return maxf(0,ng)

func update_progress() -> void:
	progress = pulp_mass()/jar if jar else 0.0

func remove_piece(i: int) -> void:
	var part: Dictionary = solids[i]
	assert(part.remaining==1.0)
	loaded[part.index] -= part.grams
	jar -= part.grams
	jar_ng -= part.grams*LEVELS[lot][part.index]
	solids.remove_at(i)
	update_progress()

func grind(seconds: float) -> Array[int]:
	var finished: Array[int] = []
	if not closed or jar==0: return finished
	for i in range(solids.size()-1,-1,-1):
		var part: Dictionary = solids[i]
		part.remaining = maxf(0,part.remaining-seconds/2.5)
		if part.remaining<0.000001:
			finished.append(i)
			solids.remove_at(i)
	update_progress()
	homogeneity = progress
	return finished

func collect() -> void:
	var available := pulp_mass()
	if closed or available<1 or spoon>0: return
	spoon = mini(SCOOP,floori(available))
	var ng := pulp_marker()
	var bias := 1.0+0.48*(1.0-homogeneity)*(-1 if floori(available)%2 else 1)
	spoon_ng = ng if spoon==available else minf(ng,ng*spoon/available*bias)
	jar -= spoon
	jar_ng -= spoon_ng
	incomplete = incomplete or loaded_mass()<562
	uneven = uneven or progress<1
	update_progress()

func dose() -> void:
	if spoon==0 or tube>=CAPACITY: return
	var ng := spoon_ng/spoon
	spoon -= 1
	spoon_ng -= ng
	tube += 1
	tube_ng += ng
	recorded = false
	submitted = false

func spill() -> float:
	var ng := spoon_ng/spoon
	spoon -= 1
	spoon_ng -= ng
	spilled += 1
	spilled_ng += ng
	return ng

func correct() -> void:
	if spoon>0 or tube==0: return
	spoon = 1
	spoon_ng = tube_ng/tube
	tube -= 1
	tube_ng -= spoon_ng
	recorded = false
	submitted = false

func discard() -> void:
	discarded += spoon
	discarded_ng += spoon_ng
	spoon = 0
	spoon_ng = 0

func transfer_reserve() -> void:
	if spoon>0:
		reserve += spoon
		reserve_ng += spoon_ng
		spoon = 0
		spoon_ng = 0
	elif reserve>0:
		spoon = mini(SCOOP,reserve)
		spoon_ng = reserve_ng*spoon/reserve
		reserve -= spoon
		reserve_ng -= spoon_ng

func total() -> int:
	return stored_grams+reserve+jar+spoon+tube+discarded+spilled
