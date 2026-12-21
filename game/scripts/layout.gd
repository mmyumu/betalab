extends RefCounted

const F = preload("res://scripts/forms.gd")
var lab
var stations := {}
var moving := ""
var ghost: Node3D
var bars := []
var destination := Vector3.ZERO
var valid := false
var blocked_reason := ""
var query := PhysicsShapeQueryParameters3D.new()
var footprint_offset := 0.0
# Continuous supported rectangles in the XZ plane, including the shared corner.
const SURFACES := [
	Rect2(-3.775,-0.995,7.55,1.66),
	Rect2(-2.93,2.632,5.86,0.92),
	Rect2(2.93,-0.995,0.84,4.55)
]
const EDGE_ASSIST := 0.15
const DIRECTIONS := [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN,
	Vector2(-0.707,-0.707),Vector2(0.707,-0.707),Vector2(-0.707,0.707),Vector2(0.707,0.707)]

func setup(parent) -> void:
	lab = parent
	var b = lab.prep.analysis.bench
	var w = lab.prep.w
	register("Déchets",[w.bin],w.bin.SIZE)
	register("Balance",[lab.balance],Vector3(0.76,0.28,0.82),0.076)
	register("Broyeur",[w.jar,w.lid,w.motor,w.cryo],Vector3(0.63,0.86,0.69),0.053)
	register("Vortex",[b.vortex,b.v_key],Vector3(0.53,0.26,0.59),-0.032)
	register("Support",[b.stand],Vector3(0.37,0.04,0.37))
	register("Cônes",[b.tips],Vector3(0.34,0.23,0.385))
	register("Rebut",[b.drain],Vector3(0.365,0.16,0.26))
	register("Centrifugeuse",[b.centrifuge,b.cover,b.spin_key,b.latch],Vector3(0.815,1.01,0.78),-0.035)

func register(title: String, nodes: Array, size: Vector3, offset := 0.0) -> void:
	var main: Node3D = nodes[0]
	stations[title] = {"nodes":nodes,"home":main.position,"size":size,"offset":offset}
	main.set_meta("station",title)
	if main==lab.balance:
		lab.balance.base.set_meta("station",title)
		lab.balance.pan.set_meta("station",title)

func name_for(obj: Object) -> String:
	return obj.get_meta("station") if obj and obj.has_meta("station") else ""

func rear_bench(pos: Vector3) -> bool:
	# The side bench extends past the front edge of the rear bench.
	return pos.z>2.6 and pos.x<2.93

func shift(station: Dictionary, pos: Vector3) -> void:
	var main: Node3D = station.nodes[0]
	var origin := main.position
	var turn := Basis(Vector3.UP,PI) if rear_bench(origin)!=rear_bench(pos) else Basis.IDENTITY
	for node: Node3D in station.nodes:
		node.position = pos+turn*(node.position-origin)
		node.basis = turn*node.basis

func snapshot() -> Dictionary:
	var data := {}
	for title in stations: data[title] = stations[title].nodes[0].position
	return data

func restore(data: Dictionary) -> void:
	cancel()
	for title in stations: shift(stations[title],data.get(title,stations[title].home))

func begin(obj: Object) -> bool:
	var title := name_for(obj)
	if title=="": return false
	if lab.left or lab.held:
		lab.prep.message("Libère tes deux mains pour déplacer l’appareil.")
		return true
	var station: Dictionary = stations[title]
	var main: Node3D = station.nodes[0]
	if main==lab.prep.w.bin:
		for item in lab.items+lab.reception.objects+lab.storage.supplies.copies.keys():
			if item.visible and main.inside(item.position):
				lab.prep.message("Retire les objets du bac avant de le déplacer.")
				return true
	var a = lab.prep.analysis
	if (title=="Balance" and (lab.balance.load_items or lab.balance.gross)) or (title=="Vortex" and (a.action=="mix" or a.near(a.tube,a.bench.mix_pos()))) or (title=="Support" and a.near(a.tube,main.position+Vector3.UP*0.034)) or (title=="Centrifugeuse" and (a.turning or a.near(a.tube,a.spin_slot()))) or (title=="Broyeur" and lab.prep.task!=""):
		lab.prep.message("Retire la charge ou arrête l’appareil avant de le déplacer.")
		return true
	moving = title
	ghost = Node3D.new()
	lab.add_child(ghost)
	for node: Node3D in station.nodes:
		for source: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
			if not source.is_visible_in_tree(): continue
			var copy := MeshInstance3D.new()
			copy.mesh = source.mesh
			copy.material_override = source.material_override
			ghost.add_child(copy)
			copy.transform = source.global_transform.translated(-main.position)
		node.visible = false
	lab.reflection.set_carried(ghost,true)
	var size: Vector3 = station.size
	# The preview meshes already include the rotation of the current station.
	footprint_offset = -station.offset if rear_bench(station.home)!=rear_bench(main.position) else station.offset
	var shape := BoxShape3D.new()
	shape.size = size
	query.shape = shape
	var excluded: Array[RID] = []
	for node in station.nodes:
		if node is CollisionObject3D: excluded.append(node.get_rid())
		for child in node.find_children("*","CollisionObject3D",true,false): excluded.append(child.get_rid())
	query.exclude = excluded
	ghost.set_meta("radius",size.x*0.5+0.035)
	ghost.set_meta("grip",Vector3(0,minf(size.y*0.5,0.17),footprint_offset+size.z*0.24))
	for side in [-1,1]:
		bars.append(F.box(ghost,Vector3(side*size.x/2,-0.05,footprint_offset),Vector3(0.014,0.008,size.z),"33fca9"))
		bars.append(F.box(ghost,Vector3(0,-0.05,footprint_offset+side*size.z/2),Vector3(size.x,0.008,0.014),"33fca9"))
	guide()
	return true

func clear_at(center: Vector2, height: float) -> bool:
	query.transform.origin = Vector3(center.x,0.924+height/2,center.y)
	return lab.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func fit(center: Vector2, size: Vector3) -> Vector2:
	var half := Vector2(size.x,size.z)*0.5
	var nearest := center
	var distance := EDGE_ASSIST
	var bounds: Rect2
	for surface: Rect2 in SURFACES:
		var allowed := Rect2(surface.position+half,surface.size-2*half)
		var candidate := center.clamp(allowed.position,allowed.end)
		var gap := center.distance_to(candidate)
		if gap<=distance:
			distance = gap
			nearest = candidate
			bounds = allowed
	if bounds.size==Vector2.ZERO: return center
	valid = clear_at(nearest,size.y)
	if valid: return nearest
	# Correct a small overlap without moving an already valid placement.
	for radius in [0.02,0.05,0.09]:
		for direction: Vector2 in DIRECTIONS:
			var candidate: Vector2 = nearest+direction*radius
			if candidate!=candidate.clamp(bounds.position,bounds.end): continue
			if candidate.distance_to(center)>EDGE_ASSIST: continue
			if clear_at(candidate,size.y):
				valid = true
				return candidate
	blocked_reason = "Emplacement occupé"
	return nearest

func guide() -> void:
	var station: Dictionary = stations[moving]
	var origin: Vector3 = station.nodes[0].position
	var eye: Vector3 = lab.camera.position
	var p: Variant = Plane(Vector3.UP,0.918).intersects_ray(eye,-lab.camera.basis.z)
	valid = false
	blocked_reason = "Vise la paillasse à portée de main"
	if p==null or eye.distance_to(p)>3:
		ghost.visible = false
		return
	ghost.visible = true
	blocked_reason = "L’appareil dépasse de la paillasse"
	var flip := rear_bench(origin)!=rear_bench(p)
	var offset := -footprint_offset if flip else footprint_offset
	var center := fit(Vector2(p.x,p.z+offset),station.size)
	destination = Vector3(center.x,0.918,center.y-offset)
	ghost.rotation.y = PI if flip else 0
	ghost.position = destination+Vector3.UP*0.057
	for bar in bars: bar.material_override.albedo_color = Color("38f7c1" if valid else "ff5039")

func place() -> void:
	guide()
	if not valid:
		lab.prep.message(blocked_reason)
		return
	shift(stations[moving],destination)
	cancel()

func cancel() -> void:
	if moving=="": return
	for node in stations[moving].nodes: node.visible = true
	ghost.queue_free()
	bars.clear()
	moving = ""
