extends RefCounted

const F = preload("res://scripts/forms.gd")
var lab
var ring: MeshInstance3D
var entries := []
var patches := []
var landing := Vector3.ZERO
var support := "bench"
var focus := -1

func setup(parent) -> void:
	lab = parent
	var torus := TorusMesh.new()
	torus.inner_radius = 0.073
	torus.outer_radius = 0.084
	torus.rings = 32
	ring = F.shape(lab,torus,Vector3.ZERO,"36ffc4")
	ring.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	for i in 4:
		var tick := F.box(ring,Vector3(0,0,0.101).rotated(Vector3.UP,i*PI/2),Vector3(0.009,0.008,0.029),"36ffc4",0.002)
		tick.rotation.y = i*PI/2
		tick.material_override = ring.material_override

func mark(point: Vector3, ready: bool, radius := 1.0) -> void:
	ring.visible = true
	ring.position = point+Vector3.UP*0.009
	ring.material_override.albedo_color = Color("36ffc4" if ready else "ff943c")
	ring.scale = Vector3.ONE*radius

func parent_for(place: String) -> Node3D:
	match place:
		"pan": return lab.balance.pan
		"bowl": return lab.bowl
		"board": return lab.prep.w.board
	return lab

func aim(hit: Dictionary) -> void:
	# A wall cannot support a deposit. Project down from the near side.
	if hit.is_empty() or hit.normal.y<0.4:
		var origin: Vector3 = hit.position+hit.normal*0.06 if hit else lab.camera.position-lab.camera.basis.z
		var ray := PhysicsRayQueryParameters3D.create(origin,Vector3(origin.x,-0.2,origin.z))
		if lab.held: ray.exclude = [lab.held.get_rid()]
		var below: Dictionary = lab.get_world_3d().direct_space_state.intersect_ray(ray)
		if below: hit = below
	var obj: Object = hit.get("collider")
	landing = hit.get("position",lab.target_ring.position)
	support = "bench"
	if obj==lab.balance.pan:
		support = "pan"
		landing.y = lab.balance.pan.global_position.y+0.253
	elif obj==lab.bowl:
		support = "bowl"
		landing = lab.bowl.position-Vector3.UP*0.036
	elif obj==lab.prep.w.board: support = "board"
	focus = -1
	for i in entries.size():
		if entries[i].place==support and patches[i].global_position.distance_to(landing)<0.078:
			focus = i
			break

func deposit(grams: float, ng: float, kind: String) -> void:
	var index := -1
	for i in entries.size():
		if entries[i].kind==kind and entries[i].place==support and patches[i].global_position.distance_to(landing)<0.055:
			index = i
			break
	if index<0:
		var parent := parent_for(support)
		entries.append({"place":support,"pos":parent.to_local(landing),"grams":0.0,"ng":0.0,"kind":kind})
		index = entries.size()-1
		build(entries[index])
	entries[index].grams += grams
	entries[index].ng += ng
	update()

func build(entry: Dictionary) -> void:
	var patch := F.group(parent_for(entry.place),entry.pos)
	var color: String = {"pulp":"f9b743","is":"c26db4","salt":"fff7dc","solvent":"40b9dc","extract":"59c8ed"}[entry.kind]
	var solid: bool = entry.kind in ["pulp","salt"]
	F.ball(patch,Vector3.ZERO,Vector3(0.085,0.036 if solid else 0.007,0.076),color)
	for i in 7:
		F.ball(patch,Vector3(0.036+i*0.002,0,0).rotated(Vector3.UP,i*2.39),Vector3(0.023,0.018 if solid else 0.006,0.025),color)
	F.batch(patch)
	patches.append(patch)

func update() -> void:
	lab.balance.residue = 0
	var bowl_mass := 124.0
	for i in entries.size():
		var entry: Dictionary = entries[i]
		var scale := clampf(pow(entry.grams,0.333),0.6,2.4)
		patches[i].scale = Vector3.ONE*scale
		if entry.place=="pan": lab.balance.residue += entry.grams
		if entry.place=="bowl": bowl_mass += entry.grams
	lab.bowl.mass = bowl_mass/1000

func can_clean(hit: Dictionary) -> bool:
	aim(hit)
	return focus>=0

func clean(hit: Dictionary) -> bool:
	if not can_clean(hit): return false
	var entry: Dictionary = entries[focus]
	if entry.kind=="pulp":
		var batch = lab.prep.batch
		batch.spilled -= roundi(entry.grams)
		batch.spilled_ng -= entry.ng
		batch.discarded += roundi(entry.grams)
		batch.discarded_ng += entry.ng
	patches[focus].free()
	patches.remove_at(focus)
	entries.remove_at(focus)
	focus = -1
	update()
	lab.prep.analysis.sample.log_action("Nettoyage du dépôt")
	lab.prep.refresh()
	return true

func recover(batch) -> void:
	if focus<0 or batch.spoon or entries[focus].kind!="pulp": return
	var entry: Dictionary = entries[focus]
	var grams := mini(batch.SCOOP,roundi(entry.grams))
	var ng: float = entry.ng*grams/entry.grams
	batch.spoon = grams
	batch.spoon_ng = ng
	batch.spilled -= grams
	batch.spilled_ng -= ng
	if entry.place!="bowl": batch.recovered = true
	entry.grams -= grams
	entry.ng -= ng
	if entry.grams<=0:
		patches[focus].free()
		patches.remove_at(focus)
		entries.remove_at(focus)
	focus = -1
	update()

func restore(saved: Array) -> void:
	for patch in patches: patch.free()
	patches.clear()
	entries = saved
	for entry in entries: build(entry)
	focus = -1
	ring.visible = false
	update()
