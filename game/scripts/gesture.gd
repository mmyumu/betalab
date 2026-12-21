extends RefCounted

# A short action continues after the button is released. Either hand can
# hold the tool, and the subject can also be standing on a work surface.
var tool: RigidBody3D
var subject: RigidBody3D
var opening := false
var time := 0.0
var start := Vector3.ZERO
var support_start := Vector3.ZERO

func begin(lab, item: RigidBody3D, other: RigidBody3D, removing := false) -> void:
	tool = item
	subject = other
	opening = removing
	time = 0
	start = lab.camera.to_local(tool.position)
	support_start = lab.camera.to_local(other.position)
	lab.target_ring.visible = false
	lab.prep.deposits.ring.visible = false
	lab.storage.aimed = {}
	lab.reception.clear_aim()

func label(lab) -> String:
	if opening: return "Ouverture…"
	if tool==lab.reception.gun: return "Lecture du code…"
	if tool==lab.reception.meter: return "Mesure…"
	if tool in lab.reception.tags: return "Étiquetage…"
	if tool==lab.prep.analysis.bench.loose: return "Montage du cône…"
	return "Fermeture…"

func move(lab, item: RigidBody3D, point: Vector3) -> void:
	if item==lab.left: item.position = point
	elif item==lab.held: lab.target = point

func tick(lab, delta: float) -> void:
	time += delta
	var t := minf(1.0,time/0.43)
	var cam: Camera3D = lab.camera
	var side := 1.0 if tool==lab.held else -1.0
	var reader: bool = tool in [lab.reception.gun,lab.reception.meter]
	var offset := Vector3(-side*0.095,-0.16,-1.03)
	if not reader: offset.y = -0.22
	if tool==lab.prep.analysis.bench.loose: offset.y = 0.10
	offset = support_start.lerp(offset,smoothstep(0,0.42,t))
	if subject in [lab.held,lab.left]:
		move(lab,subject,lab.through_passage(subject,lab.reception.before_glass(subject,cam.to_global(offset))))
	var point := subject.position
	var yaw := cam.rotation.y
	if reader:
		var aimed := cam.to_global(Vector3(side*0.24,0.005,-0.53))
		point = cam.to_global(start).lerp(aimed,smoothstep(0,0.42,t))
		var end := subject.position+cam.basis.z*float(subject.get_meta("radius"))*0.7
		if tool==lab.reception.gun:
			var bag: bool = subject in lab.reception.bags
			subject.basis = Basis(Vector3.UP,cam.rotation.y)*Basis(Vector3.RIGHT,0.55)
			end = subject.to_global(Vector3(0,0.135,0.059) if bag else Vector3(0,0.013,0.137))
		end += cam.basis.x*lerpf(-0.10,0.10,t)
		var direction := end-point-Vector3.UP*0.08
		if direction.cross(Vector3.UP).length_squared()>0.0001:
			tool.basis = Basis.looking_at(direction)
		if t>0.34: lab.reception.trace(tool,end)
	elif tool==lab.prep.analysis.bench.loose:
		point -= Vector3.UP*0.35
		point = cam.to_global(start).lerp(point,smoothstep(0,0.85,t))
	elif tool in lab.reception.tags:
		point += Vector3.UP*0.14
		point = cam.to_global(start).lerp(point,smoothstep(0,0.85,t))
	else:
		var phase := t if opening else 1.0-t
		var height := 0.151 if tool==lab.prep.w.cap else 0.114
		point += Vector3.UP*(height+0.08*smoothstep(0.18,0.56,phase))
		var away := cam.to_global(Vector3(0.29*side,-0.08,-0.74) if opening else start)
		point = point.lerp(away,smoothstep(0.42,1.0,phase))
		yaw += side*2.6*smoothstep(0,0.48,phase)
	if not reader: tool.rotation = Vector3(0,yaw,0)
	move(lab,tool,lab.through_passage(tool,lab.reception.before_glass(tool,point)))
	if t>=1: finish(lab)

func finish(lab) -> void:
	if not tool: return
	var item := tool
	tool = null
	lab.reception.beam.visible = false
	if not opening:
		if item==lab.prep.analysis.bench.loose: lab.prep.analysis.attach_tip()
		elif item.has_meta("delivery"): lab.reception.use_on(item,subject)
		else: lab.seal(item)
		lab.hud.tone(760,0.08)
	subject = null
