extends SceneTree

var lab
var failures := 0

func _initialize() -> void:
	lab = load("res://lab.tscn").instantiate()
	root.add_child(lab)
	call_deferred("exercise")

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func move_mouse(pixels: int) -> void:
	var event := InputEventMouseMotion.new()
	event.screen_relative = Vector2(pixels,0)
	root.push_input(event,true)

func exercise() -> void:
	lab.fps = true
	for hz in [60,120]:
		var direct_error := 0.0
		for smooth in [false,true]:
			lab.quality.smooth_mouse = smooth
			lab.camera.rotation = Vector3.ZERO
			var packets := 0
			var error := 0.0
			# Constant motion at 125 reports/s, 4 pixels per report.
			var expected: float = 500.0/hz
			for i in range(1,hz+1):
				var count := floori(i*125.0/hz)
				for j in range(packets,count):
					move_mouse(4)
				packets = count
				var before: float = lab.camera.rotation.y
				lab.update_look(1.0/hz)
				var travel: float = (before-lab.camera.rotation.y)/lab.LOOK_GAIN
				if i>1: error += pow(travel-expected,2)
			lab.update_look(1.0/hz)
			check(absf(lab.camera.rotation.y+500*lab.LOOK_GAIN)<0.00001,"Wrong total angle")
			var end: float = lab.camera.rotation.y
			lab.update_look(1.0/hz)
			check(lab.camera.rotation.y==end,"Drift after stopping")
			print(hz," Hz smooth=",smooth," RMS travel error (px): ",sqrt(error/(hz-1)))
			if smooth: check(error<direct_error,"Uneven mouse motion")
			else: direct_error = error
	move_mouse(20)
	lab.update_look(1.0/120)
	lab.capture(false)
	var stopped: float = lab.camera.rotation.y
	lab.update_look(1.0/120)
	check(stopped==lab.camera.rotation.y,"Movement after release")
	quit(1 if failures else 0)
