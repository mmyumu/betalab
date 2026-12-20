extends "res://tests/weigh.gd"

func exercise() -> void:
	for point in [["lot",0,1.57,-0.386],["cut",-1.92,1.57,-0.34],["tube",1.33,1.75,-0.46],["lab",0,3.28,-0.28]]:
		game.camera.position = Vector3(point[1],1.73,point[2])
		game.camera.rotation.x = point[3]
		await wait_steps(35)
		await shot(point[0])
	quit()
