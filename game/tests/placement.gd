extends "res://tests/mission.gd"

func preview(target: Vector3) -> void:
	point(target)
	game.layout.guide()

func exercise() -> void:
	var layout = game.layout
	var scale = game.balance
	await wait_steps(60)
	await move_to(0.61)
	click(scale.position+Vector3.UP*0.25)
	await move_to(2.71)
	var corner := Vector3(3.32,0.918,0.1)
	preview(corner)
	verify(layout.valid and layout.destination.distance_to(corner)<0.001,"Use full width at the end of the bench")
	preview(Vector3(1.24,0.918,0.28))
	verify(layout.valid and layout.destination.z<=0.18,"Snap just inside front edge")
	preview(Vector3(1.37,0.918,0.02))
	verify(layout.valid and layout.destination.x<1.37,"Slide clear of spatula")
	preview(Vector3(3.32,0.918,1.28))
	verify(not layout.valid,"Keep occupied wing blocked")
	preview(Vector3(2.1,0.918,1.18))
	verify(not layout.valid,"No support in aisle")
	preview(Vector3(3.33,0.918,2.25))
	verify(layout.valid,"Use full depth of side bench")
	if "--shots" in OS.get_cmdline_user_args():
		await wait_steps(5)
		await shot("beta-placement")
	layout.cancel()
	var vortex = game.prep.analysis.bench.vortex
	await move_to(1.1)
	click(vortex.position+Vector3.UP*0.2)
	click(Vector3(1.37,0.918,0.05),MOUSE_BUTTON_RIGHT)
	await wait_steps(3)
	click(vortex.position+Vector3.UP*0.2)
	preview(Vector3(1.4,0.918,0.02))
	if layout.moving=="Vortex":
		var frame: Vector3 = (layout.bars[0].global_position+layout.bars[2].global_position)/2
		verify(absf(frame.z-layout.destination.z-0.032)<0.001,"Frame follows vortex orientation after second pickup")
		layout.place()
		verify(vortex.position.distance_to(Vector3(1.4,0.918,0.02))<0.001,"Place at exact preview")
	else: verify(false,"Pick vortex again")
	quit(1 if failures else 0)
