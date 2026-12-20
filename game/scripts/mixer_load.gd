extends RefCounted

const Slices = preload("res://scripts/slices.gd")
const F = preload("res://scripts/forms.gd")
const FLOOR := 0.25
const RIM := 0.63
const LAYER := 2
const WALL := 4
const MASS_HEIGHT := 0.00052
var models: Array[RigidBody3D] = []
var entries := []
var surface := FLOOR
var wave := 0.0
var motion := 0.0
var liquid := ShaderMaterial.new()

func make_pulp(jar: StaticBody3D) -> MeshInstance3D:
	var profile := [Vector2(0,-0.5),Vector2(0.217,-0.5)]
	for i in range(12,-1,-1): profile.append(Vector2(0.217*i/12.0,0.5))
	var mesh := F.lathe(jar,profile,"f7bd4c")
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
varying vec3 local_point;
uniform float phase;
uniform float motion;
uniform float fill;
void vertex() {
	local_point = VERTEX;
	vec2 p = VERTEX.xz / 0.217;
	float r = length(p);
	float wave = dot(p,vec2(sin(phase), cos(phase)));
	float vortex = 0.5 - r*r;
	float height = (wave*0.009 - vortex*0.034)*motion + smoothstep(0.90,1.0,r)*0.004;
	VERTEX.y += (VERTEX.y+0.5)*height/max(fill,0.06);
}
void fragment() {
	vec2 p = (local_point.xz+local_point.y*0.14)*42.0 + vec2(phase*0.1,phase*0.04);
	vec2 cell = floor(p);
	float seed = fract(sin(dot(cell,vec2(51.7,118.3)))*4571.3);
	vec2 offset = 0.19 + 0.62*fract(vec2(seed*9.41,seed*33.57));
	float grain = 1.0-smoothstep(0.02,0.07+0.12*seed,length(fract(p)-offset));
	ALBEDO = mix(vec3(0.97,0.53,0.095),vec3(1.0,0.76,0.31),max(0.0,NORMAL.y)*0.24);
	ALBEDO += vec3(grain*(seed-0.44)*0.24);
	ROUGHNESS = 0.32;
}
"""
	liquid.shader = shader
	mesh.material_override = liquid
	return mesh

func build(jar: StaticBody3D) -> void:
	# The broad selection collider belongs to the bench. Inside it, the
	# original fruit bodies collide with the bottom, walls and each other.
	var shell := StaticBody3D.new()
	jar.add_child(shell)
	shell.collision_layer = WALL
	shell.collision_mask = LAYER
	F.cylinder(shell,FLOOR-0.012,0.225,0.024)
	for i in 28:
		var angle := TAU*i/28
		var wall := F.solid(shell,Vector3(0,0.445,0.227).rotated(Vector3.UP,angle),Vector3(0.055,0.4,0.014))
		wall.rotation.y = angle

func resize(body: RigidBody3D, grams: int, fraction: float) -> void:
	# Volume, not length, is proportional to remaining mass.
	var factor := pow(fraction,1.0/3.0)
	body.mass = maxf(0.0001,grams*fraction/1000)
	for child in body.get_children():
		if not child is Node3D: continue
		if not child.has_meta("unmilled"): child.set_meta("unmilled",child.scale)
		child.scale = child.get_meta("unmilled")*factor

func attach(prep, fruit: RigidBody3D, record: Dictionary, pose: Transform3D) -> void:
	fruit.reparent(prep.w.jar)
	fruit.transform = pose
	fruit.visible = true
	fruit.freeze = false
	fruit.lock_rotation = false
	fruit.collision_layer = LAYER
	fruit.collision_mask = LAYER | WALL
	fruit.linear_velocity = Vector3.DOWN*0.1
	fruit.angular_velocity = Vector3.ZERO
	fruit.sleeping = false
	fruit.reset_physics_interpolation()
	models.append(fruit)
	entries.append(record)
	motion = 1.0

func add(prep, index: int, fruit: RigidBody3D) -> void:
	var record := {"index":index,"grams":roundi(fruit.mass*1000)}
	if fruit.has_meta("faces"):
		record.faces = fruit.get_meta("faces")
		prep.portions.erase(fruit)
		prep.lab.items.erase(fruit)
	var pose: Transform3D = prep.w.jar.global_transform.affine_inverse()*fruit.global_transform
	attach(prep,fruit,record,pose)

func detach(prep, i: int, taking := false) -> RigidBody3D:
	var body := models[i]
	var record: Dictionary = entries[i]
	models.remove_at(i)
	entries.remove_at(i)
	if not taking and record.has("faces"):
		body.free()
		return null
	body.reparent(prep.lab)
	resize(body,record.grams,1)
	body.angular_velocity = Vector3.ZERO
	body.linear_velocity = Vector3.ZERO
	prep.hide_item(body,not taking)
	if taking and record.has("faces"):
		prep.portions.append(body)
		prep.lab.items.append(body)
	return body

func clear(prep) -> void:
	while models: detach(prep,models.size()-1)
	surface = FLOOR
	motion = 0

func snapshot() -> Array:
	for i in models.size(): entries[i].local_pose = models[i].transform
	return entries

func restore(prep, saved: Array) -> void:
	var batch = prep.batch
	var legacy: bool = not batch.solids and not saved.is_empty() and not saved[0].has("local_pose")
	if legacy and batch.progress>=1: return
	if legacy: batch.homogeneity = batch.progress
	for i in saved.size():
		var entry: Dictionary = saved[i]
		if legacy:
			batch.solids.append({"index":entry.index,"grams":entry.grams,"remaining":(1-batch.progress)*batch.jar/maxi(1,batch.loaded_mass())})
		var body: RigidBody3D = prep.fruits[entry.index]
		if entry.has("faces"):
			body = Slices.make(prep.lab,entry.index,entry.grams,Transform3D.IDENTITY,entry.faces.duplicate(true))
			body.body_entered.connect(prep.lab._contact.bind(body))
		var fallback := Transform3D(entry.get("pose",Basis.IDENTITY),Vector3(0.1,0.35+0.1*floori(i/3.0),0).rotated(Vector3.UP,i*TAU/3))
		attach(prep,body,entry,entry.get("local_pose",fallback))
		resize(body,entry.grams,batch.solids[i].remaining)
	surface = FLOOR+batch.pulp_mass()*MASS_HEIGHT

func grind(prep, dt: float) -> void:
	var batch = prep.batch
	# Keep physical bodies paired with their material even when an older
	# addition finishes before a newer one.
	for i in batch.grind(dt): detach(prep,i)
	for i in models.size():
		resize(models[i],entries[i].grams,batch.solids[i].remaining)

func tick(prep, dt: float) -> void:
	var w = prep.w
	var mixing: bool = prep.task=="mix"
	var grams: float = prep.batch.pulp_mass()
	var displaced := 0.0
	for body in models:
		var pos := body.position
		var r := 0.095*pow(body.mass/0.186,1.0/3.0)
		var immersed := clampf((surface-pos.y+r)/(2*r),0,1) if grams>0 else 0.0
		displaced += immersed*body.mass*0.024
		if body.sleeping and not mixing and immersed==0: continue
		var acceleration := Vector3.ZERO
		if immersed>0:
			acceleration.y = 14.0*immersed
			acceleration -= body.linear_velocity*immersed*14
		if mixing:
			var tangent := Vector3(pos.z,0,-pos.x)
			acceleration += w.jar.basis*(tangent*43-Vector3(pos.x,0,pos.z)*14)
			acceleration -= body.linear_velocity*3.1
			body.angular_velocity = Vector3(1.7,5,1.2)
		if not acceleration.is_zero_approx(): body.apply_central_force(acceleration*body.mass)
	surface = minf(RIM-0.01,FLOOR+grams*MASS_HEIGHT+displaced)
	motion = 1 if mixing else maxf(0,motion-1.6*dt)
	wave += dt*16*motion
	var h := maxf(0.0001,surface-FLOOR)
	w.pulp.visible = grams>0.0001
	w.pulp.scale.y = h
	w.pulp.position.y = FLOOR+h*0.5
	liquid.set_shader_parameter("motion",motion)
	liquid.set_shader_parameter("phase",wave)
	liquid.set_shader_parameter("fill",h)
