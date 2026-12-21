extends RefCounted

# Virtual instrument. Amounts follow the sample into the tip and vial.
# Coefficients and peaks are game parameters, not a validated method.
const STANDARD_NG := 1000.0
const STANDARDS := [0.0,50.0,150.0]
# Accelerated game clock. Gas inventory in simulated mL at ambient pressure.
var cleanup_ml := 0.0
var cleanup_ng := 0.0
var cleanup_is := 0.0
var cleanup_dirt := 0.0
var cleanup_time := 0.0
var temperature := 21.0
var degraded := 0.0
var cold := false
var residual := 0.0
var trapped := 0.0
var popped := false
var splashed := false
var vent_loss := 0.0
var contact_dirt := 0.0
var loose_dirt := 0.0
var tip_dirt := 0.0
var vial_dirt := 0.0
var solvent := 0.0
var delivered := 0
var missed := 0
var calibration: Array[bool] = [false,false,false]
var sampled_early := false
var salts := 0
var standard := 0
var mixed := 0.0
var separated := 0.0
var late_standard := false
var leakage := 0.0
var wet := false
var tip := false
var used := false
var dirty := false
var deep := false
var tip_ml := 0.0
var tip_ng := 0.0
var tip_is := 0.0
var vial_ml := 0.0
var vial_ng := 0.0
var vial_is := 0.0
var removed_ng := 0.0
var removed_is := 0.0
var waste_ml := 0.0
var vial_closed := false
var analysis := 0.0
var running := false
var result := {}
var history: Array[String] = []

func log_action(words: String) -> void:
	history.append(words)
	if history.size()>60: history.pop_front()

func add(kind: String) -> void:
	match kind:
		"solvent":
			if solvent>=20: return
			solvent += 1
			delivered += 1
		"is":
			if mixed>0: late_standard = true
			standard += 1
		"salt": salts += 1
	wet = true
	mixed = 0
	separated = 0

func pressure(grams: int) -> float:
	return 1.0+trapped/maxf(5.0,50.0-grams-solvent-salts*2.0)

func evolve(dt: float, sealed: bool, grams: int) -> bool:
	var gas := minf(residual,dt*6.0)
	residual -= gas
	if sealed: trapped += gas
	return pressure(grams)>=1.65

func release_gas(b, violent: bool) -> void:
	var excess := pressure(b.tube)-1.0
	trapped = 0
	if excess<0.08: return
	popped = popped or violent
	var fraction := minf(0.32,excess*(0.38 if violent else 0.16))
	var grams := mini(b.tube,roundi(b.tube*fraction))
	var ng: float = maxf(0,b.tube_ng-removed_ng)*grams/maxi(1,b.tube)
	b.tube -= grams
	b.tube_ng -= ng
	b.discarded += grams
	b.discarded_ng += ng
	var ml := solvent*fraction
	removed_is += maxf(0,standard*STANDARD_NG-removed_is)*fraction
	solvent -= ml
	waste_ml += ml
	vent_loss += grams+ml*0.79
	mixed = minf(mixed,0.25 if violent else 0.55)
	separated = 0
	log_action(("Éjection" if violent else "Décompression")+" • perte %d g et %.2f mL" % [grams,ml])

func process(dt: float, cooled: bool, grams: int) -> void:
	temperature = lerpf(temperature,3.0 if cooled else 21.0,1.0-exp(-dt*(0.24 if cooled else 0.035)))
	if grams and solvent==0 and removed_ng==0:
		degraded = minf(0.6,degraded+dt*maxf(0,temperature-12.0)*0.000018)
	if cleanup_time>0:
		cleanup_time = maxf(0,cleanup_time-dt)
		if cleanup_time==0:
			cleanup_ng *= 0.96
			cleanup_is *= 0.96
			cleanup_dirt *= 0.12
			log_action("d-SPE • séparation terminée")

func purify(volume: float) -> void:
	if not tip or cleanup_time>0: return
	if cleanup_ml<=0 and tip_ml>0:
		cleanup_ml = tip_ml
		cleanup_ng = tip_ng
		cleanup_is = tip_is
		cleanup_dirt = tip_dirt
		tip_ml = 0
		tip_ng = 0
		tip_is = 0
		tip_dirt = 0
		cleanup_time = 5.0
		log_action("d-SPE • agitation puis centrifugation")
	elif cleanup_ml>0 and tip_ml<=0:
		tip_ml = minf(volume,cleanup_ml)
		var fraction := tip_ml/cleanup_ml
		tip_ng = cleanup_ng*fraction
		tip_is = cleanup_is*fraction
		tip_dirt += cleanup_dirt*fraction
		if used:
			dirty = true
			tip_dirt += 0.18
		used = true
		cleanup_ml -= tip_ml
		cleanup_ng -= tip_ng
		cleanup_is -= tip_is
		cleanup_dirt -= cleanup_dirt*fraction
		log_action("Prélèvement après purification")

func vortex(dt: float, sealed: bool) -> void:
	separated = 0
	if not sealed and solvent>0:
		var lost := minf(solvent,dt*0.9)
		leakage += lost
		solvent -= lost
		waste_ml += lost
	if solvent>0: mixed = minf(1,mixed+dt/2.5)

static func spin_progress(volume: float, progress: float, dt: float) -> float:
	return minf(1,progress+dt/4.0) if volume>0 else progress

func spin(dt: float) -> void:
	separated = spin_progress(solvent,separated,dt)

func eject() -> void:
	waste_ml += tip_ml
	tip_dirt = 0
	tip = false
	used = false
	tip_ml = 0
	tip_ng = 0
	tip_is = 0

func aspirate(b, volume: float, bottom: bool) -> void:
	if not tip or tip_ml>0 or solvent<=0: return
	tip_ml = minf(solvent,volume)
	sampled_early = sampled_early or mixed<0.99 or separated<0.99
	dirty = dirty or used
	tip_dirt += contact_dirt*tip_ml+(0.18 if used else 0.0)+(0.55 if bottom else 0.0)+(0.28 if b.recovered else 0.0)+0.4*(1.0-separated)
	used = true
	deep = deep or bottom
	var loss := clampf(1.0-leakage/10.0,0.0,1.0)
	var recovery := (0.25+mixed*0.75)*(1.0 if salts==1 else 0.63)*loss
	var matrix := (0.62+0.38*separated)*(0.48 if bottom else 1.0)
	var fraction := tip_ml/solvent
	# A shared recovery cancels in the ratio. An internal standard added
	# after extraction cannot correct prior loss or poor homogenization.
	tip_ng = maxf(0,b.tube_ng*(1.0-degraded)*recovery-removed_ng)*fraction*matrix
	tip_is = maxf(0,standard*STANDARD_NG*(1.0 if late_standard else recovery)-removed_is)*fraction
	removed_ng += tip_ng
	removed_is += tip_is
	solvent -= tip_ml
	log_action("Prélèvement %.1f mL" % tip_ml)

func dispense() -> void:
	if vial_closed or tip_ml<=0: return
	var ratio := clampf((2.0-vial_ml)/tip_ml,0,1)
	vial_ml += tip_ml*ratio
	vial_dirt += tip_dirt*ratio
	tip_dirt *= 1-ratio
	vial_ng += tip_ng*ratio
	vial_is += tip_is*ratio
	tip_ml *= 1-ratio
	tip_ng *= 1-ratio
	tip_is *= 1-ratio
	log_action("Flacon %.1f mL" % vial_ml)

func clear_vial() -> void:
	waste_ml += vial_ml
	vial_dirt = 0
	vial_ml = 0
	vial_ng = 0
	vial_is = 0

func start() -> void:
	running = true
	analysis = 0
	result = {}

func integrate(b, in_rack: bool, factor := 1.0, gain := 1.0, carry := 0.0, extra: Array[String] = []) -> Dictionary:
	var flags: Array[String] = []
	flags.append_array(b.intake_flags)
	flags.append_array(extra)
	if not b.received: flags.append("Lot non enregistré")
	elif b.early: flags.append("Réception tardive")
	if b.recovered: flags.append("Broyat récupéré hors récipient")
	if b.bare: flags.append("Découpe hors planche")
	if b.incomplete or b.loaded_mass()<562: flags.append("Lot incomplet")
	if b.uneven: flags.append("Broyage partiel")
	if not b.recorded or b.unweighed: flags.append("Masse non vérifiée")
	if b.recorded and b.weighed!=b.TARGET: flags.append("Prise de %d g" % b.weighed)
	if delivered!=10: flags.append("Solvant • %d mL" % delivered)
	if missed: flags.append("Versement hors tube")
	if sampled_early: flags.append("Prélèvement prématuré")
	if not calibration[0]: flags.append("Blanc absent")
	if not calibration[1] or not calibration[2]: flags.append("Étalonnage incomplet")
	if standard!=1: flags.append("Étalon interne × %d" % standard)
	if late_standard: flags.append("Étalon tardif")
	if salts!=1: flags.append("Sels × %d" % salts)
	if mixed<0.99: flags.append("Agitation incomplète")
	if separated<0.99: flags.append("Séparation incomplète")
	if degraded>0.05: flags.append("Dégradation thermique du marqueur")
	if popped: flags.append("Bouchon éjecté")
	if splashed: flags.append("Blouse souillée")
	if vent_loss>0: flags.append("Perte par décompression • %.2f g" % vent_loss)
	if contact_dirt>0: flags.append("Contact avec du matériel souillé")
	if vial_dirt>0.001: flags.append("Matrice dans le flacon")
	if leakage>0: flags.append("Perte au vortex")
	if deep: flags.append("Interface aspirée")
	if dirty: flags.append("Cône réutilisé")
	if not in_rack: flags.append("Position vide")
	if not vial_closed: flags.append("Flacon ouvert")
	if vial_ml<0.5: flags.append("Volume insuffisant")
	var measurable := factor>=0.05 and calibration[1] and calibration[2] and in_rack and vial_ml>=0.5 and vial_is>0.0001
	var area := 0.0
	var ref := 0.0
	if in_rack and vial_ml>0:
		# Co-extractives suppress both channels, with imperfect compensation.
		var load := vial_dirt/vial_ml
		area = gain*factor*(120.0*vial_ng/vial_ml/(1.0+load)+carry)
		ref = gain*100.0*vial_is/vial_ml/(1.0+0.78*load)
	# Linear response against the two reference solutions and the blank.
	var slope := factor*(1.80-0.60)/(STANDARDS[2]-STANDARDS[1])
	var value := 0.0
	if measurable:
		value = area/ref/slope*10.0/maxf(1,b.weighed if b.recorded else 10)
	var error: float = absf(value-b.expected())/b.expected()
	var score := 0 if not measurable else maxi(0,100-roundi(error*100)-flags.size()*8)
	return {"value":value,"reference":b.expected(),"measurable":measurable,"flags":flags,
		"score":score,"area":area,"is":ref,"lot":b.lot,"accepted":measurable and flags.is_empty() and error<0.1}
