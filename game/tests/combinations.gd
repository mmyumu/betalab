extends "res://tests/hands.gd"

func exercise() -> void:
	var r = game.reception
	var w = game.prep.w
	var b = game.prep.analysis.bench
	var pairs := [
		[r.gun,r.bags[0],"scan"],[r.gun,r.forms[0],"scan"],
		[r.meter,r.bags[0],"temperature"],[r.tags[0],r.bags[0],"label"],
		[b.loose,b.pipette,"tip"],[w.spoon,b.reserve,"reserve"],
		[w.spoon,w.tube,"dose"],[b.pipette,w.tube,"aspirate"],
		[b.pipette,b.vial,"dispense"],[b.bottles.solvent,w.tube,"solvent"],
		[b.bottles.salt,w.tube,"salt"],[b.bottles.is,w.tube,"is"]
	]
	for pair in pairs:
		for reverse in [false,true]:
			await check_pair(pair[0],pair[1],pair[2],reverse)
	game.restart()
	game.hold_left(r.gun)
	game.pick_up(w.spoon,game.aim_position())
	key(KEY_C)
	verify(not game.can_present() and not game.presenting and game.left==r.gun and game.held==w.spoon,"Ignore incompatible pair")
	quit(1 if failures else 0)

func check_pair(tool: RigidBody3D, subject: RigidBody3D, action: String, reverse: bool) -> void:
	game.restart()
	var r = game.reception
	var p = game.prep
	var sample = p.analysis.sample
	p.stored = false
	p.capped = false
	sample.vial_closed = false
	if action in ["aspirate","dispense"]: sample.tip = true
	if action=="aspirate": sample.solvent = 5
	if action=="dispense": sample.tip_ml = 1
	if action in ["reserve","dose"]: p.batch.spoon = 1
	if subject.has_meta("delivery"): r.open_box(0)
	p.hide_item(tool,false)
	p.hide_item(subject,false)
	p.refresh()
	await move_to(0.1)
	game.pick_up(tool if reverse else subject,game.aim_position())
	key(KEY_X)
	game.pick_up(subject if reverse else tool,game.aim_position())
	var original = game.held
	var label := action+" with "+str(tool.name)+(" left" if reverse else " right")
	verify(game.can_present(),label+" available")
	key(KEY_C)
	if action in ["reserve","dose","solvent","aspirate","dispense"]:
		await wait_steps(42)
		var away := Vector3(0,1.5,3)
		press(away,true)
		await wait_steps(56)
		press(away,false)
	key(KEY_C,false)
	if action in ["scan","temperature","label","tip"]: await wait_steps(60)
	if action in ["salt","is"]: await wait_steps(180)
	match action:
		"scan": verify(r.orders[0].registered,label)
		"temperature": verify(r.orders[0].measured>0,label)
		"label": verify(r.orders[0].label==0 and not tool.visible and (game.held==subject if reverse else game.left==subject),label)
		"tip": verify(sample.tip and game.held==subject and not tool.visible,label)
		"reserve": verify(p.batch.reserve==1,label)
		"dose": verify(p.batch.tube==1,label)
		"aspirate": verify(sample.tip_ml==1,label)
		"dispense": verify(sample.vial_ml==1,label)
		"solvent": verify(sample.delivered>0 and sample.missed==0,label)
		"salt": verify(sample.salts==1 and sample.missed==0,label)
		"is": verify(sample.standard==1 and sample.missed==0,label)
	if action not in ["tip","label"]:
		verify(not game.presenting and game.held==original and game.left==(tool if reverse else subject),label+" restores hands")
