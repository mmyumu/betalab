extends Node3D
const F = preload("res://scripts/forms.gd")
const INK := "153e5c"
const BLUE := "277bb6"
const MINT := "139b90"
const WHITE := "fff6df"
const AMBER := "ffad36"
const BASE := 0.918
const MIX := Vector3(0.98,1.173,3.04)
const SPIN := Vector3(0.205,1.248,3.02)
const RACK := Vector3(-2.408,1.032,2.835)
const COLORS := {"solvent":"40b9dc","is":"c26db4","salt":"ffac31"}
const TITLES := {"solvent":"Solvant","is":"Micropipette ISTD","salt":"Sachet de sels"}
var lab
var w
var bottles := {}
var tools: Array[RigidBody3D] = []
var reserve: RigidBody3D
var reserve_label: Label3D
var bubbles := []
var loose: RigidBody3D
var pipette: RigidBody3D
var vial: RigidBody3D
var stopper: RigidBody3D
var cap_on: Node3D
var cone: Node3D
var column: MeshInstance3D
var fill: MeshInstance3D
var layer: MeshInstance3D
var bath: StaticBody3D
var cleanup: StaticBody3D
var cleanup_text: Label3D
var bath_text: Label3D
var stand: StaticBody3D
var vortex: StaticBody3D
var centrifuge: StaticBody3D
var rotor: Node3D
var cover: StaticBody3D
var spin_key: StaticBody3D
var v_key: StaticBody3D
var references: Array[RigidBody3D] = []
var cabinet: StaticBody3D
var rack: StaticBody3D
var run_key: StaticBody3D
var tips: StaticBody3D
var drain: StaticBody3D
var signal_values := PackedFloat32Array()
var screen: StaticBody3D
var caption := ""
var status := ""
var spin_text: Label3D
var vortex_text: Label3D
var latch: StaticBody3D
var tip_text: Label3D
var fluid: MeshInstance3D

func label(parent: Node, title: String, pos: Vector3, size: float, color := WHITE) -> Label3D:
	var text := F.text(parent,title,pos,size,color)
	text.rotation.y = PI
	return text

func key(pos: Vector3, title: String, color: String, width := 0.22) -> StaticBody3D:
	var button: StaticBody3D = w.station(pos)
	button.rotation.x = 0.74
	F.box(button,Vector3.ZERO,Vector3(width,0.118,0.058),INK,0.024)
	F.box(button,Vector3(0,0,-0.032),Vector3(width-0.017,0.1,0.04),color,0.016)
	F.solid(button,Vector3.ZERO,Vector3(width,0.13,0.105))
	label(button,title,Vector3(0,0,-0.056),0.042,INK)
	return button

func tool(title: String, grams: int, pos: Vector3, radius: float, height: float) -> RigidBody3D:
	var body: RigidBody3D = w.tool(title,grams,pos,radius)
	body.set_meta("bottom",height/2)
	F.cylinder(body,0,radius,height)
	tools.append(body)
	return body

func build(parent, workshop) -> void:
	lab = parent
	w = workshop
	var bench: StaticBody3D = w.station(Vector3(0,0,3.092))
	F.solid(bench,Vector3.UP*0.858,Vector3(5.86,0.12,0.92))
	F.box(bench,Vector3.UP*0.858,Vector3(5.87,0.12,0.93),"e1dace",0.028)
	for i in 7:
		var x := (i-3)*0.837
		F.box(bench,Vector3(x,0.035,0),Vector3(0.831,0.07,0.87),"41829f",0.022)
		var door: StaticBody3D = lab.storage.front(bench.position+Vector3(x,0.432,-0.459),Vector2(0.81,0.73),"70bdbc",PI)
		if i==0:
			cabinet = door
			F.box(cabinet,Vector3(0,-0.085,0.027),Vector3(0.63,0.12,0.012),INK,0.008)
			F.text(cabinet,"LC   •   BL   /   50   /   150",Vector3(0,-0.085,0.035),0.045,WHITE)
	F.batch(bench)
	build_reagents()
	build_purification()
	build_instruments()
	build_sampler()
	build_detector()

func build_purification() -> void:
	bath = w.station(Vector3(-3.39,BASE,0.22))
	F.box(bath,Vector3.UP*0.058,Vector3(0.47,0.116,0.41),BLUE,0.025)
	F.solid(bath,Vector3.UP*0.058,Vector3(0.47,0.116,0.41))
	F.box(bath,Vector3.UP*0.117,Vector3(0.425,0.004,0.372),"67ddef")
	for i in 12:
		var pos := Vector3(0.158,0.13,0).rotated(Vector3.UP,i*TAU/12)
		F.box(bath,pos,Vector3(0.06,0.057,0.057),"cdf5ff",0.012).rotation.y = i
	bath_text = F.text(bath,"GLACE",Vector3(0,0.057,0.207),0.048,WHITE)
	cleanup = w.station(Vector3(-3.36,BASE,-0.36))
	F.box(cleanup,Vector3.UP*0.186,Vector3(0.54,0.372,0.44),WHITE,0.032)
	F.solid(cleanup,Vector3.UP*0.186,Vector3(0.54,0.372,0.44))
	F.box(cleanup,Vector3(0,0.22,0.22),Vector3(0.49,0.12,0.018),INK,0.008)
	F.text(cleanup,"d-SPE    /    PSA",Vector3(0,0.125,0.222),0.047,INK)
	cleanup_text = F.text(cleanup,"PRÊT",Vector3(0,0.217,0.233),0.049,"82ffcc")
	F.disc(cleanup,Vector3.UP*0.38,0.134,0.026,MINT)
	F.disc(cleanup,Vector3.UP*0.395,0.074,0.008,INK)

func build_reagents() -> void:
	stand = w.station(Vector3(1.55,BASE,2.98))
	F.disc(stand,Vector3.UP*0.015,0.185,0.03,MINT)
	F.disc(stand,Vector3.UP*0.032,0.134,0.005,WHITE)
	F.cylinder(stand,0.017,0.185,0.034)
	label(stand,"V01",Vector3(0,0.03,-0.185),0.045,INK).rotation.x = 0.95
	for i in 3:
		var kind: String = ["is","solvent","salt"][i]
		var pos := Vector3(2.64-0.345*i,1.119,3.095)
		var bottle := tool(TITLES[kind],100,pos,0.062 if kind=="is" else 0.118,0.39)
		bottles[kind] = bottle
		bottle.set_meta("kind",kind)
		var tint: String = COLORS[kind]
		match kind:
			"is":
				F.disc(bottle,Vector3.UP*0.047,0.052,0.196,"fdf6e4")
				F.disc(bottle,Vector3.UP*0.154,0.055,0.035,tint)
				F.disc(bottle,Vector3.UP*0.181,0.023,0.033,INK)
				F.disc(bottle,Vector3.UP*0.201,0.043,0.017,tint)
				F.disc(bottle,Vector3.DOWN*0.081,0.025,0.081,tint)
				F.lathe(bottle,[Vector2(0.005,-0.196),Vector2(0.024,-0.114)],"f4df9d")
				F.box(bottle,Vector3(0,0.055,-0.05),Vector3(0.105,0.084,0.022),INK,0.009)
				label(bottle,"ISTD
50 µL",Vector3(0,0.055,-0.063),0.027)
				F.box(bottle,Vector3(0.046,0.118,0),Vector3(0.085,0.029,0.063),tint,0.012)
				var holder: StaticBody3D = w.station(Vector3(pos.x,BASE,pos.z+0.07))
				F.box(holder,Vector3(0,0.011,0),Vector3(0.242,0.022,0.207),INK,0.012)
				F.box(holder,Vector3(0,0.155,0.066),Vector3(0.036,0.31,0.035),MINT,0.01)
				for side in [-1,1]:
					F.box(holder,Vector3(side*0.066,0.309,0),Vector3(0.029,0.026,0.21),MINT,0.009)
				F.box(holder,Vector3(0,0.31,0.07),Vector3(0.15,0.026,0.033),MINT,0.01)
			"salt":
				F.box(bottle,Vector3.ZERO,Vector3(0.238,0.373,0.061),"e6e2d6",0.028)
				for side in [-1,1]:
					F.box(bottle,Vector3(0,side*0.174,0),Vector3(0.25,0.042,0.03),tint,0.006)
					for j in 17:
						F.box(bottle,Vector3((j-8)*0.014,side*0.18,-0.017),Vector3(0.004,0.025,0.004),"f7c96a")
				F.box(bottle,Vector3(0,0.044,-0.03),Vector3(0.226,0.082,0.007),tint)
				label(bottle,"SELS",Vector3(0,0.045,-0.036),0.055,INK)
				label(bottle,"QuEChERS
1 dose",Vector3(0,-0.066,-0.036),0.034,INK)
				F.batch(bottle)
			"solvent":
				F.lathe(bottle,[Vector2(0,-0.195),Vector2(0.099,-0.195),Vector2(0.118,-0.17),Vector2(0.118,0.064),Vector2(0.056,0.116),Vector2(0.056,0.146),Vector2(0,0.146)],"995123")
				F.disc(bottle,Vector3.UP*0.147,0.068,0.048,BLUE)
				F.disc(bottle,Vector3.UP*0.185,0.031,0.036,tint)
				F.box(bottle,Vector3(0,-0.046,-0.113),Vector3(0.204,0.15,0.018),WHITE,0.007)
				label(bottle,"ACN",Vector3(0,-0.022,-0.126),0.053,INK)
				label(bottle,"10 mL",Vector3(0,-0.079,-0.126),0.031,INK)
	layer = F.disc(w.tube,Vector3.ZERO,0.069,1,"56cfe7")
	layer.visible = false
	for i in 10:
		var bead := F.ball(w.tube,Vector3.ZERO,Vector3.ONE*0.012,"d9faf5")
		bead.visible = false
		bubbles.append(bead)
	fluid = F.disc(self,Vector3.ZERO,0.009,1,"48ccfc")
	fluid.visible = false

func mix_pos() -> Vector3:
	return vortex.position+Vector3.UP*0.255

func spin_center() -> Vector3:
	return centrifuge.position+Vector3.UP*0.33

func build_instruments() -> void:
	vortex = w.station(Vector3(MIX.x,BASE,MIX.z))
	for x in [-0.195,0.195]:
		for z in [-0.19,0.19]: F.disc(vortex,Vector3(x,0.016,z),0.048,0.032,"21323e")
	F.disc(vortex,Vector3.UP*0.205,0.18,0.025,"88a4b2")
	F.disc(vortex,Vector3.UP*0.253,0.094,0.007,"304553")
	F.disc(vortex,Vector3(-0.109,0.055,-0.265),0.036,0.041,INK).rotation.x = PI/2
	F.box(vortex,Vector3(-0.109,0.072,-0.287),Vector3(0.006,0.024,0.005),WHITE)
	F.box(vortex,Vector3(0,0.105,0),Vector3(0.525,0.21,0.525),BLUE,0.052)
	F.box(vortex,Vector3(0,0.032,0),Vector3(0.512,0.062,0.518),INK,0.025)
	F.disc(vortex,Vector3.UP*0.224,0.163,0.062,INK)
	F.solid(vortex,Vector3.UP*0.105,Vector3(0.525,0.21,0.525))
	F.cylinder(vortex,0.225,0.16,0.06)
	v_key = key(Vector3(1.076,1.071,2.771),"MIX",AMBER,0.164)
	vortex_text = label(vortex,"VORTEX",Vector3(-0.119,0.113,-0.266),0.038)
	centrifuge = w.station(Vector3(SPIN.x,BASE,SPIN.z))
	F.box(centrifuge,Vector3.UP*0.159,Vector3(0.806,0.318,0.702),"e4efed",0.06)
	F.box(centrifuge,Vector3.UP*0.06,Vector3(0.811,0.11,0.706),MINT,0.04)
	F.solid(centrifuge,Vector3.UP*0.165,Vector3(0.806,0.33,0.702))
	rotor = F.group(centrifuge,Vector3.UP*0.321)
	F.disc(rotor,Vector3.ZERO,0.308,0.018,INK)
	for side in [-1,1]:
		F.disc(rotor,Vector3(0.164*side,0.011,0),0.108,0.009,MINT)
	F.disc(rotor,Vector3(-0.164,0.035,0),0.08,0.046,AMBER)
	F.disc(rotor,Vector3.UP*0.035,0.047,0.052,"9eabb5")
	for side in [-1,1]:
		F.disc(rotor,Vector3(0,0.017,side*0.177),0.087,0.016,"091d2d")
		F.disc(rotor,Vector3(0,0.025,side*0.177),0.073,0.004,"4a6b80")
	cover = w.station(SPIN+Vector3(0,0,0.32))
	for side in [-1,1]:
		F.box(cover,Vector3(side*0.338,0.162,-0.32),Vector3(0.032,0.324,0.64),INK,0.013)
	for side in [-1,1]:
		var pane := F.box(cover,Vector3(0,0.162,-0.318+side*0.306),Vector3(0.686,0.324,0.03),"7db1bb",0.01)
		pane.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pane.material_override.albedo_color.a = 0.26
	F.box(cover,Vector3(0,0.347,-0.32),Vector3(0.722,0.056,0.676),MINT,0.025)
	F.box(cover,Vector3(0,0.32,-0.664),Vector3(0.312,0.055,0.061),INK,0.023)
	F.solid(cover,Vector3(0,0.346,-0.32),Vector3(0.72,0.068,0.68))
	F.solid(cover,Vector3(0,0.319,-0.67),Vector3(0.34,0.072,0.07))
	latch = key(Vector3(0.407,0.992,2.667),"CAPOT","81e9df",0.235)
	spin_key = key(Vector3(0.409,1.144,2.663),"SPIN",AMBER,0.235)
	F.box(centrifuge,Vector3(-0.129,0.196,-0.351),Vector3(0.429,0.131,0.034),INK,0.016)
	spin_text = label(centrifuge,"4 000 rpm",Vector3(-0.129,0.2,-0.37),0.052,"a2ffe4")

func build_sampler() -> void:
	tips = w.station(Vector3(-0.44,BASE,3.12))
	F.box(tips,Vector3.UP*0.088,Vector3(0.34,0.176,0.384),MINT,0.02)
	F.solid(tips,Vector3.UP*0.111,Vector3(0.34,0.222,0.384))
	for i in 3:
		for j in 3:
			F.disc(tips,Vector3((i-1)*0.09,0.19,(j-1)*0.105),0.032,0.076,"ffdc7e")
	label(tips,"CÔNES",Vector3(0,0.093,-0.196),0.054)
	drain = w.station(Vector3(-0.984,BASE,3.29))
	F.box(drain,Vector3.UP*0.076,Vector3(0.364,0.152,0.26),INK,0.03)
	F.solid(drain,Vector3.UP*0.076,Vector3(0.364,0.152,0.26))
	F.box(drain,Vector3.UP*0.156,Vector3(0.31,0.012,0.204),"102939",0.005)
	label(drain,"REBUT",Vector3(0,0.082,-0.135),0.051)
	pipette = tool("Micropipette",88,Vector3(-0.717,0.991,3.045),0.069,0.578)
	pipette.rotation.x = PI/2
	F.box(pipette,Vector3(0.057,0.199,0),Vector3(0.105,0.035,0.071),WHITE,0.012)
	F.disc(pipette,Vector3.UP*0.27,0.027,0.048,INK)
	F.disc(pipette,Vector3.UP*0.298,0.052,0.019,MINT)
	F.disc(pipette,Vector3.UP*0.102,0.058,0.272,WHITE)
	F.disc(pipette,Vector3.UP*0.245,0.068,0.066,BLUE)
	F.disc(pipette,Vector3.DOWN*0.136,0.029,0.212,BLUE)
	F.disc(pipette,Vector3.DOWN*0.26,0.018,0.062,INK)
	F.box(pipette,Vector3(0,0.085,-0.052),Vector3(0.126,0.085,0.036),INK,0.012)
	tip_text = label(pipette,"1.0",Vector3(0,0.086,-0.073),0.045)
	cone = F.group(pipette,Vector3.DOWN*0.29)
	F.lathe(cone,[Vector2(0.008,-0.13),Vector2(0.03,0)],"ffdd73")
	column = F.disc(cone,Vector3.DOWN*0.098,0.015,0.065,"39b7e5")
	vial = tool("Flacon LC",8,Vector3(-1.107,1.028,2.894),0.068,0.21)
	w.glass(vial,-0.103,0.066,0.208)
	F.disc(vial,Vector3.DOWN*0.096,0.07,0.017,BLUE)
	F.box(vial,Vector3(0,0,-0.068),Vector3(0.114,0.061,0.008),WHITE)
	label(vial,"LC",Vector3(0,0,-0.075),0.044,INK)
	fill = F.disc(vial,Vector3.ZERO,0.062,1,"36badd")
	stopper = tool("Capsule LC",3,Vector3(-1.348,0.95,2.904),0.072,0.048)
	cap_on = F.group(vial,Vector3.UP*0.114)
	for cap in [stopper,cap_on]:
		F.disc(cap,Vector3.ZERO,0.072,0.048,"e06346")
		F.disc(cap,Vector3.UP*0.024,0.032,0.006,WHITE)

	loose = tool("Cône neuf",1,Vector3.ZERO,0.03,0.13)
	F.lathe(loose,[Vector2(0.008,-0.065),Vector2(0.03,0.065)],"ffdd73")

	reserve = tool("Pot HDPE",38,Vector3(1.19,1.041,-0.65),0.125,0.24)
	F.disc(reserve,Vector3.ZERO,0.122,0.234,"f5f2de")
	F.disc(reserve,Vector3.UP*0.105,0.125,0.03,MINT)
	F.disc(reserve,Vector3.UP*0.12,0.105,0.003,"77462a")
	F.box(reserve,Vector3(0,0,0.12),Vector3(0.194,0.113,0.016),INK,0.008)
	reserve_label = F.text(reserve,"HDPE",Vector3(0,0,0.13),0.036,WHITE)

func hose(parent: Node3D, path: Array, color: String, radius := 0.006) -> void:
	for i in range(1,path.size()):
		var d: Vector3 = path[i]-path[i-1]
		var line := F.disc(parent,(path[i]+path[i-1])/2,radius,d.length()+0.002,color)
		line.quaternion = Quaternion(Vector3.UP,d.normalized())

func build_stack() -> void:
	var lc: StaticBody3D = w.station(Vector3(-1.765,BASE,3.349))
	var enamel := "e2ece9"
	F.solid(lc,Vector3.UP*0.398,Vector3(0.563,0.796,0.46))
	F.box(lc,Vector3.UP*0.035,Vector3(0.573,0.07,0.452),INK,0.012)
	for i in 3:
		var y := 0.177+0.224*i
		F.box(lc,Vector3.UP*y,Vector3(0.563,0.218,0.454),enamel,0.018)
		F.box(lc,Vector3(-0.02,y,-0.229),Vector3(0.485,0.174,0.02),"c2d4d7",0.009)
		F.box(lc,Vector3(0.136,y,-0.242),Vector3(0.151,0.165,0.014),INK,0.006)
		F.box(lc,Vector3(0.255,y,-0.231),Vector3(0.018,0.14,0.014),MINT)
		F.box(lc,Vector3(-0.062,y-0.058,-0.244),Vector3(0.196,0.015,0.012),"7497a3")
		label(lc,["POMPE","INJECTEUR","COLONNE"][i],Vector3(-0.083,y+0.02,-0.244),0.033,INK)
		for j in 3:
			F.disc(lc,Vector3(0.136,y-0.04+0.04*j,-0.252),0.009,0.01,["405f76","75f5c2","a1f2de"][j]).rotation.x = PI/2
	F.box(lc,Vector3.UP*0.771,Vector3(0.576,0.069,0.46),BLUE,0.012)
	for i in 3:
		var x := 0.177*(i-1)
		var flask := F.group(lc,Vector3(x,0.798,0))
		F.lathe(flask,[Vector2(0,0),Vector2(0.069,0),Vector2(0.08,0.018),Vector2(0.08,0.159),Vector2(0.04,0.201),Vector2(0.04,0.225)],"96c8ce" if i!=2 else "b27139")
		F.disc(flask,Vector3.UP*0.231,0.049,0.035,BLUE)
		F.box(flask,Vector3(0,0.089,-0.079),Vector3(0.107,0.098,0.007),WHITE)
		label(flask,["A","B","W"][i],Vector3(0,0.089,-0.086),0.052,INK)
		hose(lc,[Vector3(x,1.04,0),Vector3(x,1.099+0.018*i,0),Vector3(0.303+0.012*i,1.048,0),Vector3(0.298+0.012*i,0.18,-0.21),Vector3(0.223,0.18,-0.23)],"406477")
	var ms: StaticBody3D = w.station(Vector3(-2.569,BASE,3.355))
	F.box(ms,Vector3.UP*0.322,Vector3(0.973,0.644,0.492),enamel,0.047)
	F.solid(ms,Vector3.UP*0.322,Vector3(0.973,0.644,0.492))
	F.box(ms,Vector3.UP*0.069,Vector3(0.977,0.126,0.497),INK,0.026)
	F.box(ms,Vector3(0,0.562,-0.246),Vector3(0.937,0.073,0.028),BLUE,0.011)
	label(ms,"LC–MS/MS     •     QQQ",Vector3(-0.137,0.564,-0.263),0.043)
	for i in 11:
		F.box(ms,Vector3(-0.241,0.182+i*0.024,-0.249),Vector3(0.312,0.009,0.011),"7093a0")
	for i in 3:
		F.disc(ms,Vector3(0.297+0.045*i,0.563,-0.263),0.011,0.012,"8bf9ca").rotation.x = PI/2
	F.box(ms,Vector3(0.204,0.305,-0.247),Vector3(0.451,0.398,0.062),INK,0.035)
	for ring in [[0.172,-0.291,"527589"],[0.143,-0.313,"b9ced1"],[0.119,-0.34,"173146"],[0.093,-0.353,"347b91"]]:
		F.disc(ms,Vector3(0.206,0.311,ring[1]),ring[0],0.032,ring[2]).rotation.x = PI/2
	label(ms,"ESI",Vector3(0.204,0.276,-0.373),0.039)
	hose(ms,[Vector3(0.213,0.344,-0.375),Vector3(0.342,0.511,-0.376)],"ddddc7",0.028)
	hose(ms,[Vector3(0.302,0.46,-0.375),Vector3(0.44,0.61,-0.375),Vector3(0.559,0.651,-0.287),Vector3(0.574,0.636,-0.242)],"b66f30",0.009)
	F.batch(ms)
	F.batch(lc)

func reference_slot(index: int) -> Vector3:
	return RACK+Vector3.RIGHT*(3-index)*0.22

func build_detector() -> void:
	build_stack()
	screen = w.station(Vector3(-2.605,1.925,3.187))
	F.box(screen,Vector3(0,-0.38,0),Vector3(0.125,0.25,0.124),INK,0.018)
	F.box(screen,Vector3(0,0.017,-0.132),Vector3(1.405,0.821,0.093),"40667e",0.032)
	F.solid(screen,Vector3(0,0.017,-0.132),Vector3(1.405,0.821,0.093))
	screen.scale = Vector3.ONE*0.762
	F.box(screen,Vector3(0,0.017,-0.19),Vector3(1.343,0.759,0.052),INK,0.025)
	F.batch(screen)
	rack = w.station(Vector3(-2.108,BASE,RACK.z))
	F.box(rack,Vector3.UP*0.055,Vector3(0.995,0.109,0.325),BLUE,0.03)
	F.solid(rack,Vector3.UP*0.055,Vector3(0.995,0.109,0.325))
	for i in 4:
		var x := 0.36-0.22*i
		label(rack,["BL","50","150","V01"][i],Vector3(x,0.055,-0.166),0.048)
		F.disc(rack,Vector3(x,0.11,0),0.088,0.008,INK)
		if i<3:
			var home := cabinet.to_global(Vector3(0.22*(i-1),0.109,-0.18))
			var ref := tool(["Blanc LC","Étalon 50","Étalon 150"][i],10,home,0.063,0.157)
			F.disc(ref,Vector3.ZERO,0.057,0.157,"92d1d6")
			F.disc(ref,Vector3.UP*0.079,0.063,0.04,[MINT,BLUE,AMBER][i])
			F.box(ref,Vector3(0,0,-0.057),Vector3(0.097,0.058,0.008),WHITE)
			label(ref,["BL","50","150"][i],Vector3(0,0,-0.063),0.036,INK)
			references.append(ref)
	run_key = key(Vector3(-2.756,1.044,2.906),"RUN",AMBER,0.193)

func peaks(first: float, second: float, scan: float, result := {}) -> void:
	signal_values.resize(72)
	var center: float = result.get("rt",186.0)/7.5
	var width: float = result.get("width",5.0)/5.0
	var dirt: float = result.get("matrix",0.0)
	for i in 72:
		var h := 0.005
		if i<=scan*72:
			h += dirt*0.014*(1+sin(i*4.1))
			h += first/width*exp(-pow((i-center)/(3.2*width),2))+second*exp(-pow((i-49)/2.8,2))
		signal_values[i] = clampf(h,0.005,0.361)
