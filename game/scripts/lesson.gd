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
