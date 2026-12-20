extends SceneTree

# Replay mouse motion through the same input path as the player, with VSync
# left at its regular setting. Measure wall time independently of simulation time.
var lab
var samples: Array[float] = []
var last := 0
var frame := 0
var previous_x := 0
var start := 0

func _initialize() -> void:
	lab = load("res://lab.tscn").instantiate()
	root.add_child(lab)
	lab.fps = true
	RenderingServer.frame_post_draw.connect(sample)

func sample() -> void:
	var now := Time.get_ticks_usec()
	if frame == 0:
		start = now
		var key := InputEventKey.new()
		key.keycode = KEY_F3
		key.pressed = true
		root.push_input(key,true)
	if frame == 45:
		print(RenderingServer.get_video_adapter_name()," / ",root.size," / ",
			DisplayServer.screen_get_refresh_rate()," Hz / VSync ",DisplayServer.window_get_vsync_mode(),
			" / cap ",Engine.max_fps)
	if frame > 45:
		samples.append((now-last)/1000.0)
	last = now
	frame += 1
	var x := roundi(420*sin((now-start)*0.000006))
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(x-previous_x,0)
	previous_x = x
	root.push_input(motion,true)
	if samples.size() == 300:
		samples.sort()
		print("Median %.2f ms | p95 %.2f | p99 %.2f | peak %.2f | >25 ms %d" % [
			samples[150],samples[284],samples[296],samples.back(),samples.filter(func(t):return t>25).size()])
		quit()
