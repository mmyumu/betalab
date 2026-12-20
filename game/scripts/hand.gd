extends Node3D
const F = preload("res://scripts/forms.gd")
const GLOVE = "379aea"
var side := 1.0
var sleeve: Node3D
var thumb: Node3D
var fingers: Array[Node3D] = []
var amount := 0.0

func _ready() -> void:
	# Hand faces the object on the left. The forearm runs towards the camera.
	sleeve = F.group(self,Vector3(0.068,-0.035,0.079))
	var fabric := F.disc(sleeve,Vector3.UP*1.61,0.089,3.10,"b3cde0")
	fabric.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	F.disc(sleeve,Vector3.UP*0.067,0.084,0.057,"b5d3e1")
	F.disc(sleeve,Vector3.UP*0.034,0.079,0.028,"2065ad")
	F.ball(self,Vector3(0.039,-0.024,0.034),Vector3(0.134,0.179,0.164),GLOVE)
	for i in 3:
		var joint := F.group(self,Vector3(0.032,0.031-i*0.049,0.0))
		F.ball(joint,Vector3(-0.027,0,-0.056),Vector3(0.082,0.064,0.146-i*0.012),GLOVE).rotation.y = 0.46
		fingers.append(joint)
	thumb = F.group(self,Vector3(0.015,0.02,0.063))
	F.ball(thumb,Vector3(-0.047,0.011,0.025),Vector3(0.14,0.081,0.083),"4aaaff").rotation.z = -0.33
	visible = false

func follow(item: Node3D, camera: Camera3D, delta: float, wrist: Vector2) -> void:
	visible = is_instance_valid(item)
	amount = move_toward(amount,1.0 if visible else 0.0,delta*6)
	if not visible:return
	# Keep the sleeve aimed at the shoulder as the glove turns.
	basis = Basis.from_euler(Vector3(0.42*sin(wrist.y),camera.rotation.y+0.38*sin(wrist.x),-0.24*sin(wrist.x)))
	basis.x *= side
	var radius: float = item.get_meta("radius")
	var grip: Vector3 = item.get_meta("grip",Vector3.ZERO)
	global_position = item.get_global_transform_interpolated()*grip + basis * Vector3(radius+0.12*(1.0-amount),-0.09*(1.0-amount),0)
	var shoulder := camera.to_global(Vector3(side*0.54,-0.51,-0.23))
	var direction := to_local(shoulder)-sleeve.position
	sleeve.quaternion = Quaternion(Vector3.UP,direction.normalized())
	thumb.rotation.y = lerpf(1.0,0.26,amount)
	for joint in fingers:
		joint.rotation.y = lerpf(-0.5,0.46,amount)
