extends "res://tests/hands.gd"

func exercise() -> void:
	var p = game.prep
	var a = p.analysis
	for vessel in [p.w.tube,a.bench.vial]:
		var cap = p.w.cap if vessel==p.w.tube else a.bench.stopper
		for reverse in [false,true]:
			game.restart()
			p.stored = false
			p.capped = false
			a.sample.vial_closed = false
			p.hide_item(vessel,false)
			p.hide_item(cap,false)
			p.refresh()
			game.hold_left(cap if reverse else vessel)
			game.pick_up(vessel if reverse else cap,game.aim_position())
			key(KEY_C)
			key(KEY_C,false)
			await wait_steps(58)
			verify(p.capped if vessel==p.w.tube else a.sample.vial_closed,"C closes "+str(vessel.name))
			verify(not cap.visible and not game.presenting and (game.held==vessel if reverse else game.left==vessel),"Keep vessel in original hand")
	game.restart()
	await wait_steps(48)
	var r = game.reception
	var box: RigidBody3D = r.boxes[1]
	var paper: RigidBody3D = r.forms[1]
	var bag: RigidBody3D = r.bags[1]
	await move_to(-7.88,1.15)
	click(box.position+Vector3.UP*0.186)
	await wait_steps(48)
	point(paper.position)
	await wait_steps(4)
	verify(game.highlight.target==paper and game.highlight.parts.size()>0,"Highlight paper inside carton")
	point(box.position+Vector3.BACK*0.29)
	await wait_steps(4)
	verify(game.highlight.target==box,"Highlight front wall instead of contents")
	click(box.position+Vector3.BACK*0.29)
	verify(game.held==box and r.orders[1].open,"Carry open carton by wall")
	await move_to(-5.71)
	await put(r.CHECK)
	verify(box.position.distance_to(r.CHECK+Vector3.UP*0.186)<0.07,"Place open carton")
	verify(paper.position.distance_to(box.to_global(Vector3.UP*0.137))<0.005 and bag.position.distance_to(box.to_global(Vector3.DOWN*0.008))<0.005,"Both contents follow carton")
	point(box.position+Vector3.BACK*0.29)
	key(KEY_E)
	await wait_steps(48)
	verify(not r.orders[1].open and not paper.visible and not bag.visible and is_equal_approx(box.mass,0.988),"E closes full carton")
	click(box.position+Vector3.UP*0.186)
	await wait_steps(48)
	await take(paper)
	await put(Vector3(-6.38,0.92,-0.28))
	var at := paper.position
	var lid: Node3D = r.flaps[1]
	click(lid.to_global(Vector3.BACK*0.3))
	await wait_steps(48)
	verify(not r.orders[1].open and paper.visible and not bag.visible,"Click lid closes partially emptied carton")
	verify(Notebook.save(game,SAVE)==OK and Notebook.restore(game,SAVE)==OK,"Save partial carton")
	await wait_steps(65)
	click(box.position+Vector3.UP*0.186)
	await wait_steps(48)
	verify(bag.visible and paper.position.distance_to(at)<0.02 and paper.visible,"Reopen without recalling extracted paper")
	point(Vector3(-5.71,3.0,0))
	await wait_steps(4)
	verify(game.highlight.target==null,"Clear highlight off target")
	quit(1 if failures else 0)
