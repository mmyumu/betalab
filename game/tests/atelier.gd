extends "res://tests/hands.gd"

func exercise() -> void:
	await wait_steps(42)
	var p = game.prep
	var a = p.analysis
	var r = game.reception
	var shelf = game.storage
	var archive = shelf.fronts.find_key(shelf.ARCHIVE)
	await move_to(-5.32)
	click(archive.position)
	await wait_steps(52)
	var file = shelf.file
	for i in 2:
		r.open_box(i)
		await wait_steps(42)
		await move_to(r.boxes[i].position.x)
		await take(r.forms[i])
		click(r.bags[i].position+Vector3.UP*0.12,MOUSE_BUTTON_RIGHT)
		await wait_steps(40)
		verify(not game.held and r.forms[i].freeze and r.forms[i].position.y>r.bags[i].position.y+0.14,"Paper rests above bag")
		await take(r.forms[i])
		await move_to(-5.32)
		click(file.folder.position+Vector3.UP*0.23,MOUSE_BUTTON_RIGHT)
		verify(not game.held and not r.forms[i].visible,"Filed receipt")
	verify(Notebook.save(game,SAVE)==OK and Notebook.restore(game,SAVE)==OK,"Save archive")
	click(file.folder.position+Vector3.UP*0.23)
	await wait_steps(55)
	verify(not paused and file.active and r.forms[0].visible,"Read original form in scene")
	key(KEY_RIGHT)
	await wait_steps(34)
	verify(r.forms[1].visible and not r.forms[0].visible,"Next order")
	if "--shots" in OS.get_cmdline_user_args(): await shot("archive-beta")
	key(KEY_ENTER)
	await wait_steps(48)
	verify(game.held==r.forms[1] and not paused,"Retrieve paper")
	game.restart()
	await move_to(1.0,1.77)
	game.options.show_pause()
	game.options.toggle_mode()
	game.options.close()
	await wait_steps(2)
	verify(not game.tutorial and game.hud.card.modulate.a==0,"Free mode")
	game.options.show_pause()
	game.options.toggle_mode()
	game.options.close()
	var tube = p.w.tube
	p.stored = false
	p.capped = false
	p.hide_item(tube,false)
	tube.rotation = Vector3.ZERO
	tube.position = Vector3(1.0,1.06,0.38)
	p.batch.tube = 10
	p.batch.tube_ng = 800
	p.refresh()
	await wait_steps(40)
	game.pick_up(tube,game.aim_position())
	key(KEY_X)
	game.pick_up(a.bench.bottles.salt,game.aim_position())
	key(KEY_C)
	key(KEY_C,false)
	await wait_steps(180)
	verify(a.sample.salts==1 and not game.presenting and a.sample.missed==0,"Single salt dose on tap")
	game.drop()
	game.pick_up(a.bench.bottles.solvent,game.aim_position())
	key(KEY_C)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	root.push_input(wheel,true)
	verify(a.flow==3,"Wheel changes flow in focus")
	await wait_steps(140)
	press(tube.position,true)
	await wait_steps(150)
	press(tube.position,false)
	key(KEY_C,false)
	verify(a.sample.delivered==3 and a.sample.missed==0,"Metered flow")
	game.drop()
	key(KEY_X)
	game.drop()
	tube.position = Vector3(1.0,1.06,0.38)
	p.capped = true
	a.sample.residual = 50
	p.refresh()
	await wait_steps(120)
	verify(a.sample.trapped>0 and p.capped,"Pressure builds")
	verify(Notebook.save(game,SAVE)==OK and Notebook.restore(game,SAVE)==OK,"Save pressure")
	await wait_steps(433)
	verify(not p.capped and p.w.cap.visible and a.sample.popped,"Ejection")
	if "--shots" in OS.get_cmdline_user_args(): await shot("burst-beta")
	await wait_steps(200)
	verify(game.spray.stains.size()>10,"Droplets hit geometry")
	verify(p.batch.total()==10 and p.batch.tube<10 and is_equal_approx(p.batch.tube_ng+p.batch.discarded_ng,800),"Conserve spilled mass and marker")
	var s = a.sample
	s.residual = 30
	s.evolve(8,false,10)
	verify(s.residual==0 and not s.evolve(8,true,10),"Vented tube stays closed")
	game.restart()
	await move_to(-0.74,1.63)
	await wait_steps(70)
	var tool = a.bench.pipette
	verify(absf(tool.basis.y.y)<0.001,"Horizontal pipette")
	await take(tool)
	a.sample.tip = true
	a.refresh()
	await put(Vector3(-0.72,0.92,3.04))
	verify(tool.to_global(Vector3.DOWN*0.42).y>0.918 and absf(tool.basis.y.y)<0.01,"Placed tip clears counter")
	if "--shots" in OS.get_cmdline_user_args(): await shot("pipette-beta")
	quit(1 if failures else 0)
