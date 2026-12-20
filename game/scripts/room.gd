extends RefCounted
const F = preload("res://scripts/forms.gd")
const CREAM = "fff4da"
const INK = "204369"

static func build(root: Node3D) -> DirectionalLight3D:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	world.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("99deef")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff7f1")
	env.ambient_light_energy = 0.46
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-48,-34,0)
	sun.light_energy = 0.32
	sun.light_color = Color("fff0d6")
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 5.5
	sun.shadow_blur = 2.0
	var shell := StaticBody3D.new()
	root.add_child(shell)
	shell.name = "Atelier"
	F.solid(shell,Vector3(0,-0.1,0),Vector3(10,0.2,9))
	F.box(shell,Vector3(0,-0.055,0),Vector3(9,0.1,9),"8cb5bb")
	for i in range(-5,6):
		for j in range(-5,6):
			F.box(shell,Vector3(i*0.78,-0.011,j*0.78),Vector3(0.772,0.02,0.772),"a9caca" if (i+j)%2 else "b6d2cd")
	for side in [-1,1]:
		if side==-1:
			for section in [[-1.65,4.7],[3.3,1.4],[1.65,1.9]]:
				var top: bool = section[0]==1.65
				var at := Vector3(-3.9,3.24 if top else 1.8,section[0])
				var size := Vector3(0.2,1.22 if top else 4.0,section[1])
				F.box(shell,at,size,CREAM)
				F.solid(shell,at,size)
			continue
		var wall := Vector3(side*3.9,1.8,0)
		F.box(shell,wall,Vector3(0.2,4,8),CREAM)
		F.solid(shell,wall,Vector3(0.2,4,8))
		for z in [-2,0,2]:
			F.box(shell,Vector3(side*3.74,0.61,z),Vector3(0.15,1.22,1.99),"67b4ba")
			F.box(shell,Vector3(side*3.72,1.23,z),Vector3(0.23,0.055,2.01),"41869b")
	F.solid(shell,Vector3(0,1.85,3.8),Vector3(8,4,0.2))
	F.box(shell,Vector3(0,1.85,3.8),Vector3(8,4,0.2),"90c9cf")
	# Continuous splashback and under-shelf lighting behind the instruments.
	for i in range(-13,14):
		for j in 4:
			F.box(shell,Vector3(i*0.277,1.01+j*0.176,3.67),Vector3(0.272,0.171,0.04),"b6dedd" if (i+j)%4 else "cae9dd")
	F.box(shell,Vector3(0,1.65,3.658),Vector3(7.5,0.033,0.085),"36878e")
	F.box(shell,Vector3(0,2.095,3.551),Vector3(7.5,0.085,0.29),INK,0.018)
	F.box(shell,Vector3(0,2.044,3.455),Vector3(7.35,0.025,0.059),"fffad9")
	# Recessed service rail above the analytical bench.
	F.box(shell,Vector3(0,1.778,3.625),Vector3(7.46,0.128,0.055),"aac3cb",0.008)
	for x in [-1.32,-0.56,0.96,2.1]:
		F.box(shell,Vector3(x,1.778,3.589),Vector3(0.235,0.107,0.024),"eaf1ed",0.009)
		for side in [-1,1]:
			var socket := Vector3(x+side*0.054,1.778,3.575)
			F.disc(shell,socket,0.04,0.008,"7894a2").rotation.x = PI/2
			F.disc(shell,socket+Vector3.FORWARD*0.004,0.033,0.008,"e8eeee").rotation.x = PI/2
			for dx in [-0.014,0.014]:
				F.disc(shell,socket+Vector3(dx,0,-0.009),0.005,0.004,"254058").rotation.x = PI/2
	for x in [-1.9,0,1.9]:
		var lamp := OmniLight3D.new()
		root.add_child(lamp)
		lamp.position = Vector3(x,2.23,2.61)
		lamp.light_color = Color("fff7da")
		lamp.light_energy = 0.79
		lamp.omni_range = 2.45
	F.box(shell,Vector3(0,3.87,0),Vector3(8,0.1,8),CREAM).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	F.solid(shell,Vector3(0,1.85,-1.15),Vector3(8,4,0.15))
	F.box(shell,Vector3(0,0.69,-1.11),Vector3(8,1.38,0.12),"71abbd")
	# Window onto the hills, with a ceramic tiled splashback.
	for i in range(-19,20):
		for j in 3:
			F.box(shell,Vector3(i*0.21,0.91+j*0.18,-1.026),Vector3(0.205,0.176,0.061),"a9ded8" if (i+j)%5 else "c3e8dd")
	build_window(shell)
	var outside := preload("res://scripts/outside.gd").new()
	outside.name = "Outside"
	root.add_child(outside)
	outside.setup(env,sun)
	for x in [-2.7,2.35]:
		F.box(shell,Vector3(x,2.23,-0.85),Vector3(1.42,1.56,0.49),INK,0.048)
		for s in [-1,1]:
			F.box(shell,Vector3(x+s*0.349,2.24,-0.59),Vector3(0.685,1.51,0.06),"74bdbc",0.025)
			F.box(shell,Vector3(x+s*0.082,1.76,-0.525),Vector3(0.034,0.28,0.042),CREAM,0.016)
	F.box(shell,Vector3(0,0.826,-0.21),Vector3(7.5,0.13,1.72),"326482",0.04)
	F.box(shell,Vector3(0,0.88,-0.21),Vector3(7.55,0.075,1.75),"cdc6b7",0.033)
	F.solid(shell,Vector3(0,0.8175,-0.21),Vector3(7.55,0.2,1.75))
	F.solid(shell,Vector3(0,0.37,-0.21),Vector3(7.48,0.74,1.58))
	for i in range(-4,5):
		if i==2:
			F.box(shell,Vector3(1.64,0.267,-0.21),Vector3(0.812,0.534,1.56),"5e99b2",0.018)
			F.box(shell,Vector3(1.64,0.644,-0.133),Vector3(0.806,0.215,0.38),"234962")
			for side in [-1,1]:
				F.box(shell,Vector3(1.64+side*0.4,0.645,0.311),Vector3(0.017,0.22,0.55),"326482")
		else:
			F.box(shell,Vector3(i*0.82,0.395,-0.21),Vector3(0.812,0.745,1.56),"5e99b2",0.023)
		for j in 3:
			if i==2 and j==2: continue
			F.box(shell,Vector3(i*0.82,0.178+j*0.234,0.58),Vector3(0.795,0.224,0.065),"8fc7c8",0.022)
			F.box(shell,Vector3(i*0.82,0.23+j*0.234,0.631),Vector3(0.21,0.029,0.061),INK,0.014)
	var tray := Vector3(-0.68,0.934,0.016)
	F.box(shell,tray,Vector3(0.81,0.034,0.68),"157d80",0.016)
	F.box(shell,tray+Vector3.UP*0.011,Vector3(0.79,0.021,0.66),"55c5ab",0.01)
	F.solid(shell,tray,Vector3(0.81,0.044,0.68))
	for edge in [-1,1]:
		var size := Vector3(0.81,0.047,0.021)
		var offset := Vector3(0,0.021,edge*0.33)
		F.box(shell,tray+offset,size,"219e94",0.01)
		F.solid(shell,tray+offset,size)
		size = Vector3(0.022,0.047,0.659)
		offset = Vector3(edge*0.394,0.021,0)
		F.box(shell,tray+offset,size,"219e94",0.01)
		F.solid(shell,tray+offset,size)
	for part in shell.get_children():
		if part is MeshInstance3D and (part.position.z < -2 or part.position.y < 0.8):
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	F.batch(shell)
	return sun

static func build_window(shell: Node3D) -> void:
	# Recessed aluminium frames, dark glazing seals and a continuous sill.
	const FRAME := "d3e2e5"
	const SEAL := "365567"
	F.box(shell,Vector3(0,1.39,-1.043),Vector3(8,0.072,0.35),"d6e0e1",0.018)
	F.box(shell,Vector3(0,1.355,-0.91),Vector3(8,0.018,0.068),"608897")
	F.box(shell,Vector3(0,3.456,-1.074),Vector3(8,0.93,0.135),"b2d0d5")
	for y in [1.476,2.973]:
		F.box(shell,Vector3(0,y,-1.106),Vector3(8,0.104,0.126),FRAME,0.009)
		F.box(shell,Vector3(0,y+0.056*signf(2-y),-1.11),Vector3(8,0.018,0.067),SEAL)
	for x in [-3.76,-1.91,-1.13,0.87,1.56,3.76]:
		F.box(shell,Vector3(x,2.22,-1.115),Vector3(0.094,1.418,0.071),SEAL)
		F.box(shell,Vector3(x,2.22,-1.073),Vector3(0.068,1.413,0.087),FRAME,0.008)
		F.box(shell,Vector3(x-0.017,2.22,-1.027),Vector3(0.004,1.382,0.004),"8aa9b1")
	# Opening lights flank the fixed picture window.
	for x in [-1.17,0.91]:
		F.box(shell,Vector3(x,2.115,-1.015),Vector3(0.035,0.084,0.051),SEAL,0.011)
		F.box(shell,Vector3(x,2.064,-0.978),Vector3(0.025,0.149,0.024),"eaf2f1",0.009)
	F.box(shell,Vector3(-0.15,2.987,-0.98),Vector3(3.55,0.094,0.129),"799ba6",0.018)
	for i in 5:
		F.box(shell,Vector3(-0.15,2.912-i*0.048,-0.987),Vector3(3.47,0.008,0.066),"e0e9e9",0.003).rotation.x = -0.56
	for x in [-1.77,-0.85,0.59,1.445]:
		F.box(shell,Vector3(x,2.811,-0.972),Vector3(0.006,0.259,0.007),SEAL)
	F.box(shell,Vector3(-0.15,2.687,-0.985),Vector3(3.48,0.02,0.064),"95abb7",0.006)
	var pane := MeshInstance3D.new()
	var glass := QuadMesh.new()
	glass.size = Vector2(7.6,1.41)
	pane.mesh = glass
	pane.position = Vector3(0,2.226,-1.15)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
void fragment() {
	float edge = pow(1.0 - abs(dot(VIEW, NORMAL)), 2.0);
	float streak = fract(UV.x * 4.0 + UV.y * 0.27 - VIEW.x * 0.26);
	float highlight = smoothstep(0.22,0.23,streak) * (1.0-smoothstep(0.31,0.53,streak));
	ALBEDO = vec3(0.78,0.96,1.0);
	ALPHA = 0.043 + 0.18*edge + 0.079*highlight + 0.19*pow(UV.y,8.0);
}
"""
	pane.material_override = material
	# Keep the shader separate from the opaque decoration batch.
	F.group(shell).add_child(pane)
