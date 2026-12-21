extends Node3D
const F = preload("res://scripts/forms.gd")
const COAT := "e7f2f4"
const SEAM := "afc9d5"
const NAVY := "234660"
const APPLE := "ed4143"
const GOLD := "ffb42c"
const MINT := "1cc6ae"
const BODY := 2
const PORTRAIT := 4
var shoes: Array[Node3D] = []
var shadows: Array[MeshInstance3D] = []
var coat: Node3D
var thighs: Array[Node3D] = []
var shins: Array[Node3D] = []
var arms: Array[Node3D] = []
var sleeves: Array[MeshInstance3D] = []
var gloves: Array[Node3D] = []
var phase := 0.0
var stride := Vector3.ZERO
var portrait: Node3D
var sprout: Node3D

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	portrait = F.group(self)
	coat = F.group(self)
	var fabric := F.lathe(coat,[Vector2(0.244,0.784),Vector2(0.246,0.81),Vector2(0.223,1.016),Vector2(0.189,1.185),Vector2(0.213,1.392),Vector2(0.224,1.48),Vector2(0.157,1.534),Vector2(0.072,1.546)],COAT)
	fabric.scale.z = 0.66
	# The placket and snaps follow the front curve down to the hem.
	for pair in [[0.783,1.02,0.165,0.15],[1.02,1.184,0.15,0.128],[1.184,1.48,0.128,0.151]]:
		var dy: float = pair[1]-pair[0]
		var dz: float = pair[2]-pair[3]
		var strip := F.group(coat,Vector3(0,(pair[0]+pair[1])/2,-(pair[2]+pair[3])/2))
		strip.rotation.x = atan2(dz,dy)
		F.box(strip,Vector3.ZERO,Vector3(0.037,dy,0.005),"f8fbff")
		F.box(strip,Vector3(0.019,0,0),Vector3(0.004,dy,0.004),SEAM)
		for j in 2:
			F.disc(strip,Vector3(0,dy*(j-0.5)/2,-0.005),0.009,0.007,GOLD if j else MINT).rotation.x = PI/2
		F.batch(strip)
	var shadow := ShaderMaterial.new()
	shadow.shader = Shader.new()
	shadow.shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
void fragment() {
	vec2 d = abs(UV-vec2(0.5));
	ALBEDO = vec3(0.04,0.09,0.12);
	ALPHA = 0.26 * (1.0-smoothstep(0.18,0.49,length(d)));
}
"""
	for side in [-1,1]:
		var shade := MeshInstance3D.new()
		shade.mesh = PlaneMesh.new()
		shade.mesh.size = Vector2(0.32,0.53)
		shade.material_override = shadow
		add_child(shade)
		shadows.append(shade)
		var pocket := F.group(coat,Vector3(side*0.132,0.99,-0.129))
		pocket.rotation.y = -side*0.433
		pocket.rotation.x = 0.10
		F.box(pocket,Vector3.ZERO,Vector3(0.132,0.152,0.013),"d6e8ed",0.006)
		F.box(pocket,Vector3(0,0.07,-0.008),Vector3(0.132,0.016,0.008),MINT)
		if side==1:
			for i in 2:
				F.disc(pocket,Vector3(-0.027+i*0.024,0.094,0),0.007,0.05,["167da2","ef9d4c"][i])
		else:
			# A little apple peeks out of the coat pocket.
			F.ball(pocket,Vector3(0,0.078,0),Vector3(0.081,0.076,0.037),APPLE)
			F.ball(pocket,Vector3(0.016,0.119,0),Vector3(0.045,0.022,0.024),"72bc3f").rotation.z = 0.49
			for dx in [-0.014,0.014]:
				F.ball(pocket,Vector3(dx,0.094,-0.016),Vector3(0.008,0.012,0.007),NAVY)
		var lapel := F.box(coat,Vector3(side*0.053,1.448,-0.141),Vector3(0.043,0.131,0.014),SEAM,0.008)
		lapel.rotation.z = -side*0.55
		var thigh := F.group(self)
		F.disc(thigh,Vector3.DOWN*0.19,0.088,0.38,NAVY)
		F.ball(thigh,Vector3.DOWN*0.38,Vector3.ONE*0.171,NAVY)
		thighs.append(thigh)
		var shin := F.group(self,Vector3(side*0.119,0.85,0))
		F.disc(shin,Vector3.DOWN*0.37,0.085,0.75,NAVY)
		F.disc(shin,Vector3.DOWN*0.71,0.087,0.05,"335c74")
		shins.append(shin)
		var shoe := F.group(self)
		shoe.rotation.y = -side*0.12
		F.box(shoe,Vector3(0,0.027,-0.062),Vector3(0.144,0.05,0.313),"17334a",0.025)
		F.box(shoe,Vector3(0,0.049,-0.062),Vector3(0.146,0.026,0.316),GOLD,0.012)
		F.box(shoe,Vector3(0,0.09,-0.064),Vector3(0.14,0.086,0.302),MINT,0.041)
		F.ball(shoe,Vector3(0,0.109,-0.048),Vector3(0.137,0.107,0.194),NAVY)
		for j in 3:
			F.box(shoe,Vector3(0,0.143+j*0.008,-0.109+j*0.023),Vector3(0.082,0.01,0.013),GOLD,0.004)
		F.box(shoe,Vector3(0,0.093,-0.175),Vector3(0.142,0.084,0.092),COAT,0.038)
		for dx in [-0.022,0.022]:
			F.ball(shoe,Vector3(dx,0.136,-0.168),Vector3(0.014,0.008,0.023),NAVY)
		F.batch(shoe)
		shoes.append(shoe)
		var arm := F.group(portrait,Vector3(side*0.246,1.435,0))
		F.ball(arm,Vector3.ZERO,Vector3(0.16,0.184,0.172),COAT)
		sleeves.append(F.disc(arm,Vector3.DOWN*0.255,0.078,0.51,COAT))
		var glove := F.group(arm,Vector3.DOWN*0.51)
		F.disc(glove,Vector3.DOWN*0.01,0.079,0.043,MINT)
		F.ball(glove,Vector3.DOWN*0.097,Vector3(0.111,0.204,0.145),"379aea")
		gloves.append(glove)
		arms.append(arm)
	F.batch(coat)
	build_head()
	for mesh: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		mesh.layers = PORTRAIT if portrait.is_ancestor_of(mesh) else BODY
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func build_head() -> void:
	var head := F.group(portrait,Vector3(0,1.704,-0.033))
	F.disc(head,Vector3.DOWN*0.142,0.073,0.154,"bc805d")
	F.ball(head,Vector3.ZERO,Vector3(0.272,0.298,0.257),"db986f")
	F.ball(head,Vector3(0,0.059,0.018),Vector3(0.311,0.228,0.30),"412b44")
	# Apple-shaped cap with twin lobes and a springy leaf.
	for side in [-1,1]:
		F.ball(head,Vector3(side*0.058,0.123,0),Vector3(0.221,0.176,0.331),APPLE)
	F.ball(head,Vector3(0,0.088,-0.133),Vector3(0.301,0.038,0.134),"a9234e")
	sprout = F.group(head,Vector3(0,0.19,0))
	F.disc(sprout,Vector3.UP*0.029,0.011,0.075,"603634")
	F.ball(sprout,Vector3(0.049,0.053,0),Vector3(0.137,0.052,0.052),"8edc3e").rotation.z = 0.44
	F.box(head,Vector3(0,-0.064,-0.109),Vector3(0.205,0.117,0.081),MINT,0.035)
	for side in [-1,1]:
		var lens := Vector3(0.069*side,0.02,-0.14)
		F.disc(head,lens,0.075,0.048,NAVY).rotation.x = PI/2
		F.disc(head,lens+Vector3.FORWARD*0.024,0.067,0.012,GOLD).rotation.x = PI/2
		F.disc(head,lens+Vector3.FORWARD*0.031,0.053,0.012,"c2f5fc").rotation.x = PI/2
		F.ball(head,lens+Vector3(-side*0.012,0,-0.038),Vector3(0.046,0.071,0.02),NAVY)
		F.ball(head,lens+Vector3(-side*0.012+0.006,0.015,-0.049),Vector3.ONE*0.015,"ffffff")
		F.box(head,Vector3(0.019*side,-0.077,-0.152),Vector3(0.046,0.009,0.007),COAT).rotation.z = side*0.39
	F.batch(head)

func follow(eye: Camera3D, movement: Vector3, dt: float, left_hand: Node3D, right_hand: Node3D) -> void:
	rotation.y = eye.rotation.y
	position = Vector3(eye.position.x,0,eye.position.z)+basis.z*0.253
	# Bend from the collar so the coat stays below the eyes at every height.
	var crouch := clampf((1.73-eye.position.y)/1.05,0,1)
	portrait.position = Vector3(0,eye.position.y-1.73,0)
	var collar := Vector3.UP*1.546
	coat.rotation.x = -1.16*crouch
	coat.position = portrait.position+collar-coat.basis*collar
	var hip := coat.transform*(Vector3.UP*0.85)
	# Drive the step cycle from actual distance so blocked motion stops it.
	movement.y = 0
	var distance := movement.length()
	phase = fmod(phase+distance*TAU/1.26,TAU)
	sprout.rotation.z = 0.19+sin(phase*2)*stride.length()*0.32
	var local := basis.inverse()*movement.normalized()
	stride = stride.move_toward(local,dt*10)
	for i in 2:
		var side := 2*i-1
		var step := sin(phase)*side
		var lift := maxf(0,cos(phase)*side)*stride.length()*0.068
		var swing := stride*step*0.16
		swing.x *= 0.39
		swing.z *= 1.0-0.60*crouch
		var shoe := shoes[i]
		shoe.position = Vector3(side*0.138,lift,-0.10+0.08*crouch)+swing
		shadows[i].position = Vector3(shoe.position.x,0.002,shoe.position.z-0.061)
		var shin := shins[i]
		var thigh := thighs[i]
		thigh.position = hip+Vector3.RIGHT*side*0.119
		var ankle := shoe.position+Vector3.UP*0.11
		var axis := ankle-thigh.position
		var bend := sqrt(maxf(0,0.38*0.38-axis.length_squared()/4))
		shin.position = thigh.position+axis/2+Vector3.FORWARD.slide(axis.normalized()).normalized()*bend
		thigh.quaternion = Quaternion(Vector3.DOWN,(shin.position-thigh.position).normalized())
		var lower_leg := shoe.position+Vector3.UP*0.11-shin.position
		shin.quaternion = Quaternion(Vector3.DOWN,lower_leg.normalized())
		shin.scale.y = lower_leg.length()/0.74
		var hand := left_hand if i==0 else right_hand
		var arm := arms[i]
		arm.position = coat.transform*Vector3(side*0.246,1.435,0)-portrait.position
		var length := 0.51
		if hand.visible:
			# Connect the portrait to the rendered grip without stretching the glove.
			var reach := portrait.to_local(hand.global_position)-arm.position
			arm.quaternion = Quaternion(Vector3.DOWN,reach.normalized())
			length = maxf(0.04,reach.length()-0.097)
		else:
			arm.rotation = Vector3(0.09+0.96*crouch+swing.z,0,0)
		sleeves[i].scale.y = length/0.51
		sleeves[i].position.y = -length*0.5
		gloves[i].position.y = -length
