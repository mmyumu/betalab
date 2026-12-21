extends RefCounted

const F = preload("res://scripts/forms.gd")
const COLORS := ["e65745","159e99","e9ae42"]
const INK := "183749"
var lab
var door: StaticBody3D
var folder := StaticBody3D.new()
var papers: Array[RigidBody3D] = []
var tabs := []
var camera := Camera3D.new()
var active := false
var exiting := false
var index := 0
var move_camera: Tween
var turn: Tween
var strip: CanvasLayer
var caption: Label3D
var origin: Vector3

func build(parent, unit: Dictionary) -> void:
	lab = parent
	door = unit.door
	lab.add_child(folder)
	origin = unit.home*Vector3(0,-0.337,-0.29)
	folder.position = origin
	lab.add_child(camera)
	camera.near = 0.015
	camera.cull_mask = 1
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	F.solid(folder,Vector3(0,0.19,0),Vector3(0.567,0.38,0.403))
	F.box(folder,Vector3.UP*0.015,Vector3(0.554,0.03,0.405),INK,0.01)
	for side in [-1,1]:
		F.box(folder,Vector3(0,0.156,side*0.196),Vector3(0.563,0.31,0.019),INK,0.01)
		for j in 18:
			F.box(folder,Vector3(side*0.26,0.16,-0.179+j*0.021),Vector3(0.025,0.282,0.032),"bad5d5" if j%2 else "74969f").rotation.y = 0.8 if j%2 else -0.8
	for i in 3:
		var z := 0.14-i*0.134
		var h := 0.316+i*0.026
		F.box(folder,Vector3(0,h/2,z),Vector3(0.52,h,0.008),COLORS[i],0.004)
		var tab := Vector3((i-1)*0.166,h+0.013,z)
		F.box(folder,tab,Vector3(0.16,0.052,0.009),COLORS[i],0.004)
		F.box(folder,tab+Vector3.BACK*0.006,Vector3(0.14,0.034,0.004),"fff3d3")
		tabs.append(F.text(folder,"",tab+Vector3.BACK*0.01,0.022,INK))
	F.box(folder,Vector3(0,0.22,0.207),Vector3(0.163,0.039,0.01),"091924",0.005)
	F.box(folder,Vector3(0,0.114,0.208),Vector3(0.415,0.116,0.009),"fff3d3",0.004)
	F.text(folder,"BONS DE RÉCEPTION",Vector3(0,0.135,0.215),0.032,INK)
	caption = F.text(folder,"",Vector3(0,0.089,0.215),0.024,"12725e")
	F.batch(folder)
	refresh()

func refresh() -> void:
	for i in 3:
		tabs[i].text = "PV-%03d" % (241+i)
		if i<lab.reception.forms.size() and lab.reception.forms[i] in papers: tabs[i].text = "• "+tabs[i].text
	caption.text = "%02d   /   03" % papers.size()

func prompt() -> String:
	if lab.held: return "{place}   •   Classer le bon" if lab.held in lab.reception.forms else "Classeur des bons"
	return "{interact}   •   Feuilleter les bons   (%d)" % papers.size()

func guide(item: RigidBody3D) -> bool:
	lab.reception.clear_aim()
	lab.prep.destination = ""
	lab.prep.analysis.dest = ""
	lab.target_ring.visible = false
	lab.target = origin+Vector3(0,0.41,0.59)
	if item in lab.reception.forms: item.rotation = Vector3(1.25,0,0)
	return true

func insert() -> bool:
	var paper: RigidBody3D = lab.held
	if paper not in lab.reception.forms:
		lab.prep.message("Ce classeur est réservé aux bons.")
		return true
	lab.drop()
	lab.prep.hide_item(paper,true)
	papers.append(paper)
	lab.reception.log_event(lab.reception.forms.find(paper),"Archivage du bon")
	refresh()
	return true

func open() -> bool:
	if lab.held: return true
	if not papers:
		lab.prep.message("Classeur vide • vise les intercalaires avec un bon en main.")
		return true
	if lab.turn_tween: lab.turn_tween.kill()
	active = true
	lab.capture(false)
	lab.hud.visible = false
	lab.left_hand.visible = false
	lab.hand.visible = false
	if lab.left: lab.left.visible = false
	camera.transform = lab.camera.transform
	camera.fov = lab.camera.fov
	camera.make_current()
	strip = CanvasLayer.new()
	lab.add_child(strip)
	var bar: PanelContainer = lab.hud.panel(strip,"132e46ea",20)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_bottom = -27
	bar.offset_top = -27
	lab.hud.line(bar,"",19,"fff9e9")
	move_camera = camera.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	move_camera.tween_property(folder,"position",origin+Vector3.BACK*0.49,0.36)
	move_camera.tween_property(camera,"position",origin+Vector3(0,0.745,1.43),0.42)
	move_camera.tween_property(camera,"rotation",Vector3(-0.25,0,0),0.42)
	move_camera.tween_property(camera,"fov",43.0,0.42)
	index = 0
	browse(0)
	return true

func browse(step: int) -> void:
	if exiting: return
	if turn: turn.kill()
	papers[index].visible = false
	index = posmod(index+step,papers.size())
	var sheet := papers[index]
	sheet.visible = true
	sheet.rotation = Vector3(PI/2,-0.27*signi(step),0)
	sheet.position = origin+Vector3(0.16*signi(step),0.34,0.5)
	sheet.reset_physics_interpolation()
	turn = sheet.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	turn.tween_property(sheet,"position",origin+Vector3(0,0.55,0.68),0.24)
	turn.tween_property(sheet,"rotation",Vector3(PI/2-0.25,0,0),0.24)
	lab.hud.tone(408,0.09,-23)
	var hint: Label = strip.get_child(0).get_child(0)
	hint.text = lab.controls.text("%d / %d    •    Molette ou flèches pour feuilleter    •    {use}   Reprendre    •    Échap   Fermer" % [index+1,papers.size()])

func close(take := false) -> void:
	if exiting: return
	exiting = true
	move_camera.kill()
	turn.kill()
	var paper := papers[index]
	paper.visible = false
	move_camera = camera.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	move_camera.tween_property(folder,"position",origin,0.32)
	move_camera.tween_property(camera,"transform",lab.camera.transform,0.32)
	move_camera.tween_property(camera,"fov",lab.camera.fov,0.32)
	move_camera.finished.connect(func():
		active = false
		exiting = false
		lab.camera.make_current()
		strip.queue_free()
		lab.hud.visible = true
		if lab.left: lab.left.visible = true
		lab.capture(true)
		if take:
			papers.erase(paper)
			lab.prep.hide_item(paper,false)
			lab.pick_up(paper,lab.aim_position())
			lab.reception.log_event(lab.reception.forms.find(paper),"Retrait du bon")
			refresh()
	)

func handle(event: InputEvent) -> void:
	if not (event is InputEventMouseButton or event is InputEventKey) or not event.pressed or event.is_echo(): return
	var code: int = lab.controls.code_for(event)
	if code in [KEY_ESCAPE,lab.controls.keys.place]: close()
	elif code in [KEY_ENTER,lab.controls.keys.use,lab.controls.keys.interact]: close(true)
	elif code in [KEY_LEFT,KEY_UP,-MOUSE_BUTTON_WHEEL_UP,lab.controls.keys.left]: browse(-1)
	elif code in [KEY_RIGHT,KEY_DOWN,-MOUSE_BUTTON_WHEEL_DOWN,lab.controls.keys.right]: browse(1)
