extends Node3D
const F = preload("res://scripts/forms.gd")
const PATH := "user://landscape.cfg"
const PLACES := ["Forêt","Ville","Montagne"]
const SEASONS := ["Printemps","Été","Automne","Hiver"]
const TIMES := ["Matin","Midi","Soir","Nuit"]
var settings := [0,1,1]
var env: Environment
var sun: DirectionalLight3D
var backdrop: Node3D
var skyline := MeshInstance3D.new()
var gradient := ShaderMaterial.new()

func setup(world: Environment, light: DirectionalLight3D) -> void:
	env = world
	sun = light
	var quad := QuadMesh.new()
	quad.size = Vector2(180,88)
	skyline.mesh = quad
	skyline.position = Vector3(0,0,-36)
	skyline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(skyline)
	gradient.shader = Shader.new()
	gradient.shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
uniform vec3 sunlight : source_color;
uniform vec2 sun_position;
void fragment() {
	// World directions keep the sky stable as the player turns.
	vec3 world = mat3(INV_VIEW_MATRIX) * -VIEW;
	vec2 dir = world.xy;
	float h = clamp(dir.y * 1.9,0.0,1.0);
	vec3 sky = mix(horizon, zenith, smoothstep(0.0,1.0,h));
	float d = length(dir-sun_position);
	sky = mix(sky,sunlight,0.48*exp(-d*7.0));
	ALBEDO = mix(sky,sunlight,1.0-smoothstep(0.033,0.036,d));
}
"""
	skyline.material_override = gradient
	var cfg := ConfigFile.new()
	if cfg.load(PATH)==OK:
		for i in 3: settings[i] = clampi(cfg.get_value("view",str(i),settings[i]),0,2 if i==0 else 3)
	rebuild()

func change(which: int, index: int) -> void:
	settings[which] = index
	var cfg := ConfigFile.new()
	for i in 3: cfg.set_value("view",str(i),settings[i])
	cfg.save(PATH)
	rebuild()

func cone(pos: Vector3, r: float, h: float, tint: String) -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = 0.015
	shape.bottom_radius = r
	shape.height = h
	shape.radial_segments = 9
	var mountain := F.shape(backdrop,shape,pos,tint)
	mountain.rotation.y = pos.x
	if pos.z < -8:
		mountain.scale.z = 0.68

func rebuild() -> void:
	if backdrop: backdrop.free()
	backdrop = F.group(self)
	var place: int = settings[0]
	var season: int = settings[1]
	var hour: int = settings[2]
	var sky := Color(["ffd6ad","d6f1f3","ffc6a0","344d78"][hour])
	gradient.set_shader_parameter("horizon",sky)
	gradient.set_shader_parameter("zenith",Color(["6ca5d2","3689c7","725c99","091933"][hour]))
	gradient.set_shader_parameter("sunlight",Color(["fff5cb","ffffef","ffd885","cadcf9"][hour]))
	gradient.set_shader_parameter("sun_position",[Vector2(-0.17,0.19),Vector2(0.145,0.273),Vector2(0.15,0.16),Vector2(-0.16,0.295)][hour])
	env.background_color = sky
	env.ambient_light_color = Color(["ffe6c8","fff7f1","ffddc6","bed7ff"][hour])
	env.ambient_light_energy = [0.47,0.46,0.45,0.39][hour]
	sun.rotation_degrees = Vector3([-24,-48,-19,-41][hour],[-58,-34,62,20][hour],0)
	sun.light_energy = [0.31,0.32,0.28,0.16][hour]
	sun.light_color = Color(["ffdfba","fff0d6","ffb990","a9caff"][hour])
	var leaves: Array = [["53a58a","9fcf75","ffbab8"],["21676a","358576","79af79"],["a75942","e88237","ffbc49"],["3d717d","b8d7e4","f4fbfc"]][season]
	var rng := RandomNumberGenerator.new()
	rng.seed = 190
	# Distant ridges break the horizon. Keep foreground foliage low enough
	# to see the skyline even when standing close to the glass.
	for i in range(-8,9):
		var x := i*3.1
		var h := 2.8+1.1*sin(i*3.6+0.48)
		if place==2:
			var peak := Vector3(x,0.39,-12-absf(cos(i))*3)
			var height := 4.65+h
			cone(peak,5.25,height,"5783a2" if i%2 else "7499b0")
			var ratio := 0.245 if season==3 else 0.16
			cone(peak+Vector3.UP*height*(1-ratio)/2,5.46*ratio,height*ratio+0.055,"fcfaf2")
		else:
			F.ball(backdrop,Vector3(x,-1.7,-16),Vector3(10,6.35+h,4),"70a1b7" if i%2 else "8db9c5")
		F.ball(backdrop,Vector3(x,-0.5,-9),Vector3(7,4.7+cos(i*2.7),3),"cee3ed" if season==3 else "599995")
		if hour!=3 and i%2==0:
			for j in 5:
				var cloud := Vector3(x+2.9+j*0.76,5.75+0.93*sin(i*4.6+1)+0.24*sin(j*2.0),-18)
				F.ball(backdrop,cloud,Vector3(2.36,0.31+0.58*sin(j*0.74),1.26),"fef5ed" if hour!=2 else "ffbc99")
	if place==1:
		for i in range(-10,11):
			var x := i*1.35
			var levels := rng.randi_range(5,13)
			var z := -rng.randf_range(6.6,9.1)
			F.box(backdrop,Vector3(x,levels*0.19,z),Vector3(1.31,levels*0.38,1.33),["6f95ad","aabfd1","cea89c"][posmod(i,3)])
			F.box(backdrop,Vector3(x,levels*0.38+0.095,z),Vector3(0.82,0.19,0.9),"536983")
			for floor_index in range(3,levels):
				for j in 4:
					var window := F.box(backdrop,Vector3(x-0.464+j*0.31,0.17+floor_index*0.38,z+0.67),Vector3(0.216,0.21,0.02),"416280")
					if hour>=2 and rng.randf()<0.45: window.material_override.albedo_color = Color("ffdb83")
	for i in range(-18,19):
		var x := i*0.51+rng.randf_range(-0.13,0.13)
		var z := rng.randf_range(-7.3,-4.15)
		var h := rng.randf_range(1.43,2.77)-(0.51 if place else 0.0)
		var radius := rng.randf_range(0.35,0.62)
		F.disc(backdrop,Vector3(x,h*0.49,z),0.053,h*0.98,"816551")
		if place==1 or (i%3!=0 and season!=3):
			for j in 3:
				var crown := Vector3(x+radius*(j-1)*0.51,h-0.13*abs(j-1),z+(j-1)*0.11)
				F.ball(backdrop,crown,Vector3(1.48,1.61,1.56)*radius,leaves[posmod(i+j/2,3)])
		else:
			for j in 4: cone(Vector3(x,h+j*0.225-0.7,z),radius*(1-j*0.164),0.82,leaves[mini(j,2)])
	if hour==3:
		for i in 100:
			F.ball(backdrop,Vector3(rng.randf_range(-18,18),rng.randf_range(3,10),-15),Vector3.ONE*rng.randf_range(0.018,0.06),"ffffdc")
	for mesh in backdrop.get_children(): mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	F.batch(backdrop)
	for mesh in backdrop.get_children():
		var mat: StandardMaterial3D = mesh.material_override
		if mat.albedo_color.is_equal_approx(Color("fef5ed")) or mat.albedo_color.is_equal_approx(Color("ffbc99")) or mat.albedo_color.is_equal_approx(Color("ffdb83")) or mat.albedo_color.is_equal_approx(Color("ffffdc")):
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		elif hour==3: mat.albedo_color *= Color("6486b2")
