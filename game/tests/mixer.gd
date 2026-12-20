extends "res://tests/mission.gd"

const Notebook = preload("res://scripts/notebook.gd")
const SAVE := "user://test-mixed.cfg"

func mix(steps: int) -> void:
	var w = game.prep.w
	await move_to(-2.2)
	click(w.lid.to_global(Vector3(0,0,0.22)))
	await wait_steps(52)
	press(w.motor.position,true)
	await wait_steps(steps)
	press(w.motor.position,false)
	click(w.lid.to_global(Vector3(0,0,0.22)))
	await wait_steps(52)

func load_one(fruit: RigidBody3D) -> void:
	await move_to(-1.2)
	await take(fruit)
	await move_to(-2.18)
	await put(game.prep.w.jar.position+Vector3.UP*0.60)

func exercise() -> void:
	stage_apples()
	var p = game.prep
	var w = p.w
	var b = p.batch
	var red: RigidBody3D = p.fruits[0]
	var green: RigidBody3D = p.fruits[1]
	await wait_steps(65)
	await load_one(red)
	verify(red.get_parent()==w.jar and red in w.contents.models and not red.freeze,"Original apple is a live body")
	verify(red.position.y>0.29 and red.position.y<0.44,"Gravity brings fruit to the bottom")
	await mix(320)
	verify(w.pulp.visible and b.pulp_mass()==186 and w.contents.models.is_empty(),"First fruit fully processed")
	var level: float = w.pulp.scale.y
	await load_one(green)
	verify(w.pulp.visible and w.pulp.scale.y>=level-0.001 and b.jar==398,"Adding solids preserves the first puree")
	verify(green in w.contents.models and green.position.y<0.52,"New fruit rests in pulp")
	verify(b.pulp_mass()==186 and b.pulp_marker()==186*32,"Unprocessed fruit is excluded from puree")
	if "--shots" in OS.get_cmdline_user_args():
		game.quality.apply(false)
		game.hud.visible = false
		game.camera.position = Vector3(-2.32,1.88,0.91)
		point(w.jar.position+Vector3.UP*0.455)
		await wait_steps(8)
		await shot("lab-mixed")
	game.camera.position = Vector3(-2.45,1.73,0.73)
	click(green.global_position)
	verify(game.held==green and b.jar==186 and b.pulp_mass()==186,"Retrieve unprocessed fruit through the open top")
	if game.held!=green:
		quit(1)
		return
	await put(w.jar.position+Vector3.UP*0.60)
	b.collect()
	verify(b.spoon==6 and is_equal_approx(b.spoon_ng,6*32),"Only the original pulp reaches the spoon")
	await mix(120)
	var mass: float = b.pulp_mass()
	verify(mass>180 and mass<392 and w.contents.models.size()==1,"Partially process second fruit")
	await load_one(p.fruits[2])
	verify(is_equal_approx(mass,b.pulp_mass()),"Third fruit preserves partial grinding")
	verify(Notebook.save(game,SAVE)==OK and Notebook.restore(game,SAVE)==OK,"Save and reload mixed contents")
	await wait_steps(60)
	b = p.batch
	verify(is_equal_approx(b.pulp_mass(),mass) and w.contents.models.size()==2,"Restore separate grinding states")
	await mix(208)
	verify(w.contents.models.size()==1 and w.contents.models[0]==p.fruits[2],"Older piece finishes first")
	await mix(145)
	verify(w.contents.models.is_empty() and b.pulp_mass()==556 and b.total()==562,"All remaining solids become pulp")
	verify(is_equal_approx(b.jar_ng+b.spoon_ng,b.expected()*562),"Marker conserved")
	game.restart()
	await wait_steps(65)
	verify(not red.visible and not green.visible and red.get_parent()==game and is_equal_approx(green.mass,0.212),"Reset restores original fruit")
	quit(1 if failures else 0)
