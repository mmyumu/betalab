extends RefCounted
const F = preload("res://scripts/forms.gd")

static func item(parent: Node, title: String, grams: int, pos: Vector3) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.name = title
	body.mass = grams / 1000.0
	body.contact_monitor = true
	body.max_contacts_reported = 24
	body.continuous_cd = true
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = 0.7
	body.physics_material_override.bounce = 0.09
	body.angular_damp = 3.2
	parent.add_child(body)
	body.set_meta("title",title)
	body.position = pos
	body.set_meta("home", pos)
	return body

static func apple(parent: Node, index: int, pos: Vector3) -> RigidBody3D:
	var grams: int = [186, 212, 164][index]
	var body := item(parent, ["Pomme rouge","Pomme verte","Pomme jaune"][index], grams, pos)
	var skin: String = ["ed413c","98c72e","ffae24"][index]
	var s := pow(grams / 186.0, 1.0/3.0)
	var fruit := F.group(body)
	fruit.scale = Vector3.ONE * s
	var profile := []
	for pair in [[0,-75],[24,-87],[50,-86],[66,-76],[81,-50],[94,-12],[98,22],[94,48],[86,66],[74,79],[56,86],[39,85],[21,75],[10,65],[0,62]]:
		profile.append(Vector2(pair[0],pair[1])*0.001)
	F.lathe(fruit, profile, skin, true)
	var stem := F.disc(fruit, Vector3(0.007,0.102,0),0.007,0.082,"603625")
	stem.rotation.z = -0.29
	var leaf := F.ball(fruit, Vector3(-0.027,0.132,0),Vector3(0.094,0.015,0.05),"34864d")
	leaf.rotation = Vector3(0.38,0.27,-0.34)
	F.ball(fruit,Vector3(-0.023,0.139,0),Vector3(0.079,0.004,0.004),"8cc958").rotation = leaf.rotation
	var rng := RandomNumberGenerator.new()
	rng.seed = index+45
	for i in 32:
		var a := rng.randf()*TAU
		var y := rng.randf_range(-0.008,0.047)
		var radius := 0.098 - absf(y - 0.022) * 0.147
		radius *= 1.0 + 0.027*cos(5.0*a) + 0.014*sin(3.0*a)
		F.ball(fruit,Vector3(radius*cos(a),y,radius*sin(a)),Vector3.ONE*rng.randf_range(0.002,0.004),"ffdb84")
	F.batch(fruit)
	var hull := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for pair in [Vector2(0.05,-0.087), Vector2(0.085,-0.05), Vector2(0.098,0.022), Vector2(0.082,0.071),Vector2(0.05,0.087)]:
		for j in 12:
			pts.append(Vector3(pair.x*cos(j*TAU/12),pair.y,pair.x*sin(j*TAU/12))*s)
	hull.points = pts
	body.set_meta("points",pts)
	hull.margin = 0.001
	F.collider(body,hull)
	body.rotation.y = [-0.39, 0.17, 0.85][index]
	body.set_meta("radius", 0.098*s)
	return body

static func bowl(parent: Node, pos: Vector3) -> RigidBody3D:
	var body := item(parent,"Coupelle",124,pos)
	body.set_meta("radius",0.206)
	body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = Vector3(0,-0.034,0)
	var profile := []
	for pair in [[0,-60],[124,-60],[145,-56],[168,-37],[188,4],[207,55],[207,64],[201,70],[194,68],[187,57],[172,10],[153,-24],[132,-37],[0,-37]]:
		profile.append(Vector2(pair[0],pair[1])*0.001)
	F.lathe(body,profile,"cbe1df")
	F.lathe(body,[Vector2(0.198,0.028),Vector2(0.206,0.05)],"17a399")
	F.cylinder(body,-0.049,0.145,0.022)
	for i in 16:
		var a := i*TAU/16.0
		var edge := F.solid(body,Vector3(0,0.008,0.169).rotated(Vector3.UP,a),Vector3(0.073,0.131,0.016))
		edge.rotation = Vector3(0.43,a,0)
	return body
