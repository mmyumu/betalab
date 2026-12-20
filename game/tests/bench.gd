extends "res://tests/mission.gd"

const Notebook = preload("res://scripts/notebook.gd")
const SAVE := "user://test-layout.cfg"

func exercise() -> void:
	var p = game.prep
	var w = p.w
	var b = game.balance
	await wait_steps(72)
	await move_to(0.65)
	click(b.position+Vector3.UP*0.25)
	verify(game.layout.moving=="Balance","Pick scale using tray")
	click(w.board.position,MOUSE_BUTTON_RIGHT)
	verify(not game.layout.valid and game.layout.moving=="Balance","Reject occupied spot")
	var at := Vector3(1.24,0.918,0.04)
	click(at,MOUSE_BUTTON_RIGHT)
	verify(game.layout.moving=="" and b.position.distance_to(at)<0.01,"Move scale")
	if game.layout.moving!="":
		quit(1)
		return
	await wait_steps(25)
	await move_to(1.55)
	p.batch.add(0,186)
	p.batch.closed = true
	p.batch.grind(3)
	p.batch.closed = false
	p.batch.collect()
	p.refresh()
	await take(w.spoon)
	var pan: Vector3 = b.position+Vector3.UP*0.253
	point(pan)
	await wait_steps(55)
	verify(p.deposits.ring.visible and p.deposits.support=="pan","Preview on relocated pan")
	press(pan,true)
	await wait_steps(88)
	press(pan,false)
	await wait_steps(55)
	verify(p.batch.spoon==4 and b.gross==2 and p.batch.spilled==2,"Weigh pulp directly")
	press(pan,true)
	await wait_steps(155)
	press(pan,false)
	await wait_steps(55)
	verify(p.batch.spoon==0 and b.gross==6,"Empty spoon on pan")
	click(pan)
	await wait_steps(55)
	verify(b.gross==0 and p.batch.spoon==6 and p.batch.recovered,"Recover from pan")
	var ground := Vector3(1.51,0,1.14)
	point(ground)
	await wait_steps(75)
	press(ground,true)
	await wait_steps(44)
	press(ground,false)
	await wait_steps(10)
	verify(p.batch.spilled==1 and p.deposits.patches[0].position.y<0.03 and p.batch.total()==186,"Spill onto floor, conserve mass")
	verify(absf(p.batch.spilled_ng+p.batch.spoon_ng+p.batch.jar_ng-186*32)<0.01,"Conserve marker after spilling")
	verify(Notebook.save(game,SAVE)==OK and Notebook.restore(game,SAVE)==OK,"Save and reload layout")
	verify(b.position.distance_to(at)<0.01 and p.deposits.entries.size()==1,"Layout and deposits restored")
	await put(Vector3(1.82,0.918,0.12))
	await wait_steps(8)
	click(ground)
	verify(p.deposits.entries.is_empty() and p.batch.discarded==1 and p.batch.total()==186,"Clean spill without losing mass")
	game.restart()
	await wait_steps(55)
	var bench = p.analysis.bench
	game.camera.position = Vector3(1.2,1.73,1.57)
	click(bench.vortex.position+Vector3.UP*0.23)
	verify(game.layout.moving=="Vortex","Pick vortex")
	at.x = 1.4
	click(at,MOUSE_BUTTON_RIGHT)
	verify(bench.mix_pos().distance_to(at+Vector3.UP*0.255)<0.01 and bench.v_key.position.z>at.z,"Vortex controls follow to opposite bench")
	game.restart()
	stage_apples()
	await wait_steps(50)
	await move_to(-1.22)
	var apple: RigidBody3D = p.fruits[0]
	await take(apple)
	await put(w.BOARD)
	await move_to(-1.85)
	await take(w.knife)
	point(apple.position)
	await wait_steps(50)
	click(apple.position)
	await wait_steps(70)
	var piece: RigidBody3D = p.portions[0]
	game.grip.angle = PI/2
	point(piece.position)
	await wait_steps(55)
	click(piece.position)
	await wait_steps(70)
	await put(w.knife.get_meta("home")-Vector3.UP*0.03)
	for quarter in p.portions.duplicate():
		await take(quarter)
		await put(w.jar.position+Vector3.UP*0.60)
	if "--shots" in OS.get_cmdline_user_args():
		game.quality.apply(false)
		game.hud.visible = false
		game.camera.position = Vector3(-2.39,1.88,0.84)
		point(w.jar.position+Vector3.UP*0.49)
		await wait_steps(8)
		await shot("lab-quarters")
	verify(w.contents.models.size()==3 and p.batch.jar==186,"Three distinct pieces in blender")
	var count := 0
	for entry in w.contents.entries:
		var planes := 0
		for face in entry.faces:
			if face[1]: planes += 1
		if planes==2: count+=1
	verify(count==2,"Both quarters retain the two cut faces")
	verify(Notebook.save(game,SAVE)==OK and Notebook.restore(game,SAVE)==OK and w.contents.models.size()==3,"Restore exact mixer pieces")
	quit(1 if failures else 0)
