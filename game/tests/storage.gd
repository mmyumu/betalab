extends "res://tests/hands.gd"

func crouch(down: bool) -> void:
	var evt := InputEventKey.new()
	evt.keycode = KEY_CTRL
	evt.pressed = down
	Input.parse_input_event(evt)
	Input.flush_buffered_events()
	await wait_steps(52)

func view(name_: String) -> void:
	if "--shots" in OS.get_cmdline_user_args(): await shot("storage-"+name_)

func exercise() -> void:
	var storage = game.storage
	var file = storage.file
	var r = game.reception
	await move_to(-5.32,1.93)
	await crouch(true)
	verify(game.camera.position.y<0.7,"Ctrl lowers eye")
	point(file.door.position)
	key(KEY_E)
	await wait_steps(54)
	await view("folder")
	for i in 3:
		r.open_box(i)
		game.pick_up(r.forms[i],game.aim_position())
		click(file.origin+Vector3.UP*0.23,MOUSE_BUTTON_RIGHT)
		await wait_steps(4)
	verify(file.papers.size()==3,"Three receipts filed")
	click(file.origin+Vector3.UP*0.24)
	await wait_steps(60)
	await view("zoom")
	key(KEY_LEFT)
	await wait_steps(35)
	verify(file.index==2 and file.papers[2].visible,"Cycle backwards")
	await view("last")
	key(KEY_ESCAPE)
	await wait_steps(48)
	verify(not file.active and game.fps and not file.papers[2].visible,"Put back document")
	point(file.door.position)
	key(KEY_E)
	await wait_steps(55)
	verify(not storage.units[file.door].open,"Close cabinet")
	await move_to(-6.17,1.76)
	await wait_steps(45)
	var door: StaticBody3D
	for candidate in storage.fronts:
		if absf(candidate.position.x+6.17)<0.02: door = candidate
	click(door.position)
	await wait_steps(54)
	var base := Vector3(-6.17,0.109,0.32)
	game.pick_up(r.meter,game.aim_position())
	await put(base)
	verify(not game.held and r.meter.position.distance_to(base+Vector3.UP*0.134)<0.04,"Physical shelf placement")
	await view("shelf")
	click(door.position)
	await wait_steps(55)
	verify(not storage.units[door].open,"Close with contents")
	verify(Notebook.save(game,SAVE)==OK and Notebook.restore(game,SAVE)==OK,"Save furniture")
	await crouch(true)
	click(door.position)
	await wait_steps(55)
	await view("recover")
	await take(r.meter)
	game.drop()
	await move_to(0.0,1.96)
	await crouch(true)
	var drawer: StaticBody3D = storage.fronts.find_key("Rangement 17")
	click(drawer.position)
	await wait_steps(55)
	game.pick_up(game.prep.w.spoon,game.aim_position())
	await put(drawer.position+Vector3(0,-0.085,-0.27))
	verify(not game.held and game.prep.w.spoon.position.distance_to(drawer.position+Vector3(0,-0.085,-0.27))<0.08,"Crouched placement over drawer rim")
	point(drawer.position+Vector3.UP*0.08)
	await view("drawer")
	await crouch(false)
	verify(game.camera.position.y>1.7,"Ctrl release stands")
	await move_to(2.0,1.45)
	var high: StaticBody3D
	for candidate in storage.fronts:
		if candidate.position.y>1.8 and absf(candidate.position.x-2.0)<0.02: high = candidate
	click(high.position)
	await wait_steps(56)
	verify(storage.units[high].open,"Open above the monitor")
	await view("upper")
	click(high.position)
	await wait_steps(56)
	verify(not storage.units[high].open,"Close by aiming inside")
	quit(1 if failures else 0)
