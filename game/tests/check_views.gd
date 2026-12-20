extends "res://tests/mission.gd"

func exercise() -> void:
	if DisplayServer.get_name()=="headless":
		quit()
		return
	game.quality.apply(false)
	game.hud.visible = false
	await wait_steps(42)
	game.camera.position = Vector3(-2.21,1.71,1.23)
	game.camera.look_at(Vector3(-2.21,1.55,3.12))
	await wait_steps(8)
	await shot("lab-detector")
	game.camera.position = Vector3(1.94,1.71,1.55)
	game.camera.look_at(Vector3(1.94,1.11,3.05))
	await wait_steps(8)
	await shot("lab-reagents")
	game.camera.position = Vector3(1.59,1.73,1.9)
	click(game.prep.w.drawer.position)
	await wait_steps(70)
	await shot("lab-drawer")
	var p = game.prep
	p.stored = false
	p.capped = false
	p.hide_item(p.w.tube,false)
	p.w.tube.rotation = Vector3.ZERO
	p.w.tube.position = game.balance.position+Vector3.UP*0.39
	p.batch.add(0,186)
	p.batch.closed = true
	p.batch.grind(3)
	p.batch.closed = false
	p.batch.collect()
	p.refresh()
	await move_to(1.05,1.22,-0.45)
	await take(p.w.spoon)
	point(p.w.tube.position)
	await wait_steps(48)
	await shot("lab-aim")
	game.restart()
	game.camera.position = Vector3.ZERO+Vector3(0,1.73,1.58)
	var view = game.get_node("Outside")
	for i in 3:
		view.settings = [i,[2,1,3][i],[1,3,0][i]]
		view.rebuild()
		game.camera.look_at(Vector3(0,1.54,-1))
		await wait_steps(4)
		await shot("lab-view"+str(i))
	view.settings = [1,3,3]
	view.rebuild()
	game.options.open()
	await process_frame
	await shot("lab-options")
	quit()
