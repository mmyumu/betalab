extends RefCounted
const Slices = preload("res://scripts/slices.gd")

const FILE := "user://verger-session.cfg"
const BATCH_FIELDS := "reserve reserve_ng lot received intake_flags early bare unweighed incomplete uneven spilled spilled_ng recovered loaded jar spoon tube discarded jar_ng spoon_ng tube_ng discarded_ng solids homogeneity progress closed tared recorded submitted weighed"
const ASSAY_FIELDS := "contact_dirt cleanup_ml cleanup_ng cleanup_is cleanup_dirt cleanup_time temperature degraded cold residual trapped popped splashed vent_loss loose_dirt tip_dirt vial_dirt delivered missed calibration sampled_early solvent salts standard mixed separated late_standard leakage wet tip used dirty deep tip_ml tip_ng tip_is vial_ml vial_ng vial_is removed_ng removed_is waste_ml vial_closed analysis running result history"

static func pack(obj: Object, fields: String) -> Dictionary:
	var data := {}
	for field in fields.split(" "): data[field] = obj.get(field)
	return data

static func unpack(obj: Object, data: Dictionary, fields: String) -> void:
	for field in fields.split(" "):
		if not data.has(field): continue
		var existing: Variant = obj.get(field)
		if existing is Array: existing.assign(data[field])
		else: obj.set(field,data[field])

static func save(lab, path := FILE) -> Error:
	var p = lab.prep
	var a = p.analysis
	lab.storage.settle()
	var cfg := ConfigFile.new()
	cfg.set_value("lot","state",pack(p.batch,BATCH_FIELDS))
	cfg.set_value("assay","state",pack(a.sample,ASSAY_FIELDS))
	cfg.set_value("prep","state",pack(p,"stored capped drawer_open"))
	cfg.set_value("bench","state",pack(a,"lid amount changed last_run rack_loaded decision"))
	cfg.set_value("bench","lc",pack(a.lc,"memory fouling method"))
	cfg.set_value("bench","spin",a.timer if a.turning else -1.0)
	cfg.set_value("scale","state",pack(lab.balance,"tare tared_bowl"))
	cfg.set_value("player","view",lab.camera.transform)
	var bodies := []
	for item in lab.items:
		var info := {"pose":item.transform,"visible":item.visible,"held":item==lab.held,"left":item==lab.left}
		if item in p.portions:
			info["index"] = item.get_meta("fruit")
			info["grams"] = roundi(item.mass*1000)
			info["faces"] = item.get_meta("faces")
		bodies.append(info)
	cfg.set_value("room","bodies",bodies)
	cfg.set_value("room","storage",lab.storage.snapshot())
	cfg.set_value("player","tutorial",lab.tutorial)
	cfg.set_value("room","reception",lab.reception.snapshot())
	if is_instance_valid(p.last_weighed_fruit):
		cfg.set_value("scale","last_fruit",lab.items.find(p.last_weighed_fruit))
	cfg.set_value("room","layout",lab.layout.snapshot())
	cfg.set_value("room","stains",lab.spray.snapshot())
	cfg.set_value("room","deposits",p.deposits.entries)
	cfg.set_value("room","mixer",p.w.contents.snapshot())
	return cfg.save(path)

static func restore(lab, path := FILE) -> Error:
	var cfg := ConfigFile.new()
	var error := cfg.load(path)
	if error!=OK: return error
	var p = lab.prep
	var a = p.analysis
	var bodies: Array = cfg.get_value("room","bodies",[])
	# Loose cone was appended after the original permanent items.
	var cone_index: int = lab.items.find(a.bench.loose)
	if bodies.size()==cone_index or (bodies.size()>cone_index and bodies[cone_index].has("index")):
		bodies.insert(cone_index,{"pose":Transform3D.IDENTITY,"visible":false,"held":false})
	var pot_index: int = lab.items.find(a.bench.reserve)
	if bodies.size()==pot_index or (bodies.size()>pot_index and bodies[pot_index].has("index")):
		bodies.insert(pot_index,{"pose":a.bench.reserve.transform,"visible":true,"held":false})
	var ref_index: int = lab.items.find(a.bench.references[0])
	if bodies.size()==ref_index or (bodies.size()>ref_index and bodies[ref_index].has("index")):
		var old: Array = cfg.get_value("assay","state",{}).get("calibration",[true,true,true])
		for i in 3:
			var ref: RigidBody3D = a.bench.references[i]
			var pos: Vector3 = a.bench.reference_slot(i)+Vector3.UP*0.081 if old[i] else ref.get_meta("home")
			bodies.insert(ref_index+i,{"pose":Transform3D(Basis.IDENTITY,pos),"visible":true,"held":false})
		var vial: Dictionary = bodies[lab.items.find(a.bench.vial)]
		if vial.pose.origin.distance_to(Vector3(-2.41,1.13,2.95))<0.09:
			vial.pose.origin = a.bench.RACK+Vector3.UP*0.106
	if bodies.size()<lab.items.size()-p.portions.size(): return ERR_FILE_CORRUPT
	lab.restart()
	lab.layout.restore(cfg.get_value("room","layout",{}))
	unpack(a.lc,cfg.get_value("bench","lc",{}),"memory fouling method")
	unpack(p.batch,cfg.get_value("lot","state"),BATCH_FIELDS)
	unpack(a.sample,cfg.get_value("assay","state"),ASSAY_FIELDS)
	# Old sessions included calculated masses in the operator's notes.
	for i in a.sample.history.size():
		var entry: String = a.sample.history[i]
		if entry.begins_with("Coupe ") and entry.ends_with(" g"):
			a.sample.history[i] = "Découpe de pomme"
		elif entry=="1 g de broyat hors V01":
			a.sample.history[i] = "Broyat versé hors V01"
	unpack(p,cfg.get_value("prep","state"),"stored capped drawer_open")
	unpack(a,cfg.get_value("bench","state"),"lid amount changed last_run rack_loaded decision")
	unpack(lab.balance,cfg.get_value("scale","state"),"tare tared_bowl")
	lab.camera.transform = cfg.get_value("player","view")
	p.w.drawer.position.z = 1.17 if p.drawer_open else 0.636
	p.w.lid.rotation.x = 0 if p.batch.closed else -1.72
	a.bench.cover.rotation.x = 0 if a.lid else 1.36
	# Older saves recorded only the number of halves in the mixer.
	if not cfg.get_value("lot","state").has("loaded"):
		for i in 3:
			if not bodies[i].visible: p.batch.loaded[i] = p.batch.FRUIT_G[i]
		for entry in bodies:
			if entry.has("index"): p.batch.loaded[entry.index] -= entry.grams
	var carried: RigidBody3D
	for i in bodies.size():
		var entry: Dictionary = bodies[i]
		if entry.has("index"):
			var index: int = entry.index
			var part: RigidBody3D
			if entry.has("faces"):
				part = Slices.make(lab,index,entry.grams,entry.pose,entry.faces)
			else:
				var skin := Slices.skin(p.fruits[index].get_meta("radius"))
				var hi := Slices.bounds(skin).size.y*0.5
				var lo := -hi
				for step in 13:
					var d := (lo+hi)/2
					var cap := Slices.clip(skin,Plane(Vector3.DOWN,d))
					if cap.is_empty() or Slices.volume(cap)*p.batch.FRUIT_G[index]<entry.grams*Slices.volume(skin): lo = d
					else: hi = d
				part = Slices.make(lab,index,entry.grams,entry.pose,Slices.clip(skin,Plane(Vector3.DOWN,hi)))
			part.lock_rotation = true
			lab.items.append(part)
			p.portions.append(part)
			part.body_entered.connect(lab._contact.bind(part))
		var item: RigidBody3D = lab.items[i]
		p.hide_item(item,not entry.visible or (item==p.w.tube and p.stored))
		item.transform = entry.pose
		item.linear_velocity = Vector3.ZERO
		item.angular_velocity = Vector3.ZERO
		item.reset_physics_interpolation()
		if entry.held: carried = item
		if entry.get("left",false): lab.hold_left(item)
	var last: int = cfg.get_value("scale","last_fruit",-1)
	if last>=0 and last<lab.items.size(): p.last_weighed_fruit = lab.items[last]
	p.w.contents.restore(p,cfg.get_value("room","mixer",[]))
	lab.spray.restore(cfg.get_value("room","stains",[]))
	p.deposits.restore(cfg.get_value("room","deposits",[]))
	var spin: float = cfg.get_value("bench","spin",-1.0)
	if spin>=0:
		a.timer = spin
		a.turning = true
		a.action = "spin"
		a.rotor_tube = a.tube
		a.tube.freeze = true
	lab.reception.restore(cfg.get_value("room","reception",{}))
	lab.storage.restore(cfg.get_value("room","storage",{}))
	lab.tutorial = cfg.get_value("player","tutorial",true)
	p.refresh()
	if carried: lab.pick_up(carried,lab.aim_position())
	if not a.sample.result.is_empty():
		a.bench.peaks(a.sample.result.area/60000.0,a.sample.result.is/50000.0,1.0,a.sample.result)
	return OK
