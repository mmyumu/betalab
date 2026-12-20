extends StaticBody3D
const F = preload("res://scripts/forms.gd")
const SIZE := Vector3(0.60,0.32,0.68)

var residue: MeshInstance3D

func _ready() -> void:
	residue = F.ball(self,Vector3(-0.15,0.037,0.13),Vector3(0.14,0.04,0.13),"e39b3e")
	residue.visible = false
	var base := Vector3(0,0.018,0)
	F.box(self,base,Vector3(0.57,0.036,0.65),"126966",0.016)
	F.solid(self,base,Vector3(0.57,0.036,0.65))
	F.box(self,Vector3.UP*0.036,Vector3(0.52,0.003,0.60),"a6dcd0",0.001)
	for side in [-1,1]:
		wall(Vector3(side*0.27,0.157,0),Vector3(0.026,0.284,0.648))
		wall(Vector3(0,0.157,side*0.31),Vector3(0.52,0.284,0.026))
		F.box(self,Vector3(side*0.27,0.302,0),Vector3(0.06,0.036,0.68),"1bb79e",0.012)
		F.box(self,Vector3(0,0.302,side*0.31),Vector3(0.515,0.036,0.06),"1bb79e",0.012)
		for edge in [-1,1]:
			F.box(self,Vector3(side*0.27,0.16,edge*0.31),Vector3(0.036,0.29,0.038),"107973",0.009)
		for angle in [0.0,PI/2]:
			var plate := F.group(self,Vector3.ZERO)
			plate.rotation.y = angle+(PI if side<0 else 0)
			var z := 0.326 if angle==0 else 0.286
			F.box(plate,Vector3(0,0.105,z),Vector3(0.357,0.087,0.009),"103946",0.004)
			F.box(plate,Vector3(-0.15,0.105,z+0.006),Vector3(0.019,0.061,0.003),"ffb13b")
			F.text(plate,"DÉCHETS",Vector3(0.012,0.105,z+0.007),0.053,"ecfffa")

func wall(at: Vector3, dimensions: Vector3) -> void:
	var pane := F.box(self,at,dimensions,"47bfae",0.008)
	pane.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.material_override.albedo_color.a = 0.38
	F.solid(self,at,dimensions)

func inside(point: Vector3) -> bool:
	var local := to_local(point)
	return absf(local.x)<0.28 and absf(local.z)<0.32 and local.y>=-0.01 and local.y<0.34
