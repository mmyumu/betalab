extends "res://tests/weigh.gd"

func exercise() -> void:
	game.hud.visible = false
	var body = game.body
	var fridge: Vector3 = game.reception.COLD
	game.camera.position = Vector3(fridge.x,1.73,1.60)
	point(fridge+Vector3.UP*1.73)
	await wait_steps(30)
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = KEY_CTRL
		key.pressed = down
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		var drift := 0.0
		for i in 48:
			if down and not Input.is_key_pressed(KEY_CTRL):
				Input.parse_input_event(key)
				Input.flush_buffered_events()
			await process_frame
			var collar: Vector3 = body.coat.to_global(Vector3.UP*1.546)
			var neck: Vector3 = body.portrait.to_global(Vector3.UP*1.546)
			drift = maxf(drift,collar.distance_to(neck))
		verify(drift<0.01,"Collar stays at neck throughout crouch and rise (max drift %s)" % drift)
		verify(is_equal_approx(game.camera.position.y,0.85 if down else 1.73),"Ctrl sets eye height %s" % game.camera.position.y)
		if down:
			point(fridge+Vector3.UP*0.85)
			await wait_steps(4)
			verify(game.reflection.pane.visible,"Crouched reflection visible")
			if "--shots" in OS.get_cmdline_user_args(): await shot("crouch-mirror")
			game.camera.rotation.x = -1.47
			await wait_steps(4)
			if "--shots" in OS.get_cmdline_user_args(): await shot("crouch-feet")
	quit(1 if failures else 0)
