extends SceneTree

# Use wall time since Godot caps the frame delta on a slow renderer.
var game
var samples: Array[float] = []
var last := 0
var frame := 0

func _initialize() -> void:
	game = load("res://lab.tscn").instantiate()
	root.add_child(game)
	RenderingServer.frame_post_draw.connect(sample)

func sample() -> void:
	var now := Time.get_ticks_usec()
	if frame > 5:
		samples.append((now-last)/1000.0)
	last = now
	frame += 1
	game.camera.rotation.y = 0.18*sin(frame*0.15)
	if samples.size() == 24:
		samples.sort()
		print("Adapter ",RenderingServer.get_video_adapter_name()," / ",root.size)
		print("Median %.1f ms | p95 %.1f ms | %d draws | %d primitives" % [
			samples[12],samples[22],
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		quit()
