extends SubViewport

const Technician = preload("res://scripts/technician.gd")
const CARRIED := 1 << 3
var mirror := Camera3D.new()
var pane := MeshInstance3D.new()
var eye: Camera3D
var hinge: StaticBody3D

func setup(view: Camera3D, door: StaticBody3D) -> void:
	eye = view
	hinge = door
	transparent_bg = true
	gui_disable_input = true
	render_target_update_mode = UPDATE_DISABLED
	mirror.cull_mask = Technician.BODY | Technician.PORTRAIT | CARRIED
	mirror.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mirror)
	door.add_child(pane)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.195,1.505)
	pane.mesh = quad
	pane.position = Vector3(0.703,1.164,-0.016)
	pane.rotation.y = PI
	pane.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D portrait : filter_linear, repeat_disable;
void fragment() {
	vec4 reflection = texture(portrait, vec2(1.0-SCREEN_UV.x,SCREEN_UV.y));
	ALBEDO = reflection.rgb * vec3(0.97,0.99,1.0);
	ALPHA = reflection.a * 0.38;
}
"""
	material.set_shader_parameter("portrait",get_texture())
	material.render_priority = 2
	pane.material_override = material

# Share the actual meshes and labels, preserving the normal camera layers.
func set_carried(item: Node3D, carried: bool) -> void:
	for part: GeometryInstance3D in item.find_children("*","GeometryInstance3D",true,false):
		if carried: part.layers |= CARRIED
		else: part.layers &= ~CARRIED

func _process(_delta: float) -> void:
	# Keep a single mirror on the glass surface facing the viewer.
	var inside := hinge.to_local(eye.global_position).z>0
	pane.position.z = 0.016 if inside else -0.016
	pane.rotation.y = 0 if inside else PI
	var normal := pane.global_basis.z
	var offset := eye.global_position-pane.global_position
	var distance := normal.dot(offset)
	pane.visible = eye.current and distance>0.04 and offset.length()<3.2 and absf(pane.global_basis.x.dot(offset))<0.92 and eye.global_basis.z.dot(offset)>0.0
	if not pane.visible: return
	var aspect := eye.get_viewport().get_visible_rect().size.aspect()
	var resolution := Vector2i(roundi(360*aspect),360)
	if size!=resolution: size = resolution
	mirror.fov = eye.fov
	mirror.global_position = eye.global_position-2*distance*normal
	mirror.basis = Basis.looking_at((-eye.global_basis.z).bounce(normal),eye.global_basis.y.bounce(normal))
	render_target_update_mode = UPDATE_ONCE
