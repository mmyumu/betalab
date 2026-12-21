extends RefCounted

# Vertical clearance is independent of the footprint on the bench.
var lift := 0.22
var manual := false
var lowering := false
var yaw := 0.0
var bottom := 0.0
var anchor := Vector3.ZERO
var aimed: RigidBody3D
var pressing := false
var keyboard := false
var depth := 0.0
var angle := 0.0
var relative_pose := Basis.IDENTITY
const DRAG_THRESHOLD := 4.0
var rotating := false
var dragged := false
var pending_motion := Vector2.ZERO
var wrist := Vector2.ZERO
var stroke := Vector3.ZERO
var stroke_yaw := 0.0
var returning := false

# Only follow heading. Looking up or down must not tip a vessel.
func relative_to_player(item: RigidBody3D, heading: float) -> Basis:
	if item.has_meta("points"):
		return Basis(Vector3.UP,-heading)*item.basis
	return Basis(Vector3.UP,item.rotation.y-heading)

func follow(item: RigidBody3D, heading: float) -> void:
	item.basis = Basis(Vector3.UP,heading)*relative_pose

func begin_turn() -> void:
	rotating = true
	dragged = false
	pending_motion = Vector2.ZERO

func turn(item: RigidBody3D, motion: Vector2, heading: float, tilt := false) -> void:
	if not dragged:
		pending_motion += motion
		if pending_motion.length()<DRAG_THRESHOLD: return
		dragged = true
		motion = pending_motion
	var turn_by := motion*0.009
	if not tilt or not item.has_meta("points"):
		if motion.y!=0: raise_by(-motion.y*0.002)
		turn_by.y = 0
	wrist += turn_by
	angle += turn_by.x
	var pose := Basis(Vector3.UP,turn_by.x)*relative_pose
	if item.has_meta("points"):
		pose = Basis(Vector3.RIGHT,turn_by.y)*pose
	relative_pose = pose.orthonormalized()
	follow(item,heading)

func strike(target: Vector3) -> void:
	if pressing: return
	stroke = target-Vector3.UP*lift
	stroke_yaw = yaw
	pressing = true
	keyboard = false
	depth = 0

func rebound() -> void:
	if not keyboard and pressing:
		returning = true
		manual = false
		lift = maxf(lift,0.20)
	else:
		stop()

func reset() -> void:
	lift = 0.22
	manual = false
	lowering = false
	aimed = null
	yaw = 0
	angle = 0
	relative_pose = Basis.IDENTITY
	rotating = false
	wrist = Vector2.ZERO
	stop()

func stop() -> void:
	returning = false
	pressing = false
	keyboard = false
	depth = 0

func raise_by(amount: float) -> void:
	manual = true
	lift = clampf(lift+amount,0,0.50)

func adjust(delta: float, item: RigidBody3D, controls) -> void:
	if returning:
		depth = move_toward(depth,0,delta*8)
		if depth==0: stop()
		return
	if pressing and not keyboard:
		# Reach the selected line before lowering the blade.
		var offset := item.position-stroke
		if depth>0 or Vector2(offset.x,offset.z).length()<0.004:
			depth = minf(1,depth+delta*5.5)
		return
	if lowering: raise_by(-delta*0.52)
	if controls.pressed("up"): raise_by(delta*0.52)
	if controls.pressed("down"): raise_by(-delta*0.52)
	if pressing and keyboard: depth = minf(1,depth+delta*1.6)

func thickness(item: RigidBody3D) -> float:
	if item.has_meta("points"):
		var up := item.basis.inverse()*Vector3.UP
		var extent := 0.0
		for v: Vector3 in item.get_meta("points"): extent = maxf(extent,-up.dot(v))
		return extent
	if item.has_meta("bottom"): return item.get_meta("bottom")
	var r: float = item.get_meta("radius")
	if r>0.19: return 0.06
	return r*0.89

func placement(lab, p: Vector3) -> void:
	bottom = thickness(lab.held)
	anchor = p+Vector3.UP*(bottom+0.004)
	lab.target_ring.position = p+Vector3.UP*0.006
	lab.target_ring.visible = true
	lab.target = anchor+Vector3.UP*lift

# The knife is a finite edge in world space. Aiming only moves the blade.
# The crossing test below decides which fruit (if any) is actually sliced.
func crosses(item: RigidBody3D, at: Vector3, normal: Vector3) -> bool:
	if item.mass<0.0015: return false
	var d := normal.dot(item.position-at)
	var axis := item.basis.inverse()*normal
	var lo := INF
	var hi := -INF
	for v: Vector3 in item.get_meta("points"):
		var projection := d+v.dot(axis)
		lo = minf(lo,projection)
		hi = maxf(hi,projection)
	return lo < -0.003 and hi > 0.003

func knife(lab, fruit: Array[RigidBody3D], mouse: Vector2, height: float) -> void:
	if pressing and not keyboard:
		lab.target = stroke+Vector3.UP*lift*(1-depth*depth)
		lab.held.rotation.y = stroke_yaw
		lab.target_ring.visible = false
		lab.prep.w.line.visible = true
		return
	var cam: Camera3D = lab.camera
	var ray := cam.project_ray_normal(mouse)
	var point: Variant = Plane(Vector3.UP,height+0.089).intersects_ray(cam.position,ray)
	aimed = null
	if point==null or cam.position.distance_to(point)>2.85:
		stop()
		return
	yaw = cam.rotation.y+angle
	var along := Vector3.BACK.rotated(Vector3.UP,yaw)
	var across := Vector3.RIGHT.rotated(Vector3.UP,yaw)
	var best := INF
	for apple in fruit:
		if not apple.visible or apple.collision_layer!=1: continue
		var d: Vector3 = apple.position-point
		if absf(d.y)>0.105 or absf(d.dot(along))>0.132 or not crosses(apple,point,across): continue
		if d.length()<best:
			best = d.length()
			aimed = apple
	var tip: Vector3 = point
	tip.y = height+0.047+maxf(0.0,lift*(1-depth))
	lab.target = tip+along*0.105
	lab.held.rotation.y = yaw
	lab.target_ring.visible = false
	var marker: MeshInstance3D = lab.prep.w.line
	marker.visible = true
	marker.rotation.y = yaw
	marker.position = Vector3(tip.x,height+0.005,tip.z)
	marker.material_override.albedo_color = Color("27e8ab" if aimed else "ffac44")

func contact(knife_body: RigidBody3D, fruits: Array[RigidBody3D]) -> RigidBody3D:
	if returning or rotating or (not pressing and not manual) or (pressing and depth==0): return null
	var nearest: RigidBody3D
	var best := INF
	for apple in fruits:
		if not apple.visible or apple.collision_layer!=1: continue
		var rel := knife_body.to_local(apple.position)
		var distance := absf(rel.z+0.105)
		if distance>0.135 or distance>=best: continue
		var edge := rel.y+0.044
		var base := thickness(apple)
		if edge<base*0.73 or edge>base+0.024: continue
		if not crosses(apple,knife_body.position,knife_body.basis.x): continue
		nearest = apple
		best = distance
	return nearest
