extends "res://tests/mission.gd"

func view(label: String) -> void:
	await wait_steps(6)
	if "--shots" in OS.get_cmdline_user_args(): await shot("beta-"+label)

func check_reflected(item: Node3D, expected: bool) -> void:
	var parts := item.find_children("*","GeometryInstance3D",true,false)
	var valid := not parts.is_empty()
	for part: GeometryInstance3D in parts:
		var reflected: bool = (part.layers & game.reflection.mirror.cull_mask)!=0
		valid = valid and reflected==expected and (part.layers & game.camera.cull_mask)!=0
	if expected:
		var glass: MeshInstance3D = game.reflection.pane
		var eye: Vector3 = glass.to_local(game.reflection.mirror.global_position)
		var target := glass.to_local(item.global_position)
		var through := eye.lerp(target,-eye.z/(target.z-eye.z))
		var half_size: Vector2 = glass.mesh.size*0.5
		verify(eye.z<0 and target.z>0 and absf(through.x)<half_size.x and absf(through.y)<half_size.y,"Sight line crosses glass for "+str(item.name))
	verify(valid,("Reflect carried " if expected else "Exclude released ")+str(item.name))

func exercise() -> void:
	game.hud.visible = false
	game.quality.apply(false)
	await wait_steps(9)
	await move_to(-5.3,1.8,-1.47)
	await view("feet")
	var body = game.body
	verify(body.shoes.size()==2 and is_zero_approx(body.shoes[0].global_position.y) and is_zero_approx(body.shoes[1].global_position.y),"Both shoes at floor level")
	var walk := InputEventKey.new()
	walk.keycode = KEY_Z
	walk.pressed = true
	Input.parse_input_event(walk)
	Input.flush_buffered_events()
	var lifted := [false,false]
	# Fix the movement interval independently of headless rendering speed.
	for step in 50:
		game.last_render_us = 0
		await process_frame
		for i in 2:
			if body.shoes[i].position.y>0.001: lifted[i] = true
		if lifted[0] and lifted[1]: break
	walk.pressed = false
	Input.parse_input_event(walk)
	Input.flush_buffered_events()
	verify(lifted[0] and lifted[1],"Walking lifts each foot in turn")
	for step in 30:
		game.last_render_us = 0
		await process_frame
		if body.stride.is_zero_approx(): break
	verify(is_zero_approx(body.shoes[0].global_position.y) and is_zero_approx(body.shoes[1].global_position.y),"Feet settle after walking")
	verify(not game.reflection.pane.visible,"Reflection off away from refrigerator")
	var r = game.reception
	await move_to(r.COLD.x,1.08)
	point(r.COLD+Vector3.UP*1.35)
	await view("reflection")
	verify(game.reflection.pane.visible,"Portrait visible on door")
	game.camera.position.x += 0.26
	point(r.COLD+Vector3.UP*1.55)
	await view("oblique")
	check_reflected(r.gun,false)
	game.pick_up(r.gun,game.aim_position())
	await wait_steps(105)
	check_reflected(r.gun,true)
	game.swap_hands()
	game.pick_up(r.meter,game.aim_position())
	await wait_steps(105)
	await view("two-tools")
	check_reflected(r.gun,true)
	check_reflected(r.meter,true)
	for i in 2:
		var hand = game.left_hand if i==0 else game.hand
		var center: Vector3 = body.gloves[i].to_global(Vector3.DOWN*0.097)
		verify(center.distance_to(hand.global_position)<0.001,"Reflected glove follows hand "+str(i))
	game.drop()
	check_reflected(r.meter,false)
	game.swap_hands()
	r.toggle_door()
	await wait_steps(48)
	await move_to(r.COLD.x+0.08,1.99)
	point(r.door.to_global(Vector3(0.703,1.61,0)))
	await wait_steps(36)
	await view("inside-tool")
	check_reflected(r.gun,true)
	game.swap_hands()
	await wait_steps(6)
	check_reflected(r.gun,true)
	game.swap_hands()
	game.drop()
	check_reflected(r.gun,false)
	await view("inside-door")
	var glass: MeshInstance3D = game.reflection.pane
	verify(glass.visible and glass.position.z>0 and glass.global_basis.z.dot(game.camera.position-glass.global_position)>0,"Inner glass reflects the player on the open door")
	r.toggle_door()
	await wait_steps(48)
	await move_to(r.COLD.x,1.29)
	point(r.COLD+Vector3.UP*1.35)
	await wait_steps(5)
	verify(glass.visible and glass.position.z<0,"Closing the door restores the outside reflection")
	var outside = game.get_node("Outside")
	await move_to(0,1.82,-0.05)
	verify(not game.reflection.pane.visible,"Reflection turns off on leaving reception")
	for i in 3:
		outside.settings = [i,[1,3,2][i],[1,3,0][i]]
		outside.rebuild()
		await view("glass"+str(i))
	await move_to(0.35,1.38)
	point(Vector3(0.35,1.2,3))
	await view("analysis-wall")
	quit(1 if failures else 0)
