extends Node
const Bench = preload("res://scripts/analysis_bench.gd")
const Assay = preload("res://scripts/assay.gd")
var lc := preload("res://scripts/chromatography.gd").new()
var bench := Bench.new()
var sample := Assay.new()
var lab
var prep
var tube: RigidBody3D
var dest := ""
var action := ""
var timer := 0.0
var amount := 1.0
var lid := false
var turning := false
var rotor_tube: RigidBody3D
var rack_loaded := false
var decision := ""
var changed := false
var flow := 4
var volume_step := 0.0
var free_pour := false
var pour_kind := ""
var tip_low := false
var last_run := {}
var lid_tween: Tween
var stats := ConfigFile.new()
const PROFILE := "user://verger-progress.cfg"

func setup(scene, station) -> void:
	lab = scene
	prep = station
	tube = prep.w.tube
	add_child(bench)
	bench.build(lab,prep.w)
	for item in bench.tools: lab.items.append(item)
	stats.load(PROFILE)
	reset()

func reset() -> void:
	cancel(true)
	if lid_tween: lid_tween.kill()
	lc.memory = 0
	lc.fouling = 0
	lc.method = lc.DEFAULTS.duplicate()
	sample = Assay.new()
	flow = 4
	prep.hide_item(bench.loose,true)
	lid = false
	turning = false
	rack_loaded = false
	decision = ""
	amount = 1.0
	changed = false
	timer = 0
	bench.cover.rotation.x = 1.36
	bench.rotor.rotation.y = 0
	prep.hide_item(bench.stopper,false)
	tube.freeze = false
	bench.vial.freeze = false
	bench.peaks(0,0,0)
	bench.caption = "LC-MS/MS    •    PRÊT"
	bench.status = "Placer le flacon et appuyer sur RUN"
	refresh()

func cancel(force := false) -> void:
	if action=="spin" and not force: return
	if action=="spin":
		turning = false
		bench.rotor.rotation.y = 0
		rotor_tube.position = spin_slot()+Vector3.UP*0.146
		rotor_tube.freeze = false
		rotor_tube.reset_physics_interpolation()
		rotor_tube = null
	if action=="pour" and lab.held: lab.grip.follow(lab.held,lab.camera.rotation.y)
	free_pour = false
	action = ""
	bench.fluid.visible = false
	timer = 0
	dest = ""

func near(item: RigidBody3D, surface: Vector3) -> bool:
	return item.visible and item!=lab.held and item!=lab.left and item.position.distance_to(surface+Vector3.UP*float(item.get_meta("bottom")))<0.096

func spin_slot() -> Vector3:
	return bench.spin_center()+bench.centrifuge.basis.x*0.164

func refresh() -> void:
	bench.cap_on.visible = sample.vial_closed
	bench.fill.visible = sample.vial_ml>0
	bench.fill.scale.y = maxf(0.001,sample.vial_ml*0.091)
	bench.fill.position.y = -0.084+bench.fill.scale.y/2
	bench.vial.mass = (8+sample.vial_ml+(3 if sample.vial_closed else 0))/1000.0
	bench.cone.visible = sample.tip
	bench.column.visible = sample.tip_ml>0
	bench.tip_text.text = "%.1f" % amount
	bench.layer.visible = sample.solvent>0 or sample.standard>0 or sample.salts>0
	var h := minf(0.19,prep.batch.tube*0.009)
	if bench.layer.visible:
		prep.w.filling.scale.y = maxf(h,0.001)
		prep.w.filling.position.y = -0.105+h/2
		bench.layer.scale.y = minf(0.23-h,0.009+0.009*sample.solvent)
		bench.layer.position.y = -0.105+h+bench.layer.scale.y/2
		bench.layer.material_override.albedo_color = Color("ddb476").lerp(Color("65dbed"),sample.separated)
	tube.mass = (18.0+prep.batch.tube+(4 if prep.capped else 0)+sample.solvent*0.79+sample.salts*4+sample.standard*0.1)/1000.0
	bench.spin_text.text = "SPIN  %d %%" % int(sample.separated*100) if sample.wet else "4 000 rpm"
	bench.vortex_text.text = "%d %%" % int(sample.mixed*100) if sample.mixed else "VORTEX"
	if not sample.result.is_empty(): show_report()

func prompt(obj: Object) -> String:
	if lab.presenting and lab.held==bench.bottles.solvent:
		return "ACN   •   %.0f mL   •   Molette %d mL/s   •   {use} maintenu" % [sample.solvent,flow]
	if action=="pour": return "Relâcher   •   %.0f mL" % sample.solvent if pour_kind=="solvent" else "Versement en cours"
	if action=="mix": return "Vortex   •   %d %%" % int(sample.mixed*100)
	if lab.held:
		match dest:
			"solvent": return "Maintenir pour verser   •   %.0f mL" % sample.solvent
			"is","salt": return "Verser une dose"
			"bath": return "Déposer V01 sur glace"
			"purify": return "d-SPE • distribuer" if sample.tip_ml>0 else "d-SPE • prélever"
			"stand": return "Installer V01"
			"spin": return "Rotor   •   déposer le tube"
			"mix": return "Poser sur le vortex"
			"tip": return "Passe la pipette à gauche avec {swap}, puis {interact} sur le rack"
			"drain": return "Éjecter le cône" if lab.held==bench.pipette else "Vider le flacon"
			"aspirate": return ("Phase basse" if tip_low else "Phase haute")+"   •   %.1f mL" % amount
			"dispense": return "Distribuer %.1f mL" % sample.tip_ml
			"seal": return "Fermer le flacon"
			"rack":
				if sample.running: return "Injection en cours"
				if rack_blocked(): return "Position V01 occupée"
				if lab.held==tube: return "{place}   •   Poser le tube   •   Seul le flacon LC sera analysé"
				return "{place}   •   Charger "+str(lab.held.get_meta("title"))
		if lab.held.has_meta("kind"): return "{use}   •   Verser hors tube"
		if lab.held==bench.pipette: return "Maj + molette   •   %.1f mL" % amount
		return ""
	if obj in [bench.cover,bench.latch]: return "Ouvrir la centrifugeuse" if lid else "Rabattre le couvercle"
	if obj==bench.cleanup: return "Purification d-SPE • distribue avec la pipette puis change de cône"
	if obj==bench.bath: return "Bain de glace • pose V01 pour le refroidir"
	if obj==bench.spin_key: return "Arrêter" if turning else "Lancer la centrifugeuse"
	if obj==bench.v_key: return "Maintenir pour agiter"
	if obj==bench.run_key: return "Lancer la séquence"
	if obj==bench.vial and sample.vial_closed: return "Capsule pour ouvrir   •   Corps pour prendre"
	return ""

func click(obj: Object, mouse: Vector2) -> bool:
	if obj is RigidBody3D and obj in bench.references and sample.running and near(obj,bench.reference_slot(bench.references.find(obj))):
		prep.message("Injection en cours.")
		return true
	elif obj in [bench.cover,bench.latch]:
		if turning:
			prep.message("Le verrou reste fermé pendant la rotation.")
			return true
		lid = not lid
		if lid_tween: lid_tween.kill()
		lid_tween = bench.cover.create_tween()
		lid_tween.tween_property(bench.cover,"rotation:x",0.0 if lid else 1.36,0.31)
	elif obj==bench.spin_key:
		if turning:
			cancel(true)
			return true
		if not lid or bench.cover.rotation.x>0.015:
			prep.message("Verrou ouvert • ferme la centrifugeuse.")
			return true
		lab.storage.supplies.select_at(tube,spin_slot())
		if not near(tube,spin_slot()):
			prep.message("Le logement V01 est vide.")
			return true
		if not prep.capped:
			prep.message("V01 est ouvert. Referme-le avant la rotation.")
			return true
		action = "spin"
		timer = 0
		turning = true
		rotor_tube = tube
		tube.freeze = true
	elif obj==tube and (tube==rotor_tube or (lid and near(tube,spin_slot()))):
		prep.message("Le tube est sous le couvercle.")
		return true
	elif obj==bench.v_key:
		lab.storage.supplies.select_at(tube,bench.mix_pos())
		if not near(tube,bench.mix_pos()):
			prep.message("Le support du vortex est vide.")
			return true
		action = "mix"
		timer = 0
	elif obj==bench.vial and sample.running and near(bench.vial,Bench.RACK):
		prep.message("Injection en cours.")
		return true
	elif obj==bench.vial and sample.vial_closed and lab.look(mouse).position.y>bench.vial.position.y+0.074:
		lab.uncap(obj)
	elif obj==bench.run_key:
		if sample.running: return true
		decision = ""
		for i in bench.references.size():
			sample.calibration[i] = near(bench.references[i],bench.reference_slot(i))
		sample.start()
		lab.storage.supplies.select_at(bench.vial,Bench.RACK)
		rack_loaded = near(bench.vial,Bench.RACK)
		last_run = lc.sequence(sample,prep.batch,rack_loaded)
		sample.log_action("Séquence lancée")
		bench.status = "Préparation de la séquence"
	else:
		return false
	prep.remaining = 0
	lab.hud.tone(681,0.13)
	refresh()
	return true

func slot(name_: String, pos: Vector3) -> void:
	dest = name_
	lab.grip.placement(lab,pos)

func rack_blocked() -> bool:
	if lab.held not in [tube,bench.vial]: return false
	for obj in lab.storage.supplies.copies:
		if lab.storage.supplies.occupies_rack(obj): return true
	return near(tube,Bench.RACK) or near(bench.vial,Bench.RACK)

func aiming_at_rack(obj: Object) -> bool:
	if obj==bench.rack or lab.storage.supplies.occupies_rack(obj): return true
	if not obj is RigidBody3D: return false
	if obj==bench.vial or obj==tube: return near(obj,Bench.RACK)
	var index := bench.references.find(obj)
	return index>=0 and near(obj,bench.reference_slot(index))

func guide(obj: Object, p: Vector3) -> void:
	dest = ""
	var held: RigidBody3D = lab.held
	if (held==bench.vial or held in bench.references or held==tube) and aiming_at_rack(obj):
		var index := bench.references.find(held)
		slot("rack",Bench.RACK if index<0 else bench.reference_slot(index))
		held.rotation = Vector3.ZERO
		lab.target.z -= 0.09
		lab.target_ring.scale = Vector3.ONE*0.92
		lab.target_ring.visible = not sample.running and not rack_blocked()
	elif held==tube:
		if obj==bench.bath: slot("bath",bench.bath.position+Vector3.UP*0.117)
		elif obj==bench.stand: slot("stand",bench.stand.position+Vector3.UP*0.034)
		elif obj==bench.vortex: slot("mix",bench.mix_pos())
		elif obj==bench.centrifuge and not lid: slot("spin",spin_slot()+Vector3.UP*0.008)
	elif held==bench.stopper and obj==bench.vial:
		dest = "seal"
		lab.target = bench.vial.position+Vector3.UP*0.18
	elif held.has_meta("kind") and (obj==tube or free_pour or action=="pour"):
		dest = held.get_meta("kind")
		var axis := Vector3.RIGHT.rotated(Vector3.UP,lab.camera.rotation.y)
		var tilt := lerpf(0.55,2.0,minf(1.0,timer/0.145)) if action=="pour" else 0.55
		var base: Vector3 = tube.position+Vector3.UP*0.135 if obj==tube else prep.deposits.landing
		var height: float = clampf(lab.grip.lift,0.105,0.40)
		lab.target = base+Vector3.UP*height+axis*0.19
		held.rotation.y = lab.camera.rotation.y
		held.rotation.z = tilt+0.14*sin(timer*49) if dest=="salt" else tilt
		if dest=="is":
			held.rotation.z = 0
			lab.target = base+Vector3.UP*(height+0.133)
		prep.deposits.mark(base,obj==tube and not prep.capped and (dest!="solvent" or sample.solvent<20))
	elif held==bench.pipette:
		if obj==bench.cleanup:
			dest = "purify"
			lab.target = bench.cleanup.position+Vector3.UP*0.82
		elif obj==bench.tips: dest = "tip"
		elif obj==tube:
			dest = "aspirate"
			tip_low = p.y<tube.position.y-0.007 or lab.grip.lift<0.08
			lab.target = tube.position+Vector3.UP*(0.39 if tip_low else 0.495)
		elif obj==bench.vial:
			prep.deposits.mark(bench.vial.position+Vector3.UP*0.11,not sample.vial_closed and sample.vial_ml<2,0.83)
			dest = "dispense"
			lab.target = bench.vial.position+Vector3.UP*0.50
		elif obj==bench.drain or obj==prep.w.bin: dest = "drain"
	elif held==bench.vial and obj in [bench.drain,prep.w.bin]: dest = "drain"
	if dest!="" and dest not in ["bath","spin","stand","mix","rack"]: lab.target_ring.visible = false
	if action=="pour" and dest not in ["solvent","salt","is"]: cancel()
	if held.has_meta("kind") and dest=="":
		prep.deposits.mark(prep.deposits.landing,false,0.68)
	if held==bench.pipette and dest=="" and sample.tip_ml>0:
		prep.deposits.mark(prep.deposits.landing,false,0.68)

func use() -> bool:
	if action=="pour": return true
	if dest=="" and lab.held.has_meta("kind"):
		start_pour(lab.held.get_meta("kind"),false)
		return true
	if dest=="" and lab.held==bench.pipette and sample.tip_ml>0:
		prep.deposits.deposit(sample.tip_ml,0,"extract")
		sample.waste_ml += sample.tip_ml
		sample.tip_ml = 0
		sample.tip_ng = 0
		sample.tip_is = 0
		sample.missed += 1
		refresh()
		return true
	if dest=="" or dest in ["bath","spin","stand","mix","rack"]: return false
	if dest in ["solvent","salt","is","aspirate"] and prep.capped:
		prep.message("Le bouchon ferme V01.")
		return true
	match dest:
		"solvent","salt","is":
			if action!="": return true
			start_pour(dest,false)
		"purify":
			if not sample.tip: prep.message("Monte un cône.")
			elif sample.cleanup_time>0: prep.message("Purification en cours.")
			elif (sample.tip_ml>0)==(sample.cleanup_ml>0): prep.message("Il faut un récipient vide et un extrait.")
			else: sample.purify(amount)
		"tip":
			prep.message("Passe la pipette à gauche, prends un cône puis {present}.")
		"drain":
			if lab.held==bench.pipette: sample.eject()
			elif not sample.vial_closed: sample.clear_vial()
			else: prep.message("Enlève la capsule rouge.")
		"aspirate":
			if not sample.tip: prep.message("Prends un cône jaune.")
			elif sample.tip_ml>0: prep.message("Le cône contient encore du liquide.")
			elif sample.solvent<=0: prep.message("Aucune phase liquide à prélever.")
			else: sample.aspirate(prep.batch,amount,tip_low)
		"dispense":
			if sample.vial_closed: prep.message("Enlève la capsule rouge.")
			elif sample.tip_ml<=0: prep.message("Cône vide.")
			else: sample.dispense()
		"seal":
			if sample.vial_closed:
				prep.message("Le flacon est déjà fermé.")
				return true
			lab.gesture.begin(lab,bench.stopper,bench.vial)
	refresh()
	lab.hud.tone(611,0.12)
	return true

func take_tip() -> void:
	if sample.tip or bench.loose.visible:
		prep.message("Un cône est déjà sorti. Éjecte le cône usagé au rebut.")
		return
	prep.hide_item(bench.loose,false)
	bench.loose.position = bench.tips.position+Vector3.UP*0.25
	lab.pick_up(bench.loose,lab.aim_position())

func attach_tip() -> void:
	if lab.left==bench.loose: lab.swap_hands()
	if lab.held!=bench.loose or lab.left!=bench.pipette: return
	lab.drop()
	prep.hide_item(bench.loose,true)
	sample.tip = true
	sample.tip_dirt += sample.loose_dirt
	sample.loose_dirt = 0.0
	lab.swap_hands()
	refresh()
	lab.hud.tone(760,0.12)

func start_pour(kind: String, free: bool) -> void:
	if action!="": return
	free_pour = free
	pour_kind = kind
	action = "pour"
	timer = 0
	volume_step = 0.38 if lab.presenting else 0.18

func transfer() -> void:
	if not prep.batch.recorded: prep.batch.unweighed = true
	sample.add(dest)
	changed = true
	if dest=="solvent":
		if sample.history and sample.history[-1].begins_with("Solvant •"): sample.history.pop_back()
		sample.log_action("Solvant • %.0f mL" % sample.solvent)
	else: sample.log_action("ISTD +1" if dest=="is" else "Sels +1")
	lab.hud.tone(521,0.08,-24)
	refresh()

func release() -> void:
	if action=="mix": sample.log_action("Vortex • %d %%" % int(sample.mixed*100))
	if action=="mix" or (action=="pour" and pour_kind=="solvent" and not free_pour): cancel()

func eject_cap() -> void:
	if tube==rotor_tube or action in ["mix","pour"]: cancel(true)
	prep.capped = false
	sample.release_gas(prep.batch,true)
	var cap: RigidBody3D = lab.storage.supplies.available(prep.w.cap)
	prep.hide_item(cap,false)
	cap.position = tube.to_global(Vector3.UP*0.185)
	cap.reset_physics_interpolation()
	cap.lock_rotation = false
	cap.sleeping = false
	cap.linear_velocity = tube.basis.y*5.2+Vector3.RIGHT.rotated(Vector3.UP,randf()*TAU)*1.6
	cap.angular_velocity = Vector3(12,6,9)
	lab.spray.burst(tube,true)
	lab.hud.tone(88,0.32,-5)
	prep.message("Surpression • bouchon éjecté, prise compromise.")
	prep.refresh()

# Detached tubes still exchange heat and release gas. The cleanup station
# belongs to the lab and advances only on the main sample.
var passive := Assay.new()

func tick_other_tubes(dt: float) -> void:
	var stock = lab.storage.supplies
	for body in stock.copies.keys():
		if stock.kinds[stock.copies[body]]!="tube": continue
		var state: Dictionary = stock.states[body]
		var fluid: Dictionary = state.sample
		var cooled := near(body,bench.bath.position+Vector3.UP*0.117)
		passive.temperature = fluid.temperature
		passive.degraded = fluid.degraded
		passive.solvent = fluid.solvent
		passive.removed_ng = fluid.removed_ng
		passive.residual = fluid.residual
		passive.trapped = fluid.trapped
		passive.salts = fluid.salts
		passive.process(dt,cooled,state.batch.tube)
		fluid.temperature = passive.temperature
		fluid.degraded = passive.degraded
		if cooled: bench.bath_text.text = "%.1f °C" % fluid.temperature
		var burst := passive.evolve(dt,state.prep.capped,state.batch.tube)
		fluid.residual = passive.residual
		fluid.trapped = passive.trapped
		if burst:
			var current := tube
			stock.activate(body)
			eject_cap()
			stock.activate(current)

func tick(dt: float) -> void:
	for i in bench.bubbles.size():
		var bubble: Node3D = bench.bubbles[i]
		bubble.visible = sample.residual>0 and not prep.capped
		if bubble.visible:
			var phase := fmod(sample.residual*0.27+i*0.37,1.0)
			bubble.position = Vector3(0.045,0.17-0.18*phase,0).rotated(Vector3.UP,i*2.39)
	var chilled := near(tube,bench.bath.position+Vector3.UP*0.117)
	sample.process(dt,chilled,prep.batch.tube)
	bench.bath_text.text = "%.1f °C" % sample.temperature if chilled else "GLACE"
	bench.cleanup_text.text = ("MIX" if sample.cleanup_time>3 else "SPIN") if sample.cleanup_time>0 else ("%.1f mL" % sample.cleanup_ml if sample.cleanup_ml else "PRÊT")
	tick_other_tubes(dt)
	if sample.evolve(dt,prep.capped,prep.batch.tube): eject_cap()
	if action!="": timer += dt
	match action:
		"pour":
			if not lab.held or dest=="": cancel()
			else:
				var mouth: Vector3 = lab.held.to_global(Vector3.UP*(-0.195 if pour_kind=="is" else 0.20))
				var d := mouth-tube.position
				var caught: bool = not prep.stored and not prep.capped and d.y>0.122 and Vector2(d.x,d.z).length()<0.074
				var fall := maxf(0.0,mouth.y-(tube.position.y+0.086 if caught else prep.deposits.landing.y))
				bench.fluid.visible = timer>=0.15 and fall>0.002
				bench.fluid.scale.y = maxf(0.001,fall)
				bench.fluid.position = mouth-Vector3.UP*fall/2.0
				bench.fluid.material_override.albedo_color = Color(Bench.COLORS[pour_kind])
				if lab.presenting and not caught and timer<1.3:
					volume_step = maxf(volume_step,timer)
					bench.fluid.visible = false
				elif timer>=volume_step:
					volume_step += 1.0/flow if lab.presenting else 0.25
					if caught and (pour_kind!="solvent" or sample.solvent<20):
						transfer()
					else:
						prep.deposits.deposit({"is":0.05,"solvent":0.79,"salt":4.0}[pour_kind],0,pour_kind)
						sample.missed += 1
						sample.log_action("Versement hors tube")
						prep.message("Le jet a manqué l’ouverture.")
					if pour_kind!="solvent" or sample.solvent>=20:
						cancel()
						if pour_kind!="solvent" and lab.presenting: lab.finish_combination()
		"mix":
			if not near(tube,bench.mix_pos()): cancel()
			else:
				tube.linear_velocity = Vector3(cos(timer*51),0,sin(timer*51))*0.31
				sample.vortex(dt,prep.capped)
				refresh()
		"spin":
			bench.rotor.rotation.y += dt*18
			rotor_tube.position = bench.spin_center()+bench.centrifuge.basis*Vector3(0.164,0.146,0).rotated(Vector3.UP,bench.rotor.rotation.y)
			if rotor_tube==tube:
				sample.spin(dt)
				refresh()
			else:
				var stored: Dictionary = lab.storage.supplies.states[rotor_tube].sample
				stored.separated = Assay.spin_progress(stored.solvent,stored.separated,dt)
			if timer>=4.0:
				cancel(true)
				sample.log_action("Centrifugation terminée")
				lab.hud.tone(920,0.33)
	if sample.running:
		sample.analysis += dt
		var runs: Array = last_run.get("runs",[last_run])
		var steps := []
		for i in 3:
			if sample.calibration[i]: steps.append(i)
		var count := steps.size()+runs.size()
		var injection := mini(count-1,int(sample.analysis/1.5))
		var stage: int = steps[injection] if injection<steps.size() else 3
		var run: Dictionary = runs[maxi(0,injection-steps.size())]
		var scale: float = lc.method.volume/5.0
		var heights := [last_run.get("blank",0.0)/60000,0.10*scale*lc.response(),0.30*scale*lc.response(),minf(0.36,run.area/60000.0)]
		bench.caption = "%02d    %s" % [injection+1,["BLANC","ÉTALON 50","ÉTALON 150","V01"][stage]]
		bench.status = "Injection %d / %d    •    %.1f s" % [injection+1,count,sample.analysis]
		if stage==3 and not rack_loaded:
			bench.status = "Position vide"
			bench.peaks(0,0,1)
		else:
			bench.peaks(heights[stage],0.2*scale if stage!=3 else minf(0.34,run.is/50000.0),fmod(sample.analysis,1.5)/1.5,run if stage==3 else {})
		if sample.analysis>=1.5*count:
			sample.running = false
			sample.result = last_run.duplicate(true)
			bench.peaks(heights[3],minf(0.34,last_run.is/50000.0),1,last_run)
			lab.hud.tone(1024,0.43)
			show_report()

func show_report() -> void:
	var r := sample.result
	var value := "%.1f µg/kg" % r.value if r.measurable else "Non quantifiable"
	bench.caption = "V01    /    "+value
	bench.status = "Aire %.0f     •     ISTD %.0f" % [r.area,r.is]

func advice() -> Array:
	if sample.running: return ["09   /   LC-MS/MS","Séquence en cours   •   %.1f s" % sample.analysis]
	if decision!="": return ["COMMANDE TERMINÉE",decision+"   •   {journal} pour continuer"]
	if not sample.result.is_empty():
		var r := sample.result
		return ["RAPPORT   •   %d / 100" % r.score,"Consulte le LIMS puis rends ton avis avec {journal}."]
	if not changed and not prep.batch.submitted and (not prep.batch.recorded or not prep.capped): return []
	if not changed and not prep.batch.submitted:
		return ["06   /   V01","LIMS à droite pour la fiche, {turn} pour la paillasse d’analyse."]
	if prep.capped and (sample.standard==0 or sample.solvent<9.99 or not sample.salts) and not sample.mixed:
		return ["06   /   EXTRACTION","Pose V01 sur le socle vert puis clique sur le bouchon bleu."]
	if sample.standard==0:
		if tube not in [lab.left,lab.held] and not near(tube,bench.stand.position+Vector3.UP*0.034): return ["06   /   EXTRACTION","Porte V01 au socle vert. {turn} pour faire demi-tour."]
		return ["06   /   EXTRACTION","Ouvre V01. Ajoute 50 µL avec la pipette ISTD rose."]
	if sample.cleanup_ml==0 and sample.delivered<10 and sample.tip_ml==0 and sample.vial_ml==0:
		return ["06   /   SOLVANT     •     %.0f mL" % sample.solvent,"Verse l’ACN au bouchon bleu sur V01. Relâche à 10 mL."]
	if not sample.salts: return ["06   /   EXTRACTION","Ajoute le sachet de sels orange."]
	if not prep.capped and sample.mixed<0.99: return ["07   /   FERMETURE","Prends le bouchon bleu. Vise V01 puis {place}."]
	if sample.mixed<0.99: return ["07   /   VORTEX","Rebouche V01. Pose-le sur le vortex et maintiens MIX."]
	if turning: return ["07   /   CENTRIFUGATION","Rotor en mouvement   •   %d %%" % int(sample.separated*100)]
	if sample.separated<0.99 and near(tube,spin_slot()):
		return ["07   /   CENTRIFUGATION","Appuie sur SPIN et attends l’arrêt." if lid else "Appuie sur CAPOT pour verrouiller le rotor."]
	if sample.separated<0.99: return ["07   /   CENTRIFUGATION","Pose V01 dans le rotor, puis CAPOT et SPIN."]
	if sample.vial_ml==0:
		if lid and near(tube,spin_slot()): return ["08   /   TRANSFERT","Appuie sur CAPOT, puis débouche le tube."]
		if prep.capped: return ["08   /   TRANSFERT","Prends V01 par le corps, pose-le au socle et retire le bouchon."]
		if not sample.tip:
			if lab.combination_tool()==bench.loose: return ["08   /   CÔNE","{present} pour emboîter le cône sur la pipette."]
			if lab.held==bench.pipette: return ["08   /   CÔNE","{swap} pour tenir la pipette à gauche."]
			if lab.left==bench.pipette: return ["08   /   CÔNE","Vise les cônes jaunes et appuie sur {interact}."]
			return ["08   /   TRANSFERT","Prends la micropipette blanche à côté des cônes."]
		if sample.cleanup_ml>0 and sample.used and not sample.tip_ml: return ["08   /   PURIFICATION","Éjecte le cône au rebut puis monte un cône neuf."]
		if sample.cleanup_ml>0 and not sample.tip_ml: return ["08   /   PURIFICATION","Après SPIN, prélève sur le module d-SPE à gauche du broyeur."]
		if sample.tip_ml==0: return ["08   /   TRANSFERT","Ouvre V01 et vise la phase haute pour aspirer."]
		if sample.tip_dirt>0.15: return ["08   /   PURIFICATION","Extrait chargé • dépose-le sur d-SPE à gauche du broyeur."]
		return ["08   /   TRANSFERT","Distribue le liquide dans le petit flacon LC."]
	if not sample.vial_closed: return ["08   /   FLACON","Pose la capsule rouge sur le flacon LC."]
	if near(bench.vial,Bench.RACK): return ["09   /   LC-MS/MS","Prends BL, 50 et 150 dans le placard sous l’écran. Charge le portoir puis appuie sur RUN."]
	return ["09   /   LC-MS/MS","Dépose le flacon dans le rack bleu puis lance RUN."]

func decide(accept: bool) -> void:
	if sample.result.is_empty() or decision!="": return
	var r := sample.result
	var correct: bool = accept==r.accepted
	var points := roundi(r.score*0.8)+(20 if correct else 0)
	decision = ("Transmission" if accept else "Reprise") + (" justifiée" if correct else " à revoir")
	decision += "    •    %d / 100" % points
	if lab.reception.legacy: return
	var key := str(prep.batch.lot)
	var best: int = stats.get_value("best",key,0)
	stats.set_value("best",key,maxi(best,points))
	stats.set_value("last",key,decision)
	if get_tree().current_scene==lab: stats.save(PROFILE)

func journal_text() -> String:
	var b = prep.batch
	var rows := PackedStringArray()
	rows.append_array(lab.reception.journal())
	if lab.reception.active<0 and sample.result.is_empty():
		rows.append("Contrôle le scellé, relève la température et scanne le bon ou le sachet.")
		rows.append("Imprime et colle l’étiquette avant d’ouvrir le sachet au laboratoire.")
		return "\n".join(rows)
	var client: String = lab.reception.CLIENTS[b.lot]
	rows.append("Commande %02d    /    %s" % [b.lot+1,client])
	rows.append("Meilleur score     %d / 100" % int(stats.get_value("best",str(b.lot),0)))
	rows.append("Échantillon V01    •    %s" % ("enregistré" if b.received else "sans bon"))
	rows.append("V01   •   %.1f °C     Pression %.2f bar     Matrice flacon %.2f" % [sample.temperature,sample.pressure(b.tube),sample.vial_dirt])
	rows.append("Prise d’essai    •    "+b.weighing_label())
	rows.append("ISTD × %d     Solvant restant %.1f mL     Sels × %d     Flacon %.1f mL" % [sample.standard,sample.solvent,sample.salts,sample.vial_ml])
	if sample.result.is_empty():
		rows.append("")
		rows.append("Repères pour le lot de pommes")
		rows.append("1    Enregistrer, couper, broyer les trois fruits et peser 10 g nets.")
		rows.append("2    V01 ouvert, une dose d’ISTD, 10 mL de solvant et une de sels.")
		rows.append("3    Après dégazage, refermer, agiter au vortex puis séparer en centrifugeuse.")
		rows.append("4    Prélever 1 mL en haut, remplir et fermer le flacon LC.")
		rows.append("5    Charger V01 et lancer RUN. Les références sont déjà en place.")
	else:
		var r := sample.result
		rows.append("")
		rows.append("Mesure    %s    •    Référence du lot    %.1f µg/kg" % ["%.1f µg/kg" % r.value if r.measurable else "non quantifiable",r.reference])
		rows.append("Aires    Marqueur %.0f     ISTD %.0f     •     Qualité %d / 100" % [r.area,r.is,r.score])
		if r.get("runs",[]).size()>1:
			rows.append("Injections V01 • moyenne de %d répétitions" % r.runs.size())
			for i in r.runs.size():
				var run: Dictionary = r.runs[i]
				rows.append("   %02d   •   " % (i+1)+("%.2f µg/kg" % run.value if run.measurable else "Non quantifiable"))
		if r.has("method"):
			rows.append("MRM %.1f vers %.1f   •   %.0f V   •   %.0f µL" % [r.method.q1,r.method.q3,r.method.energy,r.method.volume])
			rows.append("Rétention simulée %.1f s   •   Aire de confirmation %.1f   •   Blanc %.1f" % [r.rt,r.qualifier,r.blank])
		for flag in r.flags: rows.append("•   "+str(flag))
		if "Réception tardive" in r.flags or "Lot non enregistré" in r.flags:
			rows.append("La réception atteste l’identité du lot. Elle ne modifie pas le signal.")
		if "Lot incomplet" in r.flags or "Broyage partiel" in r.flags:
			rows.append("Les pommes ont des teneurs différentes. La prise peut être biaisée.")
		if "Interface aspirée" in r.flags:
			rows.append("Un prélèvement trop profond entraîne de la matrice dans le flacon.")
		if "Étalon tardif" in r.flags:
			rows.append("Un étalon ajouté après coup ne subit pas les pertes précédentes.")
		if not r.measurable:
			rows.append("Vérifie le signal ISTD, les étalons et le volume du flacon V01.")
		if r.flags.is_empty(): rows.append("Aucun écart identifié.")
		rows.append(decision if decision!="" else "Faut-il rendre le résultat ou demander une reprise ?")
	rows.append("")
	rows.append("Gestes")
	rows.append("Molette ou {up} / {down} pour régler la hauteur. {lower} abaisse.")
	rows.append("{drop} lâche en mouvement. {interact} abaisse la lame. Maj + molette la tourne.")
	rows.append("{pour} incline le flacon librement. Maj + molette règle la pipette.")
	rows.append("{hints} masque les consignes. {turn} fait demi-tour. Échap permet de sauver.")
	if sample.history:
		rows.append("")
		rows.append("Historique des opérations")
		for entry in sample.history: rows.append("   "+entry)
	return "\n".join(rows)
