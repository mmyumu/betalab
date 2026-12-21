extends "res://tests/mission.gd"
const Notebook = preload("res://scripts/notebook.gd")
const SAVE_SLOT := "user://test-analysis.cfg"
var faults := "--faults" in OS.get_cmdline_user_args()
var resume := "--resume" in OS.get_cmdline_user_args()

func key_v(pressed: bool) -> void:
	var evt := InputEventKey.new()
	evt.keycode = KEY_V
	evt.pressed = pressed
	root.push_input(evt,true)

func checkpoint() -> void:
	game.options.show_pause()
	verify(Notebook.save(game,SAVE_SLOT)==OK,"Save checkpoint")
	verify(Notebook.restore(game,SAVE_SLOT)==OK,"Reload checkpoint")
	game.options.close()


func rear(x: float, z:=1.52) -> void:
	game.camera.position = Vector3(x,1.73,z)
	game.camera.rotation = Vector3(-0.355,PI,0)
	await wait_steps(6)

func exercise() -> void:
	if "--full" in OS.get_cmdline_user_args():
		await super.exercise()
		return
	await wait_steps(72)
	var p = game.prep
	p.stored = false
	p.hide_item(p.w.tube,false)
	p.w.tube.rotation = Vector3.ZERO
	p.w.tube.position = Vector3(0.61,1.311,-0.05)
	p.batch.received = true
	p.batch.loaded.assign(p.batch.FRUIT_G)
	p.batch.tube = 10
	p.batch.tube_ng = p.batch.expected()*10
	p.batch.recorded = true
	p.batch.weighed = 10
	p.refresh()
	await wait_steps(70)
	await after_prep()
	quit(1 if failures else 0)

func after_prep() -> void:
	var p = game.prep
	var a = p.analysis
	var s = a.sample
	var bench = a.bench
	var tube = p.w.tube
	await move_to(0.64)
	await take(tube)
	await rear(1.95)
	await put(bench.stand.position)
	verify(a.near(tube,bench.stand.position+Vector3.UP*0.034),"Tube on stand")
	click(tube.position+Vector3.UP*0.13)
	verify(game.held==p.w.cap,"Open sample")
	await put(Vector3(1.34,0.92,2.77))
	await snapshot("extraction")
	for id in ["is","solvent","salt"]:
		if faults and id=="is": continue
		var bottle = bench.bottles[id]
		await take(bottle)
		if faults and id=="solvent":
			point(Vector3(2.42,0.92,2.77))
			key_v(true)
			await wait_steps(35)
			key_v(false)
			verify(s.missed>0 and s.solvent==0,"Missed pour stays out of tube")
		point(tube.position)
		await wait_steps(25)
		press(tube.position,true)
		await wait_steps(295 if id=="solvent" else 60)
		press(tube.position,false)
		await put(bottle.get_meta("home")-Vector3.UP*0.195)
	verify(s.standard==(0 if faults else 1) and s.salts==1 and s.solvent==10,"Reagents delivered")
	await take(p.w.cap)
	await put(tube.position)
	verify(p.capped,"Reclosed")
	await rear(1.12)
	await take(tube)
	await put(bench.MIX)
	verify(a.near(tube,bench.MIX),"Tube on vortex")
	press(bench.v_key.position,true)
	await wait_steps(322)
	press(bench.v_key.position,false)
	verify(s.mixed>=0.99,"Vortex")
	await take(tube)
	await rear(0.51)
	await put(a.spin_slot())
	verify(a.near(tube,a.spin_slot()),"Tube in rotor")
	var handle := Vector3(0,0.319,-0.67)
	await snapshot("rotor")
	click(bench.cover.to_global(handle))
	await wait_steps(58)
	verify(a.lid,"Close cover")
	click(bench.spin_key.position)
	await wait_steps(167)
	if resume:
		checkpoint()
		s = a.sample
		verify(a.turning and s.separated>0,"Rotor resumes")
	await wait_steps(343)
	verify(s.separated>=0.99,"Separation")
	click(bench.cover.to_global(handle))
	await wait_steps(60)
	verify(not a.lid,"Open cover")
	click(tube.position+Vector3.UP*0.132)
	verify(game.held==p.w.cap,"Open extract")
	await put(Vector3(0.65,0.92,2.73))
	await rear(-0.443)
	await take(bench.pipette)
	terminal_key(KEY_X)
	point(bench.tips.position+Vector3.UP*0.20)
	terminal_key(KEY_E)
	verify(game.held==bench.loose,"Single cone")
	terminal_key(KEY_C)
	await wait_steps(60)
	verify(s.tip,"Attach tip")
	await put(tube.position+Vector3.UP*0.085,MOUSE_BUTTON_LEFT)
	verify(absf(s.tip_ml-1)<0.001 and not s.deep,"Aspirate upper layer")
	await put(bench.vial.position,MOUSE_BUTTON_LEFT)
	verify(absf(s.vial_ml-1)<0.001,"Fill vial")
	await put(Vector3(-0.772,0.92,3.0))
	await rear(-1.38)
	await take(bench.stopper)
	await put(bench.vial.position)
	verify(s.vial_closed,"Seal vial")
	await take(bench.vial)
	await rear(-2.127)
	await put(bench.RACK)
	verify(a.near(bench.vial,bench.RACK),"Load rack")
	await load_references(bench)
	await rear(-2.127)
	click(bench.run_key.position)
	verify(s.running,"Start injection")
	await wait_steps(259)
	if resume:
		checkpoint()
		s = a.sample
		verify(s.running and s.analysis>1,"Sequence resumes")
	await wait_steps(491)
	await snapshot("chromato")
	verify(not s.result.is_empty(),"Result available")
	print(s.result)
	verify(s.result.get("accepted",false)!=faults,"Report consistent")
	if faults: verify(not s.result.measurable and "Étalon interne × 0" in s.result.flags,"Missing ISTD in report")
	game.options.open_journal()
	await process_frame
	await process_frame
	await snapshot("journal")
	if faults: game.options.reject.pressed.emit()
	else: game.options.accept.pressed.emit()
	verify(a.decision!="" and game.options.advance.visible,"Report signed")
	game.options.advance.pressed.emit()
	verify(p.batch.lot==1 and p.batch.tube==0 and not paused,"Next lot")

func load_references(bench) -> void:
	await rear(-2.51,1.66)
	var crouch := InputEventKey.new()
	crouch.keycode = KEY_CTRL
	crouch.pressed = true
	Input.parse_input_event(crouch)
	await wait_steps(52)
	click(bench.cabinet.position)
	await wait_steps(52)
	for i in 3:
		var ref: RigidBody3D = bench.references[i]
		await take(ref)
		crouch.pressed = false
		Input.parse_input_event(crouch)
		await wait_steps(52)
		await put(bench.reference_slot(i))
		verify(game.prep.analysis.near(ref,bench.reference_slot(i)),"Load "+str(ref.name))
		if i<2:
			crouch.pressed = true
			Input.parse_input_event(crouch)
			await wait_steps(52)
