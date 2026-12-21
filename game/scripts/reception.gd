extends "res://scripts/receiving_room.gd"

const MINUTES_PER_SECOND := 0.5
const DUE := [240,180,360]
var orders := []
var active := -1
var selected := -1
var opened := false
var clock := 0.0
var motions: Array[Tween] = []
var door_tween: Tween
var beam: MeshInstance3D
var focus: Object
var return_box := -1
var shelf := -1
var door_blocked := false
var placing_on_tray := false
var legacy := false

func setup(parent) -> void:
	super.setup(parent)
	beam = F.disc(self,Vector3.ZERO,0.004,1.0,"ff5148")
	beam.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	reset()

func code(i: int) -> String:
	return "PV-%03d" % (241+i)

func log_event(i: int, words: String) -> void:
	orders[i].events.append("%02d:%02d   %s" % [int(clock)/60,int(clock)%60,words])
	if orders[i].events.size()>20: orders[i].events.pop_front()
	lab.hud.tone(740,0.09)
	refresh()

func set_body(body: RigidBody3D, at: Vector3, show_body := true, fixed := false) -> void:
	body.transform = Transform3D(Basis.IDENTITY,at)
	body.visible = show_body
	body.collision_layer = 1 if show_body else 0
	body.collision_mask = body.collision_layer
	# Restore collision filters before waking a previously hidden body.
	body.freeze = fixed or not show_body
	body.sleeping = false
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.reset_physics_interpolation()

func reset() -> void:
	for motion in motions: motion.kill()
	motions.clear()
	if door_tween: door_tween.kill()
	legacy = false
	clock = 0
	opened = false
	door.rotation.y = 0
	active = -1
	selected = -1
	orders.clear()
	clear_aim()
	gross_text.text = "0 g"
	meter_text.text = "°C"
	for obj in objects:
		set_body(obj,obj.get_meta("home"),obj in [gun,meter] or obj in boxes)
	for i in 3:
		orders.append({"open":false,"empty":false,"bag_inside":true,"form_inside":true,"read":false,"checked":false,"measured":-1.0,"registered":false,"arrival_scan":-1.0,
			"printed":false,"label":-1,"temp":6.0+i,"warm":0.0,"cold":-1,"done":false,"events":[],"unpacked":false})
		flaps[i].rotation.x = 0
		lab.prep.hide_item(lab.prep.fruits[i],true)
		configure_box(i)
	refresh()

func clear_aim() -> void:
	return_box = -1
	door_blocked = false
	focus = null
	shelf = -1
	placing_on_tray = false
	if beam: beam.visible = false

func refresh() -> void:
	for i in 3:
		var s: Dictionary = orders[i]
		stickers[i].visible = s.label>=0
		if s.label>=0: receipts[i].text = "R%02d" % (s.label+1)
	if active>=0 and not legacy:
		var s: Dictionary = orders[active]
		var b = lab.prep.batch
		b.lot = active
		b.received = s.registered
		b.intake_flags.clear()
		if not s.read: b.intake_flags.append("Bon non consulté")
		if active==2: b.intake_flags.append("Scellé rompu à l’arrivée")
		if not s.checked: b.intake_flags.append("État du sachet non vérifié")
		if s.measured<0: b.intake_flags.append("Température non relevée")
		elif s.measured>12: b.intake_flags.append("Température à vérifier")
		if s.has("confirmed_net") and s.confirmed_net!=562: b.intake_flags.append("Masse de réception incohérente")
		if s.label<0: b.intake_flags.append("Étiquette absente")
		elif s.label!=active: b.intake_flags.append("Erreur d’identité du lot")
		if s.warm>=60: b.intake_flags.append("Attente prolongée hors froid")
		if remaining(active)<0: b.intake_flags.append("Délai de réception dépassé")

func tick(dt: float) -> void:
	var previous := int(clock)
	clock += dt*MINUTES_PER_SECOND
	for i in orders.size():
		if orders[i].open and not orders[i].empty and not boxes[i].sleeping:
			follow_box(i)
	for s in orders:
		if s.done: continue
		var refrigerated: bool = s.cold>=0 and not opened
		s.temp = move_toward(s.temp,4.0 if refrigerated else 21.0,dt*(0.14 if refrigerated else 0.045))
		if not refrigerated and s.temp>12 and not s.unpacked: s.warm += dt*MINUTES_PER_SECOND
	if previous!=int(clock):
		update_gross()
		refresh()
	if not lab.held: clear_aim()

func update_gross() -> void:
	var grams := 0
	for obj in objects+lab.items+lab.storage.supplies.copies.keys():
		if not obj.visible or obj==lab.held or obj==lab.left: continue
		var d: Vector3 = obj.position-CHECK
		if absf(d.x)>0.47 or absf(d.z)>0.427 or d.y<0 or d.y>0.48: continue
		if not obj.freeze and obj.linear_velocity.length()>0.05: continue
		grams += roundi(obj.mass*1000)
	gross_text.text = "%d g" % grams
	for i in 3:
		if orders[i].open:
			var bag: RigidBody3D = bags[i]
			if resting_bag(bag) and bag.position.distance_to(CHECK+Vector3.UP*0.125)<0.2 and grams==570 and orders[i].get("gross")!=570:
				orders[i].gross = grams
				log_event(i,"Pesée du sachet • %d g brut")
			continue
		if orders[i].has("gross") or boxes[i]==lab.held or boxes[i]==lab.left: continue
		if boxes[i].position.distance_to(CHECK+Vector3.UP*0.186)<0.2 and grams==988:
			orders[i].gross = grams
			log_event(i,"Pesée du colis • %d g brut" % grams)

func check_mass(i: int, step: int) -> String:
	var s: Dictionary = orders[i]
	if not s.has("gross"): return "Pose le colis ou le sachet seul sur la balance."
	if step:
		s.offset = clampi(s.get("offset",0)+step,-100,0)
		s.erase("confirmed_net")
		refresh()
		return "Décalage de lecture %d g" % s.offset
	var tare := 426 if s.gross==988 else 8
	s.confirmed_net = s.gross+s.get("offset",0)-tare
	log_event(i,"Masse nette confirmée • %d g" % s.confirmed_net)
	return "Masse conforme" if s.confirmed_net==562 else "Écart de masse à vérifier"

func remove_from_box(item: RigidBody3D) -> void:
	if item not in forms and item not in bags: return
	var i: int = item.get_meta("order")
	var key := "bag_inside" if item in bags else "form_inside"
	if not orders[i].get(key,false): return
	orders[i][key] = false
	configure_box(i)
	item.freeze = false

func follow_box(i: int) -> void:
	var s: Dictionary = orders[i]
	var box: RigidBody3D = boxes[i]
	if s.bag_inside: bags[i].transform = box.transform.translated_local(Vector3.DOWN*0.008)
	if s.form_inside: forms[i].transform = box.transform.translated_local(Vector3.UP*(0.137 if s.bag_inside else -0.144))

func configure_box(i: int) -> void:
	var s: Dictionary = orders[i]
	var box: RigidBody3D = boxes[i]
	var base: CollisionShape3D = box.get_child(0)
	base.shape.size.y = 0.035 if s.open else 0.372
	base.position.y = -0.17 if s.open else 0.0
	for wall in walls[i]: wall.disabled = not s.open
	lid_targets[i].collision_layer = 1 if s.open else 0
	s.empty = not s.bag_inside and not s.form_inside
	box.mass = 0.410
	for item in [bags[i],forms[i]]:
		if not (s.bag_inside if item==bags[i] else s.form_inside): continue
		set_body(item,box.position,s.open,true)
		if not s.open: box.mass += item.mass
	follow_box(i)
	box.freeze = s.open and not s.empty and box!=lab.held

func open_box(i: int, opening := true) -> void:
	update_gross()
	orders[i].open = opening
	configure_box(i)
	var tween: Tween = flaps[i].create_tween()
	motions.append(tween)
	tween.tween_property(flaps[i],"rotation:x",-1.94 if opening else 0.0,0.32).set_trans(Tween.TRANS_SINE)
	selected = i
	log_event(i,"Ouverture du colis" if opening else "Fermeture du colis")

func scan(i: int) -> void:
	selected = i
	var s: Dictionary = orders[i]
	if active==i and s.unpacked and not s.registered: lab.prep.batch.early = true
	if not s.registered: s.arrival_scan = clock
	s.registered = true
	log_event(i,"Enregistrement LIMS • R%02d" % (i+1))
	lab.prep.refresh()
	lab.prep.message(code(i)+" enregistré   •   R%02d" % (i+1))

func print_tag() -> void:
	if selected<0 or not orders[selected].registered:
		lab.prep.message("Scanne un code-barres avant l’impression.")
		return
	if orders[selected].printed:
		lab.prep.message("Étiquette déjà imprimée pour "+code(selected))
		return
	orders[selected].printed = true
	var tag: RigidBody3D = tags[selected]
	set_body(tag,printer.position+Vector3(0,0.033,0.178),true,true)
	var motion := tag.create_tween()
	motions.append(motion)
	motion.tween_property(tag,"position:z",printer.position.z+0.259,0.25)
	log_event(selected,"Impression de l’étiquette")

func resting_bag(bag: RigidBody3D) -> bool:
	if not bag.visible or bag.freeze or bag==lab.held or bag==lab.left: return false
	# Sleeping bodies may stop reporting contacts. Check support on opening.
	return bag.sleeping or (bag.linear_velocity.length()<0.05 and bag.get_contact_count()>0)

func open_bag(bag: RigidBody3D) -> void:
	if active>=0:
		lab.prep.message("V01 est occupé. Tu peux conserver les autres lots au froid.")
		return
	if not resting_bag(bag):
		lab.prep.message("Pose le sachet à plat avant de l’ouvrir.")
		return
	var space := bag.get_world_3d().direct_space_state
	var base := bag.position-Vector3.UP*float(bag.get_meta("bottom"))
	var positions: Array[Vector3] = []
	# Check all three landing spots before changing the lot or removing the bag.
	for j in 3:
		var at: Vector3 = base+bag.basis*BAG_FRUIT[j]
		var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.04,at-Vector3.UP*0.04,1,[bag.get_rid()])
		var hit := space.intersect_ray(ray)
		if not hit or hit.normal.y<0.98 or hit.position.y<0.1:
			lab.prep.message("Pose le sachet sur une surface plane, loin du bord.")
			return
		var apple: RigidBody3D = lab.prep.fruits[j]
		var check := PhysicsShapeQueryParameters3D.new()
		check.shape = apple.shape_owner_get_shape(apple.get_shape_owners()[0],0)
		var landing: Vector3 = hit.position+Vector3.UP*(0.002+lab.grip.thickness(apple))
		check.transform = Transform3D(Basis.IDENTITY,landing)
		check.exclude = [bag.get_rid()]
		check.collision_mask = 1
		if space.intersect_shape(check,1):
			lab.prep.message("Dégage la place autour du sachet.")
			return
		positions.append(landing)
	_unpack_bag(bag.get_meta("order"),positions)
	# Keep fruit upright as when placed by hand.
	for apple in lab.prep.fruits:
		apple.lock_rotation = true

func _unpack_bag(i: int, positions: Array[Vector3]) -> void:
	active = i
	selected = i
	var s: Dictionary = orders[i]
	s.unpacked = true
	s.cold = -1
	lab.prep.batch.early = not s.registered
	set_body(bags[i],bags[i].position,false)
	for j in 3:
		var apple: RigidBody3D = lab.prep.fruits[j]
		set_body(apple,positions[j])
	log_event(i,"Ouverture du sachet")
	lab.prep.refresh()

func toggle_door() -> void:
	lab.prep.remaining = 0
	opened = not opened
	if door_tween: door_tween.kill()
	refresh()
	door_tween = door.create_tween()
	door_tween.tween_property(door,"rotation:y",1.48 if opened else 0.0,0.34)
	lab.hud.tone(245,0.15)

func click(obj: Object, hit: Dictionary, mouse: Vector2) -> bool:
	if obj==door:
		toggle_door()
		return true
	if obj==printer:
		print_tag()
		return true
	if not obj is RigidBody3D or not obj.has_meta("delivery"): return false
	var i: int = obj.get_meta("order")
	if obj in boxes:
		if orders[i].open and hit.get("lid",false):
			open_box(i,false)
			return true
		if not orders[i].open and obj.to_local(hit.position).y>0.17:
			open_box(i)
			return true
	if obj in bags:
		if orders[i].cold>=0:
			if not opened: return true
			orders[i].cold = -1
			log_event(i,"Sortie du froid")
		elif obj.to_local(hit.position).z < -0.128:
			selected = i
			orders[i].checked = true
			var condition := "Scellé rompu à l’arrivée" if i==2 else "Scellé intact, fruits en bon état"
			log_event(i,condition)
			lab.prep.message(code(i)+"   •   "+condition)
			return true
	if obj in forms:
		selected = i
		orders[i].read = true
		log_event(i,"Lecture du bon")
	obj.freeze = false
	lab.pick_up(obj,mouse)
	return true

func door_clear() -> bool:
	return opened and door.rotation.y>=1.47

func extent_along(item: RigidBody3D, normal: Vector3) -> float:
	if item.has_meta("delivery"):
		var shape: CollisionShape3D = item.get_child(0)
		var size: Vector3 = shape.shape.size
		return (item.basis.inverse()*normal).abs().dot(size)*0.5
	return item.get_meta("radius")

# The glass swings with the door. Keep either hand on the viewer's side.
func before_glass(item: RigidBody3D, target: Vector3) -> Vector3:
	var eye := door.to_local(lab.camera.position)
	var side := signf(eye.z)
	var at := door.to_local(target)
	if side==0 or at.z*side>=absf(eye.z): return target
	var extent := extent_along(item,door.global_basis.z)
	var gap := 0.045+extent
	if at.z*side>=gap: return target
	var hit := eye.lerp(at,clampf(eye.z/(eye.z-at.z),0,1))
	if absf(hit.x-0.703)>0.703+extent or absf(hit.y-1.168)>0.86+extent: return target
	at.z = side*gap
	return door.to_global(at)

func limit_reach(mouse: Vector2) -> void:
	if lab.camera.position.x>COLD.x+3.8: return
	var target: Vector3 = lab.target
	var item: RigidBody3D = lab.held
	if door_clear():
		if shelf<0:
			lab.target = before_glass(item,target)
			if lab.target!=target: lab.target_ring.visible = false
		return
	# Keep the cold compartment inaccessible until the door finishes opening.
	var extent := extent_along(item,Vector3.BACK)
	var stop_z := door.position.z-0.045-extent
	var behind := target.z>stop_z and absf(target.x-COLD.x)<0.71+extent
	var eye: Vector3 = lab.camera.position
	var front: Variant = Plane(Vector3.BACK,door.position.z).intersects_ray(eye,lab.camera.project_ray_normal(mouse))
	door_blocked = behind or (front!=null and absf(front.x-COLD.x)<0.71 and front.y>0.3 and front.y<2.04 and eye.distance_to(front)<2.85)
	if not door_blocked: return
	lab.target.z = minf(target.z,stop_z)
	lab.target_ring.visible = false
	lab.grip.anchor.z = minf(lab.grip.anchor.z,stop_z)

func guide_cold(hit: Dictionary, mouse: Vector2) -> bool:
	var item: RigidBody3D = lab.held
	if not door_clear() or lab.presenting or item==lab.prep.w.board: return false
	var obj: Object = hit.get("collider")
	var eye: Vector3 = lab.camera.position
	var ray: Vector3 = lab.camera.project_ray_normal(mouse)
	if ray.z<=0 or obj==door: return false
	var front: Variant = Plane(Vector3.BACK,COLD.z-0.357).intersects_ray(eye,ray)
	if front==null or absf(front.x-COLD.x)>0.646 or front.y<0.31 or front.y>2.02 or front.distance_to(eye)>2.85: return false
	if hit and eye.distance_to(hit.position)<eye.distance_to(front)-0.02: return false
	var level := shelves.find(obj)
	if obj is RigidBody3D:
		for i in shelves.size():
			var dy: float = obj.position.y-shelves[i].position.y
			if dy>=0 and dy<0.48:
				level = i
				break
	if level<0:
		level = clampi(floori((front.y-0.465)/0.502),0,2)
	var y: float = shelves[level].position.y+0.019
	var x: float = hit.position.x if hit and obj in shelves else front.x
	if item in bags: x = COLD.x
	var z: float = clampf(COLD.z-hit.position.z-0.357,-0.57,-0.15) if obj in shelves and item not in bags else -0.357
	if obj is RigidBody3D:
		x = obj.position.x
		z = COLD.z-obj.position.z-0.357
	var compartment := {"levels":[y],"width":1.29,"height":0.502,"depth":0.714,"offset":0.357}
	lab.storage.guide_inside(compartment,fridge,Vector3(COLD.x-x,y,z))
	shelf = level
	focus = obj
	return true

func guide(mouse: Vector2, hit: Dictionary) -> bool:
	clear_aim()
	var item: RigidBody3D = lab.held
	if not item.has_meta("delivery"): return false
	lab.prep.destination = ""
	lab.prep.analysis.dest = ""
	lab.prep.deposits.ring.visible = false
	focus = hit.get("collider")
	var eye: Vector3 = lab.camera.position
	var ray: Vector3 = lab.camera.project_ray_normal(mouse)
	var point: Variant = Plane(Vector3.UP,0.918).intersects_ray(eye,ray)
	var station_target: bool = point!=null and eye.distance_to(point)<2.78 and point.z<0.7 and point.z> -0.88
	var target: Vector3 = point if station_target else eye+ray*0.92+Vector3.DOWN*0.29
	if not station_target and hit and hit.normal.y>0.7:
		target = hit.position
		station_target = true
	if station_target and absf(target.x-CHECK.x)<0.47 and absf(target.z-CHECK.z)<0.427:
		target.y = CHECK.y
	if station_target and item in bags and target.distance_to(TRAY)<0.51:
		target = TRAY
		placing_on_tray = true
	if station_target and point!=null and item in boxes and point.distance_to(CHECK)<0.54:
		target = CHECK+Vector3.UP*0.004
		station_target = true
	if focus==lab.balance.pan and hit.normal.y>0.7:
		target = hit.position
		station_target = true
	lab.target_ring.scale = Vector3.ONE*clampf(float(item.get_meta("radius"))/0.098,0.4,1.8)
	lab.grip.placement(lab,target)
	if not station_target:
		lab.target = target
		lab.target_ring.visible = false
	if (item==meter and focus!=null) or (item==gun and (focus in bags or focus in forms)):
		if item==gun or is_zero_approx(lab.grip.angle): item.rotation.y = lab.camera.rotation.y
		lab.target = eye+lab.camera.basis*Vector3(0.26,-0.189,-0.52)
		lab.target_ring.visible = item==meter and station_target and hit.normal.y>0.85
		trace(item,hit.position)
	if item in forms:
		var i: int = forms.find(item)
		var box: RigidBody3D = boxes[i]
		var local: Vector3 = box.to_local(hit.position) if hit else Vector3.ONE
		if orders[i].open and box!=lab.left and absf(local.x)<0.279 and absf(local.z)<0.27 and absf(local.y)<0.22:
			return_box = i
			item.basis = box.basis
			lab.target = box.position+Vector3.UP*0.29
			lab.target_ring.position = box.position+Vector3.UP*0.19
			lab.target_ring.visible = true
			return true
		if hit and hit.normal.y>0.85 and hit.position.y>target.y:
			station_target = true
			lab.grip.placement(lab,hit.position)
		var tilt := 0.0 if station_target else 1.05
		item.rotation.x = tilt
		if not station_target:
			lab.target = eye+lab.camera.basis*Vector3(0,-0.1,-0.67)
	return true

func trace(item: RigidBody3D, end: Vector3) -> void:
	var origin := item.to_global(Vector3(0,0.08,-0.11))
	var d := end-origin
	if d.length()<0.001: return
	beam.position = origin+d*0.5
	beam.quaternion = Quaternion(Vector3.UP,d.normalized())
	beam.scale.y = d.length()
	beam.visible = true

func place() -> bool:
	if door_blocked:
		lab.prep.message("Attends l’ouverture de la porte." if opened else "Ouvre d’abord le réfrigérateur.")
		return true
	var item: RigidBody3D = lab.held
	if item in forms and return_box>=0:
		var i := return_box
		lab.drop()
		orders[i].form_inside = true
		configure_box(i)
		return true
	return false

func use() -> bool:
	var item: RigidBody3D = lab.held
	if not item.has_meta("delivery"): return false
	var i: int = item.get_meta("order")
	if item==meter and focus:
		measure(focus)
		return true
	if item in bags and door_blocked and opened: return true
	if item in bags and (focus==door or door_blocked):
		if lab.left: lab.prep.message("Libère une main pour ouvrir la porte.")
		else: toggle_door()
	elif item in bags:
		lab.prep.message("Pose le sachet puis vise-le et appuie sur {interact} pour l’ouvrir.")
	elif item in boxes and not orders[i].empty:
		lab.prep.message("Pose le colis puis clique sur le couvercle.")
	elif item in forms:
		lab.prep.message(code(i)+"   •   "+CLIENTS[i]+"   •   Pommes")
	elif focus is RigidBody3D and focus.has_meta("delivery"):
		use_on(item,focus)
	return true

func measure(subject: Node3D) -> void:
	var temp := 21.0
	var label: String = subject.get_meta("title","Surface")
	if subject in bags:
		var i := bags.find(subject)
		temp = orders[i].temp
		orders[i].measured = temp
		log_event(i,"Température relevée • %.1f °C" % temp)
		label = code(i)
	elif subject==lab.prep.w.tube:
		temp = lab.prep.analysis.sample.temperature
	elif subject==lab.prep.analysis.bench.bath:
		temp = 0.0
	elif subject==fridge or subject in shelves or (subject is RigidBody3D and absf(subject.position.x-COLD.x)<0.63 and absf(subject.position.z-COLD.z)<0.36):
		temp = 4.0
	elif subject.has_meta("points") and active>=0:
		temp = orders[active].temp
	meter_text.text = "%.1f°" % temp
	lab.prep.message(label+"   •   %.1f °C" % temp)

func use_on(item: RigidBody3D, subject: RigidBody3D) -> void:
	if item==meter:
		measure(subject)
		return
	var other: int = subject.get_meta("order")
	if other<0: return
	var s: Dictionary = orders[other]
	if item==gun and (subject in forms or subject in bags):
		scan(other)
	elif item in tags and subject in bags:
		s.label = item.get_meta("order")
		lab.release_item(item)
		set_body(item,item.position,false)
		log_event(other,"Étiquette R%02d apposée" % (s.label+1))
	else: lab.prep.message("Vise le sachet ou le bon.")

func prompt(obj: Object, on_lid := false) -> String:
	var held: RigidBody3D = lab.held
	if held:
		if door_blocked:
			if opened: return "Ouverture du réfrigérateur…"
			return "{use}   •   Ouvrir le réfrigérateur" if held in bags else "Réfrigérateur fermé"
		if held in boxes: return "{place}   •   Poser le carton"
		if held in bags:
			if focus==door: return "{use}   •   Fermer la porte" if opened else "{use}   •   Ouvrir le réfrigérateur"
			if shelf>=0: return "{place}   •   Ranger au froid"
			return "{place}   •   Poser sur le plateau" if placing_on_tray else "{place}   •   Poser le sachet"
		if held==gun: return "{use}   •   Scanner le bon ou le sachet" if beam.visible else "Vise le code du sachet ou du bon   •   {place} pour poser"
		if held==meter: return "{use}   •   Mesurer la température      {place}   •   Poser"
		if held in tags: return "{use} sur le sachet   •   Coller l’étiquette"
		if return_box>=0: return "{place}   •   Remettre le bon dans le carton"
		if held in forms: return "{use}   •   Lire le bon      {place}   •   Poser"
		return ""
	if obj==door: return "Fermer le réfrigérateur" if opened else "Ouvrir le réfrigérateur"
	if obj==printer: return "Imprimer l’étiquette de "+code(selected) if selected>=0 else "Imprimante d’étiquettes"
	if not obj is RigidBody3D or not obj.has_meta("delivery"): return ""
	var i: int = obj.get_meta("order")
	if obj in boxes:
		if on_lid: return "{use}   •   Refermer le carton"
		if orders[i].open: return "{use}   •   Prendre le carton      {interact}   •   Refermer"
		return "Dessus   •   Ouvrir      Face   •   Prendre le colis"
	if obj in bags:
		if orders[i].cold>=0: return "Sortir du réfrigérateur"
		if resting_bag(obj): return "{use}   •   Prendre      {interact}   •   Ouvrir le sachet"
		return "Languette   •   Contrôler le scellé      Corps   •   Prendre"
	return "Prendre   •   "+str(obj.get_meta("title"))

func advice() -> Array:
	if active>=0 or legacy: return []
	var head := "01   /   RÉCEPTION     •     {journal}   Carnet"
	var item: RigidBody3D = lab.held
	if item in boxes and orders[item.get_meta("order")].empty: return [head,"Dépose le carton vide pour libérer le poste."]
	if item in boxes: return [head,"Pose le carton sur la balance à droite des arrivages."]
	if item in bags:
		if active<0 and lab.camera.position.x < -3.9:
			return [head,"Labo à droite des arrivages • Réfrigérateur en face des colis"]
		return [head,"Vise le plateau vert près de la balance. {place} pour poser le sachet."]
	if lab.hover in bags and resting_bag(lab.hover):
		return [head,"{interact} pour ouvrir le sachet. Clique sur la languette pour contrôler le scellé."]
	if item in forms: return [head,"Lève les yeux pour lire le bon, puis pose-le."]
	if item==gun: return [head,"Vise le sachet puis clique pour enregistrer son code."]
	if selected<0:
		if lab.hover in boxes and not orders[boxes.find(lab.hover)].open:
			return [head,"{use} sur le dessus du carton pour l’ouvrir."]
		for i in 3:
			if orders[i].cold>=0: return [head,code(i)+" est au froid. {turn} pour faire demi-tour."]
		return [head,"Prends un colis par sa face ou ouvre-le par le dessus."]
	var s: Dictionary = orders[selected]
	if s.cold>=0: return [head,"Ferme le réfrigérateur." if opened else "Sachet au froid. Tu peux reprendre un autre colis."]
	if not s.open and not s.empty: return [head,"Ouvre le carton de "+code(selected)+"."]
	if not s.read: return [head,"Prends le bon posé sur le sachet."]
	if not s.checked: return [head,"Clique sur la languette de couleur du sachet pour l’inspecter."]
	if s.measured<0: return [head,"Prends le thermomètre jaune et vise le sachet."]
	if not s.registered: return [head,"Scanne le sachet avec le lecteur vert du poste LIMS."]
	if not s.printed: return [head,"Clique sur l’imprimante à droite de l’écran."]
	if s.label<0: return [head,"Prends l’étiquette imprimée et colle-la sur le sachet."]
	return [head,"Transporte le sachet au labo ou range-le au réfrigérateur."]

func remaining(i: int) -> float:
	var scanned: float = orders[i].arrival_scan
	return DUE[i]-(clock if scanned<0 else scanned)

func journal() -> PackedStringArray:
	var lines := PackedStringArray()
	if legacy: return lines
	lines.append("Réception   •   %02d:%02d     /     temps simulé" % [int(clock)/60,int(clock)%60])
	for i in 3:
		var s: Dictionary = orders[i]
		var status := "reçu" if s.registered else "à enregistrer"
		if s.cold>=0: status = "au froid" if not opened else "porte ouverte"
		if s.done: status = "terminé"
		elif s.unpacked: status = "en préparation"
		var delay := "à scanner sous %d min" % ceili(remaining(i))
		if s.registered: delay = "reçu à temps"
		if remaining(i)<0: delay = "réception hors délai"
		lines.append("%s   •   %s   •   %s   •   %s" % [code(i),CLIENTS[i],status,delay])
		for event in s.events: lines.append("    "+event)
	lines.append("")
	return lines

func snapshot() -> Dictionary:
	var poses := []
	for obj in objects:
		poses.append({"pose":obj.transform,"show":obj.visible,"fixed":obj.freeze and obj!=lab.left,"held":obj==lab.held,"left":obj==lab.left})
	return {"active":active,"selected":selected,"orders":orders.duplicate(true),"clock":clock,"opened":opened,"objects":poses,"legacy":legacy,"reading":meter_text.text}

func restore(data: Dictionary) -> void:
	if not data:
		legacy = true
		active = lab.prep.batch.lot
		for obj in objects: set_body(obj,obj.position,false)
		return
	active = data.active
	selected = data.selected
	orders = data.orders
	clock = data.clock
	opened = data.opened
	legacy = data.legacy
	meter_text.text = data.reading
	door.rotation.y = 1.48 if opened else 0
	for i in objects.size():
		var entry: Dictionary = data.objects[i]
		set_body(objects[i],entry.pose.origin,entry.show,entry.fixed)
		objects[i].transform = entry.pose
		if entry.get("left",false): lab.hold_left(objects[i])
		if entry.held: lab.pick_up(objects[i],lab.aim_position())
	for i in 3:
		var s: Dictionary = orders[i]
		if not s.has("bag_inside"):
			for item in [bags[i],forms[i]]:
				var inside: bool = item.visible and item.freeze and item!=lab.left and item.position.distance_to(boxes[i].position)<0.18
				s["bag_inside" if item==bags[i] else "form_inside"] = not s.open or inside
		flaps[i].rotation.x = -1.94 if s.open else 0.0
		if not legacy: configure_box(i)
	refresh()

func next_order() -> void:
	var data := snapshot()
	var last: int = active if active>=0 else lab.prep.batch.lot
	data.orders[last].done = true
	data.active = -1
	data.selected = -1
	for obj in data.objects:
		obj.held = false
		obj.left = false
	var next := (last+1)%3
	for step in 3:
		if not data.orders[next].done: break
		next = (next+1)%3
	var lc = lab.prep.analysis.lc
	var column := [lc.memory,lc.fouling,lc.method]
	var stored: Dictionary = lab.storage.snapshot()
	var positions: Dictionary = lab.layout.snapshot()
	lab.restart()
	lab.layout.restore(positions)
	if not data.orders[next].done and not data.legacy:
		restore(data)
		lab.storage.restore(stored)
		lc.memory = column[0]
		lc.fouling = column[1]
		lc.method = column[2]
	lab.prep.batch.lot = next
	lab.prep.refresh()
