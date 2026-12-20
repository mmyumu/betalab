extends CanvasLayer

const CONFIG := "user://renderer.cfg"
const NAMES := {"auto":"Automatique", "vulkan":"Vulkan", "d3d12":"Direct3D 12", "opengl3":"OpenGL"}
var choices := ["auto","vulkan"]
var active := ""
var saved := "auto"
var selected := "auto"
var buttons := {}
var confirm: Button
var note: Label
var lab: Node
var resume_capture := false
const Notebook = preload("res://scripts/notebook.gd")
var journal: VBoxContainer
var entries: Label
var journal_back: Button
var accept: Button
var reject: Button
var advance: Button
var pause_info: Label
var from_pause := false
var pause_page: VBoxContainer
var settings_page: VBoxContainer
var quit_page: VBoxContainer
var resume_button: Button
var settings_button: Button
var quit_button: Button
var cancel_quit: Button
var journal_button: Button
var bindings := preload("res://scripts/bindings_page.gd").new()
var bindings_from_settings := false
var face := FontFile.new()
var mono := FontFile.new()

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	lab = get_parent()
	var hud = lab.hud

	if OS.get_name()=="Windows":
		choices.append("d3d12")
	choices.append("opengl3")
	active = RenderingServer.get_current_rendering_driver_name()
	if active.begins_with("opengl"): active = "opengl3"
	var config := ConfigFile.new()
	if config.load(CONFIG)==OK:
		var value = config.get_value("betalab","driver","auto")
		if value in choices: saved = value

	var shade := ColorRect.new()
	shade.color = Color("082532c7")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	face.load_dynamic_font("res://fonts/Ubuntu-M.ttf")
	mono.load_dynamic_font("res://fonts/UbuntuMono-B.ttf")
	var shell := HBoxContainer.new()
	shell.theme = Theme.new()
	shell.theme.default_font = face
	shell.add_theme_constant_override("separation",0)
	center.add_child(shell)
	var art := preload("res://scripts/menu_art.gd").new()
	art.custom_minimum_size = Vector2(236,486)
	art.face = face
	art.mono = mono
	shell.add_child(art)
	var card: PanelContainer = hud.panel(shell,"f7faf6",20)
	var surface: StyleBoxFlat = card.get_theme_stylebox("panel")
	surface.corner_radius_top_left = 0
	surface.corner_radius_bottom_left = 0
	surface.set_content_margin_all(32)
	surface.shadow_size = 0
	card.add_child(bindings)
	bindings.setup(self,lab.controls)
	pause_page = page(card,430)
	caption(pause_page,"SESSION    /    LABORATOIRE")
	heading(pause_page,"Pause")
	resume_button = action(pause_page,"Reprendre",close)
	style(resume_button,true)
	action(pause_page,"Commandes",open_bindings)
	settings_button = action(pause_page,"Options",open)
	journal_button = action(pause_page,lab.controls.text("Carnet    {journal}"),open_journal)
	action(pause_page,"Récupérer la spatule",recover_spoon)
	action(pause_page,"Sauvegarder la partie",checkpoint)
	action(pause_page,"Charger la sauvegarde",restore)
	pause_info = hud.line(pause_page,"",16,"11756c")
	quit_button = action(pause_page,"Quitter le jeu",show_quit)

	journal = page(card,740)
	heading(journal,"Carnet du laboratoire")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(740,420)
	journal.add_child(scroll)
	entries = hud.line(scroll,"",19,"193950")
	entries.add_theme_constant_override("line_spacing",6)
	var actions := HBoxContainer.new()
	journal.add_child(actions)
	actions.add_theme_constant_override("separation",10)
	journal_back = action(actions,"Retour",back)
	accept = action(actions,"Transmettre",decide.bind(true))
	reject = action(actions,"Demander une reprise",decide.bind(false))
	advance = action(actions,"Commande suivante",next_lot)
	style(advance,true)
	quit_page = page(card,420)
	heading(quit_page,"Quitter le jeu ?")
	hud.line(quit_page,"La progression non sauvegardée sera perdue.",18,"335771")
	cancel_quit = action(quit_page,"Annuler",show_pause)
	style(cancel_quit,true)
	action(quit_page,"Quitter le jeu",func(): get_tree().quit())

	settings_page = page(card,530)
	var box := settings_page
	heading(box,"Options")
	action(box,"Commandes",open_bindings)
	caption(box,"DÉCOR DU LABORATOIRE")
	var outside = lab.get_node("Outside")
	var scenery := HBoxContainer.new()
	box.add_child(scenery)
	for i in 3:
		var list := OptionButton.new()
		scenery.add_child(list)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.custom_minimum_size.y = 42
		for title in [outside.PLACES,outside.SEASONS,outside.TIMES][i]: list.add_item(title)
		list.select(outside.settings[i])
		list.item_selected.connect(select_view.bind(i))
		style(list,false)
	hud.line(box,"Décor mémorisé dès la sélection",15,"11756c")
	caption(box,"MOTEUR DE RENDU")
	hud.line(box,"En cours   ·   "+str(NAMES.get(active,active)),19,"335771")
	for driver in choices:
		var button := action(box,NAMES[driver],choose.bind(driver))
		buttons[driver] = button
	note = hud.line(box,"",17,"335771")
	note.custom_minimum_size.y = 56
	var row := HBoxContainer.new()
	box.add_child(row)
	row.add_theme_constant_override("separation",12)
	action(row,"Annuler",back)
	confirm = action(row,"Enregistrer",apply_selection)
	style(confirm,true)

func heading(parent: Node, title: String) -> void:
	var label: Label = lab.hud.line(parent,title,36,"103946")
	label.add_theme_font_override("font",face)

func caption(parent: Node, title: String) -> Label:
	var label: Label = lab.hud.line(parent,title,17,"11756c")
	label.add_theme_font_override("font",mono)
	return label

func open_bindings() -> void:
	bindings_from_settings = settings_page.visible
	bindings.refresh()
	show_page(bindings,bindings.buttons.use)

func select_view(index: int, which: int) -> void:
	lab.get_node("Outside").change(which,index)

func page(card: PanelContainer, width: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	card.add_child(box)
	box.visible = false
	box.custom_minimum_size.x = width
	box.add_theme_constant_override("separation",12)
	return box

func action(parent: Node, title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 48
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size",19)
	button.pressed.connect(callback)
	parent.add_child(button)
	style(button,false)
	return button

func style(button: Button, highlighted: bool) -> void:
	for state in ["normal","hover","pressed","focus"]:
		var bg := StyleBoxFlat.new()
		bg.set_corner_radius_all(8)
		bg.content_margin_left = 10
		bg.content_margin_right = 10
		var base := "0b766b" if highlighted else "e3efec"
		bg.bg_color = Color(base)
		if state=="hover": bg.bg_color = bg.bg_color.darkened(0.12)
		if state=="focus":
			bg.draw_center = false
			bg.set_border_width_all(3)
			bg.border_color = Color("ed9c37")
		button.add_theme_stylebox_override(state,bg)
		button.add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color",Color("ffffff" if highlighted else "193950"))

func _input(event: InputEvent) -> void:
	if lab.lims.active:
		get_viewport().set_input_as_handled()
		lab.lims.handle(event)
		return
	if visible and bindings.visible and bindings.listening!="":
		bindings.capture(event)
		return
	if not (event is InputEventKey or event is InputEventMouseButton) or not event.pressed or event.is_echo(): return
	var code: int = lab.controls.code_for(event)
	if code==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if visible: back()
		else: show_pause()
	elif code==lab.controls.keys.journal and (not visible or (code>0 and (journal.visible or pause_page.visible))):
		get_viewport().set_input_as_handled()
		if visible and journal.visible: back()
		elif not visible or pause_page.visible: open_journal()
	elif code==KEY_F2:
		get_viewport().set_input_as_handled()
		if visible and settings_page.visible: back()
		elif not visible or pause_page.visible: open()

func show_page(current: VBoxContainer, focus: Button) -> void:
	if not visible:
		resume_capture = lab.fps
		lab.capture(false)
		get_tree().paused = true
		visible = true
	for item in [pause_page,settings_page,quit_page,journal,bindings]:
		item.visible = item == current
	focus.grab_focus()

func show_pause() -> void:
	pause_info.text = ""
	show_page(pause_page,resume_button)

func show_quit() -> void:
	show_page(quit_page,cancel_quit)

func open() -> void:
	from_pause = visible and pause_page.visible
	choose(saved)
	show_page(settings_page,buttons[saved])

func back() -> void:
	if bindings.visible and bindings_from_settings:
		show_page(settings_page,buttons[selected])
	elif bindings.visible or quit_page.visible or ((settings_page.visible or journal.visible) and from_pause):
		show_pause()
	else:
		close()

func close() -> void:
	visible = false
	get_tree().paused = false
	lab.capture(resume_capture)
	lab.quality.reset_timings()

func windowed() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_WINDOWED,DisplayServer.WINDOW_MODE_MAXIMIZED]

func target() -> String:
	if selected!="auto": return selected
	if saved=="auto": return active
	if OS.get_name()!="Windows": return "opengl3"
	return "d3d12" if windowed() else "vulkan"

func choose(driver: String) -> void:
	selected = driver
	for id in choices:
		var button: Button = buttons[id]
		button.text = NAMES[id] + ("    ✓" if id==driver else "")
		style(button,id==driver)
	var restart := target()!=active
	confirm.text = "Appliquer et relancer" if restart else "Enregistrer"
	if selected=="auto" and OS.get_name()=="Windows":
		note.text = "Vulkan en plein écran, Direct3D 12 en fenêtre au lancement."
	else:
		note.text = "Choix enregistré   ·   "+str(NAMES[saved])+"      /      Cible   ·   "+str(NAMES[target()])
	note.text += "\nLa relance réinitialisera la partie en cours." if restart else "\nLa partie en cours sera conservée."

func save_choice() -> Error:
	if selected=="auto":
		if not FileAccess.file_exists(CONFIG): return OK
		return DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIG))
	var config := ConfigFile.new()
	config.set_value("betalab","driver",selected)
	var method := "gl_compatibility" if selected=="opengl3" else "mobile"
	var suffix := ".windows" if OS.get_name()=="Windows" else ""
	config.set_value("rendering","renderer/rendering_method"+suffix,method)
	if selected!="opengl3":
		config.set_value("rendering","rendering_device/driver."+OS.get_name().to_lower(),selected)
	return config.save(CONFIG)

func restart_args() -> PackedStringArray:
	var args := PackedStringArray()
	if not OS.has_feature("template"):
		args.append_array(["--path",ProjectSettings.globalize_path("res://")])
	if target()!="opengl3":
		args.append_array(["--rendering-method","mobile","--rendering-driver",target()])
	else:
		args.append_array(["--rendering-method","gl_compatibility"])
	args.append("--")
	if windowed(): args.append("--window")
	args.append("--responsive" if lab.quality.responsive else "--sync")
	return args

func apply_selection() -> void:
	if save_choice()!=OK:
		note.text = "Impossible d’enregistrer le réglage.\nLa partie reste ouverte."
		return
	if target()==active:
		saved = selected
		back()
		return
	OS.set_restart_on_exit(true,restart_args())
	get_tree().quit()

func recover_spoon() -> void:
	var spoon = lab.prep.w.spoon
	if lab.held==spoon or lab.left==spoon:
		pause_info.text = "La spatule est déjà en main."
	elif lab.held or lab.layout.moving!="":
		pause_info.text = "Libère la main droite avant de récupérer la spatule."
	else:
		close()
		spoon.position = lab.camera.to_global(Vector3(0.18,-0.16,-0.85))
		spoon.reset_physics_interpolation()
		lab.pick_up(spoon,lab.aim_position())

func checkpoint() -> void:
	pause_info.text = "Partie sauvegardée." if Notebook.save(lab)==OK else "Échec de la sauvegarde."

func restore() -> void:
	if Notebook.restore(lab)==OK: close()
	else: pause_info.text = "Aucune sauvegarde lisible."

func open_journal() -> void:
	from_pause = visible and pause_page.visible
	update_journal()
	show_page(journal,journal_back)

func update_journal() -> void:
	var a = lab.prep.analysis
	entries.text = lab.controls.text(a.journal_text())
	accept.visible = not a.sample.result.is_empty() and a.decision==""
	reject.visible = accept.visible
	advance.visible = a.decision!=""

func decide(positive: bool) -> void:
	lab.prep.analysis.decide(positive)
	update_journal()
	journal_back.grab_focus()

func next_lot() -> void:
	lab.reception.next_order()
	close()
