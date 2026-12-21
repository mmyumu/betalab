extends "res://tests/hands.gd"

func exercise() -> void:
	var stock = game.storage.supplies
	var p = game.prep
	var b = p.analysis.bench
	await wait_steps(48)
	for item in [p.w.spoon,p.w.knife,b.pipette,b.loose,b.vial,b.stopper,p.w.cap,p.w.tube]:
		game.restart()
		var first: RigidBody3D
		var place: Vector3
		var model: RigidBody3D = stock.slots[item]
		var u: Dictionary = stock.drawers[model]
		await move_to(u.door.position.x,1.74)
		for count in 2:
			click(u.door.position)
			await wait_steps(54)
			var display: RigidBody3D = item if item==p.w.tube and count==0 else model
			verify(u.open and display.visible,"Refill "+str(item.name))
			point(display.global_position)
			if "--shots" in OS.get_cmdline_user_args() and count==0:
				await wait_steps(4)
				await shot("qa-drawer"+str(item.name))
			click(display.global_position)
			verify(game.held!=null and stock.slots.get(game.held)==model and game.held!=first,"Distinct supply "+str(item.name))
			if not game.held:
				print(game.look(game.aim_position()),model.global_position)
				break
			if count==0:
				first = game.held
				match stock.kinds[model]:
					"tube":
						p.analysis.sample.add("salt")
						p.capped = false
						p.batch.tube = 5
						p.batch.tube_ng = 42
					"spoon": p.batch.spoon = 3
					"vial":
						p.analysis.sample.vial_ml = 1.25
						p.analysis.sample.vial_closed = true
					"pipette":
						p.analysis.sample.tip = true
						p.analysis.sample.tip_ml = 0.4
						p.analysis.amount = 0.6
				p.refresh()
				await put(Vector3(u.door.position.x,0.918,0.42))
				place = first.position
				click(u.door.position)
				await wait_steps(54)
				verify(not u.open,"Close drawer")
		if game.held and first:
			verify(first.visible and first.position.distance_to(place)<0.04,"Original stays put "+str(item.name))
			var kind: String = stock.kinds[model]
			verify(stock.capture(kind)==stock.defaults[model],"Unused "+kind)
			if kind=="tube": verify(p.batch.total()==5 and not b.layer.visible and not p.w.filling.visible,"No cloned material")
			verify(Notebook.save(game,SAVE)==OK and Notebook.restore(game,SAVE)==OK and game.held==item,"Reload "+kind)
			game.drop()
			await wait_steps(4)
			var original: RigidBody3D
			for obj in stock.copies:
				if obj.position.distance_to(place)<0.04: original = obj
			verify(original!=null,"Original restored "+kind)
			if not original: continue
			click(original.position)
			verify(game.held==original,"Pick original "+kind)
			var sample = p.analysis.sample
			match kind:
				"tube": verify(sample.salts==1 and p.batch.tube_ng==42 and p.batch.total()==5 and not p.capped and b.layer.visible,"Original keeps powder")
				"spoon": verify(p.batch.spoon==3 and p.w.scoop.visible,"Original keeps pulp")
				"vial": verify(sample.vial_ml==1.25 and sample.vial_closed and b.fill.visible,"Original keeps liquid and cap")
				"pipette": verify(sample.tip and sample.tip_ml==0.4 and p.analysis.amount==0.6,"Original keeps cone and setting")
	game.restart()
	verify(stock.copies.is_empty(),"Clear spares")
	await two_tubes()
	quit(1 if failures else 0)

func two_tubes() -> void:
	var p = game.prep
	var a = p.analysis
	var stock = game.storage.supplies
	var tube: RigidBody3D = p.w.tube
	var model: RigidBody3D = stock.slots[tube]
	await move_to(1.64,1.74)
	p.stored = false
	p.hide_item(tube,false)
	tube.rotation = Vector3.ZERO
	tube.position = a.spin_slot()+Vector3.UP*0.146
	a.sample.add("solvent")
	a.sample.temperature = 6.0
	a.lid = true
	a.bench.cover.rotation.x = 0
	a.click(a.bench.spin_key,game.aim_position())
	verify(a.turning,"Start with first tube")
	await wait_steps(4)
	click(p.w.drawer.position)
	await wait_steps(52)
	click(model.global_position)
	verify(game.held!=tube and game.held==p.w.tube and a.rotor_tube==tube,"Take fresh tube during spin")
	verify(Notebook.save(game,SAVE)==OK and Notebook.restore(game,SAVE)==OK,"Save concurrent tubes")
	var spinning: RigidBody3D = a.rotor_tube
	if not spinning or spinning==game.held:
		verify(false,"Restore distinct rotor and hand")
		return
	await wait_steps(490)
	verify(not a.turning and not spinning.freeze and stock.states[spinning].sample.separated>0.99 and a.sample.separated==0,"Only the rotor tube spins")
	verify(stock.states[spinning].sample.temperature>7 and a.sample.temperature==21,"Independent temperatures during spin")
	a.lid = false
	game.swap_hands()
	game.pick_up(spinning,game.aim_position())
	verify(a.sample.solvent==1 and game.left!=spinning,"Two distinct tubes in hand")
	game.swap_hands()
	verify(a.sample.solvent==0 and game.left==spinning,"Swap to empty tube")
	verify(Notebook.save(game,SAVE)==OK and Notebook.restore(game,SAVE)==OK and game.left and game.held and game.left!=game.held,"Reload two tubes in hands")
	game.swap_hands()
	verify(a.sample.solvent==1,"Recover solvent after swapping")
	game.restart()
