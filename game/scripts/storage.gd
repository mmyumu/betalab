extends RefCounted

const F = preload("res://scripts/forms.gd")
const ARCHIVE := "Archives • Bons de réception"
const INK := "204369"
var lab
var fronts := {}
var units := {}
var interiors := {}
var supplies := preload("res://scripts/supplies.gd").new()
var file := preload("res://scripts/filing.gd").new()
var aimed: Dictionary
var fits := false
var pose := Transform3D.IDENTITY

func panel(body: StaticBody3D, at: Vector3, size: Vector3, tint: String) -> void:
	F.box(body,at,size,tint,0.004)
	F.solid(body,at,size)

func front(at: Vector3, size: Vector2, tint: String, yaw := 0.0, archive := false, hinge := 1, existing: StaticBody3D = null) -> StaticBody3D:
	var door := existing if existing else StaticBody3D.new()
	if not existing: lab.add_child(door)
	door.position = at
	door.rotation.y = yaw
	var id := ARCHIVE if archive else "Rangement %02d" % (fronts.size()+1)
	fronts[door] = id
	var drawer := size.y<0.3
	var depth := 0.51 if drawer else (0.36 if size.y>1 else 0.61)
	var width := size.x
	var bottom := -size.y/2
	var tray := StaticBody3D.new()
	lab.add_child(tray)
	tray.transform = door.transform
	var unit := {"door":door,"tray":tray,"home":door.transform,"drawer":drawer,"depth":depth,
		"width":width,"height":size.y,"hinge":hinge,"open":false,"motion":null,"cargo":{},"levels":[]}
	units[door] = unit
	interiors[tray] = unit
	if not existing:
		panel(door,Vector3.ZERO,Vector3(width,size.y,0.046),tint)
		var grip := Vector3(0 if drawer else hinge*(width/2-0.09),0.05 if drawer else (-0.38 if size.y>1 else 0.12),0.053)
		var axis := Vector3.RIGHT if drawer else Vector3.UP
		for s in [-1,1]:
			F.box(door,grip+axis*s*0.085-Vector3.BACK*0.016,Vector3(0.026,0.026,0.048),"33627a",0.006)
		F.box(door,grip,Vector3(0.033,0.033,0.043)+axis*0.19,"ffb642" if archive else INK,0.012)
		F.solid(door,grip,Vector3(0.05,0.05,0.052)+axis*0.19)
		if archive:
			F.box(door,Vector3(0,0,0.029),Vector3(0.55,0.134,0.014),"143b56",0.009)
			F.text(door,"ARCHIVES   /   BONS",Vector3(0,0,0.038),0.049,"fff8e9")
		F.batch(door)
	var h := size.y-0.04 if drawer else size.y
	var z := -depth/2-0.024
	var wall := "4d8595"
	panel(tray,Vector3(0,0,0.012-depth-0.024),Vector3(width-0.01,h,0.024),wall)
	for side in [-1,1]:
		panel(tray,Vector3(side*(width/2-0.016),0,z),Vector3(0.024,h,depth),wall)
	var count := 1 if drawer or archive else (3 if size.y>1 else 2)
	for i in count:
		var y := bottom+0.026+i*size.y/count
		unit.levels.append(y)
		panel(tray,Vector3(0,y-0.012,z),Vector3(width-0.03,0.024,depth),"b7d7d4" if drawer else "e3eee7")
	if not drawer:
		panel(tray,Vector3(0,-bottom-0.01,z),Vector3(width-0.03,0.02,depth),wall)
	else:
		var back := StaticBody3D.new()
		lab.add_child(back)
		back.transform = door.transform
		panel(back,Vector3(0,0,-0.57),Vector3(width,size.y,0.025),INK)
		for side in [-1,1]:
			panel(back,Vector3(side*(width/2+0.005),0,-0.29),Vector3(0.009,size.y,0.56),INK)
	if archive: file.build(lab,unit)
	F.batch(tray)
	return door

func label(obj: Object) -> String:
	if obj==file.folder: return file.prompt()
	if not lab.held:
		var supply := supplies.prompt(obj)
		if supply!="": return supply
	if lab.held and aimed:
		if not fits: return "Pas assez de place"
		if lab.reception.shelf>=0:
			return "{place}   •   Ranger au froid   •   "+["Bas","Milieu","Haut"][lab.reception.shelf]
		return "{place}   •   Poser ici"
	if not lab.held and interiors.has(obj): obj = interiors[obj].door
	if fronts.has(obj):
		var u: Dictionary = units[obj]
		var what := "tiroir" if u.drawer else "placard"
		if obj==file.door: what = "placard des archives"
		var hint: String = "   •   Ctrl pour se baisser" if not u.open and u.home.origin.y<1 and lab.camera.position.y>1 else ""
		return "{interact}   •   "+("Fermer le " if u.open else "Ouvrir le ")+what+hint
	return ""

func interact(obj: Object) -> bool:
	if obj==file.folder: return file.open()
	if not lab.held and supplies.take(obj): return true
	if not lab.held and interiors.has(obj): obj = interiors[obj].door
	if not units.has(obj): return false
	var u: Dictionary = units[obj]
	if u.motion: return true
	if lab.held and (lab.left or lab.needs_both(lab.held)):
		lab.prep.message("Libère une main.")
		return true
	if u.drawer:
		if not u.open: supplies.refill(u)
		for item in lab.items+lab.reception.objects+supplies.copies.keys():
			if item==lab.left or item==lab.held or not item.visible or item.freeze: continue
			var p: Vector3 = u.tray.to_local(item.position)
			if absf(p.x)>u.width/2 or absf(p.y)>u.height/2 or p.z>0 or p.z< -u.depth-0.025: continue
			u.cargo[item] = p
			item.freeze = true
			item.collision_layer = 0
			item.collision_mask = 0
	u.open = not u.open
	if obj==lab.prep.w.drawer: lab.prep.drawer_open = u.open
	var tween: Tween = obj.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	u.motion = tween
	tween.tween_method(move.bind(u),0.0 if u.open else 1.0,1.0 if u.open else 0.0,0.36)
	tween.tween_callback(finish.bind(u))
	lab.hud.tone(235,0.12,-26)
	return true

func move(t: float, u: Dictionary) -> void:
	var base: Transform3D = u.home
	if u.drawer:
		u.door.transform = base.translated_local(Vector3.BACK*0.534*t)
		u.tray.transform = u.door.transform
		for item in u.cargo: item.position = u.tray.to_global(u.cargo[item])
	else:
		var pivot := Vector3.LEFT*float(u.hinge)*float(u.width)*0.5
		var turn := Basis(Vector3.UP,-u.hinge*t*1.57)
		u.door.transform = base*Transform3D(turn,pivot-turn*pivot)

func finish(u: Dictionary) -> void:
	if u.motion: u.motion.kill()
	u.motion = null
	move(1.0 if u.open else 0.0,u)
	for item in u.cargo:
		item.freeze = false
		item.collision_layer = 1
		item.collision_mask = 1
		item.linear_velocity = Vector3.ZERO
		item.angular_velocity = Vector3.ZERO
		item.sleeping = false
	u.cargo.clear()

func guide(hit: Dictionary) -> bool:
	aimed = {}
	var item: RigidBody3D = lab.held
	if lab.presenting or not hit or item==lab.prep.w.board: return false
	var obj: Object = hit.collider
	if obj==file.folder: return file.guide(item)
	var rim: bool = units.has(obj) and units[obj].drawer and units[obj].open
	if rim: obj = units[obj].tray
	if not interiors.has(obj): return false
	var u: Dictionary = interiors[obj]
	if not u.open or u.motion: return false
	return guide_inside(u,obj,obj.to_local(hit.position),rim)

func guide_inside(u: Dictionary, obj: Node3D, p: Vector3, rim := false) -> bool:
	var item: RigidBody3D = lab.held
	aimed = u
	lab.prep.destination = ""
	lab.prep.analysis.dest = ""
	lab.reception.clear_aim()
	lab.prep.deposits.ring.visible = false
	if rim: p.z = -u.depth*0.5
	var level: float = u.levels[0]
	for y in u.levels:
		if p.y>=y-0.025: level = y
	var orientation := item.basis
	if item in lab.reception.bags or item in lab.reception.boxes: orientation = obj.basis
	if item==lab.prep.analysis.bench.pipette:
		orientation = obj.basis*Basis(Vector3.BACK,PI/2)
	if item in lab.reception.forms: orientation = obj.basis
	var bounds := AABB()
	for child in item.get_children():
		if child is CollisionShape3D and not child.disabled:
			var local: Transform3D = Transform3D(obj.basis.inverse()*orientation,Vector3.ZERO)*child.transform
			var box: AABB = local*child.shape.get_debug_mesh().get_aabb()
			bounds = bounds.merge(box)
	if item==lab.prep.analysis.bench.pipette:
		# The plunger and removable tip extend beyond the barrel collider.
		bounds = bounds.expand(Vector3.LEFT*0.308)
		if lab.prep.analysis.sample.tip: bounds = bounds.expand(Vector3.RIGHT*0.42)
	var width: float = u.width*0.5-0.031
	fits = bounds.size.x<width*2 and bounds.size.z<u.depth-0.047 and bounds.size.y<u.height/u.levels.size()-0.05
	p.x = clampf(p.x,-width-bounds.position.x,width-bounds.end.x)
	p.z = clampf(p.z,-u.depth+0.027-bounds.position.z,-0.035-bounds.end.z)
	p.y = level-bounds.position.y+0.004
	p.z += u.get("offset",0.0)
	pose = Transform3D(orientation,obj.to_global(p))
	if fits:
		var query := PhysicsShapeQueryParameters3D.new()
		var shape := BoxShape3D.new()
		shape.size = bounds.size
		query.shape = shape
		query.transform = Transform3D(obj.basis,pose.origin+obj.basis*bounds.get_center())
		query.exclude = [item.get_rid()]
		query.collision_mask = 1
		fits = lab.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
	lab.target_ring.visible = fits
	lab.target_ring.position = obj.to_global(Vector3(p.x,level+0.005,p.z))
	lab.target_ring.scale = Vector3.ONE*0.76
	if obj==lab.reception.fridge:
		# Keep the preview visible even when looking horizontally at a shelf.
		# The hand reaches the exact pose only once placement starts.
		var reach := minf(1.05,lab.camera.position.distance_to(pose.origin)*0.77)
		var offset := Vector3(bounds.size.x*0.5+0.135,-0.13,-reach)
		if lab.needs_both(item): offset = Vector3(0,-bounds.size.y*0.5-0.15,-reach)
		lab.target = lab.camera.to_global(offset)
		lab.target.z = minf(lab.target.z,lab.reception.door.position.z-bounds.size.z*0.5-0.045)
	else:
		lab.target = pose.origin+obj.basis.z*0.12+Vector3.UP*0.05
	item.basis = orientation
	return true

func place(obj: Object) -> bool:
	if obj==file.folder: return file.insert()
	if not aimed and (obj==lab.reception.door or obj==lab.reception.fridge or obj in lab.reception.shelves) and lab.reception.door_clear():
		lab.prep.message("Vise l’intérieur d’une étagère.")
		return true
	if not aimed and (fronts.has(obj) or interiors.has(obj)):
		lab.prep.message("Ouvre avec {interact}, puis vise l’intérieur.")
		return true
	if not aimed: return false
	if not fits:
		lab.prep.message("Décale l’objet ou essaie un rangement plus grand.")
		return true
	lab.target = pose.origin
	lab.placing = 0.78
	return true

func land() -> void:
	var item: RigidBody3D = lab.held
	var slot: int = lab.reception.shelf
	lab.drop()
	item.transform = pose
	if slot>=0 and item in lab.reception.bags:
		var i: int = item.get_meta("order")
		item.freeze = true
		lab.reception.orders[i].cold = slot
		lab.reception.log_event(i,"Rangement au froid")
	item.reset_physics_interpolation()
	aimed = {}

func settle() -> void:
	for u in units.values():
		if u.motion: finish(u)

func snapshot() -> Dictionary:
	var data := {"open":[],"forms":[],"supplies":supplies.snapshot()}
	for door in units:
		if units[door].open: data.open.append(fronts[door])
	for paper in file.papers: data.forms.append(lab.reception.forms.find(paper))
	return data

func restore(data: Dictionary) -> void:
	aimed = {}
	file.papers.clear()
	supplies.restore(data.get("supplies",{}))
	for door in units:
		var u: Dictionary = units[door]
		u.open = fronts[door] in data.get("open",[]) or (door==lab.prep.w.drawer and lab.prep.drawer_open)
		finish(u)
	for i in data.get("forms",[]): file.papers.append(lab.reception.forms[i])
	# Migrate the former inventory save. Ordinary items go back to their home.
	for id in fronts.values():
		for n in data.get(id,[]):
			var item = lab.reception.objects[-1-n] if n<0 else lab.items[n]
			if id==ARCHIVE: file.papers.append(item)
			else:
				lab.prep.hide_item(item,false)
				item.position = item.get_meta("home")
	file.refresh()
