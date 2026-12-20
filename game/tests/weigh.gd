extends SceneTree

var game
var failures := 0

func _initialize() -> void:
	game = load("res://lab.tscn").instantiate()
	root.add_child(game)
	game.hud.muted = DisplayServer.get_name()=="headless"
	call_deferred("exercise")

func point(world: Vector3) -> void:
	game.camera.look_at(world)

func click(world: Vector3, button := MOUSE_BUTTON_LEFT) -> void:
	point(world)
	for pressed in [true,false]:
		var evt := InputEventMouseButton.new()
		evt.position = game.camera.unproject_position(world)
		evt.button_index = button
		evt.pressed = pressed
		root.push_input(evt,true)

func wait_steps(n: int) -> void:
	for i in n:
		await physics_frame

func verify(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
	else:
		print("OK ", message)

func transport(item: RigidBody3D, destination: Vector3) -> void:
	var start := item.position
	click(start)
	verify(game.held==item,"Pick "+str(item.name))
	await wait_steps(23)
	if item==game.items[0] and "--shots" in OS.get_cmdline_user_args():
		await shot("hand")
	for i in 33:
		point(start.lerp(destination,(i+1)/33.0))
		await physics_frame
	await wait_steps(28)
	click(destination,MOUSE_BUTTON_RIGHT)
	await wait_steps(170)

func exercise() -> void:
	stage_apples()
	await wait_steps(90)
	if "--shots" in OS.get_cmdline_user_args():await shot("verger")
	var bowl: RigidBody3D = game.bowl
	var scale_node = game.balance
	var apple: RigidBody3D = game.items[0]
	await transport(bowl,scale_node.position+Vector3.UP*0.253)
	verify(scale_node.gross==124,"Empty bowl")
	click(scale_node.button.global_position)
	verify(scale_node.tared_bowl and scale_node.tare==124,"Tare")
	await transport(apple,bowl.position)
	verify(scale_node.gross==310 and scale_node.gross-scale_node.tare==186,"Net apple mass")
	verify(game.last_success,"Lesson complete")
	verify(game.prep.analysis.sample.history.count("Pesée • Pomme rouge • 186 g")==1,"One stable net weighing in journal")
	if "--shots" in OS.get_cmdline_user_args():await shot("weighed")
	await transport(apple,Vector3(-0.88,0.96,0.09))
	verify(scale_node.gross==124 and scale_node.gross==scale_node.tare,"Remove apple")
	await transport(bowl,Vector3(-0.02,0.92,0.19))
	verify(scale_node.gross==0 and scale_node.tare==124,"Negative net without bowl")
	game.restart()
	stage_apples()
	await wait_steps(100)
	verify(scale_node.tare==0 and scale_node.gross==0,"Reset")
	await transport(apple,bowl.position)
	var rim := bowl.position+Vector3(0.17,0.036,0.04)
	click(rim,MOUSE_BUTTON_RIGHT)
	verify(not game.held,"Right does not grab")
	click(rim)
	verify(game.held==bowl and game.cargo.has(apple),"Grab loaded bowl by rim")
	var relative := bowl.to_local(apple.position)
	var pan: Vector3 = scale_node.position+Vector3.UP*0.253
	point(pan)
	await wait_steps(55)
	verify(bowl.to_local(apple.position).distance_to(relative)<0.004,"Transport keeps contents")
	click(pan,MOUSE_BUTTON_RIGHT)
	await wait_steps(190)
	verify(not ("186 g" in game.prep.analysis.journal_text()),"Untared bowl does not reveal fruit weight")
	verify(scale_node.gross==310 and not apple.freeze and game.cargo.is_empty(),"Weigh loaded bowl after carrying")
	await transport(apple,apple.get_meta("home"))
	for i in [1,2]:
		click(scale_node.button.global_position)
		var sample: RigidBody3D = game.items[i]
		await transport(sample,bowl.position)
		verify(scale_node.gross-scale_node.tare==roundi(sample.mass*1000),"Net "+str(sample.name))
		click(scale_node.button.global_position)
		verify(not scale_node.tared_bowl and scale_node.tare==scale_node.gross,"Detect loaded tare")
		await transport(sample,sample.get_meta("home"))
		verify(scale_node.gross==124,"Recover from loaded tare")
	game.camera.rotation.y = 0
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(30,10)
	root.push_input(motion,true)
	await process_frame
	await process_frame
	verify(game.camera.rotation.y<0 and game.aim_position()==root.get_visible_rect().size/2,"FPS look and center aim")
	var quality: float = game.get_viewport().scaling_3d_scale
	for i in 2:
		var toggle := InputEventKey.new()
		toggle.keycode = KEY_F4
		toggle.pressed = true
		root.push_input(toggle,true)
		await wait_steps(4)
		verify((game.get_viewport().scaling_3d_scale==quality)==(i==1),"Switch graphics preset")
	quit(1 if failures else 0)

func shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/"+file+".png")

func stage_apples() -> void:
	game.camera.position = Vector3(0,1.73,1.57)
	game.camera.rotation = Vector3(-0.386,0,0)
	var tray: Vector3 = game.reception.TRAY
	var positions: Array[Vector3] = [tray+Vector3(-0.205,0.129,0.084),tray+Vector3(0,0.129,-0.113),tray+Vector3(0.205,0.129,0.084)]
	game.reception._unpack_bag(0,positions)
