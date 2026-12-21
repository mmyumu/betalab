extends "res://tests/mission.gd"

const Notebook = preload("res://scripts/notebook.gd")
const Batch = preload("res://scripts/batch.gd")
const Assay = preload("res://scripts/assay.gd")
const SLOT := "user://test-freedom.cfg"

func button(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	root.push_input(event,true)

func exercise() -> void:
	stage_apples()
	var p = game.prep
	var w = p.w
	var apple: RigidBody3D = p.fruits[0]
	await wait_steps(72)
	await move_to(-1.39)
	var board: RigidBody3D = w.board
	var start := board.position
	await take(board)
	point(start+Vector3(0.09,0,0.17))
	await wait_steps(110)
	click(board.position,MOUSE_BUTTON_RIGHT)
	await wait_steps(25)
	verify(board.position.z>start.z+0.12,"Pull board towards player")
	await take(apple)
	var site := board.position+Vector3(0.154,0,-0.062)
	point(site)
	await wait_steps(60)
	var high := apple.position.y
	button(KEY_SPACE,true)
	await wait_steps(85)
	button(KEY_SPACE,false)
	verify(apple.position.y<high-0.155 and apple.position.y<site.y+0.112,"Lower fruit close to board")
	click(site,MOUSE_BUTTON_RIGHT)
	await wait_steps(120)
	verify(absf(apple.position.x-site.x)<0.035 and p.on_board(apple),"Gentle offset landing")
	await take(w.knife)
	var mark := apple.position+Vector3(0.042,0,0)
	point(mark)
	await wait_steps(40)
	verify(absf(w.knife.to_local(mark).x)<0.01,"Blade keeps chosen offset")
	button(KEY_E,true)
	await wait_steps(110)
	button(KEY_E,false)
	verify(p.portions.size()==2 and p.batch.early and not p.batch.received,"Cut before receiving fruit")
	if p.portions.size()!=2:
		quit(1)
		return
	var m1 := roundi(p.portions[0].mass*1000)
	var m2 := roundi(p.portions[1].mass*1000)
	verify(m1!=m2 and m1+m2==186,"Unequal portions %d g and %d g" % [m1,m2])
	var journal: String = p.analysis.journal_text()
	verify("Découpe de la pomme rouge" in journal and not ("%d g" % m1 in journal) and not ("%d g" % m2 in journal),"Journal describes cut without masses")
	verify(not (" g" in p.portions[0].get_meta("title")),"No calculated mass in piece title")
	await put(w.knife.get_meta("home")-Vector3.UP*0.04)
	p.analysis.sample.history.append("Coupe 52 g + 134 g")
	verify(Notebook.save(game,SLOT)==OK,"Save split fruit")
	game.restart()
	await wait_steps(35)
	verify(Notebook.restore(game,SLOT)==OK,"Restore split fruit")
	await wait_steps(55)
	verify(p.portions.size()==2 and p.batch.early and not apple.visible and board.position.z>start.z+0.12,"Restore board, fruit and traceability")
	verify(not ("134 g" in p.analysis.journal_text()),"Remove legacy calculated cut weights")
	await move_to(-1.88)
	await take(p.portions[0])
	await put(w.JAR+Vector3.UP*0.60)
	verify(not ("%d g" % m1 in p.analysis.journal_text()+p.batch.weighing_label()+w.display.text+p.instructions()[0]),"No hidden weights after loading")
	click(w.lid.to_global(Vector3(0,0,0.23)))
	await wait_steps(55)
	press(w.motor.position,true)
	await wait_steps(122)
	press(w.motor.position,false)
	verify(p.batch.progress>0 and p.batch.loaded_mass()==m1,"Mix a single piece before reception")
	test_assay()
	quit(1 if failures else 0)

func test_assay() -> void:
	for variant in ["clean","unregistered","partial","uneven","deep","missing","late"]:
		var b := Batch.new()
		var s := Assay.new()
		s.calibration.fill(true)
		b.received = variant!="unregistered"
		b.closed = true
		for i in (1 if variant=="partial" else 3):
			b.add(i,b.FRUIT_G[i])
		b.grind(1 if variant=="uneven" else 3)
		b.closed = false
		for i in 2:
			b.collect()
			for j in (6 if i==0 else 4): b.dose()
		b.recorded = true
		b.weighed = 10
		if variant not in ["missing","late"]: s.add("is")
		for i in 10: s.add("solvent")
		s.add("salt")
		s.vortex(3,true)
		if variant=="late":
			s.add("is")
			s.vortex(0.6,true)
		s.spin(4)
		s.tip = true
		s.aspirate(b,1,variant=="deep")
		s.dispense()
		s.vial_closed = true
		var r := s.integrate(b,true)
		verify(r.accepted==(variant=="clean"),variant+" quality")
		if variant=="missing": verify(not r.measurable,"Missing standard prevents quantification")
		if variant in ["uneven","partial","deep","late"]:
			verify(absf(r.reference-r.value)>5,variant+" affects measured value")
		if variant=="unregistered":
			verify(is_equal_approx(r.reference,r.value),"Traceability alone does not change chemistry")
		verify(is_equal_approx(b.jar_ng+b.spoon_ng+b.tube_ng+b.discarded_ng,b.expected()*562 if variant!="partial" else 32.0*186),"Conserve marker")
