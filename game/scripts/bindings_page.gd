extends VBoxContainer

var controls
var menu
var buttons := {}
var listening := ""
var status: Label
var return_button: Button

func setup(owner_menu, model) -> void:
	menu = owner_menu
	controls = model
	visible = false
	custom_minimum_size.x = 956
	add_theme_constant_override("separation",12)
	menu.heading(self,"Commandes")
	status = menu.caption(self,"")
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation",36)
	add_child(columns)
	var list: VBoxContainer
	for group in controls.GROUPS:
		if group!="Partie":
			list = VBoxContainer.new()
			list.size_flags_horizontal = SIZE_EXPAND_FILL
			list.add_theme_constant_override("separation",7)
			columns.add_child(list)
		menu.caption(list,group.to_upper())
		for id in controls.GROUPS[group]:
			var row := HBoxContainer.new()
			list.add_child(row)
			var title: Label = menu.lab.hud.line(row,controls.TITLES[id],19,"193950")
			title.size_flags_horizontal = SIZE_EXPAND_FILL
			var button: Button = menu.action(row,"",listen.bind(id))
			button.add_theme_font_override("font",menu.mono)
			button.clip_text = true
			button.size_flags_horizontal = SIZE_SHRINK_END
			button.custom_minimum_size = Vector2(164,40)
			buttons[id] = button
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation",10)
	add_child(footer)
	menu.action(footer,"Réinitialiser les touches",reset)
	return_button = menu.action(footer,"Retour",menu.back)
	menu.style(return_button,true)
	refresh()

func refresh(message := "Choisis une commande, puis appuie sur une touche.") -> void:
	listening = ""
	status.text = message
	for id in buttons:
		var labels := PackedStringArray()
		for code in controls.aliases(id): labels.append(controls.label(code))
		buttons[id].text = " / ".join(labels)
		buttons[id].tooltip_text = buttons[id].text
		menu.style(buttons[id],false)

func listen(id: String) -> void:
	listening = id
	buttons[id].text = "…"
	menu.style(buttons[id],true)
	status.text = "Touche ou bouton de souris   •   Échap pour annuler"

func capture(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton): return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.is_echo(): return
	var code: int = controls.code_for(event)
	if code==KEY_ESCAPE:
		refresh()
		return
	if not controls.allowed(code):
		status.text = "Commande réservée. Choisis une autre touche ou Échap."
		return
	var other = controls.keys.find_key(code)
	if other!=null and other!=listening:
		status.text = "Déjà utilisé pour « "+controls.TITLES[other]+" ». Réessaie ou Échap."
		return
	var next: Dictionary = controls.keys.duplicate()
	next[listening] = code
	commit(next)

func reset() -> void:
	commit(controls.DEFAULTS)

func commit(next: Dictionary) -> void:
	if controls.save(next)!=OK:
		refresh("Échec de l’enregistrement. Commandes inchangées.")
		return
	menu.journal_button.text = controls.text("Carnet    {journal}")
	refresh("Commandes enregistrées sur cet appareil.")
