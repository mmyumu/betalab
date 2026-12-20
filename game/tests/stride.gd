extends SceneTree

func _initialize() -> void:
	var lab = load("res://scripts/lab.gd").new()
	root.add_child(lab)
	for hz in [60.0,120.0]:
		lab.last_render_us = 0
		var distance := 0.0
		for i in range(1,241):
			var delta: float = (2.0 if i==90 else 1.0)/hz
			var step: float = lab.movement_interval(roundi(i*1000000.0/hz),delta)
			if absf(step*hz-1.0)>0.001:
				push_error("Unexpected step on frame %d" % i)
				quit(1)
				return
			distance += step*lab.WALK_SPEED
		print("OK ",hz," Hz distance ",distance)
	call_deferred("check_sprint",lab)

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func check_sprint(lab) -> void:
	key(KEY_D,true)
	for sprint in [false,true,false]:
		key(KEY_SHIFT,sprint)
		var start: float = lab.camera.position.x
		lab.walk(0.25)
		var speed: float = (lab.camera.position.x-start)*4.0
		if not is_equal_approx(speed,lab.SPRINT_SPEED if sprint else lab.WALK_SPEED) or lab.SPRINT_SPEED<=lab.WALK_SPEED:
			push_error("Unexpected speed %s with shift=%s" % [speed,sprint])
			quit(1)
			return
		print("OK Shift=",sprint," speed ",speed)
	key(KEY_D,false)
	quit()
