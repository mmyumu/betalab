extends RefCounted

# Educational channels. Time is expressed in simulated seconds.
const DEFAULTS := {"q1":256.1,"q3":209.1,"energy":19.0,"dwell":50.0,"volume":5.0,"polarity":1.0,"repeats":1.0}
const SETTINGS := [
	["q1","Précurseur Q1   (m/z)",1,1000,0.1],
	["q3","Fragment Q3   (m/z)",1,1000,0.1],
	["energy","Énergie de collision   (V)",0,80,1],
	["dwell","Temps de mesure   (ms)",10,1000,10],
	["volume","Injection   (µL)",1,10,1],
	["repeats","Injections de V01",1,5,1],
	["polarity","Polarité   (−1 ou +1)",-1,1,2]
]
var method := DEFAULTS.duplicate()
var memory := 0.0
var fouling := 0.0
var page: VBoxContainer
var fields := {}
var info: Label
var menu

func setup(parent, card) -> void:
	menu = parent
	page = menu.page(card,570)
	menu.heading(page,"Méthode LC-MS/MS")
	menu.caption(page,"MARQUEUR FICTIF    /    MRM    •    V01")
	for entry in SETTINGS:
		var row := HBoxContainer.new()
		page.add_child(row)
		var label: Label = menu.lab.hud.line(row,entry[1],20,"193950")
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var field := SpinBox.new()
		field.custom_minimum_size.x = 170
		field.min_value = entry[2]
		field.max_value = entry[3]
		field.step = entry[4]
		row.add_child(field)
		fields[entry[0]] = field
	info = menu.lab.hud.line(page,"",18,"11756c")
	var buttons := HBoxContainer.new()
	page.add_child(buttons)
	menu.action(buttons,"Référence",fill.bind(DEFAULTS))
	menu.action(buttons,"Rincer",rinse)
	var save: Button = menu.action(buttons,"Appliquer",apply)
	menu.style(save,true)
	menu.action(page,"Retour",menu.open_journal)

func fill(values: Dictionary) -> void:
	for id in fields: fields[id].value = values.get(id,DEFAULTS[id])

func open() -> void:
	fill(method)
	info.text = "Charge colonne %.0f %%   •   Mémoire %.1f unités" % [100*fouling,memory]
	menu.show_page(page,page.get_child(-1))

func rinse() -> void:
	if menu.lab.prep.analysis.sample.running:
		info.text = "Attends la fin de la séquence."
		return
	memory = 0
	fouling *= 0.2
	info.text = "Circuit rincé   •   Charge résiduelle %.0f %%" % (100*fouling)

func apply() -> void:
	if menu.lab.prep.analysis.sample.running:
		info.text = "Attends la fin de la séquence."
		return
	for id in fields: method[id] = fields[id].value
	menu.open_journal()

func response() -> float:
	if absf(method.q1-256.1)>0.5 or absf(method.q3-209.1)>0.5 or method.polarity<0: return 0
	return exp(-0.5*pow((method.energy-19.0)/9.0,2))

func acquire(sample, b, loaded: bool, repeat_injection := false) -> Dictionary:
	var gain: float = method.volume/5.0
	var factor := response()
	var blank := memory if sample.calibration[0] and not repeat_injection else 0.0
	var carry := memory*(0.01 if sample.calibration[0] and not repeat_injection else 0.4)
	var dirt: float = sample.vial_dirt/maxf(0.001,sample.vial_ml) if loaded else 0.0
	var rt := 186.0+fouling*9.0+dirt*4.0
	var flags: Array[String] = []
	if blank>120: flags.append("Résidu dans le blanc • rincer le circuit")
	if factor<0.05: flags.append("Transition MRM sans réponse exploitable")
	if absf(rt-186.0)>6: flags.append("Temps de rétention hors fenêtre")
	if method.dwell>500: flags.append("Pic sous-échantillonné")
	var r: Dictionary = sample.integrate(b,loaded,factor,gain,carry,flags)
	r["method"] = method.duplicate()
	if loaded and sample.vial_ml>0 and b.recorded and b.weighed>0:
		r["weight"] = b.weighed
		r["extract_ml"] = sample.delivered
	r["rt"] = rt
	r["blank"] = blank*gain*factor
	r["matrix"] = dirt
	r["width"] = 5.0+fouling*3.0
	r["qualifier"] = (r.area/maxf(0.0001,factor))*0.37 if method.polarity>0 else 0.0
	if loaded and sample.vial_ml>0:
		var drawn := minf(sample.vial_ml,method.volume/1000.0)
		var remaining: float = 1-drawn/sample.vial_ml
		sample.vial_ml -= drawn
		sample.vial_ng *= remaining
		sample.vial_is *= remaining
		sample.vial_dirt *= remaining
		fouling = minf(1.0,fouling+dirt*gain*0.6)
		memory = r.area/maxf(0.001,factor*gain)*(0.001+dirt*0.06)
	else:
		memory = carry
	return r

func sequence(sample, b, loaded: bool) -> Dictionary:
	var runs := []
	var sum := 0.0
	for i in int(method.get("repeats",1)):
		var run := acquire(sample,b,loaded,i>0)
		sum += run.value
		runs.append(run)
	var result: Dictionary = runs.back().duplicate(true)
	result["blank"] = runs[0].blank
	result["runs"] = runs
	for run in runs:
		result.accepted = result.accepted and run.accepted
		result.measurable = result.measurable and run.measurable
		result.score = mini(result.score,run.score)
		for flag in run.flags:
			if flag not in result.flags: result.flags.append(flag)
	result.value = sum/runs.size() if result.measurable else 0.0
	return result

static func trace(r: Dictionary) -> Array:
	var rows := []
	var step: float = 3.0*r.method.dwell/1000
	for i in ceili(540/step):
		var t := i*step
		var peak: float = exp(-0.5*pow((t-r.rt)/r.width,2))/(2.506628*r.width)
		var ref := exp(-0.5*pow((t-369.0)/5.0,2))/12.53314
		var baseline: float = (1.0+r.matrix*7.0)*(1.2+sin(t*3.71))
		rows.append([t,baseline+r.area*peak,baseline+r.qualifier*peak,baseline+r.is*ref])
	return rows

func export_trace() -> void:
	var r: Dictionary = menu.lab.prep.analysis.sample.result
	if not r.has("method"): return
	var path := "user://V01-%d.csv" % int(Time.get_unix_time_from_system()*1000)
	var file := FileAccess.open(path,FileAccess.WRITE)
	if not file:
		menu.entries.text = "Échec de l’export.\n"+menu.entries.text
		return
	file.store_csv_line(["injection","time_s","quantifier","qualifier","istd"])
	var number := 0
	for run in r.get("runs",[r]):
		number += 1
		for row in trace(run): file.store_csv_line(PackedStringArray([number]+row))
	file.close()
	var summary := FileAccess.open(path.get_basename()+".json",FileAccess.WRITE)
	if summary:
		summary.store_string(JSON.stringify(r,"  "))
		summary.close()
	menu.entries.text = "Export • "+ProjectSettings.globalize_path(path)+"\n"+menu.entries.text
