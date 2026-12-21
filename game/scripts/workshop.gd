extends Node3D
const F = preload("res://scripts/forms.gd")
const P = preload("res://scripts/produce.gd")
const BOARD := Vector3(-1.54,0.968,0.09)
const JAR := Vector3(-2.51,0.918,0.03)
const INK := "153e5c"
const MINT := "18aa98"
const IVORY := "fff3da"
const GOLD := "ffad31"
const SKINS := ["ed413c","98c72e","ffae24"]
var board: RigidBody3D
var line: MeshInstance3D
var motor: StaticBody3D
var lid: StaticBody3D
var cryo: StaticBody3D
var jar: StaticBody3D
var rotor: Node3D
var pulp: MeshInstance3D
var contents := preload("res://scripts/mixer_load.gd").new()
var display: Label3D
var screen: StaticBody3D
var bin := preload("res://scripts/waste_bin.gd").new()
var tube: RigidBody3D
var spoon: RigidBody3D
var knife: RigidBody3D
var cap: RigidBody3D
var filling: MeshInstance3D
var scoop: MeshInstance3D
var blade: Node3D
var cap_on: Node3D
var stream: Array[MeshInstance3D] = []
var drawer: StaticBody3D
var drawer_label: Label3D

func station(pos: Vector3) -> StaticBody3D:
	var part := StaticBody3D.new()
	add_child(part)
	part.position = pos
	return part

func tool(title: String, grams: int, pos: Vector3, radius: float) -> RigidBody3D:
	var body := P.item(get_parent(),title,grams,pos)
	body.lock_rotation = true
	body.set_meta("radius",radius)
	body.set_meta("tool",true)
	return body

func glass(parent: Node, y: float, radius: float, height: float) -> void:
	var wall := F.lathe(parent,[Vector2(radius,y),Vector2(radius,y+height)],"a3eaf2")
	var mat := wall.material_override as StandardMaterial3D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color("9bddeb41")
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	F.lathe(parent,[Vector2(radius-0.007,y+height),Vector2(radius+0.004,y+height),Vector2(radius+0.004,y+height-0.013)],"8ac6cd")
	for j in 5:
		F.box(parent,Vector3(0,y+height*(j+1)/6,radius),Vector3(radius*(0.43 if j%2==0 else 0.24),0.005,0.004),IVORY)

func _ready() -> void:
	board = tool("Planche",760,BOARD,0.33)
	board.set_meta("bottom",0.052)
	board.physics_material_override.friction = 1.0
	board.physics_material_override.bounce = 0.0
	line = F.box(self,Vector3.ZERO,Vector3(0.007,0.004,0.265),"27e8ab")
	line.visible = false
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	F.box(board,Vector3.DOWN*0.031,Vector3(0.74,0.042,0.68),"ce8748",0.018)
	F.box(board,Vector3.DOWN*0.008,Vector3(0.73,0.016,0.67),"f5c27a",0.007)
	F.solid(board,Vector3.DOWN*0.026,Vector3(0.74,0.052,0.68))
	for i in [-1,1]:
		F.box(board,Vector3(i*0.335,0,0),Vector3(0.007,0.002,0.61),"dc9650")
		F.box(board,Vector3(0,0,i*0.305),Vector3(0.67,0.002,0.007),"dc9650")
	for i in range(-4,5):
		F.box(board,Vector3(0,0.001,i*0.057),Vector3(0.006,0.002,0.03),"a46c3f")
	build_mixer()
	build_tools()
	tube.set_meta("bottom",0.135)
	cap.set_meta("bottom",0.023)
	knife.set_meta("bottom",0.045)
	spoon.set_meta("bottom",0.027)
	build_room()

func build_mixer() -> void:
	jar = station(JAR)
	contents.build(jar)
	F.box(jar,Vector3(0,0.098,0.034),Vector3(0.61,0.196,0.63),INK,0.055)
	F.box(jar,Vector3(0,0.132,0.034),Vector3(0.62,0.17,0.63),"249e9a",0.05)
	F.solid(jar,Vector3(0,0.104,0.034),Vector3(0.6,0.208,0.62))
	F.disc(jar,Vector3.UP*0.219,0.244,0.063,INK)
	F.cylinder(jar,0.42,0.223,0.40)
	glass(jar,0.24,0.224,0.39)
	F.box(jar,Vector3(-0.255,0.435,0),Vector3(0.058,0.25,0.064),MINT,0.023)
	for y in [0.33,0.54]:
		F.box(jar,Vector3(-0.22,y,0),Vector3(0.122,0.05,0.06),MINT,0.014)
	rotor = F.group(jar,Vector3.UP*0.252)
	F.box(rotor,Vector3.ZERO,Vector3(0.32,0.017,0.059),"8baebe",0.008)
	F.disc(rotor,Vector3.ZERO,0.042,0.05,INK)
	pulp = contents.make_pulp(jar)
	pulp.visible = false
	lid = station(JAR+Vector3(0,0.633,-0.227))
	F.disc(lid,Vector3(0,0,0.227),0.247,0.043,INK)
	F.disc(lid,Vector3(0,0.026,0.227),0.205,0.022,MINT)
	F.box(lid,Vector3(0,0.055,0.227),Vector3(0.2,0.047,0.075),IVORY,0.018)
	F.solid(lid,Vector3(0,0.012,0.224),Vector3(0.44,0.08,0.447))
	lid.rotation.x = -1.72
	var panel := F.group(jar,Vector3(-0.074,0.18,0.36))
	panel.rotation.x = -0.73
	F.box(panel,Vector3.ZERO,Vector3(0.362,0.13,0.049),INK,0.022)
	display = F.text(panel,"VIDE",Vector3(0,0.018,0.026),0.052,"95ffd1")
	F.text(panel,"BROYEUR",Vector3(0,-0.034,0.026),0.023,IVORY)
	motor = station(JAR+Vector3(0.193,0.18,0.36))
	motor.rotation.x = -0.73
	F.box(motor,Vector3.ZERO,Vector3(0.146,0.13,0.066),INK,0.018)
	F.box(motor,Vector3.FORWARD*-0.036,Vector3(0.128,0.106,0.04),"75ec83",0.016)
	F.text(motor,"MIX",Vector3(0,0,0.058),0.04,INK)
	F.solid(motor,Vector3(0,0,0.02),Vector3(0.15,0.14,0.09))

	cryo = station(JAR+Vector3(-0.15,0.065,0.365))
	F.box(cryo,Vector3.ZERO,Vector3(0.22,0.075,0.04),"98e8ff",0.012)
	F.text(cryo,"CRYO",Vector3(0,0,0.022),0.042,INK)
	F.solid(cryo,Vector3.ZERO,Vector3(0.22,0.075,0.04))

func build_knife() -> void:
	knife = tool("Couteau",98,Vector3(-2.015,0.989,0.09),0.043)
	knife.set_meta("grip",Vector3(0,0.026,0.129))
	blade = F.group(knife)
	# Cross sections from tip to heel, in mm (z, cutting edge, spine).
	var profile := [
		Vector3(-237,18,19),Vector3(-216,-5,31),Vector3(-187,-24,40),
		Vector3(-151,-37,46),Vector3(-110,-43,49),Vector3(-64,-45,50),
		Vector3(22,-45,50)
	]
	var steel := SurfaceTool.new()
	steel.begin(Mesh.PRIMITIVE_TRIANGLES)
	steel.set_smooth_group(-1)
	var colors := [Color("f2ffff"),Color("aac4d1"),Color("dcebf1"),Color("aac4d1"),Color("f2ffff")]
	var previous: Array[Vector3] = []
	for section: Vector3 in profile:
		var width := minf(6.0,(section.z-section.y)*0.18)
		var bevel := section.y+minf(12.0,(section.z-section.y)*0.33)
		var ring: Array[Vector3] = [
			Vector3(0,section.y,section.x),Vector3(width*0.68,bevel,section.x),
			Vector3(width,section.z,section.x),Vector3(-width,section.z,section.x),
			Vector3(-width*0.68,bevel,section.x)
		]
		if previous:
			for i in ring.size():
				var j := (i+1)%ring.size()
				steel.set_color(colors[i])
				for v: Vector3 in [previous[i],ring[i],ring[j],previous[i],ring[j],previous[j]]:
					steel.add_vertex(v*0.001)
		if not previous or section==profile.back():
			steel.set_color(Color("92adbb"))
			for i in range(1,ring.size()-1):
				steel.add_vertex(ring[0]*0.001)
				steel.add_vertex(ring[i if not previous else i+1]*0.001)
				steel.add_vertex(ring[i+1 if not previous else i]*0.001)
		previous = ring
	steel.generate_normals()
	var metal := F.shape(blade,steel.commit(),Vector3.ZERO,"ffffff")
	metal.material_override.vertex_color_use_as_albedo = true
	metal.material_override.vertex_color_is_srgb = true
	metal.material_override.roughness = 0.32
	metal.material_override.metallic = 0.28
	# Rounded grip, steel bolster and a mint spacer.
	F.box(blade,Vector3(0,0.025,0.132),Vector3(0.054,0.062,0.196),INK,0.016)
	F.box(blade,Vector3(0,0.019,0.029),Vector3(0.052,0.076,0.031),"bdcfd5",0.009)
	F.box(blade,Vector3(0,0.025,0.048),Vector3(0.053,0.063,0.011),MINT,0.005)
	for z in [0.082,0.188]:
		var rivet := F.disc(blade,Vector3(0,0.025,z),0.0075,0.056,GOLD)
		rivet.rotation.z = PI/2
		rivet.material_override.roughness = 0.35
	F.solid(knife,Vector3.ZERO,Vector3(0.093,0.091,0.47))
	var stand := station(Vector3(-2.015,0.926,0.09))
	F.box(stand,Vector3.ZERO,Vector3(0.141,0.016,0.558),"51778b",0.007)
	F.box(stand,Vector3.UP*0.009,Vector3(0.1,0.006,0.491),INK)
	F.solid(stand,Vector3.ZERO,Vector3(0.14,0.022,0.55))

func build_tools() -> void:
	build_knife()
	tube = tool("Tube V01",18,Vector3(1.25,1.06,0.16),0.078)
	F.cylinder(tube,0,0.081,0.27)
	F.disc(tube,Vector3.DOWN*0.119,0.088,0.032,MINT)
	glass(tube,-0.106,0.074,0.241)
	F.box(tube,Vector3(0,-0.059,0.073),Vector3(0.113,0.055,0.009),IVORY,0.004)
	F.text(tube,"V01",Vector3(0,-0.059,0.079),0.035,INK)
	filling = F.disc(tube,Vector3.ZERO,0.07,1.0,"f9b743")
	filling.visible = false
	cap = tool("Bouchon",4,Vector3(1.51,0.946,0.18),0.089)
	F.cylinder(cap,0,0.087,0.046)
	cap_on = F.group(tube,Vector3.UP*0.151)
	for node in [cap,cap_on]:
		F.disc(node,Vector3.ZERO,0.088,0.046,"176bbb")
		F.disc(node,Vector3.UP*0.022,0.074,0.007,"459ed7")
		F.text(node,"01",Vector3.UP*0.027,0.05,IVORY,-PI/2)
	spoon = tool("Spatule",22,Vector3(1.78,0.965,0.09),0.039)
	spoon.set_meta("grip",Vector3(0,0,0.115))
	F.solid(spoon,Vector3.ZERO,Vector3(0.103,0.054,0.43))
	F.box(spoon,Vector3(0,0,0.09),Vector3(0.058,0.042,0.237),"f59a2c",0.017)
	F.box(spoon,Vector3(0,0,-0.067),Vector3(0.027,0.018,0.14),"869fac",0.006)
	F.ball(spoon,Vector3(0,0,-0.148),Vector3(0.131,0.042,0.153),"a3c4d2")
	scoop = F.ball(spoon,Vector3(0,0.016,-0.148),Vector3(0.111,0.048,0.128),"f9b743")
	scoop.visible = false
	for i in 5:
		var drop := F.ball(self,Vector3.ZERO,Vector3(0.021,0.033,0.021),"ffbd47")
		drop.visible = false
		stream.append(drop)

func build_room() -> void:
	var wing := station(Vector3(3.35,0,1.8))
	F.box(wing,Vector3(0,0.04,0),Vector3(0.75,0.08,2.29),"659eb0",0.029)
	F.box(wing,Vector3(0,0.866,0),Vector3(0.84,0.103,2.31),"cdc6b7",0.027)
	F.solid(wing,Vector3(0,0.866,0),Vector3(0.84,0.104,2.31))
	F.box(wing,Vector3(0,0.42,1.46),Vector3(0.75,0.84,0.64),"659eb0",0.018)
	F.box(wing,Vector3(0,0.866,1.46),Vector3(0.84,0.103,0.65),"cdc6b7",0.02)
	F.solid(wing,Vector3(0,0.459,1.46),Vector3(0.84,0.918,0.65))
	for z in [-0.78,-0.17,0.44]:
		get_parent().storage.front(wing.position+Vector3(-0.412,0.442,z),Vector2(0.60,0.73),"91c8c0",-PI/2)
	F.batch(wing)
	add_child(bin)
	bin.position = Vector3(3.29,0.918,1.28)
	screen = station(Vector3(2.42,1.404,-0.23))
	F.box(screen,Vector3(0,-0.453,0),Vector3(0.51,0.061,0.376),INK,0.027)
	F.box(screen,Vector3(0,-0.29,-0.051),Vector3(0.123,0.324,0.11),"6fa5ae",0.02)
	F.box(screen,Vector3.ZERO,Vector3(1.026,0.668,0.083),IVORY,0.04)
	F.box(screen,Vector3(0,0,0.042),Vector3(0.974,0.614,0.018),INK,0.009)
	F.solid(screen,Vector3.ZERO,Vector3(1.02,0.67,0.1))
	drawer = station(Vector3(1.64,0.645,0.636))
	F.box(drawer,Vector3.ZERO,Vector3(0.794,0.218,0.047),MINT,0.017)
	F.solid(drawer,Vector3.ZERO,Vector3(0.794,0.218,0.047))
	get_parent().storage.front(drawer.position,Vector2(0.794,0.218),MINT,0,false,1,drawer)
	F.box(drawer,Vector3(0,0.069,0.037),Vector3(0.25,0.033,0.06),GOLD,0.015)
	drawer_label = F.text(drawer,"RÉSERVE   /   V01",Vector3(0,-0.019,0.026),0.053,IVORY)
