extends RefCounted

# Feedback follows what is actually on the pan, even if the player
# removes the container after taring, or tares a loaded container.
static func describe(scale_node, bowl: RigidBody3D) -> Array:
	var load_items: Array = scale_node.load_items
	if scale_node.steady < 0.32:
		return ["PESÉE   /   EN COURS", "Attends que la masse se stabilise."]
	if scale_node.tare and not scale_node.tared_bowl:
		return ["TARE À CORRIGER", "Retire les fruits et tare la coupelle vide."]
	if not bowl in load_items:
		if scale_node.tare and not load_items:
			return ["TARE MÉMORISÉE   /   −%d g" % scale_node.tare, "Replace la coupelle sur le plateau."]
		if load_items:
			return ["PESÉE DIRECTE   /   %d g" % scale_node.gross, "Essaie maintenant avec la coupelle vide."]
		return ["01   /   LE RÉCIPIENT", "Pose la coupelle sur la balance."]
	if not scale_node.tared_bowl:
		if load_items.size()>1:
			return ["MASSE BRUTE   /   %d g" % scale_node.gross, "Retire les pommes avant de tarer."]
		return ["02   /   COUPELLE VIDE   •   %d g" % scale_node.gross, "Appuie sur TARE pour soustraire la coupelle."]
	if not scale_node.successful(bowl):
		return ["03   /   MASSE NETTE", "Place une pomme dans la coupelle."]
	return ["PESÉE RÉUSSIE   /   %d FRUIT%s" % [load_items.size()-1, "S" if load_items.size()>2 else ""],
		"%d g brut − %d g de tare = %d g net" % [scale_node.gross,scale_node.tare,scale_node.gross-scale_node.tare]]

static func detail(lab, stage: String) -> String:
	var p = lab.prep
	var r = lab.reception
	if stage.begins_with("01"):
		if lab.held in r.forms:
			return "Ctrl pour te baisser, {interact} pour ouvrir ARCHIVES puis {place} sur le classeur."
		if lab.held==r.meter: return "{use} sur le sachet pour mesurer. Repose le thermomètre avec {place}."
		if lab.held==r.gun: return "Après le bip, repose le lecteur. Imprime au poste à droite de la balance."
		if lab.held in r.bags: return "Garde le sachet entier jusqu’au plateau. {interact} sur le sachet posé pour l’ouvrir."
		if r.selected<0: return "Pour peser le colis, prends-le par la face avant et pose-le sur la balance à droite."
		return "Contrôle le scellé et la température avant le scan. Vérifie que le numéro R correspond au lot."
	if stage.begins_with("02"):
		if lab.held==p.w.knife: return "Centre le trait sur le fruit. Maj + molette oriente la lame. Recoupe les gros morceaux."
		return "{use} pour prendre, {place} pour déposer. Charge les trois fruits pour représenter le lot."
	if stage.begins_with("03"):
		return "Option CRYO avant MIX pour broyer à froid. Attends 100 % pour homogénéiser la prise."
	if stage.begins_with("04"):
		return "Le bouton jaune TARE remet la lecture à zéro. Laisse seulement le tube vide et ouvert sur le plateau."
	if stage.begins_with("05"):
		return "Une spatule contient 6 g. Procède en deux fois. Une spatule vide reprend 1 g dans V01."
	if stage.begins_with("06"):
		if not p.batch.submitted: return "Dans Préparation, valide la fiche avec Entrée. Échap pour revenir au labo."
		if p.w.tube in [lab.held,lab.left]:
			return "{present} avec les sels ou l’ISTD pour une dose. ACN • maintiens {present} et {use}, molette pour le débit."
		return "{turn} vers les réactifs. Prends V01 et le réactif, un dans chaque main. {present} pour les utiliser ensemble."
	if stage.begins_with("07"):
		return "MIX jusqu’à 100 %, puis {place} dans le rotor ouvert. Attends la séparation complète des phases."
	if stage.begins_with("08"):
		return "Maj + molette règle 1 mL. {use} dans la couche haute, puis dans le flacon LC. Évite le dépôt."
	if stage.begins_with("09"):
		return "Baisse-toi avec Ctrl. Ouvre le placard marqué LC sous l’écran et pose chaque flacon sur le portoir."
	if stage.begins_with("RAPPORT"):
		return "Vérifie les écarts et l’ISTD. Demande une reprise si le signal ou la traçabilité est compromis."
	return ""
