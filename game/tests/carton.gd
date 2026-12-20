extends "res://tests/cut.gd"

func exercise() -> void:
	await wait_steps(60)
	await move_to(-7.65)
	var box: RigidBody3D = game.reception.boxes[1]
	var original := box.basis
	await take(box)
	verify(box.basis.is_equal_approx(original),"Grab at an angle without snapping")
	var relative: float = box.rotation.y-game.camera.rotation.y
	var start: float = game.camera.rotation.y
	for i in 12:
		rotate_hand(Vector2(PI/game.LOOK_GAIN/12,0))
		await wait_steps(2)
	await wait_steps(12)
	verify(cos(game.camera.rotation.y-start)<-0.999,"Mouse turns camera by 180 degrees")
	verify(cos(box.rotation.y-game.camera.rotation.y-relative)>0.9999,"Same face after mouse half-turn")
	right(true)
	rotate_hand(Vector2(60,0))
	right(false)
	await wait_steps(6)
	var adjusted: float = box.rotation.y-game.camera.rotation.y
	verify(cos(adjusted-relative)<0.95,"Manual rotation changes grip")
	terminal_key(KEY_F)
	await wait_steps(60)
	verify(cos(box.rotation.y-game.camera.rotation.y-adjusted)>0.9999,"Keyboard turn preserves adjusted grip")
	verify(box.basis.y.is_equal_approx(Vector3.UP),"Carton stays upright")
	if "--shots" in OS.get_cmdline_user_args(): await shot("beta-carton-turn")
	await put(game.reception.CHECK)
	var placed := box.basis
	terminal_key(KEY_F)
	await wait_steps(60)
	verify(not game.held and box.basis.is_equal_approx(placed),"Placed carton stays put")
	await move_to(-8.52)
	var r = game.reception
	await take(r.boxes[0])
	await move_to(-5.65,1.35)
	await put(Vector3(-5.65,0,2.65))
	click(r.boxes[0].position+Vector3.UP*0.186)
	await wait_steps(48)
	var paper: RigidBody3D = r.forms[0]
	await take(paper)
	verify(paper.basis.x.dot(game.camera.basis.x)>0.999,"Form faces player when picked up after half-turn")
	if "--shots" in OS.get_cmdline_user_args(): await shot("beta-form-turn")
	point(Vector3(-5.65,1.73,3.5))
	await wait_steps(28)
	verify(paper.rotation.x>1 and paper.basis.x.dot(game.camera.basis.x)>0.999,"Raised form stays readable")
	quit(1 if failures else 0)
