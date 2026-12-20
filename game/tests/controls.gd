extends "res://tests/options.gd"

const Controls = preload("res://scripts/controls.gd")
const TEST_FILE := "user://test-controls.cfg"

func shot(page: String) -> void:
	if "--shots" not in OS.get_cmdline_user_args(): return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/beta-"+page+".png")

func mouse(button: MouseButton) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
		root.push_input(event,true)

func exercise() -> void:
	lab.hud.muted = true
	var menu = lab.options
	var page = menu.bindings
	var controls = lab.controls
	controls.path = TEST_FILE
	page.reset()
	await process_frame
	key(KEY_ESCAPE)
	await shot("pause")
	menu.open_bindings()
	await shot("keys")
	page.buttons.swap.pressed.emit()
	key(KEY_E)
	check(page.listening=="swap" and controls.keys.swap==KEY_X,"Conflict leaves binding unchanged")
	key(KEY_ESCAPE)
	check(page.visible and page.listening=="","Escape cancels capture")
	page.buttons.swap.pressed.emit()
	key(KEY_F2)
	check(page.listening=="swap","Keep display shortcuts reserved")
	key(KEY_B)
	check(Controls.new(TEST_FILE).keys.swap==KEY_B,"Read saved binding")
	page.buttons.interact.pressed.emit()
	mouse(MOUSE_BUTTON_MIDDLE)
	check(controls.keys.interact==-MOUSE_BUTTON_MIDDLE,"Bind mouse")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	lab.pick_up(lab.reception.gun,lab.aim_position())
	key(KEY_X)
	check(lab.held==lab.reception.gun,"Old binding inactive")
	key(KEY_B)
	check(lab.left==lab.reception.gun,"New binding swaps hands")
	key(KEY_B)
	var r = lab.reception
	lab.camera.position = Vector3(r.COLD.x,1.73,1.52)
	lab.camera.look_at(r.COLD+Vector3(0,1.3,-0.43))
	mouse(MOUSE_BUTTON_MIDDLE)
	check(r.opened,"New mouse binding opens fridge")
	key(KEY_F2)
	await shot("options")
	menu.open_bindings()
	page.buttons.forward.pressed.emit()
	key(KEY_I)
	check(controls.names.move=="IQSD" and controls.aliases("forward")==[KEY_I],"Movement and hints reflect binding")
	page.reset()
	check(Controls.new(TEST_FILE).keys==controls.DEFAULTS,"Restore defaults")
	key(KEY_ESCAPE)
	check(menu.settings_page.visible,"Return to options")
	key(KEY_ESCAPE)
	check(not paused,"Resume after direct settings")
	key(KEY_J)
	await shot("journal")
	check(menu.journal.visible and "{" not in menu.entries.text,"Journal hints")
	quit(1 if failures else 0)
