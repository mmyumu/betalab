extends "res://tests/hands.gd"

func exercise() -> void:
	if DisplayServer.get_name()=="headless":
		quit()
		return
	var p = game.prep
	var b = p.analysis.bench
	var r = game.reception
	game.quality.apply(false)
	game.hud.visible = false
	r.boxes[1].position = r.CHECK+Vector3.UP*0.19
	await move_to(-5.71,1.93)
	point(r.CHECK+Vector3.UP*0.23)
	await wait_steps(18)
	r.update_gross()
	await shot("qa-weight")
	for i in 3:
		b.references[i].position = b.reference_slot(i)+Vector3.UP*0.083
	b.vial.position = b.RACK+Vector3.UP*0.11
	p.analysis.sample.vial_closed = true
	p.hide_item(b.stopper,true)
	p.refresh()
	await move_to(-2.39,1.68)
	point(b.rack.position+Vector3.UP*0.19)
	await wait_steps(20)
	await shot("qa-loaded")
	for item in [p.w.spoon,b.pipette,b.vial]:
		var model = game.storage.supplies.slots[item]
		var u = game.storage.supplies.drawers[model]
		await move_to(u.door.position.x,1.66)
		click(u.door.position)
		await wait_steps(52)
		point(model.global_position)
		await wait_steps(5)
		await shot("qa-"+str(item.name))
	game.restart()
	r.open_box(0)
	await wait_steps(46)
	game.pick_up(r.bags[0],game.aim_position())
	key(KEY_X)
	game.pick_up(r.gun,game.aim_position())
	await wait_steps(90)
	key(KEY_C)
	await wait_steps(38)
	await shot("qa-scanner")
	quit()
