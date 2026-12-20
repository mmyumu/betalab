extends RefCounted

# Mouse buttons use negative IDs to keep them distinct from keyboard keys.
const FILE := "user://controls.cfg"
const GROUPS := {
	"Manipulation":["use","place","interact","swap","present","drop","pour","lower","up","down"],
	"Déplacement":["forward","back","left","right","sprint","turn"],
	"Partie":["journal","hints","mute","reset"]
}
const DEFAULTS := {
	"use":-MOUSE_BUTTON_LEFT,"place":-MOUSE_BUTTON_RIGHT,"interact":KEY_E,
	"swap":KEY_X,"present":KEY_C,"drop":KEY_G,"pour":KEY_V,"lower":KEY_SPACE,
	"up":KEY_PAGEUP,"down":KEY_PAGEDOWN,"forward":KEY_Z,"back":KEY_S,
	"left":KEY_Q,"right":KEY_D,"sprint":KEY_SHIFT,"turn":KEY_F,
	"journal":KEY_J,"hints":KEY_H,"mute":KEY_M,"reset":KEY_R
}
const TITLES := {
	"use":"Prendre ou utiliser","place":"Poser ou orienter","interact":"Interagir avec la cible",
	"swap":"Échanger les objets","present":"Combiner les deux mains","drop":"Lâcher ou annuler",
	"pour":"Verser librement","lower":"Abaisser en continu","up":"Monter la main","down":"Descendre la main",
	"forward":"Avancer","back":"Reculer","left":"Aller à gauche","right":"Aller à droite",
	"sprint":"Sprinter","turn":"Faire demi-tour","journal":"Ouvrir le carnet",
	"hints":"Afficher les consignes","mute":"Couper ou rétablir le son","reset":"Recommencer la partie"
}
const EXTRA := {"forward":[KEY_W,KEY_UP],"back":[KEY_DOWN],"left":[KEY_A,KEY_LEFT],"right":[KEY_RIGHT]}
const RESERVED := [KEY_ESCAPE,KEY_F2,KEY_F3,KEY_F4,KEY_F5,KEY_F6,KEY_F11,KEY_CTRL,KEY_ALT,KEY_META,KEY_UNKNOWN,0]
const LABELS := {-1:"Clic gauche",-2:"Clic droit",-3:"Clic milieu",-8:"Souris 4",-9:"Souris 5",
	KEY_SHIFT:"Maj",KEY_SPACE:"Espace",KEY_PAGEUP:"Page haut",KEY_PAGEDOWN:"Page bas",
	KEY_LEFT:"←",KEY_RIGHT:"→",KEY_UP:"↑",KEY_DOWN:"↓",KEY_ENTER:"Entrée",KEY_BACKSPACE:"Retour arrière"}
var keys := DEFAULTS.duplicate()
var names := {}
var path: String

func _init(file := FILE) -> void:
	path = file
	var config := ConfigFile.new()
	if config.load(path)==OK:
		var candidate := {}
		for id in DEFAULTS:
			var code = config.get_value("keys",id,DEFAULTS[id])
			if not code is int or not allowed(code) or candidate.has(code): break
			candidate[code] = id
		if candidate.size()==DEFAULTS.size():
			for code in candidate: keys[candidate[code]] = code
	refresh()

func allowed(code: int) -> bool:
	return (code>0 and code not in RESERVED) or code in [-1,-2,-3,-8,-9]

func code_for(event: InputEvent) -> int:
	if event is InputEventKey: return event.keycode
	if event is InputEventMouseButton: return -event.button_index
	return 0

func label(code: int) -> String:
	if code in LABELS: return LABELS[code]
	return OS.get_keycode_string(code)

func aliases(id: String) -> Array:
	var result := [keys[id]]
	if id in EXTRA and keys[id]==DEFAULTS[id]:
		for code in EXTRA[id]:
			if not keys.values().has(code): result.append(code)
	return result

func refresh() -> void:
	for id in keys: names[id] = label(keys[id])
	var movement := ""
	for id in ["forward","left","back","right"]: movement += names[id]
	names["move"] = movement

func text(value: String) -> String:
	return value.format(names) if "{" in value else value

func pressed(id: String) -> bool:
	for code: int in aliases(id):
		if code<0 and Input.is_mouse_button_pressed(-code): return true
		if code>0 and Input.is_key_pressed(code): return true
	return false

func save(next: Dictionary) -> Error:
	var config := ConfigFile.new()
	for id in next: config.set_value("keys",id,next[id])
	var error := config.save(path)
	if error==OK:
		keys = next.duplicate()
		refresh()
	return error
