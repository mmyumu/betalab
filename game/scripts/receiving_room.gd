extends Node3D
const F = preload("res://scripts/forms.gd")
const P = preload("res://scripts/produce.gd")
const INK := "143b56"
const TEAL := "068d88"
const WHITE := "fff8e9"
const GOLD := "ffb642"
const CLIENTS := ["Coopérative du verger","Marché des collines","Vergers de la rivière"]
const COLORS := ["237cb8","168676","c05133"]
const START := Vector3(-7.88,1.73,1.88)
const BAG_FRUIT := [Vector3(-0.15,0,0.08),Vector3(0,0,-0.09),Vector3(0.15,0,0.08)]
const TRAY := Vector3(-0.68,0.957,0.016)
const CHECK := Vector3(-5.71,0.957,0.12)
const COLD := Vector3(-7.86,0,3.16)
var boxes := []
var flaps := []
var lid_targets := []
var walls := []
var bags := []
var forms := []
var tags := []
var stickers := []
var receipts := []
var objects: Array[RigidBody3D] = []
var gun: RigidBody3D
var meter: RigidBody3D
var gross_text: Label3D
var meter_text: Label3D
var monitor: StaticBody3D
var printer: StaticBody3D
var fridge: StaticBody3D
var door: StaticBody3D
var shelves := []
var lab

func station(at: Vector3) -> StaticBody3D:
	var node := StaticBody3D.new()
	add_child(node)
	node.position = at
	return node

func tool(title: String, kind: String, at: Vector3, size: Vector3, grams: int, id := -1) -> RigidBody3D:
	var body := P.item(lab,title,grams,at)
	body.set_meta("delivery",kind)
	body.set_meta("order",id)
	body.set_meta("tool",true)
	body.set_meta("radius",size.x*0.49)
	body.set_meta("bottom",size.y/2)
	body.lock_rotation = true
	F.solid(body,Vector3.ZERO,size)
	objects.append(body)
	return body

func wall_sign(parent: Node3D, at: Vector3, title: String, width: float, color := INK) -> void:
	F.box(parent,at,Vector3(width,0.254,0.065),color,0.028)
	F.text(parent,title,at+Vector3.BACK*0.035,0.091,WHITE)

# Mesh arrows stay legible on WebGL without a system symbol font.
func arrow(parent: Node3D, at: Vector3, color: String, size: float, angle := 0.0) -> void:
	var icon := F.group(parent,at)
	icon.rotation.z = angle
	F.box(icon,Vector3.ZERO,Vector3(size*0.14,size,0.002),color)
	for side in [-1,1]:
		var bar := F.box(icon,Vector3(side*size*0.15,size*0.33,0),Vector3(size*0.13,size*0.51,0.002),color)
		bar.rotation.z = side*PI/4
	F.batch(icon)

func barcode(parent: Node3D, at: Vector3, width: float) -> void:
	for i in 23:
		F.box(parent,at+Vector3.RIGHT*(i-11)*width/24,Vector3(width*(0.014 if i%3 else 0.036),0.002,0.054),INK)

func setup(parent) -> void:
	lab = parent
	var room := station(Vector3.ZERO)
	F.solid(room,Vector3(-6.55,-0.1,1.4),Vector3(5.3,0.2,5.1))
	F.box(room,Vector3(-6.895,-0.05,1.35),Vector3(5.21,0.08,5.1),"bea987")
	for i in 7:
		for j in 6:
			F.box(room,Vector3(-4.68-i*0.78,-0.011,-0.78+j*0.78),Vector3(0.772,0.02,0.772),"d7cdb6" if (i+j)%2 else "e4dbc6")
	for z in [-1.12,3.8]:
		F.box(room,Vector3(-6.48,1.9,z),Vector3(5.35,3.94,0.2),"d7e9df")
		F.solid(room,Vector3(-6.48,1.9,z),Vector3(5.35,3.94,0.2))
	F.box(room,Vector3(-9.18,1.9,1.32),Vector3(0.18,3.94,5.08),"4c8f95")
	F.solid(room,Vector3(-9.18,1.9,1.32),Vector3(0.18,3.94,5.08))
	F.box(room,Vector3(-6.5,3.84,1.3),Vector3(5.34,0.11,5),WHITE)
	for x in [-8.04,-5.22]:
		F.box(room,Vector3(x,3.75,1.35),Vector3(2.07,0.09,0.58),WHITE,0.025)
		var light := OmniLight3D.new()
		add_child(light)
		light.position = Vector3(x,2.77,1.13)
		light.light_energy = 1.06
		light.omni_range = 4.1
		light.light_color = Color("fff1d2")
	# Open link between the two work areas.
	for z in [0.655,2.62]:
		F.box(room,Vector3(-3.9,1.33,z),Vector3(0.29,2.66,0.14),TEAL,0.026)
	F.box(room,Vector3(-3.9,2.71,1.64),Vector3(0.31,0.18,2.11),TEAL,0.016)
	for side in [-1,1]:
		var header := F.group(room,Vector3(-3.9+side*0.13,2.94,1.64))
		header.rotation.y = side*PI/2
		wall_sign(header,Vector3.ZERO,"RÉCEPTION" if side==1 else "LABORATOIRE",1.58)
	# Loading shutter and wheeled delivery cart.
	F.box(room,Vector3(-7.88,1.36,-0.975),Vector3(2.36,2.72,0.1),INK,0.036)
	for i in 14:
		F.box(room,Vector3(-7.88,0.09+i*0.174,-0.911),Vector3(2.24,0.168,0.055),"669aaa" if i%2 else "72a6b0",0.012)
	var cart := Vector3(-7.88,0,0.04)
	for x in [-1.03,1.03]:
		for z in [-0.363,0.363]:
			F.disc(room,cart+Vector3(x,0.568,z),0.026,0.936,INK)
			F.disc(room,cart+Vector3(x,0.088,z),0.086,0.052,"36465b").rotation.x = PI/2
			F.disc(room,cart+Vector3(x,0.088,z+0.03),0.04,0.01,"bbcfcf").rotation.x = PI/2
		F.box(room,cart+Vector3(x,1.034,0),Vector3(0.059,0.057,0.786),INK,0.021)
	for y in [0.24,0.88]:
		F.box(room,cart+Vector3.UP*y,Vector3(2.15,0.076,0.862),TEAL,0.022)
		F.solid(room,cart+Vector3.UP*y,Vector3(2.15,0.076,0.862))
	F.box(room,cart+Vector3(0,0.88,0.432),Vector3(1.93,0.044,0.012),GOLD)
	var counter := Vector3(-5.32,0,-0.16)
	F.box(room,counter+Vector3.UP*0.036,Vector3(2.57,0.072,1.5),"548a99",0.027)
	F.box(room,counter+Vector3.UP*0.868,Vector3(2.65,0.10,1.58),WHITE,0.03)
	F.solid(room,counter+Vector3.UP*0.868,Vector3(2.65,0.1,1.58))
	for i in 3:
		lab.storage.front(counter+Vector3((i-1)*0.85,0.446,0.77),Vector2(0.836,0.73),"85c7bd",0,i==1)
	build_scale()
	var direction := F.group(room,Vector3(-5.42,1.6,3.66))
	direction.rotation.y = PI
	wall_sign(direction,Vector3.ZERO,"LABORATOIRE    /    PRÉPARATION",2.66)
	arrow(direction,Vector3(-1.14,0,0.038),WHITE,0.119,PI/2)
	F.batch(room)
	build_cold()
	build_tools()
	for i in 3: parcel(i,cart+Vector3((i-1)*0.665,1.109,0.026))

func build_scale() -> void:
	var scale := station(CHECK)
	for side in [-1,1]:
		for end in [-1,1]:
			F.disc(scale,Vector3(0.39*side,-0.035,0.35*end),0.038,0.008,INK)
	F.box(scale,Vector3.DOWN*0.022,Vector3(0.94,0.018,0.85),INK,0.007)
	F.box(scale,Vector3.DOWN*0.007,Vector3(0.925,0.014,0.837),"b9d1d1",0.006)
	F.box(scale,Vector3.ZERO,Vector3(0.891,0.003,0.8),"63bfad")
	F.solid(scale,Vector3.DOWN*0.09,Vector3(0.94,0.18,0.85))
	var pole := Vector3(-0.49,0.22,-0.61)
	F.box(scale,Vector3(-0.49,-0.023,-0.493),Vector3(0.13,0.032,0.34),INK,0.01)
	F.disc(scale,pole,0.031,0.55,INK)
	F.disc(scale,pole,0.023,0.59,"bfd4db")
	F.solid(scale,pole,Vector3(0.054,0.56,0.054))
	var at := Vector3(-0.49,0.52,-0.61)
	F.box(scale,at,Vector3(0.40,0.18,0.073),INK,0.017)
	F.solid(scale,at,Vector3(0.40,0.18,0.073))
	F.box(scale,at+Vector3(-0.034,0,0.04),Vector3(0.284,0.118,0.01),"092936",0.005)
	for side in [-1,1]:
		F.disc(scale,at+Vector3(0.148,side*0.036,0.041),0.022,0.012,GOLD if side>0 else TEAL).rotation.x = PI/2
	gross_text = F.text(scale,"0 g",at+Vector3(-0.034,0,0.049),0.069,"a6ffe4")
	F.batch(scale)

func build_cold() -> void:
	fridge = station(COLD)
	fridge.rotation.y = PI
	F.box(fridge,Vector3(0,1.14,-0.389),Vector3(1.43,2.25,0.079),INK)
	for side in [-1,1]:
		F.box(fridge,Vector3(side*0.674,1.14,0),Vector3(0.094,2.25,0.79),WHITE,0.022)
		F.solid(fridge,Vector3(side*0.674,1.14,0),Vector3(0.094,2.25,0.79))
	for y in [0.2,2.15]:
		F.box(fridge,Vector3(0,y,0),Vector3(1.409,0.26,0.78),WHITE,0.03)
	F.solid(fridge,Vector3(0,1.12,-0.391),Vector3(1.42,2.24,0.084))
	for i in 3:
		var y := 0.486+0.502*i
		var shelf := station(COLD+Vector3(0,y,0))
		F.box(shelf,Vector3.ZERO,Vector3(1.24,0.038,0.714),"83c9d2",0.014)
		F.solid(shelf,Vector3.ZERO,Vector3(1.24,0.038,0.714))
		shelves.append(shelf)
	wall_sign(fridge,Vector3(0,2.13,0.402),"FROID     •     4 °C",1.23)
	door = station(COLD+Vector3(-0.703,0, -0.435))
	F.solid(door,Vector3(0.703,1.168,0),Vector3(1.405,1.72,0.057))
	for x in [0.057,1.35]:
		F.box(door,Vector3(x,1.168,0),Vector3(0.114,1.734,0.063),TEAL,0.014)
	for y in [0.36,1.97]: F.box(door,Vector3(0.707,y,0),Vector3(1.34,0.102,0.062),TEAL)
	var glass := F.box(door,Vector3(0.7,1.16,0),Vector3(1.22,1.55,0.029),"a0d9eb")
	glass.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.material_override.albedo_color.a = 0.24
	F.box(door,Vector3(1.309,1.24,-0.069),Vector3(0.057,0.46,0.091),INK,0.022)

func build_tools() -> void:
	monitor = station(Vector3(-5.36,1.503,-0.578))
	F.box(monitor,Vector3(0,-0.314,-0.07),Vector3(0.127,0.478,0.1),INK)
	F.box(monitor,Vector3(0,-0.546,0),Vector3(0.48,0.057,0.316),INK,0.017)
	F.box(monitor,Vector3.ZERO,Vector3(1.266,0.754,0.068),INK,0.028)
	F.solid(monitor,Vector3.ZERO,Vector3(1.266,0.754,0.068))
	F.box(monitor,Vector3(0,0,0.035),Vector3(1.212,0.69,0.012),"0b2f43")
	printer = station(Vector3(-4.43,1.061,-0.31))
	F.box(printer,Vector3.ZERO,Vector3(0.471,0.285,0.373),"427895",0.049)
	F.solid(printer,Vector3.ZERO,Vector3(0.471,0.285,0.373))
	F.box(printer,Vector3(0,0.103,0),Vector3(0.459,0.082,0.372),TEAL,0.032)
	F.box(printer,Vector3(0,0.028,0.183),Vector3(0.342,0.051,0.012),INK)
	F.text(printer,"ÉTIQUETTES",Vector3(0,-0.059,0.193),0.044,WHITE)
	F.disc(printer,Vector3(0.158,0.144,0.084),0.031,0.013,GOLD)
	gun = tool("Lecteur de codes-barres","reader",Vector3(-4.89,1.08,0.246),Vector3(0.159,0.308,0.242),168)
	F.box(gun,Vector3(0,-0.033,0),Vector3(0.078,0.237,0.084),INK,0.021).rotation.x = -0.21
	F.box(gun,Vector3(0,0.092,0),Vector3(0.163,0.111,0.228),TEAL,0.028)
	F.box(gun,Vector3(0,0.092,-0.114),Vector3(0.129,0.078,0.009),INK)
	F.box(gun,Vector3(0,0.079,-0.12),Vector3(0.114,0.012,0.004),"ff5239")
	F.box(gun,Vector3(0,0.018,-0.053),Vector3(0.053,0.058,0.026),GOLD,0.012)
	F.text(gun,"SCAN",Vector3(0,0.095,0.117),0.037,WHITE)
	meter = tool("Thermomètre","meter",Vector3(-6.374,1.057,0.194),Vector3(0.142,0.267,0.159),102)
	F.box(meter,Vector3(0,-0.047,0.009),Vector3(0.076,0.177,0.083),GOLD,0.024)
	F.box(meter,Vector3(0,0.076,0),Vector3(0.15,0.112,0.159),GOLD,0.019)
	F.disc(meter,Vector3(0,0.074,-0.094),0.041,0.047,INK).rotation.x = PI/2
	F.box(meter,Vector3(0,0.076,0.081),Vector3(0.125,0.076,0.012),INK)
	meter_text = F.text(meter,"°C",Vector3(0,0.076,0.089),0.035,WHITE)

func parcel(i: int, pos: Vector3) -> void:
	var color: String = COLORS[i]
	var code := "PV-%03d" % (241+i)
	var box := tool("Colis "+code,"box",pos,Vector3(0.61,0.372,0.585),988,i)
	boxes.append(box)
	walls.append([])
	F.box(box,Vector3(0,-0.17,0),Vector3(0.61,0.032,0.585),"b47b44")
	for side in [-1,1]:
		walls[i].append(F.solid(box,Vector3(0.292*side,0,0),Vector3(0.026,0.367,0.58)))
		walls[i].append(F.solid(box,Vector3(0,0,0.281*side),Vector3(0.58,0.367,0.021)))
		F.box(box,Vector3(0.292*side,0,0),Vector3(0.026,0.367,0.58),"ce9657",0.006)
		F.box(box,Vector3(0,0,0.281*side),Vector3(0.58,0.367,0.021),"d8a361",0.006)
	F.box(box,Vector3(0,0.014,0.294),Vector3(0.474,0.216,0.006),WHITE)
	F.box(box,Vector3(-0.2,0.014,0.298),Vector3(0.07,0.213,0.005),color)
	F.text(box,"%02d" % (i+1),Vector3(-0.199,0.017,0.303),0.045,WHITE)
	F.text(box,code,Vector3(0.029,0.057,0.301),0.057,INK)
	F.text(box,"POMMES",Vector3(-0.006,-0.029,0.301),0.034,INK)
	for x in [0.092,0.134]: arrow(box,Vector3(x,-0.029,0.301),INK,0.036)
	var lid := F.group(box,Vector3(0,0.185,-0.29))
	flaps.append(lid)
	# The hinged lid is selectable without pushing neighbouring parcels.
	var surface := Area3D.new()
	lid.add_child(surface)
	surface.monitoring = false
	surface.monitorable = false
	F.solid(surface,Vector3(0,0,0.29),Vector3(0.612,0.019,0.586))
	lid_targets.append(surface)
	F.box(lid,Vector3(0,0,0.29),Vector3(0.612,0.019,0.586),"e2b476",0.006)
	F.box(lid,Vector3(0,0.012,0.29),Vector3(0.083,0.008,0.585),"a87240")
	F.box(lid,Vector3(0,0.019,0.35),Vector3(0.373,0.006,0.199),WHITE)
	F.text(lid,"OUVRIR",Vector3(0,0.023,0.308),0.046,INK,-PI/2)
	barcode(lid,Vector3(0,0.024,0.39),0.274)
	F.batch(lid)
	var bag := tool("Sachet "+code,"bag",pos,Vector3(0.529,0.245,0.489),570,i)
	bags.append(bag)
	var foil := F.box(bag,Vector3.ZERO,Vector3(0.532,0.25,0.486),"c3f3ff",0.055)
	foil.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foil.material_override.albedo_color.a = 0.26
	for j in 3:
		var fruit := F.group(bag,BAG_FRUIT[j])
		F.ball(fruit,Vector3.ZERO,Vector3(0.203,0.19,0.203),["ed413c","98c72e","ffae24"][j])
		F.disc(fruit,Vector3.UP*0.095,0.007,0.05,"654537")
	F.box(bag,Vector3(0,0.099,-0.213),Vector3(0.514,0.028,0.051),color,0.009)
	F.box(bag,Vector3(0,0.125,0.017),Vector3(0.302,0.006,0.187),WHITE)
	F.text(bag,code,Vector3(0,0.13,-0.022),0.049,INK,-PI/2)
	barcode(bag,Vector3(0,0.13,0.059),0.234)
	F.box(bag,Vector3(0.176,0.125,-0.172),Vector3(0.138,0.012,0.111),"ff7957" if i==2 else GOLD)
	F.text(bag,"ROMPU" if i==2 else "SCELLÉ",Vector3(0.176,0.132,-0.166),0.029,INK,-PI/2)
	var sticker := F.group(bag,Vector3(0,0,0.244))
	stickers.append(sticker)
	F.box(sticker,Vector3.ZERO,Vector3(0.292,0.106,0.007),TEAL)
	receipts.append(F.text(sticker,"",Vector3(0,0,0.006),0.048,WHITE))
	var paper := tool("Bon "+code,"form",pos,Vector3(0.466,0.014,0.37),8,i)
	forms.append(paper)
	F.box(paper,Vector3.ZERO,Vector3(0.466,0.013,0.37),WHITE,0.005)
	F.box(paper,Vector3(0,0.008,-0.137),Vector3(0.454,0.003,0.08),color)
	F.text(paper,"BON   /   "+code,Vector3(0,0.011,-0.135),0.035,WHITE,-PI/2)
	F.text(paper,CLIENTS[i]+"\nPommes   •   3 fruits\nRésidus de pesticides",Vector3(0,0.01,-0.002),0.029,INK,-PI/2)
	barcode(paper,Vector3(0,0.01,0.137),0.264)
	F.batch(paper)
	var tag := tool("Étiquette R%02d" % (i+1),"tag",pos,Vector3(0.292,0.012,0.138),1,i)
	tags.append(tag)
	F.box(tag,Vector3.ZERO,Vector3(0.292,0.012,0.138),TEAL,0.005)
	F.text(tag,"R%02d" % (i+1),Vector3(0,0.008,0),0.065,WHITE,-PI/2)
