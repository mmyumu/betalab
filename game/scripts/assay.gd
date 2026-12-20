extends RefCounted

# Virtual instrument. Amounts follow the sample into the tip and vial.
# Coefficients and peaks are game parameters, not a validated method.
const STANDARD_NG := 1000.0
const STANDARDS := [0.0,50.0,150.0]
var solvent := 0.0
var delivered := 0
var missed := 0
var calibration: Array[bool] = [true,true,true]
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

func vortex(dt: float, sealed: bool) -> void:
	separated = 0
	if not sealed and solvent>0:
		var lost := minf(solvent,dt*0.9)
		leakage += lost
		solvent -= lost
		waste_ml += lost
	if solvent>0: mixed = minf(1,mixed+dt/2.5)

func spin(dt: float) -> void:
	if solvent>0: separated = minf(1,separated+dt/4.0)

func eject() -> void:
	waste_ml += tip_ml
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
	used = true
	deep = deep or bottom
	var loss := clampf(1.0-leakage/10.0,0.0,1.0)
	var recovery := (0.25+mixed*0.75)*(1.0 if salts==1 else 0.63)*loss
	var matrix := (0.62+0.38*separated)*(0.48 if bottom else 1.0)
	var fraction := tip_ml/solvent
	# A shared recovery cancels in the ratio. An internal standard added
	# after extraction cannot correct prior loss or poor homogenization.
	tip_ng = maxf(0,b.tube_ng*recovery-removed_ng)*fraction*matrix
	tip_is = maxf(0,standard*STANDARD_NG*(1.0 if late_standard else recovery)-removed_is)*fraction
	removed_ng += tip_ng
	removed_is += tip_is
	solvent -= tip_ml
	log_action("Prélèvement %.1f mL" % tip_ml)

func dispense() -> void:
	if vial_closed or tip_ml<=0: return
	var ratio := clampf((2.0-vial_ml)/tip_ml,0,1)
	vial_ml += tip_ml*ratio
	vial_ng += tip_ng*ratio
	vial_is += tip_is*ratio
	tip_ml *= 1-ratio
	tip_ng *= 1-ratio
	tip_is *= 1-ratio
	log_action("Flacon %.1f mL" % vial_ml)

func clear_vial() -> void:
	waste_ml += vial_ml
	vial_ml = 0
	vial_ng = 0
	vial_is = 0

func start() -> void:
	running = true
	analysis = 0
	result = {}

func integrate(b, in_rack: bool) -> Dictionary:
	var flags: Array[String] = []
	flags.append_array(b.intake_flags)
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
	if leakage>0: flags.append("Perte au vortex")
	if deep: flags.append("Interface aspirée")
	if dirty: flags.append("Cône réutilisé")
	if not in_rack: flags.append("Position vide")
	if not vial_closed: flags.append("Flacon ouvert")
	if vial_ml<0.5: flags.append("Volume insuffisant")
	var measurable := calibration[1] and calibration[2] and in_rack and vial_ml>=0.5 and vial_is>0.0001
	var area := 0.0
	var ref := 0.0
	if in_rack and vial_ml>0:
		area = 120.0*vial_ng/vial_ml
		ref = 100.0*vial_is/vial_ml
	# Linear response against the two reference solutions and the blank.
	var slope := (1.80-0.60)/(STANDARDS[2]-STANDARDS[1])
	var value := 0.0
	if measurable:
		value = area/ref/slope*10.0/maxf(1,b.weighed if b.recorded else 10)
	var error: float = absf(value-b.expected())/b.expected()
	var score := 0 if not measurable else maxi(0,100-roundi(error*100)-flags.size()*8)
	return {"value":value,"reference":b.expected(),"measurable":measurable,"flags":flags,
		"score":score,"area":area,"is":ref,"lot":b.lot,"accepted":measurable and flags.is_empty() and error<0.1}
