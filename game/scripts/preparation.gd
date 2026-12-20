extends Node
const Slices = preload("res://scripts/slices.gd")
const Workshop = preload("res://scripts/workshop.gd")
const Batch = preload("res://scripts/batch.gd")
var lab
var deposits := preload("res://scripts/deposits.gd").new()
var analysis := preload("res://scripts/analysis.gd").new()
var w := Workshop.new()
var batch := Batch.new()
var fruits: Array[RigidBody3D] = []
var portions: Array[RigidBody3D] = []
var stored := true
var capped := true
var drawer_open := false
var task := ""
var elapsed := 0.0
var notice := ""
var remaining := 0.0
var destination := ""
var transfer_at := 0.0
var hinge: Tween
var last_weighed_fruit: RigidBody3D

func setup(parent: Node) -> void:
	lab = parent
	fruits.assign(lab.items.slice(0,3))
	lab.add_child(w)
	for item in [w.tube,w.cap,w.knife,w.spoon,w.board]:
		lab.items.append(item)
	add_child(analysis)
	analysis.setup(lab,self)
	deposits.setup(lab)
	reset()

func hide_item(item: RigidBody3D, hidden: bool) -> void:
	item.visible = not hidden
	item.freeze = hidden
	item.collision_layer = 0 if hidden else 1
	item.collision_mask = 0 if hidden else 1

func reset() -> void:
	last_weighed_fruit = null
	cancel()
	if hinge: hinge.kill()
	for item in portions:
		lab.items.erase(item)
		lab.remove_child(item)
		item.queue_free()
	portions.clear()
	w.contents.clear(self)
	for apple in fruits: hide_item(apple,false)
	analysis.reset()
	var lot := batch.lot
	batch = Batch.new()
	batch.lot = lot
	capped = true
	stored = true
	drawer_open = false
	w.drawer.position.z = 0.636
	w.lid.rotation.x = -1.72
	w.rotor.rotation.y = 0
	deposits.restore([])
	hide_item(w.cap,true)
	hide_item(w.tube,true)
	w.tube.rotation.z = PI/2
	w.tube.position = Vector3(1.64,0.666,0.40)
	remaining = 0
	destination = ""
	refresh()

func message(words: String) -> void:
	notice = words
	remaining = 2.4
	lab.hud.tone(236,0.18)

func cancel() -> void:
	analysis.cancel()
	task = ""
	elapsed = 0
	lab.grip.stop()
	w.blade.rotation.x = 0
	w.spoon.rotation.z = 0
	for part in w.stream: part.visible = false

func refresh() -> void:
	w.cryo.get_child(1).text = "CO₂ ✓" if analysis.sample.cold else "CRYO"
	w.cap_on.visible = capped
	w.tube.mass = (18.0+batch.tube+(4 if capped else 0))/1000
	analysis.bench.reserve.mass = (38.0+batch.reserve)/1000.0
	analysis.bench.reserve_label.text = "HDPE" if batch.reserve==0 else "HDPE\nBROYAT"
	w.spoon.mass = (22.0+batch.spoon)/1000
	w.scoop.visible = batch.spoon>0
	w.bin.residue.visible = batch.discarded>0
	w.filling.visible = batch.tube>0
	w.filling.scale.y = maxf(0.001,batch.tube*0.011)
	w.filling.position.y = -0.105+w.filling.scale.y/2
	w.display.text = "PRÊT" if batch.jar else "VIDE"
	if task=="mix" and batch.progress<1: w.display.text = "%d %%" % int(batch.progress*100)
	w.drawer_label.text = "TUBE   /   V01" if stored else "V01   •   SORTI"
	analysis.refresh()

func on_board(item: RigidBody3D) -> bool:
	if item in w.contents.models: return false
	var offset := w.board.to_local(item.position)
	return item.visible and item!=lab.held and item!=lab.left and absf(offset.x)<0.37 and absf(offset.z)<0.34 and offset.y>0 and offset.y<0.20

func board_fruit() -> RigidBody3D:
	for fruit in fruits:
		if on_board(fruit): return fruit
	return null

func prompt(obj: Object) -> String:
	var hint := analysis.prompt(obj)
	if hint!="": return hint
	if obj is RigidBody3D and obj in w.contents.models: return "{use}   •   Reprendre le morceau" if batch.solids[w.contents.models.find(obj)].remaining==1 else "Broyage partiel"
	if lab.held==w.board: return "Faire glisser la planche   •   {place} pour lâcher"
	if lab.held==w.knife and destination=="cut":
		if lab.grip.returning: return "Remontée"
		if lab.grip.pressing: return "Descente   •   %d %%" % int(lab.grip.depth*100)
		return "{use} pour couper   •   {interact} pour abaisser   •   Maj + molette pour tourner"
	if task=="mix": return "Maintenir MIX   •   %d %%" % int(batch.progress*100)
	if task=="dose": return "Relâcher pour arrêter"
	if lab.held:
		match destination:
			"reserve": return "Déposer le broyat dans le pot" if batch.spoon else "Prélever dans le pot"
			"return": return "Remettre le broyat dans la cuve"
			"recover": return "Reprendre le broyat"
			"spill": return "Verser   •   "+{"pan":"Plateau de pesée","bowl":"Coupelle","board":"Planche","bench":"Hors récipient"}[deposits.support]
			"load": return "Déposer dans le broyeur"
			"collect": return "Prélever du broyat"
			"dose": return "Maintenir pour verser" if batch.spoon else "Retirer un peu de broyat"
			"seal": return "Reboucher le tube"
			"bin": return "{use}  Vider la spatule   •   {place}  Déposer dans le bac" if batch.spoon else "{place}  Déposer la spatule dans le bac"
			"dock": return "Ranger le couteau"
			"board": return "Poser sur la planche"
		if lab.held==w.spoon and batch.spoon: return "Spatule chargée"
		return ""
	if obj==w.cryo: return "Broyage à froid • CO₂"
	if obj==w.motor: return "Maintenir pour broyer"
	if obj==w.lid: return "Ouvrir" if batch.closed else "Fermer le couvercle"
	if obj==w.drawer: return "Fermer le tiroir" if drawer_open else "Ouvrir le tiroir V01"
	if obj==w.tube and capped and not stored and cap_hit(lab.aim_position()): return "Déboucher V01"
	return ""

func cap_hit(mouse: Vector2) -> bool:
	var hit: Dictionary = lab.look(mouse)
	return hit.get("collider")==w.tube and hit.position.y>w.tube.position.y+0.094

func can_take(obj: RigidBody3D) -> bool:
	if obj==w.tube and stored:
		stored = false
		hide_item(w.tube,false)
		w.tube.rotation = Vector3.ZERO
		w.tube.reset_physics_interpolation()
		refresh()
	if obj==w.tube and (analysis.turning or (analysis.lid and analysis.near(w.tube,analysis.spin_slot()))):
		message("Le tube est sous le couvercle.")
		return false
	if obj==analysis.bench.vial and analysis.sample.running and analysis.near(obj,analysis.bench.RACK):
		message("Injection en cours.")
		return false
	return true

func click(obj: Object, mouse: Vector2) -> bool:
	if obj==w.cryo:
		if batch.progress>0 or task!="":
			message("Sélectionne CRYO avant de broyer.")
		else:
			analysis.sample.cold = not analysis.sample.cold
			refresh()
			message("Broyage à froid • laisse dégazer V01 avant fermeture." if analysis.sample.cold else "Broyage ambiant")
		return true
	if analysis.click(obj,mouse): return true
	if obj==w.drawer: return lab.storage.interact(obj)
	elif obj==w.tube and stored: return false
	elif obj==w.tube and capped and cap_hit(mouse):
		if analysis.sample.pressure(batch.tube)>1.08: lab.spray.burst(w.tube,false)
		analysis.sample.release_gas(batch,false)
		capped = false
		hide_item(w.cap,false)
		w.cap.position = w.tube.position+Vector3.UP*0.17
		w.cap.reset_physics_interpolation()
		lab.pick_up(w.cap,mouse)
	elif obj==w.lid:
		batch.closed = not batch.closed
		if hinge: hinge.kill()
		hinge = w.lid.create_tween()
		hinge.tween_property(w.lid,"rotation:x",0.0 if batch.closed else -1.72,0.28).set_trans(Tween.TRANS_SINE)
	elif obj==w.motor:
		if not batch.closed or w.lid.rotation.x < -0.01:
			message("Ferme le couvercle avant de broyer.")
			return true
		if batch.jar<=0:
			message("Le bol tourne à vide.")
			return true
		if batch.progress<1: task = "mix"
	elif obj==lab.balance.button:
		if lab.balance.zero(lab.bowl):
			batch.tared = not capped and batch.tube==0 and tube_alone()
			if w.tube in lab.balance.load_items and not batch.tared:
				message("Tare le tube vide, seul et sans bouchon.")
				return true
		else:
			message("Attends une lecture stable.")
			return true
	else:
		return false
	remaining = 0
	refresh()
	lab.hud.tone(730,0.18)
	return true

func tube_alone() -> bool:
	return lab.balance.residue==0 and lab.balance.load_items.size()==1 and w.tube in lab.balance.load_items

func guide(mouse: Vector2) -> void:
	destination = ""
	var held: RigidBody3D = lab.held
	var hit: Dictionary = lab.look(mouse)
	var obj: Object = hit.get("collider")
	var p: Vector3 = hit.get("position",Vector3(10,0,10))
	deposits.ring.visible = false
	if held==w.spoon or held.has_meta("kind") or held==analysis.bench.pipette: deposits.aim(hit)
	if lab.presenting:
		obj = lab.left
		p = lab.left.position
	analysis.guide(obj,p)
	if analysis.dest!="": return
	if held==w.spoon:
		if task=="dose" and (obj==w.bin or obj==w.jar or obj==w.lid): cancel()
		if obj in [w.tube,w.jar] or task=="collect":
			w.spoon.rotation.y = lab.camera.rotation.y+0.96
	var tip_offset := Vector3(0,0,0.148).rotated(Vector3.UP,w.spoon.rotation.y)
	if held==w.knife:
		if not lab.grip.pressing and absf(p.x+2.015)<0.093 and absf(p.z-0.09)<0.30:
			destination = "dock"
			w.line.visible = false
			held.rotation.y = 0
			lab.target_ring.position = Vector3(-2.015,0.947,0.09)
			lab.target = Vector3(-2.015,1.02,0.09)
			return
		w.line.visible = false
		lab.grip.knife(lab,fruits+portions,mouse,lab.grip.anchor.y-lab.grip.bottom-0.004)
		if lab.grip.aimed or lab.grip.pressing:
			destination = "cut"
		elif w.line.visible:
			destination = "blade"
		return
	if (held in fruits or held in portions) and obj==w.board:
		destination = "board"
	if obj==w.jar or obj==w.lid or task in ["load","collect"]:
		if held in portions or held in fruits or held==w.spoon:
			destination = "collect" if held==w.spoon else "load"
			lab.target_ring.visible = false
			lab.target = w.jar.position+Vector3.UP*0.81
			if held==w.spoon: lab.target += tip_offset
			if task=="collect": lab.target.y -= sin(elapsed*PI/0.64)*(0.81-w.contents.surface+0.018)
			if destination=="load":
				var local: Vector3 = w.jar.to_local(p)
				var radial := Vector2(local.x,local.z).limit_length(0.092)
				lab.target = w.jar.to_global(Vector3(radial.x,0.77+maxf(0,lab.grip.lift-0.22),radial.y))
	if not stored and obj==w.tube and (held==w.cap or held==w.spoon):
		destination = "seal" if held==w.cap else "dose"
		lab.target_ring.visible = false
		lab.target = w.tube.position+Vector3.UP*0.285
		if held==w.spoon: lab.target += tip_offset
	if held==w.spoon and destination=="collect" and batch.spoon and task!="collect":
		destination = "return"
		deposits.mark(w.jar.position+Vector3.UP*0.633,not batch.closed,2.4)
	if held==w.spoon and obj==analysis.bench.reserve:
		destination = "reserve"
		lab.target_ring.visible = false
		lab.target = analysis.bench.reserve.position+Vector3.UP*0.22+tip_offset
	if held==w.spoon and obj==w.bin:
		destination = "bin"
		lab.target = w.bin.position+Vector3.UP*0.48+tip_offset
		lab.target_ring.visible = false
	if held==w.spoon:
		if destination=="dose":
			deposits.mark(w.tube.position+Vector3.UP*0.138,not capped and batch.tube<Batch.CAPACITY)
		elif destination=="":
			if batch.spoon: destination = "spill"
			elif deposits.focus>=0 and deposits.entries[deposits.focus].kind=="pulp": destination = "recover"
			if destination!="":
				lab.target_ring.visible = false
				lab.target = deposits.landing+tip_offset+Vector3.UP*maxf(0.12,lab.grip.lift)
				deposits.mark(deposits.landing,deposits.support=="bowl" or destination=="recover",0.67)
	if held==w.tube and lab.target_ring.visible and lab.target_ring.position.distance_to(lab.balance.pan.global_position+Vector3.UP*0.253)<0.30:
		lab.target_ring.position = lab.balance.pan.global_position+Vector3.UP*0.26
		lab.grip.anchor = lab.target_ring.position+Vector3.UP*0.135
		lab.target = lab.grip.anchor+Vector3.UP*lab.grip.lift

func use() -> bool:
	if task!="": return true
	if analysis.use(): return true
	match destination:
		"cut","blade":
			lab.grip.strike(lab.target)
		"load","collect":
			if batch.closed or w.lid.rotation.x > -1.45:
				message("Ouvre le couvercle.")
				return true
			if destination=="collect" and (batch.pulp_mass()<1 or batch.spoon):
				message("Pas encore de broyat." if batch.pulp_mass()<1 else "Vide d’abord la spatule.")
				return true
			task = destination
		"return":
			if batch.closed or w.lid.rotation.x > -1.45:
				message("Ouvre le couvercle.")
				return true
			batch.jar += batch.spoon
			batch.jar_ng += batch.spoon_ng
			batch.spoon = 0
			batch.spoon_ng = 0
			batch.update_progress()
			refresh()
		"reserve":
			batch.transfer_reserve()
			analysis.sample.log_action("Pot HDPE • transfert à la spatule")
			refresh()
		"recover":
			deposits.recover(batch)
			refresh()
		"dose","spill":
			if destination=="dose" and capped:
				message("Retire le bouchon bleu.")
				return true
			if batch.spoon==0:
				batch.correct()
				refresh()
			else:
				task = "dose"
				transfer_at = 0.22
		"bin":
			batch.discard()
			refresh()
		"seal":
			lab.drop()
			hide_item(w.cap,true)
			capped = true
			refresh()
		_: return false
	remaining = 0
	return true

func release(keyboard := false) -> void:
	analysis.release()
	if keyboard and lab.grip.keyboard and lab.grip.depth<1:
		lab.grip.stop()
	if task in ["mix","dose"]:
		cancel()
		refresh()

func split(apple: RigidBody3D) -> void:
	var grams := roundi(apple.mass*1000)
	if grams<2: return
	var index := fruits.find(apple)
	var faces: Array
	if index<0:
		index = apple.get_meta("fruit")
		faces = apple.get_meta("faces")
	else:
		faces = Slices.skin(apple.get_meta("radius"))
	var axis := w.knife.basis.x
	var plane := Plane(apple.basis.inverse()*axis,axis.dot(w.knife.position-apple.position))
	var cuts := [Slices.clip(faces,plane),Slices.clip(faces,-plane)]
	if cuts[0].is_empty() or cuts[1].is_empty(): return
	var left := roundi(grams*Slices.volume(cuts[0])/Slices.volume(faces))
	if left<=0 or left>=grams: return
	if not batch.received and not batch.early:
		notice = "Coupe avant réception • écart de traçabilité."
		remaining = 2.3
	batch.note_cut(on_board(apple))
	analysis.sample.log_action("Découpe de la pomme "+["rouge","verte","jaune"][index])
	var pose := apple.transform
	hide_item(apple,true)
	if apple in portions:
		portions.erase(apple)
		lab.items.erase(apple)
		apple.queue_free()
	for i in 2:
		var offset := axis*(0.012 if i else -0.012)
		var part := Slices.make(lab,index,grams-left if i else left,pose.translated(offset),cuts[i])
		portions.append(part)
		lab.items.append(part)
		part.body_entered.connect(lab._contact.bind(part))
	lab.hud.tone(157,0.23)
	lab.grip.rebound()
	lab.grip.lift = 0.20
	lab.grip.manual = false

func load_fruit(item: RigidBody3D) -> void:
	var index: int = fruits.find(item) if item in fruits else item.get_meta("fruit")
	batch.add(index,roundi(item.mass*1000))
	lab.drop()
	w.contents.add(self,index,item)
	lab.hud.tone(309,0.13)
	cancel()
	refresh()

func take_from_jar(item: RigidBody3D, mouse: Vector2) -> void:
	var i := w.contents.models.find(item)
	if i<0 or batch.closed or task!="": return
	if batch.solids[i].remaining<1:
		message("Morceau en cours de broyage. Utilise la spatule pour la purée.")
		return
	batch.remove_piece(i)
	w.contents.detach(self,i,true)
	lab.pick_up(item,mouse)
	refresh()

func record_fruit_weighing() -> void:
	var scale_node = lab.balance
	var load_items: Array = scale_node.load_items
	if scale_node.steady<0.32: return
	var direct: bool = load_items.size()==1 and scale_node.tare==0
	var in_bowl: bool = load_items.size()==2 and lab.bowl in load_items and scale_node.tared_bowl and is_equal_approx(lab.bowl.mass,0.124)
	if scale_node.residue or not (direct or in_bowl):
		last_weighed_fruit = null
		return
	var item: RigidBody3D = load_items.back() if load_items[0]==lab.bowl else load_items[0]
	if item not in fruits and item not in portions:
		last_weighed_fruit = null
		return
	if item==last_weighed_fruit: return
	last_weighed_fruit = item
	analysis.sample.log_action("Pesée • %s • %d g" % [item.get_meta("title"),scale_node.gross-scale_node.tare])

func tick(delta: float) -> void:
	record_fruit_weighing()
	analysis.tick(delta)
	remaining -= delta
	if stored:
		w.tube.position.z = w.drawer.position.z-0.218
		w.tube.visible = w.drawer.position.z>0.855
		w.tube.collision_layer = 1 if w.tube.visible else 0
	if task!="": elapsed += delta
	if lab.held==w.knife and w.line.visible and lab.placing<=0:
		var apple: RigidBody3D = lab.grip.contact(w.knife,fruits+portions)
		if apple: split(apple)
		if lab.grip.pressing and not lab.grip.returning and lab.grip.depth>=1.0 and w.knife.position.distance_to(lab.target)<0.005:
			lab.grip.rebound()
	match task:
		"load":
			if elapsed>=0.08 and lab.held.position.distance_to(lab.target)<0.012:
				load_fruit(lab.held)
		"mix":
			if int(elapsed*9)!=int((elapsed-delta)*9): lab.hud.tone(95,0.21,-21)
			w.rotor.rotation.y += delta*22
			w.contents.grind(self,delta)
			refresh()
			if batch.progress>=1:
				lab.hud.tone(851,0.3)
				cancel()
		"collect":
			if elapsed>=0.64:
				batch.collect()
				refresh()
				cancel()
		"dose":
			if destination not in ["dose","spill"] or (destination=="dose" and (capped or batch.tube>=Batch.CAPACITY)):
				cancel()
				return
			var end: Vector3 = w.tube.position+Vector3.UP*0.093 if destination=="dose" else deposits.landing
			w.spoon.rotation.z = minf(1.16,elapsed*7)
			for i in w.stream.size():
				var part := w.stream[i]
				part.visible = elapsed>0.12
				part.position = w.spoon.to_global(Vector3(0,0,-0.148)).lerp(end,fmod(elapsed*4+i*0.2,1.0))
			if elapsed>=transfer_at and w.spoon.position.distance_to(lab.target)<0.05:
				transfer_at = elapsed+0.29
				if destination=="dose":
					batch.dose()
					if lab.spray.soiled(w.spoon): analysis.sample.contact_dirt += 0.04
					if analysis.sample.cold:
						analysis.sample.residual += 9.0
						analysis.sample.temperature = 2.0
				else:
					deposits.deposit(1,batch.spill(),"pulp")
					analysis.sample.log_action("Broyat versé hors V01")
				lab.hud.tone(488,0.08,-23)
				refresh()
				if not batch.spoon or (destination=="dose" and batch.tube==Batch.CAPACITY): cancel()
	w.contents.tick(self,delta)
	if not batch.recorded and batch.tared and not capped and tube_alone() and lab.balance.steady>=0.32 and batch.tube>0 and not analysis.sample.wet:
		batch.recorded = true
		batch.weighed = lab.balance.gross-lab.balance.tare
		analysis.sample.log_action("Balance stable • %d g nets" % batch.weighed)
		if batch.weighed==Batch.TARGET: lab.hud.tone(988,0.38)
		refresh()

func instructions() -> Array:
	if remaining>0 and notice.begins_with("Surpression"): return ["INCIDENT   /   V01",notice]
	if analysis.sample.residual>0 or analysis.sample.trapped>0:
		if capped and analysis.sample.residual>0: return ["SURPRESSION   •   %.2f bar" % analysis.sample.pressure(batch.tube),"CO₂ piégé dans V01 !"]
		if capped: return ["CO₂ PIÉGÉ","V01 sous pression • %.2f bar" % analysis.sample.pressure(batch.tube)]
		return ["DÉGAZAGE   •   CO₂","Garde V01 ouvert encore %.1f s." % (analysis.sample.residual/6)]
	if remaining>0: return ["À NOTER   /   V01",notice]
	var intake: Array = lab.reception.advice()
	if intake: return intake
	var advice := analysis.advice()
	if advice: return advice
	if not batch.received and not batch.early and not board_fruit():
		if lab.balance.load_items or lab.balance.tare:
			return lab.Lesson.describe(lab.balance,lab.bowl)
		return ["LOT %02d    /    VERGER    •    {journal}   Carnet" % (batch.lot+1),"Scanne le bon à la réception ou commence la préparation."]
	if batch.loaded_mass()<562:
		var head := "02   /   DÉCOUPE ET CHARGEMENT"
		if portions.size():
			if lab.held==w.knife: return [head,"Recoupe les morceaux ou range le couteau sur son socle bleu."]
			return [head,"Charge les morceaux dans le broyeur." if not batch.closed else "Ouvre le couvercle du broyeur."]
		if board_fruit():
			if lab.held==w.knife: return [head,"Aligne la lame. {use} pour couper."]
			return [head,"Prends le couteau sur son socle bleu."]
		return [head,"Pose une pomme sur la planche."]
	if batch.progress<1:
		return ["03   /   BROYAGE     •     %d %%" % int(batch.progress*100),"Maintiens le bouton vert MIX." if batch.closed else "Ferme le couvercle du broyeur."]
	if batch.recorded and batch.weighed==Batch.TARGET:
		if lab.held==w.spoon: return ["06   /   V01     •     10 g nets","Repose la spatule avant de reboucher le tube."]
		return ["06   /   V01     •     10 g nets","Clique sur l’écran LIMS à droite pour valider." if capped else "Rebouche le tube avec le bouchon bleu."]
	if batch.tube>0 and not batch.tared:
		return ["TARE À CORRIGER","Vide la spatule dans le bac Déchets." if batch.spoon else "Retire le broyat avec la spatule avant la tare."]
	if not batch.tared or not tube_alone():
		var head := "04   /   TARE DU TUBE"
		if stored: return [head,"Recule et prends V01 dans le tiroir ouvert." if drawer_open else "Ouvre le tiroir vert sous la paillasse à droite."]
		if capped: return [head,"Pose le tube puis retire son bouchon bleu."]
		if not tube_alone(): return [head,"Place le tube seul sur la balance."]
		return [head,"Appuie sur TARE pour soustraire la masse du tube vide."]
	var title := "05   /   CIBLE 10 g     •     "+batch.weighing_label()
	if capped: return [title,"Retire le bouchon bleu."]
	if batch.tube and not batch.recorded: return [title,"Attends la stabilisation de la balance."]
	if batch.recorded and batch.weighed>Batch.TARGET:
		return [title,"Vide la spatule dans le bac Déchets." if batch.spoon else "Retire un peu de broyat avec la spatule vide."]
	if batch.spoon: return [title,"Maintiens sur le tube pour verser, relâche à 10 g."]
	if batch.closed: return [title,"Ouvre le broyeur."]
	return [title,"Prélève avec la spatule orange."]
