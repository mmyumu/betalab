extends "res://tests/mission.gd"

const Notebook = preload("res://scripts/notebook.gd")
const SAVE := "user://test-workstation.cfg"

func view(label: String) -> void:
	if "--shots" in OS.get_cmdline_user_args(): await shot("beta-"+label)

func exercise() -> void:
	var p = game.prep
	var w = p.w
	var r = game.reception
	var pc = game.lims
	game.hud.muted = true
	await wait_steps(60)
	await move_to(-5.4)
	click(r.monitor.position)
	await wait_steps(50)
	verify(pc.active!=null and not game.fps and pc.camera.current,"Zoom on reception")
	if not pc.active:
		quit(1)
		return
	await view("reception-pc")
	var original: Transform3D = game.camera.transform
	terminal_key(KEY_Z)
	verify(pc.active.print_focus and pc.active.row==0,"Z reaches print from first row")
	terminal_key(KEY_S)
	terminal_key(KEY_DOWN)
	verify(not pc.active.print_focus and pc.active.row==1,"S and down navigate rows")
	terminal_key(KEY_S)
	terminal_key(KEY_DOWN)
	verify(pc.active.print_focus and pc.active.row==2,"Down reaches print after last row")
	terminal_key(KEY_UP)
	terminal_key(KEY_Z)
	terminal_key(KEY_J)
	terminal_key(KEY_F)
	terminal_key(KEY_R)
	verify(r.selected==1 and not game.options.visible and game.camera.transform==original,"Keyboard routes to LIMS")
	terminal_key(KEY_E)
	verify(pc.active.print_focus and pc.active.notice=="" and r.selected==1,"E confirms row without printing")
	await wait_steps(3)
	await view("print-focus")
	terminal_key(KEY_ENTER)
	verify(not r.orders[1].printed and pc.active.notice!="","Reject label before scan")
	r.scan(1)
	terminal_key(KEY_E)
	verify(r.orders[1].printed,"Print selected label")
	terminal_key(KEY_D)
	verify(pc.active.tab==1,"D opens preparation")
	terminal_key(KEY_Q)
	verify(pc.active.tab==0 and not pc.active.print_focus,"Q returns to order list")
	terminal_key(KEY_RIGHT)
	terminal_key(KEY_ENTER)
	verify(not p.batch.submitted,"No premature submission")
	await wait_steps(3)
	await view("prep-pc")
	var evt := InputEventMouseButton.new()
	evt.button_index = MOUSE_BUTTON_LEFT
	evt.pressed = true
	var panel = pc.active.surface
	evt.position = pc.camera.unproject_position(panel.to_global(Vector3(0.13,0.24,0)))
	root.push_input(evt,true)
	verify(pc.active.tab==2,"Pointer selects tab on monitor")
	terminal_key(KEY_ESCAPE)
	await wait_steps(35)
	verify(not pc.active and game.fps and game.camera.current and game.camera.transform==original,"Escape returns to original view")
	await move_to(-2.51)
	var a = p.analysis
	a.sample.result = a.sample.integrate(p.batch,false)
	a.bench.peaks(0.23,0.13,1)
	a.show_report()
	click(a.bench.screen.position)
	await wait_steps(48)
	verify(pc.active!=null,"Detector screen opens")
	await view("detector-pc")
	terminal_key(KEY_RIGHT)
	await wait_steps(3)
	await view("quality-pc")
	terminal_key(KEY_ESCAPE)
	await wait_steps(35)
	await move_to(1.75)
	await take(w.spoon)
	await move_to(2.55,2.14)
	var bin_top: Vector3 = w.bin.position+Vector3.UP*0.30
	await put(bin_top)
	await wait_steps(50)
	verify(not game.held and w.bin.inside(w.spoon.position) and w.spoon.position.y>w.bin.position.y+0.04,"Spatula rests on real bin floor")
	await view("waste-bin")
	click(bin_top)
	verify(game.held==w.spoon,"Recover spatula through bin wall")
	game.drop()
	w.spoon.position = w.spoon.get_meta("home")
	await wait_steps(45)
	click(bin_top)
	verify(game.layout.moving=="Déchets","Move empty bin")
	click(Vector3(3.35,0.918,2.18),MOUSE_BUTTON_RIGHT)
	verify(game.layout.moving=="" and w.bin.position.z>2,"Relocate bin")
	w.spoon.position = Vector3(3.29,0.2,1.28)
	p.batch.spoon = 2
	p.batch.spoon_ng = 42
	verify(Notebook.save(game,SAVE)==OK and Notebook.restore(game,SAVE)==OK,"Reload with buried spatula")
	verify(w.bin.position.z>2,"Restore bin location")
	await move_to(-1.64,1.67)
	var stock = game.storage.supplies
	var buried: RigidBody3D = w.spoon
	var model: RigidBody3D = stock.slots[buried]
	click(stock.drawers[model].door.position)
	await wait_steps(56)
	click(model.global_position)
	verify(game.held==w.spoon and game.held!=buried and game.fps,"Take a replacement spatula")
	verify(p.batch.spoon==0 and p.batch.spoon_ng==0,"Replacement is clean")
	game.drop()
	game.pick_up(buried,game.aim_position())
	verify(p.batch.spoon==2 and p.batch.spoon_ng==42,"Buried spatula retains its contents")
	quit(1 if failures else 0)
