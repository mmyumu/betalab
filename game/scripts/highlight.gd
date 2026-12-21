extends RefCounted

var target: Node3D
var overlay := ShaderMaterial.new()
var parts: Array[MeshInstance3D] = []

func _init() -> void:
	overlay.shader = Shader.new()
	overlay.shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = vec3(0.55, 1.0, 0.89);
	ALPHA = 0.13 + 0.34 * rim;
}
"""

func show_on(obj: Node3D) -> void:
	if target==obj: return
	for part in parts:
		if is_instance_valid(part) and part.material_overlay==overlay:
			part.material_overlay = null
	parts.clear()
	target = obj
	if target: add_parts(target)

func add_parts(node: Node) -> void:
	if node is MeshInstance3D and not node.material_overlay:
		node.material_overlay = overlay
		parts.append(node)
	for child in node.get_children():
		if not child is CollisionObject3D: add_parts(child)
