extends RefCounted

const F = preload("res://scripts/forms.gd")
const P = preload("res://scripts/produce.gd")
# Closed convex skin. Each polygon keeps its material through later cuts.
static func skin(radius: float) -> Array:
	var faces := []
	var previous := PackedVector3Array()
	for ring in [[50,-86],[66,-76],[81,-50],[94,-12],[98,22],[94,48],[86,66],[74,79],[56,86]]:
		var circle := PackedVector3Array()
		for j in 24:
			var a := TAU*j/24
			circle.append(Vector3(ring[0]*cos(a),ring[1],ring[0]*sin(a))*radius/98)
		if previous.is_empty():
			faces.append([circle,false])
		else:
			for j in 24:
				faces.append([PackedVector3Array([previous[j-1],previous[j],circle[j],circle[j-1]]),false])
		previous = circle
	faces.append([previous,false])
	return faces

# Clip each polygon to the negative half-space, then close the cut.
static func clip(faces: Array, plane: Plane) -> Array:
	var output := []
	var rim := PackedVector3Array()
	var seen := {}
	for face in faces:
		var points := PackedVector3Array()
		var a: Vector3 = face[0][-1]
		var da := plane.distance_to(a)
		for b: Vector3 in face[0]:
			var db := plane.distance_to(b)
			if (da>0)!=(db>0):
				var v := a.lerp(b,da/(da-db))
				var key := (v*100000).round()
				if not seen.has(key):
					rim.append(v)
					seen[key] = true
				if da!=0 and db!=0: points.append(v)
			if db<=0: points.append(b)
			a = b
			da = db
		if points.size()>=3: output.append([points,face[1]])
	if rim.size()<3: return []
	var center := Vector3.ZERO
	for v in rim: center += v
	center /= rim.size()
	var x := (rim[0]-center).normalized()
	var y := plane.normal.cross(x)
	var ordered := Array(rim)
	ordered.sort_custom(func(a: Vector3,b: Vector3):
		return atan2((a-center).dot(y),(a-center).dot(x)) < atan2((b-center).dot(y),(b-center).dot(x)))
	output.append([PackedVector3Array(ordered),true])
	return output

static func bounds(faces: Array) -> AABB:
	var box := AABB(faces[0][0][0],Vector3.ZERO)
	for face in faces:
		for v in face[0]: box = box.expand(v)
	return box

# Tetrahedra from an interior point, independent of winding.
static func volume(faces: Array) -> float:
	var origin: Vector3 = faces[0][0][0]
	var sum := 0.0
	for face in faces:
		var vs: PackedVector3Array = face[0]
		for i in range(2,vs.size()):
			sum += absf((vs[0]-origin).dot((vs[i-1]-origin).cross(vs[i]-origin)))
	return sum/6

static func make(parent: Node, index: int, grams: int, pose: Transform3D, faces: Array) -> RigidBody3D:
	var title: String = ["Morceau de pomme rouge","Morceau de pomme verte","Morceau de pomme jaune"][index]
	var body := P.item(parent,title,grams,pose.origin)
	var box := bounds(faces)
	var center := box.get_center()
	var hull := ConvexPolygonShape3D.new()
	var vertices := PackedVector3Array()
	var interior := Vector3.ZERO
	for face in faces:
		var points: PackedVector3Array = face[0]
		for i in points.size():
			points[i] -= center
			vertices.append(points[i])
			interior += points[i]
		face[0] = points
	interior /= vertices.size()
	for flesh in [false,true]:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var used := false
		for face in faces:
			if face[1]!=flesh: continue
			var vs: PackedVector3Array = face[0]
			for i in range(2,vs.size()):
				var normal := (vs[i-1]-vs[0]).cross(vs[i]-vs[0]).normalized()
				if normal.is_zero_approx(): continue
				var flip := normal.dot(vs[0]-interior)>0
				surface.set_normal(normal if flip else -normal)
				surface.add_vertex(vs[0])
				surface.add_vertex(vs[i] if flip else vs[i-1])
				surface.add_vertex(vs[i-1] if flip else vs[i])
				used = true
		if used:
			F.shape(body,surface.commit(),Vector3.ZERO,"fff1b6" if flesh else ["ed413c","98c72e","ffae24"][index])
	# Shared edges contribute the same vertex from both adjacent faces.
	var unique := {}
	for v in vertices: unique[v.snapped(Vector3.ONE*0.00001)] = v
	hull.points = PackedVector3Array(unique.values())
	body.set_meta("points",vertices)
	hull.margin = 0.0004
	F.collider(body,hull)
	body.transform = pose.translated_local(center)
	body.lock_rotation = true
	body.set_meta("fruit",index)
	body.set_meta("faces",faces)
	body.set_meta("bottom",box.size.y/2)
	body.set_meta("radius",maxf(box.size.x,box.size.z)/2)
	body.reset_physics_interpolation()
	return body
