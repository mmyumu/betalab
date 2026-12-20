extends Node

const Display = preload("res://scripts/lims_display.gd")
var lab
var screens := {}
var active: Node2D
var camera := Camera3D.new()
var motion: Tween
var exiting := false
var elapsed := 0.0
var overlay := TextureRect.new()
var original_tab := 0

func setup(parent) -> void:
	lab = parent
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(overlay)
	overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.visible = false
	get_viewport().size_changed.connect(align_overlay)
	add_child(camera)
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.near = 0.02
	camera.cull_mask = 1
	mount(lab.reception.monitor,Vector3(0,0,0.043),Vector2(1.206,0.686),0)
	mount(lab.prep.w.screen,Vector3(0,0,0.054),Vector2(0.974,0.612),1)
	mount(lab.prep.analysis.bench.screen,Vector3(0,0.017,-0.219),Vector2(1.335,0.753),2,true)

func mount(body: StaticBody3D, at: Vector3, size: Vector2, tab: int, reverse := false) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1240,720)
	viewport.disable_3d = true
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	var display := Display.new()
	display.lab = lab
	display.tab = tab
	viewport.add_child(display)
	var panel := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	panel.mesh = quad
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = viewport.get_texture()
	panel.material_override = material
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(panel)
	panel.position = at
	if reverse: panel.rotation.y = PI
	display.surface = panel
	screens[body] = display

func _process(dt: float) -> void:
	elapsed += dt
	if elapsed<0.2: return
	elapsed = 0
	for screen in screens.values():
		if screen==active or screen.surface.is_visible_in_tree() and lab.camera.is_position_in_frustum(screen.surface.global_position):
			screen.refresh()

func open(body: Object) -> void:
	if active or body not in screens: return
	if lab.turn_tween: lab.turn_tween.kill()
	lab.capture(false)
	lab.hud.visible = false
	lab.hand.visible = false
	lab.left_hand.visible = false
	lab.target_ring.visible = false
	lab.prep.deposits.ring.visible = false
	if lab.held:
		lab.held.linear_velocity = Vector3.ZERO
		lab.held.visible = false
	if lab.left: lab.left.visible = false
	active = screens[body]
	original_tab = active.tab
	active.focused = true
	active.print_focus = false
	active.notice = ""
	active.offset = 0
	active.row = maxi(0,lab.reception.selected)
	active.refresh()
	var panel: MeshInstance3D = active.surface
	var frame := panel.global_transform
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var height := maxf(panel.mesh.size.y,panel.mesh.size.x/aspect)*frame.basis.y.length()
	var normal := frame.basis.z.normalized()
	var distance := height/(1.48*tan(deg_to_rad(24.0)))
	var target := Transform3D(frame.basis.orthonormalized(),frame.origin+normal*distance)
	camera.global_transform = lab.camera.global_transform
	camera.fov = lab.camera.fov
	camera.make_current()
	animate(target,48,0.34)
	motion.finished.connect(align_overlay)

# Draw the same framebuffer at UI resolution once the camera is square
# to the monitor. This keeps fine text sharp at reduced 3D render scales.
func align_overlay() -> void:
	if not active or exiting or motion.is_running(): return
	var panel: MeshInstance3D = active.surface
	var half: Vector2 = panel.mesh.size*0.5
	var corner := panel.to_global(Vector3(-half.x,half.y,0))
	overlay.position = camera.unproject_position(corner).round()
	overlay.size = get_viewport().get_visible_rect().size-2*overlay.position
	overlay.texture = active.get_viewport().get_texture()
	overlay.visible = true

func animate(target: Transform3D, fov: float, duration: float) -> void:
	if motion: motion.kill()
	motion = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_property(camera,"global_transform",target,duration)
	motion.tween_property(camera,"fov",fov,duration)

func close() -> void:
	if not active or exiting: return
	exiting = true
	overlay.visible = false
	animate(lab.camera.global_transform,lab.camera.fov,0.23)
	motion.finished.connect(finish)

func finish() -> void:
	active.focused = false
	active.tab = original_tab
	active.notice = ""
	active.offset = 0
	active.hover = Vector2(-1,-1)
	active.refresh()
	active = null
	exiting = false
	lab.camera.make_current()
	if lab.held: lab.held.visible = true
	if lab.left: lab.left.visible = true
	lab.hud.visible = true
	lab.capture(true)

func handle(event: InputEvent) -> void:
	if exiting: return
	if event is InputEventKey and event.pressed:
		if event.keycode==KEY_ESCAPE:
			close()
		else:
			active.key(event)
	elif overlay.visible and event is InputEventMouse:
		var point: Vector2 = (event.position-overlay.position)/overlay.size*Vector2(1240,720)
		if event is InputEventMouseMotion:
			active.hover = point
			active.refresh()
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				active.move_row(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
			elif event.button_index==MOUSE_BUTTON_LEFT:
				active.click(point)
			elif -event.button_index==lab.controls.keys.interact:
				active.validate()
