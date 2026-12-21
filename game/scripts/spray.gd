extends Node3D
const F = preload("res://scripts/forms.gd")
var drops := []
var stains := []
var coat := StaticBody3D.new()
var lab

func setup(parent) -> void:
	lab = parent
	lab.body.coat.add_child(coat)
	coat.collision_layer = 16
	coat.collision_mask = 0
	F.solid(coat,Vector3.UP*1.14,Vector3(0.39,0.78,0.29))

func reset() -> void:
	for d in drops: d.mesh.queue_free()
	for stain in stains:
		if is_instance_valid(stain): stain.queue_free()
	drops.clear()
	stains.clear()

func burst(tube: RigidBody3D, violent: bool) -> void:
	var mouth := tube.to_global(Vector3.UP*0.16)
	var axis := tube.basis.y
	for i in (64 if violent else 14):
		var radial := tube.basis*Vector3.RIGHT.rotated(Vector3.UP,i*2.39996)
		var velocity := radial*randf_range(1.0,4.2)+axis*randf_range(0.55,5.1)
		var bead := F.ball(self,mouth,Vector3.ONE*randf_range(0.012,0.034),"ee9636")
		drops.append({"mesh":bead,"v":velocity*(1.0 if violent else 0.48),"life":2.0})

func impact(hit: Dictionary) -> void:
	var surface: Node3D = hit.collider
	mark(surface,hit.position,hit.normal)
	var a = lab.prep.analysis
	if surface==coat and not a.sample.splashed:
		a.sample.splashed = true
		a.sample.log_action("Projection sur la blouse")
	if surface==a.bench.vial and not a.sample.vial_closed:
		a.sample.vial_dirt += 0.1
	if surface==a.bench.pipette and a.sample.tip:
		a.sample.tip_dirt += 0.1

func mark(surface: Node3D, at: Vector3, normal: Vector3) -> void:
	var patch := F.group(surface,surface.to_local(at))
	patch.global_basis = Basis(Quaternion(Vector3.UP,normal.normalized()))
	var size := randf_range(0.04,0.105)
	F.ball(patch,Vector3.ZERO,Vector3(size,0.018,size*0.71),"d77b27")
	for i in 3:
		F.ball(patch,Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*size*0.58,Vector3(0.014,0.009,0.021),"e99131")
	stains.append(patch)

func soiled(obj: Object) -> bool:
	for stain in stains:
		if is_instance_valid(stain) and stain.get_parent()==obj: return true
	return false

func near_stain(hit: Dictionary) -> bool:
	if not hit: return false
	for stain in stains:
		if is_instance_valid(stain) and stain.get_parent()==hit.collider and stain.global_position.distance_to(hit.position)<0.068: return true
	return false

func clean(hit: Dictionary) -> void:
	for i in range(stains.size()-1,-1,-1):
		var stain = stains[i]
		if not is_instance_valid(stain):
			stains.remove_at(i)
		elif stain.get_parent()==hit.collider and stain.global_position.distance_to(hit.position)<0.48:
			stain.queue_free()
			stains.remove_at(i)
	lab.prep.analysis.sample.log_action("Nettoyage des projections")

func snapshot() -> Array:
	var data := []
	for stain in stains:
		if not is_instance_valid(stain): continue
		var surface: Node3D = stain.get_parent()
		var item: int = lab.items.find(surface) if surface is RigidBody3D else -1
		var delivery: int = lab.reception.objects.find(surface) if surface is RigidBody3D else -1
		data.append([item,delivery,surface==coat,stain.transform,stain.global_transform])
	return data

func restore(data: Array) -> void:
	for record in data:
		var surface: Node3D = lab
		if record[0]>=0: surface = lab.items[record[0]]
		elif record[1]>=0: surface = lab.reception.objects[record[1]]
		elif record[2]: surface = coat
		else:
			var pose: Transform3D = record[4]
			var delta := pose.basis.y*0.02
			var ray := PhysicsRayQueryParameters3D.create(pose.origin+delta,pose.origin-delta,1)
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			if hit: surface = hit.collider
		var frame: Transform3D = surface.global_transform*record[3] if record[0]>=0 or record[1]>=0 or record[2] else record[4]
		mark(surface,frame.origin,frame.basis.y)

func _physics_process(dt: float) -> void:
	if drops.is_empty(): return
	var space := get_world_3d().direct_space_state
	for i in range(drops.size()-1,-1,-1):
		var d: Dictionary = drops[i]
		var bead: Node3D = d.mesh
		d.life -= dt
		d.v.y -= 9.81*dt
		var next: Vector3 = bead.position+d.v*dt
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(bead.position,next,17))
		if hit: impact(hit)
		if hit or d.life<=0:
			bead.queue_free()
			drops.remove_at(i)
		else:
			bead.position = next
