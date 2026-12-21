extends "res://tests/mission.gd"
const Notebook = preload("res://scripts/notebook.gd")
const SLOT := "user://test-recut.cfg"

func right(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = down
	root.push_input(event,true)

func rotate_hand(movement: Vector2, tilt := false) -> void:
	var event := InputEventMouseMotion.new()
	event.screen_relative = movement
	event.shift_pressed = tilt
	root.push_input(event,true)

func key_e(down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_E
	event.pressed = down
	root.push_input(event,true)

func exercise() -> void:
	stage_apples()
	var p = game.prep
	var w = p.w
	var apple: RigidBody3D = p.fruits[0]
	await wait_steps(110)
	await move_to(-1.22)
	await take(apple)
	point(w.BOARD)
	await wait_steps(50)
	var view: Basis = game.camera.basis
	var before := apple.basis
	right(true)
	rotate_hand(Vector2(155,0))
	await wait_steps(18)
	verify(game.held==apple and before.x.dot(apple.basis.x)<0.4,"Rotate apple while held")
	verify(view.is_equal_approx(game.camera.basis),"View stays fixed during wrist rotation")
	var aligned := apple.basis
	right(false)
	await wait_steps(45)
	verify(game.held==apple and aligned.is_equal_approx(apple.basis),"Release after rotation keeps aligned apple in hand")
	right(true)
	rotate_hand(Vector2(1,1))
	rotate_hand(Vector2(1,0))
	right(false)
	await wait_steps(120)
	verify(not game.held and p.on_board(apple) and aligned.x.dot(apple.basis.x)>0.98,"Separate click with slight jitter places aligned apple")
	await move_to(-1.93)
	await take(w.knife)
	point(apple.position)
	await wait_steps(48)
	var strike: Vector3 = w.knife.position
	click(game.camera.position-game.camera.basis.z)
	await wait_steps(16)
	verify(game.grip.pressing and w.knife.position.y<strike.y-0.01,"Tap starts vertical stroke")
	verify(Vector2(strike.x-w.knife.position.x,strike.z-w.knife.position.z).length()<0.003,"Blade stays on its line")
	await wait_steps(62)
	verify(p.portions.size()==2 and game.held==w.knife and w.knife.position.y>strike.y-0.035,"Single cut and return")
	if p.portions.size()==2:
		await put(w.knife.get_meta("home")-Vector3.UP*0.03)
		var part: RigidBody3D = p.portions[0]
		await take(part)
		point(w.BOARD+Vector3(-0.18,0,0))
		await wait_steps(45)
		right(true)
		rotate_hand(Vector2(40,174),true)
		await wait_steps(18)
		var final_pose := part.basis
		verify(absf(final_pose.y.y)<0.2,"Shift-drag tilts a cut piece")
		right(false)
		await wait_steps(30)
		verify(game.held==part and part.basis.is_equal_approx(final_pose),"Tilted piece remains held")
		right(true)
		right(false)
		await wait_steps(140)
		verify(w.board in part.get_colliding_bodies() and part.linear_velocity.length()<0.02,"Turned piece rests on board")
	game.restart()
	stage_apples()
	await wait_steps(75)
	await move_to(-1.22)
	await take(apple)
	await put(w.BOARD)
	await move_to(-1.93)
	await take(w.knife)
	click(w.BOARD+Vector3(0.24,0,0))
	await wait_steps(110)
	verify(apple.visible and not game.grip.pressing and game.held==w.knife,"A missed strike leaves fruit intact")
	game.camera.look_at(apple.position)
	game.capture(true)
	key_e(true)
	await wait_steps(20)
	key_e(false)
	verify(apple.visible and not game.grip.pressing,"Release E cancels partial stroke")
	key_e(true)
	await wait_steps(125)
	key_e(false)
	verify(p.portions.size()==2 and game.held==w.knife,"Hold E in first person")
	if p.portions.size()!=2:
		quit(1)
		return
	var piece: RigidBody3D = p.portions[0]
	var other: RigidBody3D = p.portions[1]
	var original := roundi(piece.mass*1000)
	point(piece.position)
	game.grip.angle = PI/2
	await wait_steps(48)
	key_e(true)
	await wait_steps(120)
	key_e(false)
	verify(p.portions.size()==3 and other in p.portions,"Recut one piece across its previous face")
	var grams := 0
	for part in p.portions:
		grams += roundi(part.mass*1000)
		if part==other: continue
		var faces := 0
		for polygon in part.get_meta("faces"):
			if polygon[1]: faces += 1
		verify(faces==2 and part.mass*1000<original,"Two cut planes preserved in a quarter")
	verify(grams==186,"Recut conserves grams")
	verify(Notebook.save(game,SLOT)==OK and Notebook.restore(game,SLOT)==OK,"Save and restore recut")
	await wait_steps(30)
	var restored_faces := 0
	for part in p.portions:
		for polygon in part.get_meta("faces"):
			if polygon[1]: restored_faces += 1
	verify(p.portions.size()==3 and restored_faces==5,"Restore both faces on each quarter")
	game.restart()
	stage_apples()
	await wait_steps(66)
	await move_to(-1.22)
	await take(apple)
	await put(w.BOARD)
	await move_to(-1.54)
	await take(w.knife)
	point(apple.position+Vector3.RIGHT*0.079)
	await wait_steps(55)
	key_e(true)
	await wait_steps(120)
	key_e(false)
	verify(p.portions.size()==2,"Slice near skin")
	if p.portions.size()==2:
		var thin: RigidBody3D = p.portions[1]
		# Measure across the cut even when the apple turned on its way to the board.
		var normal: Vector3 = thin.basis.inverse()*w.knife.basis.x
		var projections := PackedFloat32Array()
		for vertex: Vector3 in thin.get_meta("points"):
			projections.append(normal.dot(vertex))
		projections.sort()
		var thickness := projections[-1]-projections[0]
		verify(thin.mass<0.015 and thickness<0.035,"Thin slice %d g, %.1f mm" % [roundi(thin.mass*1000),thickness*1000])
		await put(w.knife.get_meta("home")-Vector3.UP*0.03)
		await take(thin)
		await move_to(0.65)
		await put(game.balance.position+Vector3.UP*0.253)
		var reading := "Pesée • Morceau de pomme rouge • %d g" % roundi(thin.mass*1000)
		verify(reading in p.analysis.journal_text(),"Record measured slice on bare pan")
		verify(Notebook.save(game,SLOT)==OK and Notebook.restore(game,SLOT)==OK,"Save measured slice")
		await wait_steps(72)
		verify(p.analysis.sample.history.count(reading)==1,"Reload does not repeat the weighing")

	game.restart()
	await wait_steps(48)
	var r = game.reception
	click(r.boxes[1].position+Vector3.UP*0.186)
	await wait_steps(48)
	var paper: RigidBody3D = r.forms[1]
	await take(paper)
	point(Vector3(-7.88,1.71,0))
	await wait_steps(35)
	var initial := paper.basis
	right(true)
	for i in 30: rotate_hand(Vector2(2,0))
	right(false)
	await wait_steps(35)
	verify(game.held==paper and initial.x.dot(paper.basis.x)<0.9,"Slow rotation persists while reading delivery form")
	right(true)
	rotate_hand(Vector2(-60,0))
	right(false)
	await wait_steps(35)
	verify(game.held==paper and initial.is_equal_approx(paper.basis),"Rotate form again without releasing it")
	await put(Vector3(-7.88,0.92,0.32))
	verify(not game.held,"Next right click releases form")
	quit(1 if failures else 0)
