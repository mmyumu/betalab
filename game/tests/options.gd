extends SceneTree

var lab
var failures := 0

func _initialize() -> void:
	lab = load("res://lab.tscn").instantiate()
	root.add_child(lab)
	call_deferred("exercise")

func key(code: Key, down := true, repeat := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	event.echo = repeat
	root.push_input(event,true)

func check(ok: bool, label: String) -> void:
	if ok: print("OK ", label)
	else:
		failures += 1
		push_error(label)

func exercise() -> void:
	var menu = lab.options
	await process_frame
	await process_frame
	check(lab.fps,"Start with FPS controls")
	key(KEY_ALT)
	key(KEY_ALT,false)
	check(lab.fps,"Alt does not free cursor")
	key(KEY_F2)
	check(paused and menu.visible and not lab.fps,"Open and pause")
	menu.buttons["vulkan"].pressed.emit()
	check(menu.selected=="vulkan" and "vulkan" in menu.restart_args(),"Select Vulkan")
	menu.buttons["opengl3"].pressed.emit()
	check("gl_compatibility" in menu.restart_args(),"Select OpenGL")
	key(KEY_ESCAPE)
	check(not paused and not menu.visible and lab.fps,"Cancel and restore mouse")
	key(KEY_F2)
	check(menu.selected==menu.saved,"Discard unconfirmed choice")
	key(KEY_F2)
	check(not paused and not menu.visible,"Close with F2")
	key(KEY_ESCAPE)
	check(paused and menu.pause_page.visible and not lab.fps,"Escape pauses FPS")
	menu.settings_button.pressed.emit()
	check(paused and menu.settings_page.visible,"Pause to options")
	key(KEY_ESCAPE)
	check(paused and menu.pause_page.visible,"Options to pause")
	menu.quit_button.pressed.emit()
	check(paused and menu.quit_page.visible,"Quit requires confirmation")
	key(KEY_ESCAPE)
	check(paused and menu.pause_page.visible,"Cancel quit")
	key(KEY_ESCAPE)
	check(not paused and lab.fps,"Resume FPS with Escape")
	quit(1 if failures else 0)
