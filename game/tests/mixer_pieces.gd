extends "res://tests/mission.gd"

func exercise() -> void:
	stage_apples()
	var p = game.prep
	var w = p.w
	var b = p.batch
	var fruit: RigidBody3D = p.fruits[0]
	await wait_steps(8)
	game.camera.position = Vector3(-2.39,1.91,0.84)
	point(w.jar.position+Vector3.UP*0.465)
	game.quality.apply(false)
	game.hud.visible = false
	for i in [1,2]:
		var sample: RigidBody3D = p.fruits[i]
		game.pick_up(sample,game.aim_position())
		sample.position = w.jar.position+Vector3(0.09 if i==1 else -0.09,0.77,0)
		p.load_fruit(sample)
	b.closed = true
	w.contents.grind(p,3)
	b.closed = false
	var pulp: float = b.pulp_mass()
	w.knife.position = fruit.position
	w.knife.rotation = Vector3.ZERO
	p.split(fruit)
	for half in p.portions.duplicate():
		w.knife.position = half.position
		w.knife.rotation.y = PI/2
		p.split(half)
	verify(p.portions.size()==4,"Four original quarters")
	for i in 4:
		var part: RigidBody3D = p.portions[0]
		game.pick_up(part,game.aim_position())
		part.position = w.jar.position+Vector3(0.085,0.78,0).rotated(Vector3.UP,i*PI/2)
		p.load_fruit(part)
		verify(w.contents.models[i]==part and part.collision_mask!=0,"Same rigid body when added")
		await wait_steps(13)
	await wait_steps(84)
	verify(w.pulp.visible and b.pulp_mass()==pulp and w.contents.models.size()==4,"Pulp and four quarters coexist")
	for piece in w.contents.models:
		verify(piece.position.y>0.29 and piece.position.y<0.63 and Vector2(piece.position.x,piece.position.z).length()<0.22,"Piece remains in jar")
	if "--shots" in OS.get_cmdline_user_args(): await shot("lab-mixed-quarters")
	var previous: Vector3 = w.jar.position
	game.layout.shift(game.layout.stations["Broyeur"],Vector3(-1.6,0.918,3.05))
	await wait_steps(14)
	for piece in w.contents.models:
		verify(piece.position.length()<0.65,"Transport solids with jar")
	game.layout.shift(game.layout.stations["Broyeur"],previous)
	await wait_steps(14)
	p.batch.closed = true
	w.lid.rotation.x = 0
	p.task = "mix"
	await wait_steps(99)
	verify(b.pulp_mass()>pulp and b.pulp_mass()<562,"Milling increases level progressively")
	if "--shots" in OS.get_cmdline_user_args(): await shot("lab-milling")
	await wait_steps(225)
	verify(b.pulp_mass()==562 and w.contents.models.is_empty(),"All pieces milled")
	quit(1 if failures else 0)
