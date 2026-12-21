extends Node2D

const INK := "143449"
const DIM := "486578"
const TEAL := "006f66"
const PAPER := "ffffff"
const LINE := "d9e5e9"
const TABS := ["Réception","Préparation","LC-MS/MS","Contrôle qualité"]
var lab
var surface: MeshInstance3D
var focused := false
var tab := 0
var row := 0
var print_focus := false
var offset := 0
var notice := ""
var hover := Vector2(-1,-1)

func refresh() -> void:
	queue_redraw()
	get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE

func select_tab(index: int) -> void:
	tab = wrapi(index,0,TABS.size())
	print_focus = false
	notice = ""
	offset = 0
	refresh()

func records() -> Array:
	var a = lab.prep.analysis
	if tab==1: return a.sample.history
	if tab==3 and not a.sample.result.is_empty(): return a.sample.result.flags
	return []

func select_order(index: int) -> void:
	row = index
	lab.reception.selected = row
	lab.reception.refresh()
	notice = ""

func move_row(step: int) -> void:
	if tab==0:
		# Keep the selected order when the cursor reaches the print button.
		var count: int = lab.reception.orders.size()
		var cursor := wrapi((count if print_focus else row)+step,0,count+1)
		print_focus = cursor==count
		if not print_focus: select_order(cursor)
	elif tab==2:
		select_tab(tab+step)
	else:
		offset = clampi(offset+step,0,maxi(0,records().size()-(4 if tab==1 else 6)))
	notice = ""
	refresh()

func execute() -> void:
	var r = lab.reception
	var p = lab.prep
	match tab:
		0:
			r.selected = row
			r.refresh()
			if not r.orders[row].registered: notice = "Scanne le code-barres avant l’impression."
			elif r.orders[row].printed: notice = "Étiquette déjà imprimée."
			else:
				r.print_tag()
				notice = "Étiquette envoyée à l’imprimante."
		1:
			if p.stored: notice = "Sors le tube V01 du tiroir."
			elif not p.batch.recorded or not p.capped: notice = "Vérifie la masse nette et ferme le tube."
			else:
				p.batch.submitted = true
				p.refresh()
				notice = "Fiche V01 enregistrée."
		2: select_tab(3)
		3: select_tab(2)
	refresh()

func validate() -> void:
	if tab==0 and not print_focus:
		select_order(row)
		print_focus = true
		refresh()
	else:
		execute()

func key(event: InputEventKey) -> void:
	var code := event.keycode
	var controls = lab.controls
	if code in [KEY_UP,KEY_Z] or code in controls.aliases("forward"):
		move_row(-1)
	elif code in [KEY_DOWN,KEY_S] or code in controls.aliases("back"):
		move_row(1)
	elif event.echo:
		return
	elif code in [KEY_ENTER,KEY_KP_ENTER,KEY_E,controls.keys.interact]:
		validate()
	elif code==KEY_TAB:
		select_tab(tab+(-1 if event.shift_pressed else 1))
	elif code in [KEY_LEFT,KEY_Q] or code in controls.aliases("left"):
		select_tab(tab-1)
	elif code in [KEY_RIGHT,KEY_D] or code in controls.aliases("right"):
		select_tab(tab+1)

func click(p: Vector2) -> void:
	if Rect2(1070,10,145,52).has_point(p): lab.lims.close()
	elif Rect2(20,76,1200,66).has_point(p): select_tab(int((p.x-20)/300))
	elif tab==0 and Rect2(36,253,1168,186).has_point(p):
		select_order(int((p.y-253)/62))
		print_focus = true
		refresh()
	elif tab==0 and Rect2(925,449,277,100).has_point(p):
		notice = lab.reception.check_mass(row,(-1 if p.x<1065 else 1) if p.y>504 else 0)
		refresh()
	elif tab==2 and lab.prep.analysis.sample.running and Rect2(36,579,400,58).has_point(p):
		var a = lab.prep.analysis
		a.sample.analysis = 1.5*(a.sample.calibration.count(true)+a.last_run.get("runs",[{}]).size())
		a.sample.log_action("Fin d’acquisition accélérée")
		refresh()
	elif Rect2(866,579,338,58).has_point(p):
		print_focus = tab==0
		execute()

func box(x: float,y: float,w: float,h: float,color: String) -> void:
	draw_rect(Rect2(x,y,w,h),Color(color))

func line(x: float,y: float,words: String,px := 23,color := INK,fixed := false) -> void:
	draw_string(lab.options.mono if fixed else lab.options.face,Vector2(x,y),words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(color))

func _draw() -> void:
	var r = lab.reception
	var p = lab.prep
	var a = p.analysis
	var b = p.batch
	if not focused: row = maxi(0,r.selected)
	box(0,0,1240,720,"eef4f6")
	box(0,0,1240,76,INK)
	box(36,20,13,35,"54dec0")
	box(54,32,13,23,"ffbc55")
	line(84,50,"BetaLab",32,PAPER)
	line(230,49,"LIMS   /   3D",23,"80e6d6",true)
	line(770,47,"%02d:%02d   SIMULATION" % [int(r.clock)/60,int(r.clock)%60],20,"aae9da",true)
	if focused:
		box(1070,10,145,52,"41778a" if Rect2(1070,10,145,52).has_point(hover) else "285568")
		line(1092,45,"Quitter   ×",23,PAPER)
	box(0,76,1240,66,PAPER)
	for i in TABS.size():
		var x := 20+i*300
		if Rect2(x,76,300,66).has_point(hover): box(x,76,300,66,"e1f3f0")
		line(x+16,118,"%02d" % (i+1),21,TEAL,true)
		line(x+57,118,TABS[i],24,TEAL if tab==i else DIM)
		if tab==i: box(x,136,295,6,TEAL)
	var title: String = ["Registre des arrivages","Fiche de préparation","Acquisition chromatographique","Revue des résultats"][tab]
	line(36,192,title,32)
	if tab!=0: line(881,189,"%s    /    V01" % r.code(b.lot),25,TEAL,true)
	box(36,211,1168,347,PAPER)
	match tab:
		0: reception(r)
		1: preparation(p,b)
		2: acquisition(a)
		3: report(a)
	var action: String = ["Imprimer l’étiquette","Enregistrer la fiche","Contrôle qualité","Voir le chromatogramme"][tab]
	box(866,579,338,58,"009385" if Rect2(866,579,338,58).has_point(hover) else TEAL)
	line(890,616,action,23,PAPER)
	if focused and (tab!=0 or print_focus):
		draw_rect(Rect2(860,573,350,70),Color("d47a12"),false,4)
	if notice!="": line(38,616,notice,23,TEAL)
	elif tab==0: line(38,616,"Sélection   /   "+r.code(row)+"   •   "+r.CLIENTS[row],22,DIM)
	elif tab==1: line(38,616,"Fiche enregistrée" if b.submitted else "Fiche en cours de saisie",23,TEAL)
	elif tab==2 and a.sample.running:
		box(36,579,400,58,TEAL)
		line(58,616,"Accélérer la fin de la séquence",22,PAPER)
	elif tab==3: line(38,616,a.decision if a.decision!="" else "Décision dans le carnet du laboratoire",22,DIM)
	box(0,658,1240,62,"dbe8ed")
	line(36,697,"Q D  Onglets     Z S  Parcourir     E / Entrée  Valider     Échap  Quitter" if focused else "BETALAB    /    POSTE DE TRAVAIL                                      LIMS",22,DIM,true)

func reception(r) -> void:
	for pair in [[56,"DOSSIER"],[249,"CLIENT"],[678,"TEMP."],[852,"STATUT"]]:
		line(pair[0],241,pair[1],20,DIM,true)
	for i in 3:
		var s: Dictionary = r.orders[i]
		var y := 253+62*i
		var state := "Enregistré" if s.registered else "À scanner"
		if s.cold>=0: state = "Porte ouverte" if r.opened else "Au froid"
		if s.unpacked: state = "En préparation"
		if s.done: state = "Terminé"
		box(36,y,1168,62,"d2f3eb" if row==i else ("e8f4f4" if Rect2(36,y,1168,62).has_point(hover) else PAPER))
		box(36,y,1168,1,LINE)
		if row==i:
			box(36,y,6,62,TEAL)
			if focused and not print_focus:
				draw_rect(Rect2(38,y+2,1164,58),Color("d47a12"),false,3)
		line(56,y+40,r.code(i),25,TEAL,true)
		line(249,y+40,r.CLIENTS[i])
		line(678,y+40,"%.1f °C" % s.measured if s.measured>=0 else "—")
		line(852,y+40,state,23,TEAL if s.registered else "995215")
	var selected: Dictionary = r.orders[row]
	box(36,439,1168,1,LINE)
	line(56,486,"Bon de livraison",20,DIM)
	line(56,526,"Consulté" if selected.read else "À consulter")
	line(394,486,"Scellé",20,DIM)
	line(394,526,("Rompu" if row==2 else "Intact") if selected.checked else "Non vérifié")
	line(683,486,"Étiquette",20,DIM)
	line(683,526,"R%02d apposée" % (selected.label+1) if selected.label>=0 else ("Imprimée" if selected.printed else "Non imprimée"))

	box(925,449,277,53,TEAL)
	var reading := "Vérifier la masse"
	if selected.has("gross"):
		reading = "%d g brut  ·  %s" % [selected.gross+selected.get("offset",0),"%d g net" % selected.confirmed_net if selected.has("confirmed_net") else "Confirmer"]
	line(939,484,reading,20,PAPER)
	box(925,506,137,43,"e1f3f0")
	box(1067,506,135,43,"e1f3f0")
	line(953,535,"− 1 g",20,TEAL)
	line(1100,535,"+ 1 g",20,TEAL)

func fields(values: Array) -> void:
	for i in values.size():
		line(56+288*i,251,values[i][0],20,DIM)
		line(56+288*i,297,str(values[i][1]),26,TEAL,true)
	box(36,318,1168,2,LINE)

func rows(title: String,empty: String,count: int) -> void:
	var items := records()
	line(56,352,title,21,DIM,true)
	if items.is_empty(): line(56,405,empty)
	else:
		line(1023,352,"%d–%d / %d" % [offset+1,mini(offset+count,items.size()),items.size()],19,DIM,true)
		for i in mini(count,items.size()-offset):
			var y := 391+i*(32 if count==6 else 42)
			line(56,y,"%02d" % (offset+i+1),20,TEAL,true)
			line(112,y,items[offset+i],21)

func preparation(p,b) -> void:
	fields([["Broyage","%d %%" % (b.progress*100)],["Prise d’essai",b.weighing_label()],["Cible","10 g nets"],["Tube","En réserve" if p.stored else ("Fermé" if p.capped else "Ouvert")]])
	rows("HISTORIQUE DES OPÉRATIONS","Aucune opération enregistrée.",4)

func report(a) -> void:
	var r: Dictionary = a.sample.result
	if r.is_empty():
		line(56,278,"Aucun résultat disponible pour cette séquence.")
		return
	fields([["Résultat","%.1f µg/kg" % r.value if r.measurable else "Non quantifiable"],["Référence","%.1f µg/kg" % r.reference],["Score","%d / 100" % r.score],["Contrôle","Conforme" if r.accepted else "À revoir"]])
	rows("ÉCARTS RELEVÉS","Aucun écart relevé.",6)

func acquisition(a) -> void:
	var bench = a.bench
	line(56,252,bench.caption,24,TEAL,true)
	line(598,252,bench.status,21,DIM)
	box(56,275,1128,227,INK)
	for i in 10: box(88+i*118,291,1,191,"305262")
	for i in 5: box(80,302+45*i,1075,1,"305262")
	var points := PackedVector2Array()
	for i in bench.signal_values.size():
		points.append(Vector2(88+15*i,482-bench.signal_values[i]*495))
	if points.size()>1:
		draw_polyline(points.slice(0,41),Color("72ebd1"),4,true)
		draw_polyline(points.slice(40),Color("ffbd60"),4,true)
	line(56,540,"01    MARQUEUR",20,TEAL,true)
	line(355,540,"02    ISTD",20,"995215",true)
	line(835,540,"Signal relatif   /   temps",20,DIM)
