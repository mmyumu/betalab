extends "res://tests/weigh.gd"

func press(pos: Vector3, down: bool) -> void:
	point(pos)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = game.camera.unproject_position(pos)
	event.pressed = down
	root.push_input(event,true)

func move_to(x: float, z:=1.68, pitch:=-0.38) -> void:
	game.camera.position = Vector3(x,1.73,z)
	game.camera.rotation = Vector3(pitch,0,0)
	await wait_steps(3)

func take(body: RigidBody3D) -> void:
	var aim := body.position
	# Aim above the carton wall when reaching into an open parcel.
	if body in game.reception.bags and game.reception.orders[body.get_meta("order")].bag_inside:
		aim.y += 0.12
	click(aim)
	verify(game.held==body,"Take "+str(body.name))
	await wait_steps(25)

func put(pos: Vector3, button := MOUSE_BUTTON_RIGHT) -> void:
	point(pos)
	await wait_steps(33)
	click(pos,button)
	await wait_steps(110)

func snapshot(label: String) -> void:
	if "--shots" not in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://"+label+".png")

func terminal_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)

func exercise() -> void:
	var p = game.prep
	var w = p.w
	var b = p.batch
	await wait_steps(80)
	await receive_order()
	verify(b.received,"Receive lot")
	await move_to(2.2)
	click(w.screen.position)
	terminal_key(KEY_ENTER)
	verify(not b.submitted,"Reject premature report")
	terminal_key(KEY_ESCAPE)
	await wait_steps(35)
	await move_to(-1.6)
	click(w.motor.position)
	verify(p.task=="" and b.progress==0,"Reject open blender")
	for fruit in p.fruits:
		await move_to(-1.22)
		await take(fruit)
		await put(w.BOARD)
		verify(p.board_fruit()==fruit,"Place on board")
		await move_to(-1.93)
		await take(w.knife)
		point(fruit.position)
		await wait_steps(30)
		click(fruit.position)
		await wait_steps(52)
		verify(p.portions.size()==2,"Cut with one click")
		if fruit==p.fruits[0]:
			await snapshot("knife")
		if failures:
			print(fruit.position,w.knife.position,p.destination,game.held)
			quit(1)
			return
		await put(w.knife.get_meta("home")-Vector3.UP*0.03)
		for half in p.portions.duplicate():
			await take(half)
			await put(w.JAR+Vector3.UP*0.60)
			verify(not game.held,"Drop in blender")
	verify(b.jar==562 and b.loaded_mass()==562,"Mass of six halves")
	await snapshot("blender")
	click(w.lid.to_global(Vector3(0,0,0.23)))
	await wait_steps(48)
	verify(b.closed,"Lid closed")
	press(w.motor.position,true)
	await wait_steps(60)
	press(w.motor.position,false)
	verify(b.progress>0 and b.progress<1,"Interrupt motor")
	var partial: float = b.progress
	game.options.show_pause()
	await process_frame
	await process_frame
	game.options.close()
	verify(b.progress==partial and not paused,"Pause preserves batch")
	press(w.motor.position,true)
	await wait_steps(310)
	press(w.motor.position,false)
	verify(b.progress==1,"Homogeneous batch")
	click(w.lid.to_global(Vector3(0,0,0.23)))
	await wait_steps(48)
	verify(not b.closed,"Lid open")
	await move_to(1.34,2.1,-0.6)
	click(w.drawer.position)
	await wait_steps(60)
	verify(w.tube.visible,"Open drawer")
	await snapshot("drawer")
	await take(w.tube)
	await put(game.balance.position+Vector3.UP*0.253)
	verify(game.balance.gross==22,"Capped tube on pan")
	click(game.balance.button.global_position)
	verify(not b.tared,"Reject tare with cap")
	click(w.tube.position+Vector3.UP*0.134)
	verify(game.held==w.cap,"Uncap")
	await put(Vector3(1.24,0.92,0.21))
	click(game.balance.button.global_position)
	verify(b.tared and game.balance.tare==18,"Tare uncapped V01")
	await take(w.spoon)
	for i in 2:
		await move_to(-2.22)
		await put(w.JAR+Vector3.UP*0.60,MOUSE_BUTTON_LEFT)
		verify(b.spoon==6,"Collect pulp")
		await move_to(0.7)
		point(w.tube.position)
		await wait_steps(35)
		press(w.tube.position,true)
		await wait_steps(56)
		if i==1: await snapshot("dose")
		await wait_steps(179 if i==0 or "--excess" in OS.get_cmdline_user_args() else 89)
		press(w.tube.position,false)
		await wait_steps(55)
		verify(b.total()==562,"Mass conserved")
	if "--excess" in OS.get_cmdline_user_args():
		verify(b.recorded and b.weighed==12 and b.tube==12,"Detect overdose")
		for i in 2:
			await move_to(0.7)
			click(w.tube.position)
			verify(b.spoon==1,"Remove 1 g")
			await move_to(2.7,2.4,-0.46)
			await put(w.bin.position+Vector3.UP*0.32,MOUSE_BUTTON_LEFT)
			verify(b.spoon==0 and b.discarded==i+1 and b.total()==562,"Discard with conservation")
		await move_to(0.7)
	verify(b.recorded and b.tube==10 and game.balance.gross==28,"Stable net 10 g")
	await put(Vector3(1.42,0.92,-0.16))
	await take(w.cap)
	await put(w.tube.position)
	verify(p.capped,"Cap tube")
	await move_to(2.1)
	click(w.screen.position)
	terminal_key(KEY_ENTER)
	verify(b.submitted,"LIMS validates V01")
	await wait_steps(46)
	await snapshot("lims")
	terminal_key(KEY_ESCAPE)
	await wait_steps(35)
	await after_prep()
	game.restart()
	await wait_steps(40)
	verify(not p.batch.received and p.batch.total()==0 and game.items.size()==9+p.analysis.bench.tools.size(),"New batch")
	quit(1 if failures else 0)

func after_prep() -> void:
	pass

func receive_order() -> void:
	var r = game.reception
	var bag: RigidBody3D = r.bags[0]
	await move_to(-8.52)
	await take(r.boxes[0])
	await move_to(-5.65,1.79)
	await put(r.CHECK)
	click(r.boxes[0].position+Vector3.UP*0.186)
	await wait_steps(48)
	verify(r.orders[0].open,"Open carton at inspection station")
	await take(r.forms[0])
	await put(Vector3(-6.19,0.92,-0.25))
	click(bag.position+Vector3(0.17,0.12,-0.17))
	verify(r.orders[0].checked,"Check seal")
	await take(r.meter)
	click(bag.position+Vector3.UP*0.12)
	verify(r.orders[0].measured>0,"Measure arrival temperature")
	await put(r.meter.get_meta("home")-Vector3.UP*0.135)
	await take(r.gun)
	click(bag.position+Vector3.UP*0.12)
	verify(r.orders[0].registered,"Scan bag into LIMS")
	await put(r.gun.get_meta("home")-Vector3.UP*0.154)
	click(r.printer.position)
	await wait_steps(40)
	await take(r.tags[0])
	click(bag.position+Vector3.UP*0.12)
	verify(r.orders[0].label==0,"Label matches bag")
	await take(bag)
	await move_to(-0.66)
	await unpack_on_tray(bag)
	await wait_steps(75)
	verify(r.active==0 and game.prep.batch.intake_flags.is_empty(),"Unpack verified delivery")

func unpack_on_tray(bag: RigidBody3D) -> void:
	var r = game.reception
	var air: Vector3 = game.camera.position+Vector3(0,0,-1)
	click(air)
	verify(game.held==bag and r.active==-1,"No airborne apples when clicking in empty space")
	point(r.TRAY)
	await wait_steps(180)
	click(r.TRAY)
	verify(game.held==bag and r.active==-1,"Left click cannot unpack a carried bag")
	await put(r.TRAY)
	verify(not game.held and bag.visible and r.active==-1,"Placement keeps bag sealed")
	var pose := bag.transform
	point(bag.position)
	terminal_key(game.controls.keys.interact)
	verify(not bag.visible and not game.held,"Interact opens the resting bag")
	await wait_steps(50)
	for j in 3:
		var apple: RigidBody3D = game.prep.fruits[j]
		var expected: Vector3 = pose*r.BAG_FRUIT[j]
		verify(apple.visible and apple.position.distance_to(expected)<0.06 and apple.linear_velocity.length()<0.1,"Apple stays where it was in the bag")
