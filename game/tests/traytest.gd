extends "res://tests/hands.gd"

func exercise() -> void:
	var p = game.prep
	var a = p.analysis
	var b = a.bench
	var r = game.reception
	stage_apples()
	await move_to(-0.65)
	await wait_steps(60)
	await take(p.fruits[0])
	var start: float = game.grip.lift
	var basis: Basis = game.held.basis
	game.pose_button(game.aim_position(),true)
	var drag := InputEventMouseMotion.new()
	drag.screen_relative = Vector2(0,75)
	root.push_input(drag,true)
	game.pose_button(game.aim_position(),false)
	verify(game.held==p.fruits[0] and game.grip.lift<start-0.1 and game.held.basis.is_equal_approx(basis),"Vertical drag lowers the hand without rotation or release")
	await move_to(r.COLD.x,1.52)
	r.toggle_door()
	await wait_steps(54)
	var spot: Vector3 = r.shelves[1].position+Vector3(-0.17,0.02,-0.23)
	await put(spot)
	var first: Vector3 = p.fruits[0].position
	game.pick_up(p.fruits[1],game.aim_position())
	await put(spot)
	verify(game.held==p.fruits[1] and p.fruits[0].position.distance_to(first)<0.02,"Occupied spot keeps second fruit in hand")
	await put(spot+Vector3.RIGHT*0.42)
	verify(not game.held and absf(p.fruits[1].position.y-first.y)<0.04,"Two apples side by side")
	r.toggle_door()
	await wait_steps(52)
	verify(Notebook.save(game,SAVE)==OK and Notebook.restore(game,SAVE)==OK,"Save closed fridge")
	r.toggle_door()
	await wait_steps(70)
	for i in 2:
		var apple: RigidBody3D = p.fruits[i]
		verify(absf(apple.position.y-first.y)<0.04 and apple.position.z>r.door.position.z,"Fridge retains fruit after closing")
	game.restart()
	await move_to(-2.2,1.62)
	p.stored = false
	p.hide_item(p.w.tube,false)
	p.w.tube.rotation = Vector3.ZERO
	game.pick_up(p.w.tube,game.aim_position())
	await put(b.RACK)
	verify(a.near(p.w.tube,b.RACK) and p.w.tube.position.z+0.09<2.96,"Tube clears inlet")
	game.pick_up(b.vial,game.aim_position())
	await put(b.rack.position)
	verify(game.held==b.vial,"Prevent overlapping vessels")
	await put(Vector3(-1.04,0.918,2.77))
	await take(p.w.tube)
	await put(Vector3(-1.33,0.918,2.76))
	for i in 3:
		game.pick_up(b.references[i],game.aim_position())
		await put(b.reference_slot(i))
	await take(b.references[1])
	await put(Vector3(-1.52,0.918,2.70))
	a.click(b.run_key,game.aim_position())
	verify(a.sample.calibration==[true,false,true],"RUN reflects a manually removed standard")
	await wait_steps(185)
	verify("150" in b.caption and "2 / 3" in b.status,"Skip empty reference position")
	await wait_steps(368)
	verify(not a.sample.running and not a.sample.result.measurable,"Incomplete series reported")
	quit(1 if failures else 0)
