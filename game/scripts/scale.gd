extends Node3D
const F = preload("res://scripts/forms.gd")
var base: StaticBody3D
var pan: StaticBody3D
var button: StaticBody3D
var key: Node3D
var readout: Label3D
var status: Label3D
var residue := 0.0
var gross := 0
var tare := 0
var steady := 0.0
var load_items: Array[RigidBody3D] = []
var tared_bowl := false

func successful(bowl: RigidBody3D) -> bool:
	if not tared_bowl or steady < 0.32 or bowl not in load_items or load_items.size()<2:
		return false
	for fruit in load_items:
		if fruit != bowl:
			var local := bowl.to_local(fruit.global_position)
			if Vector2(local.x,local.z).length() > 0.17 or local.y < 0.0:
				return false
	return true

func _ready() -> void:
	position = Vector3(0.61,0.918,-0.05)
	base = StaticBody3D.new()
	add_child(base)
	F.box(base,Vector3(0,0.043,0.079),Vector3(0.743,0.074,0.797),"204566",0.033)
	F.box(base,Vector3(0,0.104,0.079),Vector3(0.76,0.137,0.81),"4289dd",0.057)
	F.box(base,Vector3(0,0.148,0.075),Vector3(0.75,0.066,0.8),"4287c1",0.032)
	F.solid(base,Vector3(0,0.09,0.079),Vector3(0.75,0.18,0.805))
	for x in [-0.31,0.31]:
		for z in [-0.25,0.4]: F.disc(base,Vector3(x,0.015,z),0.039,0.03,"183649")
	for j in 9:
		for side in [-1,1]:
			F.box(base,Vector3(side*0.379,0.095,-0.16+0.034*j),Vector3(0.005,0.048,0.012),"164575")
	F.disc(base,Vector3(0.302,0.186,0.31),0.035,0.008,"164575")
	F.disc(base,Vector3(0.302,0.192,0.31),0.027,0.007,"9ddd78")
	F.disc(base,Vector3(0.302,0.196,0.31),0.011,0.004,"f1ffe2")
	F.batch(base)
	F.disc(base,Vector3.UP*0.187,0.246,0.056,"255686")
	pan = StaticBody3D.new()
	add_child(pan)
	F.disc(pan,Vector3.UP*0.225,0.299,0.03,"7196af")
	F.disc(pan,Vector3.UP*0.242,0.3,0.015,"fff8e4")
	F.disc(pan,Vector3.UP*0.25,0.286,0.006,"8aa8b7")
	F.cylinder(pan,0.232,0.3,0.042)
	var panel := F.group(base,Vector3(-0.078,0.198,0.375))
	panel.rotation.x = -0.96
	F.box(panel,Vector3.ZERO,Vector3(0.485,0.164,0.067),"245183",0.029)
	F.box(panel,Vector3(0,0,0.03),Vector3(0.448,0.141,0.017),"123049",0.008)
	readout = F.text(panel,"0 g",Vector3(0,0.022,0.043),0.074,"8cffc8")
	status = F.text(panel,"STABLE",Vector3(0,-0.043,0.043),0.024,"9ac5ec")
	F.solid(base,panel.position,Vector3(0.485,0.164,0.067)).rotation.x = -0.96
	button = StaticBody3D.new()
	button.name = "Tare"
	add_child(button)
	button.position = Vector3(0.248,0.207,0.374)
	button.rotation.x = -0.96
	key = F.group(button)
	F.box(button,Vector3.ZERO,Vector3(0.148,0.148,0.061),"245183",0.024)
	F.box(key,Vector3(0,0,0.033),Vector3(0.125,0.12,0.047),"ffb12f",0.022)
	F.text(key,"TARE",Vector3(0,0,0.059),0.036,"583820")
	F.solid(button,Vector3(0,0,0.013),Vector3(0.15,0.155,0.085))

# Count each supported body once, including fruit inside a bowl on the pan.
func measure(items: Array[RigidBody3D], held: RigidBody3D, delta: float, left: RigidBody3D = null) -> void:
	var supported: Array[PhysicsBody3D] = [pan]
	load_items.clear()
	var moving := false
	var grams := roundi(residue)
	for pass_index in items.size():
		var found := false
		for item in items:
			if item == held or item == left or item in supported:
				continue
			for support in item.get_colliding_bodies():
				if support in supported and item.global_position.y > support.global_position.y:
					supported.append(item)
					load_items.append(item)
					grams += roundi(item.mass * 1000)
					found = true
					moving = moving or item.linear_velocity.length() > 0.10
					break
		if not found:
			break
	if moving or gross != grams:
		steady = 0.0
	steady += delta
	gross = grams
	readout.text = str(gross-tare)+" g"
	status.text = "…" if steady < 0.32 else ("NET   •   STABLE" if tare else "BRUT   •   STABLE")

func zero(bowl: RigidBody3D) -> bool:
	var tween := create_tween()
	tween.tween_property(key,"position:z",-0.018,0.055)
	tween.tween_property(key,"position:z",0.0,0.09)
	if steady < 0.32:
		return false
	tare = gross
	tared_bowl = residue==0 and load_items.size() == 1 and bowl in load_items and is_equal_approx(bowl.mass,0.124)
	return true
