extends RefCounted

const F = preload("res://scripts/forms.gd")
var lab
var slots := {}
var drawers := {}
# The existing workstations operate on one selected body per tool type.
# Keep the other physical bodies in place with their own contents and visuals.
const Notebook = preload("res://scripts/notebook.gd")
const FIELDS = {
	"tube": {
		"batch":"tube tube_ng tared recorded submitted weighed",
		"prep":"capped",
		"analysis":"changed",
		"sample":"temperature degraded residual trapped popped splashed vent_loss contact_dirt solvent delivered missed sampled_early salts standard mixed separated late_standard leakage wet removed_ng removed_is"
	},
	"spoon":{"batch":"spoon spoon_ng"},
	"loose":{"sample":"loose_dirt"},
	"pipette":{"analysis":"amount", "sample":"tip used dirty deep tip_ml tip_ng tip_is tip_dirt"},
	"vial":{"sample":"vial_ml vial_ng vial_is vial_closed vial_dirt"}
}
var copies := {}
var states := {}
var defaults := {}
var originals := {}
var indices := {}
var kinds := {}

func setup(scene) -> void:
	lab = scene
	var w = lab.prep.w
	var b = lab.prep.analysis.bench
	for u in lab.storage.units.values():
		if not u.drawer or u.home.origin.y<0.6: continue
		var column := roundi(u.home.origin.x/0.82)
		match column:
			-2:
				label(u,"DÉCOUPE")
				stock(u,w.knife,Vector3(0,-0.037,-0.17),Basis(Vector3.UP,PI/2))
				stock(u,w.spoon,Vector3(0,-0.055,-0.375),Basis(Vector3.UP,PI/2))
			0:
				label(u,"PIPETTES")
				stock(u,b.pipette,Vector3(0,-0.014,-0.22),Basis(Vector3.BACK,PI/2))
				stock(u,b.loose,Vector3(0,-0.018,-0.39))
			1:
				label(u,"FLACONS   /   BOUCHONS")
				stock(u,b.vial,Vector3(-0.2,-0.014,-0.24),Basis(Vector3.BACK,PI/2))
				stock(u,b.stopper,Vector3(0.02,-0.059,-0.24))
				stock(u,w.cap,Vector3(0.23,-0.059,-0.24))
			2:
				stock(u,w.tube,Vector3(0,-0.001,-0.235),Basis(Vector3.BACK,PI/2))

func label(u: Dictionary, text: String) -> void:
	F.box(u.door,Vector3(0,-0.049,0.026),Vector3(0.61,0.078,0.011),"204369",0.005)
	F.text(u.door,text,Vector3(0,-0.049,0.033),0.041,"fff8e9")

func stock(u: Dictionary, item: RigidBody3D, at: Vector3, orientation := Basis.IDENTITY) -> void:
	var model := item.duplicate(0) as RigidBody3D
	model.freeze = true
	model.visible = false
	model.collision_layer = 0
	model.collision_mask = 0
	u.tray.add_child(model)
	model.transform = Transform3D(orientation,at)
	slots[item] = model
	drawers[model] = u
	originals[model] = item
	indices[model] = lab.items.find(item)
	for key in ["knife","spoon","cap","tube","pipette","loose","vial","stopper"]:
		if owner_for(key).get(key)==item:
			kinds[model] = key
			defaults[model] = capture(key)
			break

func refill(u: Dictionary) -> void:
	for model in drawers:
		if drawers[model]!=u: continue
		var item = slots.find_key(model)
		if item==lab.prep.w.tube and lab.prep.stored: continue
		# Respect objects put back by the player.
		var probe := PhysicsShapeQueryParameters3D.new()
		var shape: CollisionShape3D = model.find_children("*","CollisionShape3D",true,false)[0]
		probe.shape = shape.shape
		probe.transform = shape.global_transform
		probe.collision_mask = 1
		probe.exclude = [model.get_rid()]
		model.visible = lab.get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty()
		model.collision_layer = 1 if model.visible else 0

func owner_for(kind: String) -> Object:
	return lab.prep.w if kind in ["knife","spoon","tube","cap"] else lab.prep.analysis.bench

func state_owner(key: String) -> Object:
	match key:
		"prep": return lab.prep
		"batch": return lab.prep.batch
		"analysis": return lab.prep.analysis
		_: return lab.prep.analysis.sample

func capture(kind: String) -> Dictionary:
	var data := {}
	for key in FIELDS.get(kind,{}):
		data[key] = Notebook.pack(state_owner(key),FIELDS[kind][key])
	return data

func bind_body(model: RigidBody3D, body: RigidBody3D) -> void:
	var kind: String = kinds[model]
	var owner := owner_for(kind)
	var old: RigidBody3D = owner.get(kind)
	var w = lab.prep.w
	var a = lab.prep.analysis
	var b = a.bench
	match kind:
		"tube":
			a.tube = body
			w.filling = body.get_child(w.filling.get_index())
			w.cap_on = body.get_child(w.cap_on.get_index())
			b.layer = body.get_child(b.layer.get_index())
			for i in b.bubbles.size():
				b.bubbles[i] = body.get_child(b.bubbles[i].get_index())
		"spoon":
			w.scoop = body.get_child(w.scoop.get_index())
		"vial":
			b.cap_on = body.get_child(b.cap_on.get_index())
			b.fill = body.get_child(b.fill.get_index())
		"pipette":
			b.cone = body.get_child(b.cone.get_index())
			b.column = b.cone.get_child(b.column.get_index())
			b.tip_text = body.get_child(b.tip_text.get_index())
	if old in b.tools: b.tools[b.tools.find(old)] = body
	owner.set(kind,body)
	lab.items[indices[model]] = body
	slots.erase(old)
	slots[body] = model

func activate(body: Object) -> void:
	if not copies.has(body): return
	var model: RigidBody3D = copies[body]
	var kind: String = kinds[model]
	var previous: RigidBody3D = lab.items[indices[model]]
	states[previous] = capture(kind)
	copies[previous] = model
	bind_body(model,body)
	var data: Dictionary = states[body]
	for key in FIELDS.get(kind,{}):
		Notebook.unpack(state_owner(key),data[key],FIELDS[kind][key])
	states.erase(body)
	copies.erase(body)
	var grams := 0
	for other in states:
		grams += states[other].get("batch",{}).get(kinds[copies[other]],0)
	lab.prep.batch.stored_grams = grams
	lab.prep.refresh()

func create(model: RigidBody3D, pose: Transform3D) -> RigidBody3D:
	var body := model.duplicate(0) as RigidBody3D
	lab.add_child(body)
	body.body_entered.connect(lab._contact.bind(body))
	body.transform = pose
	lab.prep.hide_item(body,false)
	body.reset_physics_interpolation()
	copies[body] = model
	states[body] = defaults[model].duplicate(true)
	if kinds[model]=="tube":
		var layer: MeshInstance3D = body.get_child(lab.prep.analysis.bench.layer.get_index())
		layer.material_override = layer.material_override.duplicate()
	return body

# Removing an attached cap must never move a loose one elsewhere in the room.
func available(cap: RigidBody3D) -> RigidBody3D:
	if not cap.visible: return cap
	var fresh := create(slots[cap],cap.transform)
	activate(fresh)
	return fresh

func prompt(obj: Object) -> String:
	if not drawers.has(obj) and not copies.has(obj): return ""
	return "{use}   •   Prendre   •   "+str(obj.get_meta("title"))

func take(obj: Object) -> bool:
	if not drawers.has(obj): return false
	if drawers[obj].motion: return true
	var body := create(obj,obj.global_transform)
	obj.visible = false
	obj.collision_layer = 0
	body.rotation = Vector3.ZERO
	lab.pick_up(body,lab.aim_position())
	return true

func soil_cone(obj: RigidBody3D) -> void:
	var a = lab.prep.analysis
	if obj==a.bench.loose:
		a.sample.loose_dirt = 0.3
	elif copies.has(obj) and kinds[copies[obj]]=="loose":
		states[obj].sample.loose_dirt = 0.3
	else: return
	a.sample.log_action("Cône en contact avec une surface souillée")

func target(obj: Object, held: RigidBody3D) -> void:
	if not copies.has(obj): return
	var model: RigidBody3D = copies[obj]
	var p = lab.prep
	var b = p.analysis.bench
	match kinds[model]:
		"tube":
			if held in [p.w.spoon,p.w.cap,b.pipette,lab.reception.meter] or held.has_meta("kind"):
				activate(obj)
		"vial":
			if held in [b.pipette,b.stopper]: activate(obj)

func occupies_rack(obj: Object) -> bool:
	return copies.has(obj) and kinds[copies[obj]] in ["tube","vial"] and lab.prep.analysis.near(obj,lab.prep.analysis.bench.RACK)

func select_at(item: RigidBody3D, surface: Vector3) -> void:
	for other in copies:
		if copies[other]==slots[item] and lab.prep.analysis.near(other,surface):
			activate(other)
			return

func snapshot() -> Dictionary:
	var data := {"copies":[],"visible":[]}
	for obj in copies:
		if not obj.visible: continue
		data.copies.append([indices[copies[obj]],obj.transform,states[obj],obj==lab.left,obj==lab.prep.analysis.rotor_tube])
	for model in drawers:
		if model.visible: data.visible.append(indices[model])
	return data

func restore(data: Dictionary) -> void:
	for model in drawers:
		if lab.items[indices[model]]!=originals[model]: activate(originals[model])
		model.visible = indices[model] in data.get("visible",[])
		model.collision_layer = 1 if model.visible else 0
	for obj in copies: obj.free()
	copies.clear()
	states.clear()
	for entry in data.get("copies",[]):
		var current: RigidBody3D = lab.items[entry[0]]
		var body := create(slots[current],entry[1])
		if entry.size()>2: states[body] = entry[2]
		# Render the restored fill level, then restore the selected instrument.
		activate(body)
		activate(current)
		if entry.size()>3 and entry[3]: lab.hold_left(body)
		if entry.size()>4 and entry[4]:
			lab.prep.analysis.rotor_tube.freeze = false
			lab.prep.analysis.rotor_tube = body
			body.freeze = true
