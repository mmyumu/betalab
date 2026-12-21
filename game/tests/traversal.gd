extends "res://tests/hands.gd"

func view(file: String) -> void:
	if "--shots" in OS.get_cmdline_user_args(): await shot("qa-"+file)

func exercise() -> void:
	var p = game.prep
	var r = game.reception
	var a = p.analysis
	var b = a.bench
	await move_to(-5.71,1.85)
	point(r.CHECK+Vector3.UP*0.23)
	await wait_steps(8)
	await view("scale")
	stage_apples()
	await wait_steps(60)
	await move_to(-0.8)
	await take(p.fruits[0])
	for z in [0.83,2.44]:
		for side in [-1,1]:
			game.camera.position = Vector3(-3.9-side*1.35,1.73,z)
			game.camera.rotation = Vector3(-0.55,0 if z<1 else PI,0)
			await wait_steps(50)
			var event := InputEventKey.new()
			event.keycode = KEY_D if (side==1)==(z<1) else KEY_Q
			event.pressed = true
			Input.parse_input_event(event)
			Input.flush_buffered_events()
			for j in 145:
				game.last_render_us = 0
				await physics_frame
			event.pressed = false
			Input.parse_input_event(event)
			Input.flush_buffered_events()
			verify((game.camera.position.x+3.9)*side>0.8 and game.held.position.distance_to(game.camera.position)<2.1,"Cross doorway carrying fruit")
	await move_to(r.COLD.x,1.36)
	click(r.COLD+Vector3(0,1.2,-0.43),MOUSE_BUTTON_RIGHT)
	verify(game.held==p.fruits[0],"Closed door keeps apple in hand")
	r.toggle_door()
	await wait_steps(56)
	for i in 3:
		if i:
			await move_to(-0.65)
			await take(p.fruits[i])
			await move_to(r.COLD.x,1.36)
		var spot: Vector3 = r.shelves[i].position+Vector3(0.22,0.01,-0.21)
		point(spot)
		await wait_steps(215)
		verify(r.shelf==i and game.target_ring.visible,"Preview shelf "+str(i))
		await view("fridge"+str(i))
		await put(spot)
		verify(not game.held and absf(p.fruits[i].position.y-spot.y-0.10)<0.025,"Apple stays on shelf "+str(i))
	game.pick_up(r.meter,game.aim_position())
	click(p.fruits[1].position)
	verify(r.meter_text.text=="4.0°","Measure a cold apple")
	game.drop()
	await take(p.fruits[2])
	key(KEY_R)
	verify(game.held==p.fruits[2],"R does not reset")
	game.restart()
	r.open_box(0)
	await wait_steps(52)
	game.pick_up(r.bags[0],game.aim_position())
	key(KEY_X)
	game.pick_up(r.gun,game.aim_position())
	await wait_steps(90)
	key(KEY_C)
	key(KEY_C,false)
	await wait_steps(37)
	verify(r.beam.visible and game.gesture.tool==r.gun,"Visible scan in progress")
	await view("scan")
	await wait_steps(30)
	verify(r.orders[0].registered and not r.beam.visible,"Brief tap completes scan")
	game.restart()
	await move_to(-2.27,1.61)
	point(b.rack.position)
	await wait_steps(12)
	await view("lc")
	a.click(b.run_key,game.aim_position())
	verify(not true in a.sample.calibration,"No default references")
	game.restart()
	await move_to(0.5)
	p.stored = false
	p.hide_item(p.w.tube,false)
	p.w.tube.rotation = Vector3.ZERO
	game.pick_up(p.w.tube,game.aim_position())
	for i in 2:
		if i: key(KEY_X)
		key(KEY_C)
		await wait_steps(27)
		await view("open"+str(i))
		await wait_steps(33)
		verify(not p.capped and p.w.cap==(game.held if i else game.left),"Open into free hand")
		key(KEY_C)
		await wait_steps(62)
		verify(p.capped and not p.w.cap.visible,"Close again")
	quit(1 if failures else 0)
