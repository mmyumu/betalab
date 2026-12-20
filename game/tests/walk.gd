extends SceneTree

var lab
var frame := 0
var previous := 0
var x := 0.0
var direction := 1
var sprint := "--sprint" in OS.get_cmdline_user_args()
var times: Array[float] = []
var steps: Array[float] = []

func _initialize() -> void:
	lab = load("res://lab.tscn").instantiate()
	root.add_child(lab)
	lab.fps = true
	RenderingServer.frame_post_draw.connect(sample)

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)

func report(label: String, data: Array[float]) -> void:
	data.sort()
	var n := data.size()
	var median := data[n/2]
	var spikes := data.filter(func(v):return absf(v-median)>median*0.25).size()
	print(label," min %.3f p01 %.3f median %.3f p99 %.3f max %.3f | >25%% deviation %d/%d" % [
		data.front(),data[n/100],median,data[n-1-n/100],data.back(),spikes,n])

func sample() -> void:
	var now := Time.get_ticks_usec()
	var pos: float = lab.camera.position.x
	if frame == 0:
		if sprint: key(KEY_SHIFT,true)
		key(KEY_D,true)
	if frame == 60:
		if "--window" in OS.get_cmdline_user_args() and DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
			push_error("Window switch failed")
			quit(1)
			return
		print("Size ",root.size)
		print("Window mode ",DisplayServer.window_get_mode()," VSync ",DisplayServer.window_get_vsync_mode()," cap ",Engine.max_fps," Hz ",DisplayServer.screen_get_refresh_rate())
		if pos <= lab.reception.START.x:
			push_error("No keyboard movement")
			quit(1)
			return
	if frame > 60:
		if not Input.is_key_pressed(KEY_D if direction>0 else KEY_A):
			push_error("Keyboard input interrupted at frame %d" % frame)
			quit(1)
			return
		times.append((now-previous)/1000.0)
		steps.append(absf(pos-x)*1000.0/(lab.SPRINT_SPEED if sprint else lab.WALK_SPEED))
	if pos*direction>1.3:
		key(KEY_D,direction<0)
		key(KEY_A,direction>0)
		direction *= -1
	x = pos
	previous = now
	frame += 1
	if times.size() == (1440 if "--long" in OS.get_cmdline_user_args() else 600):
		report("Render ms",times)
		report("Camera ms",steps)
		quit()
