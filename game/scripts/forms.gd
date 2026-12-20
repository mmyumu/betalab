extends RefCounted

# Small modelling toolkit. Dimensions and radii are in metres.
static func group(parent: Node, pos := Vector3.ZERO) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.position = pos
	return root

static func paint(color: String, matte := 0.65) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = matte
	return mat

static func shape(parent: Node, form: Mesh, pos: Vector3, color: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	parent.add_child(m)
	m.mesh = form
	m.position = pos
	m.material_override = paint(color)
	return m

static func box(parent: Node, pos: Vector3, size: Vector3, color: String, radius := 0.0) -> MeshInstance3D:
	var form := BoxMesh.new()
	form.size = size
	if radius <= 0.0:
		return shape(parent, form, pos, color)
	var inset := size * 0.5 - Vector3.ONE * minf(radius, size[size.min_axis_index()] * 0.49)
	form.subdivide_width = 5
	form.subdivide_height = 5
	form.subdivide_depth = 5
	var arrays := form.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var r := size.x * 0.5 - inset.x
	for i in points.size():
		var p := points[i]
		# Concentrate samples on the bevel, leaving the central faces flat.
		for k in 3:
			var u := p[k] / size[k] * 2.0
			p[k] = signf(u) * (inset[k] + r * (absf(u) - 1.0/3.0) * 1.5)
		var center := p.clamp(-inset, inset)
		normals[i] = (p - center).normalized()
		points[i] = center + normals[i] * r
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var model := ArrayMesh.new()
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return shape(parent, model, pos, color)

static func ball(parent: Node, pos: Vector3, size: Vector3, color: String) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	var tiny := size.length_squared() < 0.0001
	sphere.radial_segments = 5 if tiny else 16
	sphere.rings = 2 if tiny else 8
	var obj := shape(parent, sphere, pos, color)
	obj.scale = size
	return obj

static func disc(parent: Node, pos: Vector3, radius: float, height: float, color: String) -> MeshInstance3D:
	var form := CylinderMesh.new()
	form.top_radius = radius
	form.bottom_radius = radius
	form.height = height
	form.radial_segments = 12 if radius < 0.07 else 40
	return shape(parent, form, pos, color)

static func text(parent: Node, words: String, pos: Vector3, height: float, color: String, angle := 0.0) -> Label3D:
	var label := Label3D.new()
	parent.add_child(label)
	label.position = pos
	label.rotation.x = angle
	label.font_size = 88
	label.pixel_size = height / 88.0
	label.outline_size = 0
	label.text = words
	label.modulate = Color(color)
	label.double_sided = false
	return label

static func collider(body: CollisionObject3D, form: Shape3D, pos := Vector3.ZERO) -> CollisionShape3D:
	var node := CollisionShape3D.new()
	body.add_child(node)
	node.shape = form
	node.position = pos
	return node

static func solid(body: CollisionObject3D, pos: Vector3, size: Vector3) -> CollisionShape3D:
	var form := BoxShape3D.new()
	form.size = size
	return collider(body, form, pos)

static func cylinder(body: CollisionObject3D, y: float, r: float, h: float) -> void:
	var form := CylinderShape3D.new()
	form.radius = r
	form.height = h
	collider(body, form, Vector3.UP * y)

# Profile pairs are radius, elevation. Varying the radius gives the apple
# its shoulders and five shallow lobes around the dimples.
static func lathe(parent: Node, profile: Array, color: String, lobes := false) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := profile.size()
	for i in 49:
		var a := TAU * i / 48.0
		for j in rows:
			var v: Vector2 = profile[j]
			var radius := v.x
			var y := v.y
			if lobes:
				radius *= 1.0 + 0.027 * cos(5.0*a) + 0.014*sin(3.0*a)
				y += 0.003 * cos(5.0*a) * pow(absf(y)/0.1, 3.0) * clampf(radius/0.04,0,1)
			tool.add_vertex(Vector3(cos(a)*radius, y, sin(a)*radius))
			if i and j:
				var b := i*rows+j
				for n in [b-rows-1, b-1, b, b-rows-1, b, b-rows]:
					tool.add_index(n)
	tool.generate_normals()
	var obj := shape(parent, tool.commit(), Vector3.ZERO, color)
	obj.material_override.roughness = 0.43
	return obj

# Merge rigid decoration locally. Keep separate spatial groups for frustum
# culling, and leave all collision shapes and moving parts independent.
static func batch(parent: Node3D) -> void:
	var batches := {}
	for child in parent.get_children():
		if not child is MeshInstance3D: continue
		var m := child as MeshInstance3D
		var material := m.material_override as StandardMaterial3D
		var cell := (m.position / 3.0).round()
		var key := [cell,material.albedo_color,material.roughness,m.cast_shadow]
		if not batches.has(key): batches[key] = []
		batches[key].append(m)
	for group_items in batches.values():
		if group_items.size() < 2: continue
		var combined := SurfaceTool.new()
		var first: MeshInstance3D = group_items[0]
		var merged := MeshInstance3D.new()
		merged.material_override = first.material_override
		merged.cast_shadow = first.cast_shadow
		for part in group_items:
			combined.append_from(part.mesh,0,part.transform)
			part.free()
		merged.mesh = combined.commit()
		parent.add_child(merged)
