extends "res://tests/mission.gd"

const Notebook = preload("res://scripts/notebook.gd")
const SAVE := "user://test-hands.cfg"

func key(code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	root.push_input(event,true)

func exercise() -> void:
	await wait_steps(60)
	var r = game.reception
	var p = game.prep
	var a = p.analysis
	var tube = p.w.tube
	var bottle = a.bench.bottles.solvent
	game.pick_up(r.gun,game.aim_position())
	await move_to(r.COLD.x,1.52)
	point(r.COLD+Vector3(0,1.3,-0.43))
	key(KEY_E)
	verify(r.opened and game.held==r.gun,"E opens fridge without dropping scanner")
	key(KEY_X)
	verify(game.left==r.gun and not game.held,"X frees right hand")
	game.pick_up(r.meter,game.aim_position())
	key(KEY_X)
	verify(game.held==r.gun and game.left==r.meter,"X exchanges both tools")
	await wait_steps(48)
	point(r.door.to_global(Vector3(0.65,1.21,0)))
	key(KEY_E)
	verify(r.opened,"Two occupied hands cannot close door")
	verify(Notebook.save(game,SAVE)==OK and Notebook.restore(game,SAVE)==OK,"Save and reload")
	verify(game.held==r.gun and game.left==r.meter,"Restore both hands")
	game.restart()
	verify(not game.left and not game.held and not r.meter.freeze,"Reset hands")
	p.stored = false
	p.capped = false
	p.hide_item(tube,false)
	tube.position = Vector3(0.61,1.311,-0.05)
	p.refresh()
	await move_to(0.64)
	await wait_steps(70)
	await take(tube)
	key(KEY_X)
	game.layout.begin(a.bench.vortex)
	verify(game.layout.moving=="","Instrument requires both hands")
	p.remaining = 0
	await move_to(1.95)
	await take(bottle)
	point(Vector3(2.0,1.2,3.0))
	key(KEY_C)
	await wait_steps(44)
	verify(a.dest=="solvent" and game.left==tube,"C presents tube under bottle")
	press(Vector3(2.0,1.2,3.0),true)
	await wait_steps(52)
	if "--shots" in OS.get_cmdline_user_args(): await shot("betahands-pour")
	press(Vector3(2.0,1.2,3.0),false)
	key(KEY_C,false)
	verify(a.sample.solvent>0 and a.sample.missed==0,"Solvent goes into held tube")
	verify(game.held==bottle and game.left==tube and not game.presenting,"Keep both objects")
	key(KEY_X)
	verify(game.held==tube and game.left==bottle and not tube.freeze,"Recover tube")
	key(KEY_X)
	game.drop()
	game.pick_up(a.bench.pipette,game.aim_position())
	a.sample.tip = true
	var before: float = a.sample.solvent
	key(KEY_C)
	await wait_steps(42)
	click(Vector3(2.0,1.2,3.0))
	key(KEY_C,false)
	verify(a.sample.tip_ml==1 and a.sample.solvent==before-1,"Aspirate from tube in left hand")
	key(KEY_X)
	game.drop()
	game.pick_up(a.bench.vial,game.aim_position())
	key(KEY_X)
	a.sample.vial_closed = false
	key(KEY_C)
	await wait_steps(42)
	click(Vector3(2.0,1.2,3.0))
	key(KEY_C,false)
	verify(a.sample.tip_ml==0 and a.sample.vial_ml==1,"Dispense into vial in left hand")
	verify(Notebook.save(game,SAVE)==OK and Notebook.restore(game,SAVE)==OK,"Save bench tools")
	verify(game.left==a.bench.vial and game.held==a.bench.pipette and a.sample.vial_ml==1,"Restore vial and pipette")
	game.restart()
	await move_to(0.1)
	point(game.balance.position)
	game.layout.begin(game.balance.base)
	await wait_steps(10)
	verify(game.hand.visible and game.left_hand.visible and game.left_hand.position.x<game.hand.position.x,"Two gloves grip balance")
	if "--shots" in OS.get_cmdline_user_args(): await shot("betahands-balance")
	game.layout.cancel()
	await wait_steps(5)
	verify(not game.hand.visible and not game.left_hand.visible,"Release both hands")
	await check_turns()
	quit(1 if failures else 0)

func check_turns() -> void:
	stage_apples()
	await move_to(0.1,1.68,0.0)
	var p = game.prep
	var r = game.reception
	var bottle = p.analysis.bench.bottles.solvent
	for item: RigidBody3D in [r.gun,r.meter,p.w.knife,p.w.spoon,bottle,p.analysis.bench.pipette,p.fruits[0],game.bowl]:
		game.camera.rotation = Vector3(0,0.32,0)
		game.pick_up(item,game.aim_position())
		game.grip.begin_turn()
		game.grip.turn(item,Vector2(62,85),game.camera.rotation.y)
		game.grip.rotating = false
		await wait_steps(4)
		var pose := item.basis
		game.camera.rotation = Vector3(0.15,0.32-PI,0)
		await wait_steps(4)
		verify(item.basis.is_equal_approx(Basis(Vector3.UP,PI)*pose),"Half-turn preserves adjusted grip on "+str(item.name))
		if item!=game.bowl:
			key(KEY_X)
			game.camera.rotation = Vector3(0,0.32,0)
			await wait_steps(4)
			verify(game.left==item and item.basis.is_equal_approx(pose),"Left hand follows turn with "+str(item.name))
			key(KEY_X)
			await wait_steps(4)
			verify(game.held==item and item.basis.is_equal_approx(pose),"Swap keeps orientation of "+str(item.name))
		game.drop()
