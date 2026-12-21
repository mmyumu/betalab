extends Node3D
const F = preload("res://scripts/forms.gd")
const Quality = preload("res://scripts/quality.gd")
const Room = preload("res://scripts/room.gd")
const Produce = preload("res://scripts/produce.gd")
const Balance = preload("res://scripts/scale.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Hand = preload("res://scripts/hand.gd")
const Lesson = preload("res://scripts/lesson.gd")
var storage := preload("res://scripts/storage.gd").new()
var tutorial := true
var spray := preload("res://scripts/spray.gd").new()
var turn_tween: Tween
var board_offset := Vector3.ZERO
var lims := preload("res://scripts/lims.gd").new()
var controls := preload("res://scripts/controls.gd").new()
var gesture := preload("res://scripts/gesture.gd").new()
var grip := preload("res://scripts/grip.gd").new()
var layout := preload("res://scripts/layout.gd").new()
var reception := preload("res://scripts/reception.gd").new()
var prep := preload("res://scripts/preparation.gd").new()
var hud := Feedback.new()
var body := preload("res://scripts/technician.gd").new()
var reflection := preload("res://scripts/fridge_reflection.gd").new()
var hand := Hand.new()
var left_hand := Hand.new()
var left: RigidBody3D
var left_pose := Basis.IDENTITY
var presenting := false
var hands_reversed := false
var target_ring: MeshInstance3D
var target := Vector3.ZERO
const WALK_SPEED := 2.2
const SPRINT_SPEED := 4.0
const LOOK_GAIN := 0.00165
var quality := Quality.new()
var options := preload("res://scripts/options.gd").new()
var look_motion := Vector2.ZERO
var remainder := Vector2.ZERO
var last_render_us := 0
var frame_seconds := 0.0
var fps := false
var cargo := {}
var placing := 0.0
var hover: Object
var on_lid := false
var highlight := preload("res://scripts/highlight.gd").new()
var last_success := false
var balance := Balance.new()
var items: Array[RigidBody3D] = []
var bowl: RigidBody3D
var held: RigidBody3D
var camera := Camera3D.new()

func _ready() -> void:
	fps = true
	if not OS.has_feature("web"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	storage.lab = self
	var sun := Room.build(self)
	add_child(balance)
	for i in 3:
		items.append(Produce.apple(self,i,[Vector3(-0.86,1.08,0.08),Vector3(-0.654,1.08,-0.153),Vector3(-0.472,1.08,0.102)][i]))
	bowl = Produce.bowl(self,Vector3(-0.032,0.99,0.19))
	items.append(bowl)
	add_child(prep)
	prep.setup(self)
	storage.supplies.setup(self)
	layout.setup(self)
	add_child(camera)
	add_child(reception)
	reception.setup(self)
	camera.position = reception.START
	camera.rotation.x = -0.30
	camera.fov = 54
	camera.near = 0.04
	camera.cull_mask = 1 | body.BODY
	add_child(body)
	add_child(spray)
	spray.setup(self)
	add_child(reflection)
	reflection.setup(camera,reception.door)
	left_hand.side = -1
	for glove in [hand,left_hand]:
		add_child(glove)
		glove.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(hud)
	add_child(quality)
	quality.setup(sun,hud)
	add_child(lims)
	lims.setup(self)
	add_child(options)
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var ring := TorusMesh.new()
	ring.rings = 32
	ring.ring_segments = 6
	ring.inner_radius = 0.091
	ring.outer_radius = 0.099
	target_ring = F.shape(self,ring,Vector3.ZERO,"097d73")
	target_ring.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 4:
		var tick := F.box(target_ring,Vector3(0,0.008,0.105).rotated(Vector3.UP,i*PI/2),Vector3(0.012,0.021,0.027),"36ffc4",0.003)
		tick.rotation.y = i*PI/2
		tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tick.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	target_ring.visible = false
	target_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for obj in items:
		obj.body_entered.connect(_contact.bind(obj))


# Godot can report a double simulation step even during regular presentation.
# Filter frame duration only. Starting, stopping and reversing stay immediate.
func movement_interval(now_us: int, fallback: float) -> float:
	var elapsed := (now_us-last_render_us)*0.000001
	if last_render_us == 0 or elapsed > 0.1:
		frame_seconds = minf(fallback,1.0/30.0)
	else:
		var weight := clampf(frame_seconds/0.16,0.05,0.5)
		frame_seconds = lerpf(frame_seconds,elapsed,weight)
	last_render_us = now_us
	return frame_seconds

func _process(delta: float) -> void:
	if lims.active or storage.file.active:
		highlight.show_on(null)
		return
	var interval := movement_interval(Time.get_ticks_usec(),delta)
	update_look(interval)
	var before := camera.position
	walk(interval)
	camera.position.y = move_toward(camera.position.y,0.85 if Input.is_key_pressed(KEY_CTRL) else 1.73,delta*3.4)
	# The hand shares the displayed pose of the body and the current camera.
	var station := layout.ghost if layout.moving!="" and layout.ghost.visible else null
	hand.follow(station if station else held,camera,delta,grip.wrist)
	var support := held if needs_both(held) else left
	left_hand.follow(station if station else support,camera,delta,Vector2.ZERO)
	body.follow(camera,camera.position-before,interval,left_hand,hand)
	var mouse := aim_position()
	var prompt := ""
	if not is_instance_valid(hover): hover = null
	if held:
		prompt = "{place} · Poser   ·   "+str(held.get_meta("title",held.name))
	elif hover is RigidBody3D and hover in items:
		prompt = "{use} · Prendre   ·   "+str(hover.get_meta("title",hover.name))
	elif hover == balance.button:
		prompt = "Tarer" if balance.steady>=0.32 else "Stabilisation…"
	var action := prep.prompt(hover)
	if held and held==prep.w.knife and prep.destination=="blade":
		action = "{use} pour frapper   •   Maj + molette pour tourner"
	if held and target_ring.visible and held!=prep.w.board:
		var clearance := maxi(0,roundi((held.position.y-grip.anchor.y)*100))
		if action=="" or prep.destination=="board":
			action = "{place} maintenu   •   Haut / bas pour régler la hauteur   •   %d cm" % clearance
	if not held and layout.moving=="" and prep.deposits.entries and prep.deposits.can_clean(look(mouse)):
		action = "{use}   •   Nettoyer le dépôt"
	elif layout.moving!="":
		action = layout.moving+"   •   "+("{place} pour poser" if layout.valid else layout.blocked_reason)+"   •   {drop} pour annuler"
	elif not held and layout.name_for(hover)!="":
		action = "{use} · Déplacer   •   "+layout.name_for(hover)
	if not held and hover==prep.w.bin and prep.w.spoon!=left and prep.w.bin.inside(prep.w.spoon.position):
		action = "{use}   •   Récupérer la spatule"
	var delivery := reception.prompt(hover,on_lid)
	if delivery!="": action = delivery
	var furniture := storage.label(hover)
	if furniture!="": action = furniture
	if grip.rotating:
		action = "Relâche pour garder en main   •   %+d cm" % roundi(grip.lift*100) if grip.dragged else "Haut / bas pour lever ou baisser   •   Gauche / droite pour tourner"
	if held and not presenting and not storage.aimed and hover in [reception.door,prep.w.drawer,prep.w.lid,balance.button]:
		if left or needs_both(held): action = "Libère une main"
		elif hover==reception.door: action = "{interact}  Fermer le réfrigérateur" if reception.opened else "{interact}  Ouvrir le réfrigérateur"
		elif hover==prep.w.drawer: action = "{interact}  Fermer le tiroir" if prep.drawer_open else "{interact}  Ouvrir le tiroir"
		elif hover==prep.w.lid: action = "{interact}  Ouvrir le couvercle" if prep.batch.closed else "{interact}  Fermer le couvercle"
		else: action = "{interact}  Tarer"
	if hover in lims.screens and not presenting and layout.moving=="":
		action = "Libère une main" if held and (left or needs_both(held)) else "{interact}   •   Utiliser le poste LIMS"
	if not held and hover==prep.analysis.bench.tips: action = "{interact}   •   Prendre un cône"
	if not held and spray.stains and spray.near_stain(look(mouse)):
		action = "{use}   •   Nettoyer les projections"
	highlight.show_on(interaction_target(action!="" or prompt!=""))
	if not presenting:
		if left: action = "{swap}  "+str(left.get_meta("title",left.name))+"   |   "+(action if action!="" else prompt)
		if can_present(): action = "{present}  "+gesture_label()+"   •   "+action
		if gesture.tool: action = gesture.label(self)
	if OS.has_feature("web") and fps and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		action = "Clique pour jouer"
	hud.cursor(mouse,controls.text(action if action!="" else prompt),fps,held!=null or layout.moving!="")


func interaction_target(has_prompt: bool) -> Node3D:
	if gesture.tool or not hover or not fps or layout.moving!="" or grip.rotating or presenting or placing>0: return null
	if not held:
		if not has_prompt or (left and needs_both(hover)): return null
		if on_lid: return reception.flaps[reception.boxes.find(hover)]
		if hover in storage.interiors: return storage.interiors[hover].door
		return hover
	if not left and not needs_both(held):
		if hover in lims.screens or hover in storage.fronts: return hover
		if hover in [reception.door,prep.w.drawer,prep.w.lid,balance.button,reception.printer]: return hover
	if held==reception.meter and hover is RigidBody3D: return hover
	if hover in reception.bags and (held==reception.gun or held in reception.tags): return hover
	if held==reception.gun and hover in reception.forms: return hover
	if prep.analysis.dest in ["solvent","salt","is"] and hover!=prep.w.tube: return null
	if prep.analysis.dest!="" or prep.destination in ["dose","seal","load","collect","return","bin","reserve","cut"]: return hover
	return null

func _physics_process(delta: float) -> void:
	var mouse := aim_position()
	if layout.moving!="": layout.guide()
	var hit := look(mouse)
	hover = hit.get("collider")
	on_lid = hit.get("lid",false)
	var animating := gesture.tool!=null
	if animating: gesture.tick(self,delta)
	elif left and not lims.active and not storage.file.active: position_left()
	if held and not lims.active:
		grip.adjust(delta,held,controls)
		if placing<=0.0 and not animating:
			guide(mouse)
		if held==bowl: move_contents()
		var desired := target-held.position
		# Lift over the instrument before moving sideways.
		if held.position.y<1.34 and target.y>=1.45:
			desired.x *= 0.08
			desired.z *= 0.08
		if held==prep.w.board:
			# Slide the board on its feet. Friction carries objects resting on it.
			var v := (desired*9.0).limit_length(1.05)
			held.linear_velocity = held.linear_velocity.move_toward(v,delta*4.8)
		else:
			held.linear_velocity = (desired*26.0).limit_length(5.2)
		held.angular_velocity = Vector3.ZERO
		if placing>0.0:
			placing -= delta
			if placing<=0.0 or held.position.distance_to(target)<0.012:
				if storage.aimed: storage.land()
				else: drop()
	var weighable := items+reception.objects
	weighable.append_array(storage.supplies.copies.keys())
	balance.measure(weighable,held,delta,left)
	reception.tick(delta)
	prep.tick(delta)
	var words := prep.instructions()
	var alert := prep.remaining>0 or prep.analysis.sample.residual>0 or prep.analysis.sample.trapped>0
	hud.title.get_parent().visible = tutorial or alert
	hud.card.modulate.a = 1.0 if tutorial or alert else 0.0
	hud.detail.text = controls.text(Lesson.detail(self,words[0])) if tutorial and not alert else ""
	hud.detail.visible = hud.detail.text!=""
	hud.title.text = controls.text(words[0])
	hud.hint.text = controls.text(words[1])
	var success := balance.successful(bowl)
	if success and not last_success:
		hud.tone(988,0.42)
	last_success = success


func _contact(other: Node, item: RigidBody3D) -> void:
	if item.visible and item!=held and item!=left and (item==prep.analysis.bench.loose or storage.supplies.copies.has(item)):
		if item.position.y<0.2 or spray.soiled(other): storage.supplies.soil_cone(item)
	if item != held and item.linear_velocity.length() > 0.28:
		hud.tone(340 if item == bowl else 144,0.16,-21.0 if other==balance.pan else -25.0)

func aim_position() -> Vector2:
	var vp := get_viewport()
	return vp.get_visible_rect().size/2

func look(mouse: Vector2) -> Dictionary:
	var origin := camera.project_ray_origin(mouse)
	var ray := camera.project_ray_normal(mouse)
	var query := PhysicsRayQueryParameters3D.create(origin, origin+ray*2.85)
	query.collide_with_areas = true
	if held:
		var excluded: Array[RID] = [held.get_rid()]
		if held in reception.boxes:
			var i := reception.boxes.find(held)
			excluded.append(reception.lid_targets[i].get_rid())
			if reception.orders[i].get("bag_inside",false): excluded.append(reception.bags[i].get_rid())
			if reception.orders[i].get("form_inside",false): excluded.append(reception.forms[i].get_rid())
		query.exclude = excluded
	query.collision_mask = 1
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(query)
	var lid := reception.lid_targets.find(hit.get("collider"))
	if lid>=0:
		hit.collider = reception.boxes[lid]
		hit.lid = true
	if not held and hit.get("collider")==prep.w.jar and not prep.batch.closed and prep.w.contents.models:
		query.collision_mask = prep.w.contents.LAYER
		var inside := space.intersect_ray(query)
		if inside.get("collider") is RigidBody3D and inside.collider in prep.w.contents.models: return inside
	return hit

func guide(mouse: Vector2) -> void:
	# The cutting board slides on the counter. Everything carried follows the player.
	if held!=prep.w.board: grip.follow(held,camera.rotation.y)
	var hit := look(mouse)
	if presenting: storage.supplies.activate(left)
	else: storage.supplies.target(hit.get("collider"),held)
	if storage.guide(hit) or reception.guide_cold(hit,mouse):
		if held==reception.meter: reception.focus = hit.get("collider")
		return
	if not reception.guide(mouse,hit): guide_lab_item(mouse,hit)
	reception.limit_reach(mouse)
	if held!=prep.w.board:
		var safe := through_passage(held,target)
		if held.has_meta("points"):
			var r: float = held.get_meta("radius")
			safe.x = clampf(safe.x,-9.07+r,3.69-r)
			safe.z = clampf(safe.z,-0.98+r,3.63-r)
		if safe!=target:
			target = safe
			target_ring.visible = false

# Pull the hand into the opening as the shoulder crosses either jamb.
func through_passage(item: RigidBody3D, point: Vector3) -> Vector3:
	var eye := camera.position
	var radius := minf(0.35,reception.extent_along(item,Vector3.BACK))+0.025
	if minf(eye.x,point.x)>-3.75+radius or maxf(eye.x,point.x)<-4.05-radius: return point
	point.z = clampf(point.z,0.725+radius,2.55-radius)
	point.y = minf(point.y,2.61-radius)
	return point

func guide_lab_item(mouse: Vector2, surface: Dictionary) -> void:
	# Intersect the pointing ray with the support surface, not the top
	# of the grabbed item. The ring marks its predicted landing point.
	var ray := camera.project_ray_normal(mouse)
	var origin := camera.global_position
	var floor_y := 0.919
	var hit: Variant = Plane(Vector3.UP,floor_y).intersects_ray(origin,ray)
	var p: Vector3 = hit if hit != null else origin+ray*1.3
	var above_pan: Variant = Plane(Vector3.UP,1.171).intersects_ray(origin,ray)
	var pan_center := balance.pan.global_position+Vector3.UP*0.253
	var tray := Rect2(-1.09,-0.325,0.82,0.685)
	if above_pan!=null and above_pan.distance_to(pan_center)<0.308:
		p = above_pan
		if held==bowl and p.distance_to(pan_center)<0.19:
			p = pan_center
	elif tray.has_point(Vector2(p.x,p.z)):
		p.y = 0.957
	var supported: bool = surface and surface.normal.y>0.95 and surface.collider is StaticBody3D
	if supported and surface.collider!=balance.pan: p = surface.position
	if held!=bowl:
		var bowl_plane: Variant = Plane(Vector3.UP,bowl.position.y+0.022).intersects_ray(origin,ray)
		if bowl_plane!=null and bowl_plane.distance_to(bowl.position)<0.202:
			p = bowl.position-Vector3.UP*0.034
	var rear := p.z>=2.63 and p.z<=3.55 and absf(p.x)<2.93
	var wing := p.x>2.93 and p.x<3.77 and p.z<3.55
	if not supported and (p.distance_to(origin)>2.7 or ray.y>-0.12 or (p.z>0.63 and not wing and not rear)):
		p = origin+ray*1.02
		p.y = maxf(1.13,p.y-0.09)
		if ray.y < -0.45 and p.z>0.72:
			p.y = 0.0
	if held==prep.w.board:
		var at_hand: Variant = Plane(Vector3.UP,0.97).intersects_ray(origin,ray)
		if at_hand==null: return
		p = at_hand+board_offset
		p.x = clampf(p.x,-2.91,2.95)
		p.z = clampf(p.z,-0.65,0.304)
		p.y = 0.918
		grip.placement(self,p)
		target = grip.anchor-Vector3.UP*0.004
		target_ring.visible = false
		return
	var over_board: Variant = Plane(Vector3.UP,prep.w.board.position.y).intersects_ray(origin,ray)
	if over_board!=null and over_board.distance_to(origin)<2.85:
		var local: Vector3 = prep.w.board.to_local(over_board)
		if absf(local.x)<0.37 and absf(local.z)<0.34:
			p = over_board
	grip.placement(self,p)
	if p.y>1.3 and not supported:
		target = p+Vector3.UP*(grip.lift-0.22)
		target_ring.visible = false
	target_ring.scale = Vector3.ONE*clampf(float(held.get_meta("radius"))/0.098,0.4,1.8)
	prep.guide(mouse,surface)

func needs_both(obj: Object) -> bool:
	return obj in [bowl,prep.w.board] or obj in reception.boxes

func release_item(item: RigidBody3D) -> void:
	if item==left:
		reflection.set_carried(left,false)
		left = null
	else:
		drop()

func seal(cap: RigidBody3D) -> void:
	release_item(cap)
	prep.hide_item(cap,true)
	if cap==prep.w.cap: prep.capped = true
	else: prep.analysis.sample.vial_closed = true
	prep.refresh()

func can_use_on(tool: RigidBody3D, subject: RigidBody3D) -> bool:
	var bench = prep.analysis.bench
	if tool==reception.meter: return true
	if subject in reception.bags: return tool==reception.gun or tool in reception.tags
	if subject in reception.forms: return tool==reception.gun
	if subject==bench.pipette: return tool==bench.loose and not prep.analysis.sample.tip
	if subject==bench.reserve: return tool==prep.w.spoon
	if subject==prep.w.tube:
		if tool==prep.w.cap and prep.capped: return false
		return tool.has_meta("kind") or tool in [bench.pipette,prep.w.spoon,prep.w.cap]
	if tool==bench.stopper and prep.analysis.sample.vial_closed: return false
	return subject==bench.vial and tool in [bench.pipette,bench.stopper]

func combination_tool() -> RigidBody3D:
	if not held or not left: return null
	if can_use_on(held,left): return held
	if can_use_on(left,held): return left
	return null

func closed_vessel() -> RigidBody3D:
	if held and left: return null
	var vessel := held if held else left
	if vessel==prep.w.tube and prep.capped and not prep.stored: return vessel
	if vessel==prep.analysis.bench.vial and prep.analysis.sample.vial_closed: return vessel
	return null

func can_present() -> bool:
	return closed_vessel()!=null or combination_tool()!=null

func gesture_label() -> String:
	if closed_vessel(): return "Déboucher"
	var tool := combination_tool()
	if tool in [prep.w.cap,prep.analysis.bench.stopper]: return "Reboucher"
	if tool==reception.gun: return "Scanner"
	if tool==reception.meter: return "Mesurer"
	if tool in reception.tags: return "Étiqueter"
	if tool==prep.analysis.bench.loose: return "Monter le cône"
	return "Utiliser ensemble"

func uncap(vessel: RigidBody3D) -> void:
	var a = prep.analysis
	var cap: RigidBody3D = a.bench.stopper
	if vessel==prep.w.tube:
		if a.sample.pressure(prep.batch.tube)>1.08: spray.burst(vessel,false)
		a.sample.release_gas(prep.batch,false)
		prep.capped = false
		cap = prep.w.cap
	else:
		a.sample.vial_closed = false
	cap = storage.supplies.available(cap)
	prep.hide_item(cap,false)
	cap.position = vessel.position+Vector3.UP*(0.151 if vessel==prep.w.tube else 0.114)
	cap.rotation = Vector3.ZERO
	if held: hold_left(cap)
	else: pick_up(cap,aim_position())
	cap.reset_physics_interpolation()
	prep.refresh()
	gesture.begin(self,cap,vessel,true)

func combine() -> void:
	if left in storage.supplies.copies and storage.supplies.copies[left]!=storage.supplies.slots.get(held):
		storage.supplies.activate(left)
	var a = prep.analysis
	if presenting or layout.moving!="" or placing>0 or grip.rotating or grip.pressing or prep.task!="" or a.action!="": return
	if gesture.tool: return
	if closed_vessel():
		uncap(closed_vessel())
		return
	var tool := combination_tool()
	if not tool: return
	if tool.has_meta("delivery") or tool in [prep.w.cap,a.bench.stopper,a.bench.loose]:
		gesture.begin(self,tool,left if tool==held else held)
		return
	# The animated gestures drive the right hand and keep the vessel upright.
	if tool==left:
		swap_hands()
		hands_reversed = true
	presenting = true
	position_left()
	guide(aim_position())
	if tool in [a.bench.bottles.salt,a.bench.bottles.is]:
		prep.use()
		if a.action!="pour": finish_combination()

func finish_combination() -> void:
	presenting = false
	if hands_reversed:
		hands_reversed = false
		swap_hands()

# A passive grip follows the camera but keeps the vessel upright in world space.
func position_left() -> void:
	var offset := Vector3(-0.355,-0.19,-0.89)
	if presenting: offset = Vector3(-0.08,-0.17,-1.03)
	left.basis = Basis(Vector3.UP,camera.rotation.y)*left_pose
	left.position = through_passage(left,reception.before_glass(left,camera.to_global(offset)))

func hold_left(item: RigidBody3D) -> void:
	left = item
	reflection.set_carried(item,true)
	left_pose = grip.relative_to_player(item,camera.rotation.y)
	left.freeze = true
	left.collision_layer = 0
	left.collision_mask = 0
	left.linear_velocity = Vector3.ZERO
	left.angular_velocity = Vector3.ZERO
	position_left()
	left.reset_physics_interpolation()

func swap_hands() -> void:
	if presenting or layout.moving!="" or placing>0 or grip.rotating or grip.pressing or prep.task!="" or prep.analysis.action=="pour": return
	if needs_both(held):
		prep.message("Pose cet objet avant de changer de main.")
		return
	var from_left := left
	var from_right := held
	left = null
	if held:
		drop()
		hold_left(from_right)
	if from_left:
		from_left.freeze = false
		from_left.collision_layer = 1
		from_left.collision_mask = 1
		pick_up(from_left,aim_position(),true)

func use_environment() -> void:
	if layout.moving!="" or placing>0 or grip.rotating or grip.pressing or presenting: return
	var mouse := aim_position()
	var hit := look(mouse)
	var obj: Object = hit.get("collider")
	if storage.interact(obj): return
	if not held and obj==prep.analysis.bench.tips:
		prep.analysis.take_tip()
		return
	if not held and obj in reception.boxes and reception.orders[reception.boxes.find(obj)].open:
		reception.open_box(reception.boxes.find(obj),false)
		return
	if not held and obj not in reception.bags:
		interact(mouse)
		return
	if held and (left or needs_both(held)):
		prep.message("Libère une main pour interagir.")
		return
	if obj in reception.bags:
		reception.open_bag(obj)
	elif obj in lims.screens:
		lims.open(obj)
	elif obj in [reception.door,reception.printer]:
		reception.click(obj,hit,mouse)
	elif obj is StaticBody3D and prep.click(obj,mouse):
		return
	elif held==prep.w.knife and prep.w.line.visible:
		grip.pressing = true
		grip.keyboard = true

func interact(mouse: Vector2) -> void:
	if layout.moving!="" or placing>0 or grip.rotating or grip.pressing: return
	if held:
		guide(mouse)
		if reception.use(): return
		prep.use()
	else:
		var hit := look(mouse)
		var obj: Object = hit.get("collider")
		if spray.near_stain(hit):
			spray.clean(hit)
			return
		if storage.interact(obj): return
		storage.supplies.activate(obj)
		if obj in lims.screens:
			lims.open(obj)
			return
		if left and needs_both(obj):
			prep.message("Libère tes deux mains.")
			return
		if reception.click(obj,hit,mouse): return
		if obj is RigidBody3D and obj in prep.w.contents.models:
			prep.take_from_jar(obj,mouse)
			return
		if prep.deposits.clean(look(mouse)): return
		if obj==prep.w.bin and prep.w.spoon!=left and prep.w.bin.inside(prep.w.spoon.position):
			pick_up(prep.w.spoon,mouse)
			return
		if obj==prep.analysis.bench.tips and (left or hit.position.y>obj.position.y+0.17):
			prep.analysis.take_tip()
			return
		if layout.begin(obj) or prep.click(obj,mouse): return
		if obj is RigidBody3D and obj in items and prep.can_take(obj):
			pick_up(obj,mouse)

func pose_button(mouse: Vector2, pressed: bool) -> void:
	if layout.moving!="":
		if pressed: layout.place()
		return
	if placing>0 or prep.task=="load": return
	if not pressed:
		if grip.rotating:
			grip.rotating = false
			if not grip.dragged: place(mouse)
		return
	if held:
		prep.cancel()
		grip.begin_turn()
		look_motion = Vector2.ZERO
		remainder = Vector2.ZERO
		return

# Transport the contents in the bowl frame while the hand drives its
# velocity. Free physics resumes from the same pose on release.
func secure_contents() -> void:
	for item in items:
		if item==left or item in prep.w.contents.models or not item.visible or (item not in prep.fruits and item not in prep.portions): continue
		var local := bowl.to_local(item.position)
		var base := local.y-grip.thickness(item)
		if Vector2(local.x,local.z).length()>0.173 or base < -0.06 or base>0.065: continue
		reflection.set_carried(item,true)
		cargo[item] = bowl.transform.affine_inverse()*item.transform
		item.freeze = true
		item.collision_layer = 0
		item.collision_mask = 0

func move_contents(releasing := false) -> void:
	for item: RigidBody3D in cargo:
		item.transform = bowl.transform*cargo[item]
		if releasing:
			reflection.set_carried(item,false)
			item.freeze = false
			item.collision_layer = 1
			item.collision_mask = 1
			item.linear_velocity = bowl.linear_velocity
			item.angular_velocity = Vector3.ZERO
			item.sleeping = false
	if releasing: cargo.clear()

func pick_up(obj: RigidBody3D, mouse: Vector2, swapping := false) -> void:
	storage.supplies.activate(obj)
	reception.remove_from_box(obj)
	held = obj
	if obj==prep.w.cap: obj.lock_rotation = true
	reflection.set_carried(obj,true)
	if held==bowl: secure_contents()
	if held==prep.w.board:
		prep.destination = ""
		var contact: Variant = Plane(Vector3.UP,0.97).intersects_ray(camera.position,camera.project_ray_normal(mouse))
		board_offset = held.position-contact if contact!=null else Vector3.ZERO
	grip.reset()
	if swapping:
		grip.relative_pose = left_pose
		if held==prep.w.knife: grip.angle = left_pose.get_euler().y
	elif held!=prep.w.knife and held not in reception.forms:
		grip.relative_pose = grip.relative_to_player(held,camera.rotation.y)
	guide(mouse)
	target_ring.reset_physics_interpolation()
	held.sleeping = false
	held.gravity_scale = 0
	held.lock_rotation = true
	if held!=prep.w.board and (held.has_meta("tool") or held.has_meta("points")):
		held.collision_mask = 0
		held.collision_layer = 0
	if held!=prep.w.board: target = held.position+Vector3.UP*0.29
	hud.tone(420,0.11,-23)

func place(mouse: Vector2) -> void:
	if not held or placing>0.0:return
	if prep.task=="load": return
	prep.cancel()
	guide(mouse)
	if storage.place(look(mouse).get("collider")): return
	if reception.place(): return
	# Held tools ignore collisions. Release above the rim, never in the base.
	if prep.destination=="bin" or prep.w.bin.inside(grip.anchor):
		if held==prep.w.board or held==bowl:
			prep.message("Cet objet est trop large pour le bac.")
			return
		held.rotation = Vector3.ZERO
		target = prep.w.bin.position+Vector3.UP*(0.34+grip.bottom)
		placing = 0.78
		return
	if held==reception.meter and reception.beam.visible:
		target = grip.anchor
		reception.beam.visible = false
	if prep.analysis.dest=="rack":
		if prep.analysis.rack_blocked():
			prep.message("La position V01 est déjà occupée.")
			return
		if prep.analysis.sample.running:
			prep.message("Injection en cours.")
			return
		target = grip.anchor
		placing = 0.78
		return
	if prep.destination in ["load","seal"] or prep.analysis.dest=="seal":
		prep.use()
		return
	if prep.destination in ["blade","cut","collect","dose","spill","recover","return"] or prep.analysis.dest in ["tip","aspirate","dispense","drain","solvent","salt","is"]:
		target = grip.anchor
	if held==prep.analysis.bench.pipette:
		held.rotation.x = PI/2
		target = grip.anchor-Vector3.UP*(grip.bottom-0.072)
	if held==prep.w.board:
		drop()
		return
	# Restore contacts before the descending fruit overlaps the board.
	if held.has_meta("points") and target_ring.visible and held.position.distance_to(target)<0.35:
		held.collision_mask = 1
		held.collision_layer = 1
	if held!=prep.analysis.bench.pipette and target_ring.visible and not grip.manual and prep.destination!="dock":
		target = grip.anchor
	placing = 0.78

func drop(speed := Vector3.DOWN*0.02) -> void:
	hands_reversed = false
	presenting = false
	placing = 0.0
	reception.clear_aim()
	if not held:return
	if held==prep.analysis.bench.pipette and not is_zero_approx(held.basis.y.y):
		held.rotation.x = PI/2
	storage.aimed = {}
	prep.w.line.visible = false
	prep.deposits.ring.visible = false
	prep.analysis.dest = ""
	grip.reset()
	held.gravity_scale = 1
	held.collision_mask = 1
	held.collision_layer = 1
	held.lock_rotation = held.has_meta("tool") or held.has_meta("points")
	held.linear_velocity = speed
	if held==bowl: move_contents(true)
	reflection.set_carried(held,false)
	held = null
	storage.supplies.activate(left)
	target_ring.visible = false

func restart() -> void:
	gesture.finish(self)
	spray.reset()
	storage.settle()
	prep.drawer_open = false
	if turn_tween: turn_tween.kill()
	look_motion = Vector2.ZERO
	remainder = Vector2.ZERO
	drop()
	if left:
		held = left
		left = null
		held.freeze = false
		drop()
	prep.analysis.cancel(true)
	storage.restore({})
	layout.restore({})
	prep.reset()
	balance.tare = 0
	balance.tared_bowl = false
	for obj in items:
		if obj.freeze: continue
		obj.sleeping = false
		obj.position = obj.get_meta("home")
		obj.rotation = Vector3(PI/2,0,0) if obj==prep.analysis.bench.pipette else Vector3.ZERO
		obj.reset_physics_interpolation()
		obj.linear_velocity = Vector3.ZERO
		obj.angular_velocity = Vector3.ZERO
	camera.position = reception.START
	camera.rotation = Vector3(-0.30,0,0)
	prep.batch.lot = 0
	reception.reset()

func walk(delta: float) -> void:
	var x := int(controls.pressed("right"))-int(controls.pressed("left"))
	var z := int(controls.pressed("back"))-int(controls.pressed("forward"))
	var v := Vector3(x,0,z).normalized().rotated(Vector3.UP,camera.rotation.y)
	var crouching := Input.is_key_pressed(KEY_CTRL)
	var speed := 1.25 if crouching else (SPRINT_SPEED if controls.pressed("sprint") else WALK_SPEED)
	var old_x := camera.position.x
	camera.position += v*delta*speed
	camera.position.x = clampf(camera.position.x,-8.91,2.80)
	# The rear of reception is clear between the fridge and the passage.
	if camera.position.z>2.45 and old_x> -6.86 and old_x< -4.25:
		camera.position.x = clampf(camera.position.x,-6.85,-4.26)
	var open_rear := camera.position.x> -6.86 and camera.position.x< -4.25
	camera.position.z = clampf(camera.position.z,0.83,3.36 if open_rear else 2.45)

func update_look(delta: float) -> void:
	# Spread each frame's mouse travel over at most two renders. Keep the
	# average delay near 4 ms at 60–120 Hz and preserve total travel.
	var share := minf(0.5, 0.004 / maxf(delta, 0.001)) if quality.smooth_mouse else 0.0
	var pending := look_motion * share
	var movement := remainder + look_motion - pending
	remainder = pending
	look_motion = Vector2.ZERO
	if movement == Vector2.ZERO: return
	var turn := camera.rotation
	turn.y = wrapf(turn.y-movement.x*LOOK_GAIN,-PI,PI)
	turn.x = clampf(turn.x-movement.y*LOOK_GAIN,-1.47,1.33)
	camera.rotation = turn

func capture(value: bool) -> void:
	gesture.finish(self)
	highlight.show_on(null)
	prep.cancel()
	finish_combination()
	grip.lowering = false
	grip.rotating = false
	look_motion = Vector2.ZERO
	remainder = Vector2.ZERO
	fps = value
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if fps else Input.MOUSE_MODE_VISIBLE

func _input(event: InputEvent) -> void:
	if not fps: return
	if OS.has_feature("web") and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if event is InputEventMouseButton and event.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if event is InputEventKey and event.echo: return
	var code := controls.code_for(event)
	var keys := controls.keys
	if gesture.tool and not event is InputEventMouseMotion:
		if not gesture.opening or code not in [keys.place,keys.swap,keys.present,keys.drop] or not event.pressed: return
		gesture.finish(self)
	if code==keys.present:
		var a = prep.analysis
		if event.pressed:
			combine()
		elif presenting and (a.action!="pour" or a.pour_kind=="solvent"):
			prep.cancel()
			finish_combination()
		return
	if code==keys.pour:
		if held and not presenting and held.has_meta("kind") and event.pressed:
			prep.analysis.start_pour(held.get_meta("kind"),true)
		elif not event.pressed and prep.analysis.free_pour: prep.analysis.cancel()
	if code==keys.lower:
		grip.lowering = event.pressed
	if event is InputEventMouseMotion and grip.rotating:
		grip.turn(held,event.screen_relative,camera.rotation.y,event.shift_pressed)
		return
	if event is InputEventMouseMotion:
		# A captured window can emit a synthetic warp to its centre on startup.
		if Engine.get_frames_drawn()<4 and event.screen_relative.length()>300: return
		look_motion += event.screen_relative
	elif event is InputEventMouseButton:
		if held and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var step := 1.0 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1.0
			if presenting and held==prep.analysis.bench.bottles.solvent:
				prep.analysis.flow = clampi(prep.analysis.flow+int(step),1,8)
			elif held==prep.analysis.bench.pipette and event.shift_pressed:
				prep.analysis.amount = clampf(prep.analysis.amount+step*0.1,0.1,1.0)
				prep.analysis.refresh()
			elif held==prep.w.knife and event.shift_pressed: grip.angle += step*PI/18
			else: grip.raise_by(step*0.025)
			return
	if code==0: return
	if code==keys.place and not presenting:
		pose_button(aim_position(),event.pressed)
	elif code==keys.use:
		if event.pressed: interact(aim_position())
		else: prep.release()
	elif code==keys.interact and not event.pressed:
		if grip.keyboard or prep.task=="mix" or prep.analysis.action=="mix": prep.release(true)
	elif event.pressed:
		match controls.keys.find_key(code):
			"hints":
				hud.card.visible = not hud.card.visible
			"drop":
				layout.cancel()
				if held:
					if prep.destination=="load" and not prep.batch.closed:
						var pos := prep.w.jar.to_local(held.position)
						if pos.y>0.63 and Vector2(pos.x,pos.z).length()<0.11:
							prep.load_fruit(held)
							return
					var speed := held.linear_velocity.limit_length(1.7)
					prep.cancel()
					drop(speed)
			"swap": swap_hands()
			"interact": use_environment()
			"turn":
				if turn_tween: turn_tween.kill()
				turn_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				var facing := PI if cos(camera.rotation.y)>0 else 0.0
				turn_tween.tween_property(camera,"rotation",Vector3(-0.385,camera.rotation.y+wrapf(facing-camera.rotation.y,-PI,PI),0),0.38)
			"mute": hud.muted = not hud.muted
