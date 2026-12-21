# Betalab · Le verger

Premier atelier du jeu Godot 4.8. La scène est autonome et ne demande ni connexion ni serveur.

## Démarrer

Sous Windows, extraire intégralement l’archive et double-cliquer sur `Jouer.bat`. Le moteur Windows 64 bits est inclus dans l’archive. Sous Linux, depuis le dossier `game/`, exécuter `./play.sh`.

Dans un nouveau clone du dépôt, les binaires locaux ne sont pas versionnés. Avec Godot 4.8 installé, ouvrir `game/project.godot` et appuyer sur F5, ou lancer `godot --path game` depuis la racine.

## Tutoriel et jeu libre

Le tutoriel démarre automatiquement. **Échap → Mode tutoriel** passe en mode libre sans remettre la partie à zéro. Le bouton inverse rétablit les conseils. Les alertes restent actives en mode libre. Avant d’ouvrir un colis, les mains libres, **Échap → Exercice libre • Tube froid** permet en mode libre de démarrer avec V01 ouvert en cours de dégazage. **Échap → Recommencer la partie** demande confirmation avant de réinitialiser les trois arrivages et le laboratoire.

Voir le [rapport de comparaison avec le simulateur web](RAPPORT.md) pour les ajouts, les limites et les essais.

## Jouer librement

L’objectif de la première commande est de rendre une teneur en marqueur fictif pour un lot de trois pommes. Le laboratoire reste accessible dans l’ordre que tu choisis. Tu peux couper un fruit avant sa réception, ne broyer qu’une partie du lot, commencer par le tube, lancer une séquence vide ou recommencer une mesure. Les écarts apparaissent dans le carnet.

| Commande | Geste |
| --- | --- |
| ZQSD ou WASD, Maj | Marcher, maintenir Maj pour sprinter |
| Clic droit | Poser un objet, déposer un fruit dans le broyeur, remettre un bouchon |
| Clic droit maintenu + souris | Monter ou descendre la main par un mouvement vertical, tourner par un mouvement horizontal. Maj permet de basculer un fruit. Relâcher pour le garder en main |
| F | Faire demi-tour vers l’autre paillasse |
| Clic gauche | Prendre ou utiliser un objet avec la main droite |
| E | Interagir avec la cible (porte, tiroir, bouton…) avec une main libre |
| X | Échanger les objets des deux mains, même si une main est vide |
| C | Action en main selon les objets tenus. Maintenir pour présenter un récipient ou doser le solvant |
| Ctrl maintenu | S’accroupir et marcher à petits pas. Relâcher pour se relever. |
| Molette, Page haut / bas | Régler la hauteur de la main au-dessus du support |
| Espace maintenu | Descendre doucement. Relâcher près du support puis faire un clic droit pour poser. |
| G | Lâcher immédiatement avec la vitesse de la main |
| Maj + molette | Tourner la lame ou régler la micropipette entre 0,1 et 1 mL |
| V maintenu | Incliner librement un flacon. Le jet peut manquer le tube. |
| J | Ouvrir le carnet, voir les opérations et rendre le résultat |
| H | Afficher ou masquer la consigne |
| Échap | Pause, sauvegarde locale, chargement, options ou sortie |
| M | Couper ou remettre le son |

### Personnaliser les commandes

Dans **Échap → Commandes** ou **F2 → Commandes**, sélectionne le bouton d’une action et appuie sur la touche ou le bouton de souris voulu. Échap annule la saisie. Si une touche est déjà attribuée, choisis-en une autre. Le jeu enregistre les changements immédiatement dans `user://controls.cfg`, indépendamment de la sauvegarde de la partie. **Réinitialiser les touches** rétablit les commandes du tableau.

Les directions par défaut acceptent aussi WASD et les flèches. Quand tu modifies une direction, seule la nouvelle touche lui est affectée. Les raccourcis d’affichage F2 à F6 et F11, Échap, Ctrl, Alt, la touche système et la molette restent réservés. Maj + molette reste disponible même si tu modifies le sprint.

### Travailler à deux mains

**C fonctionne dans les deux sens** pour toutes les paires compatibles. Prends un objet, appuie sur X puis prends le second. Par exemple, prends le tube ouvert et le solvant dans l’ordre de ton choix. Maintiens C pour présenter le tube sous le flacon, puis maintiens le clic gauche pour verser. Relâche le clic pour arrêter le débit, puis C pour retrouver la position initiale des deux objets. En présentation de l’ACN, la molette règle le débit de 1 à 8 mL/s. Tu peux aussi présenter le tube à la spatule, à la micropipette ou à son bouchon, et le flacon LC à la micropipette ou à sa capsule.

Une pression sur C suffit pour verser une dose de sels ou d’ISTD dans V01 ouvert. Avec un tube ou un flacon LC fermé et une main libre, C dévisse le bouchon et le place dans la main libre. Appuie de nouveau sur C pour le remettre. À la réception, combine le sachet avec le thermomètre, le lecteur ou l’étiquette. C mesure, scanne ou colle. Le lecteur accepte aussi un bon.

La micropipette se pose couchée. Prends-la, appuie sur X, vise le rack jaune, puis appuie sur E et enfin C. La pipette équipée revient à droite. Pour changer le cône, clique sur le bac REBUT avec la pipette.

Le clic droit et G concernent la main droite. Pour poser l’objet de gauche, échange les objets avec X. Les appareils, la planche, la coupelle et les cartons demandent les deux mains libres.

### Réception des colis

Tu démarres devant trois cartons sur un chariot. Le laboratoire est à droite, par le passage entre les deux salles. Le réfrigérateur est derrière toi. Chaque carton contient un bon et un sachet de trois pommes. Tu peux enregistrer et ranger les trois commandes dans l’ordre que tu veux. La ligne V01 traite une préparation à la fois.

1. Prends le carton par sa face avant et pose-le sur la balance à droite. Clique sur le dessus pour l’ouvrir. Tu peux aussi l’ouvrir directement sur le chariot.
2. Prends le bon et lève les yeux pour le lire. Pose-le à part. Clique sur la languette du sachet pour contrôler le scellé.
3. Prends le thermomètre jaune et clique sur le sachet pour relever sa température. Pose le thermomètre. Utilise le lecteur vert sur le code du bon ou du sachet. L’écran du LIMS affiche le dossier sélectionné. Clique sur l’écran pour ouvrir le registre.
4. Clique sur l’imprimante, prends l’étiquette et clique sur le sachet pour la coller. R01 à R03 identifient les arrivages, V01 désigne le tube de préparation.
5. Pour différer la préparation, prends le sachet, ouvre la porte du réfrigérateur avec E et vise une étagère. Clic droit pour ranger, puis referme la porte. Pour commencer, apporte le sachet au laboratoire. Pose-le avec le clic droit sur le plateau vert près de la balance ou sur une paillasse dégagée. Vise le sachet posé et appuie sur E pour l’ouvrir. Le clic gauche sur le corps du sachet permet de le reprendre.

Le carnet J indique le délai avant le premier scan. Une seconde de jeu vaut une demi-minute simulée. La température tend vers 4 °C au froid porte fermée et vers 21 °C ailleurs. Une mesure au-dessus de 12 °C ou une heure simulée d’attente au-dessus de ce seuil avant déballage déclenchent un écart. Ces paramètres sont fictifs. L’état du scellé, les omissions et les erreurs d’identité influencent la décision et le score sans modifier le signal calculé.

L’afficheur sur colonne indique la masse brute en grammes. Dans Réception, clique sur la masse pour confirmer la masse nette après déduction de l’emballage. Les boutons − et + simulent un décalage. Un bon se repose à plat dans son carton ouvert.

Tu peux aussi mesurer un objet ou une surface en le visant avec le thermomètre, ou le tenir dans l’autre main et appuyer sur **C**. Seul un relevé sur le sachet renseigne sa fiche de réception. Le jeu utilise des températures simulées et attribue 21 °C aux surfaces ordinaires.

### Placards, tiroirs et archives

Les tiroirs étiquetés **Découpe**, **Pipettes**, **Flacons / Bouchons** et **Tubes / V01** sont sous la paillasse de préparation. Referme puis rouvre un tiroir pour renouveler les outils dans les emplacements libres. Chaque prise fournit un nouvel exemplaire. Les tubes et flacons neufs sont vides. Les objets déjà sortis conservent leur contenu, leur bouchon ou leur cône, y compris après sauvegarde.

Les trois étagères du réfrigérateur acceptent aussi les fruits, morceaux et outils qui tiennent dans l’espace libre. L’anneau indique le point de dépôt. S’il manque de la place, l’objet reste en main.

Maintiens **Ctrl** pour t’accroupir. Vise la façade et appuie sur **E** pour ouvrir ou fermer le meuble. Avec la main droite libre, le clic gauche fonctionne aussi. Pour fermer un meuble ouvert, tu peux aussi viser l’intérieur vide.

Prends un objet et fais un **clic droit** à l’endroit voulu sur la tablette ou le fond du tiroir. Vise le rebord du tiroir ouvert pour déposer l’objet au milieu. Si l’objet manque de place, décale-le ou choisis un meuble plus grand. Clique directement sur l’objet pour le reprendre.

Après le scan, ouvre **ARCHIVES** sous le comptoir de réception. Avec le bon en main droite, fais un **clic droit sur le classeur**. Pour le consulter, vise les intercalaires avec la main droite vide et appuie sur **E**. La caméra s’approche du classeur. La **molette** ou **← →** font défiler les bons. Le **clic gauche** reprend la feuille affichée. **Échap** ou **clic droit** la laisse dans le classeur.

### Utiliser un poste LIMS

Vise un des trois écrans et appuie sur E ou clique avec la main droite libre. La caméra se rapproche du poste. La simulation continue pendant la consultation. Utilise Q et D ou les flèches gauche et droite pour changer d’onglet. Z et S, les flèches haut et bas et la molette parcourent les dossiers et les listes. Dans Réception, valide un dossier avec E ou Entrée pour passer au bouton d’impression. Valide à nouveau pour imprimer. Le cadre orange indique la cible du clavier. Échap revient à la paillasse.

Le registre permet de sélectionner un dossier et d’imprimer une étiquette après le scan. Dans Préparation, vérifie la pesée et enregistre la fiche du tube rebouché. L’onglet LC-MS/MS suit la séquence lancée sur l’instrument. Contrôle qualité affiche le résultat et les écarts. La décision finale se prend dans le carnet.

### Organiser le laboratoire

Vise le corps d’un appareil et utilise le clic gauche. La silhouette suit le viseur et son contour devient vert si l’espace est libre. Pose avec le clic droit ou annule avec G. Les boutons et couvercles gardent leur action. Les appareils se retournent en passant d’une paillasse à l’autre. La balance doit être déchargée et le tube retiré des supports avant déplacement.

La balance, le broyeur, la centrifugeuse, le vortex, le support V01, les cônes, le bac de rebut et le bac Déchets se déplacent. La chaîne LC-MS/MS et le LIMS restent fixes. La disposition suit les commandes et la sauvegarde. Recommencer la partie rétablit l’installation initiale.

Dans Échap puis Options, choisis le paysage, la saison et le moment de la journée. Les trois sélections se mémorisent immédiatement, indépendamment du moteur de rendu.

### Bac Déchets

Le clic gauche vide la spatule dans le bac. Le clic droit dépose la spatule elle-même. Clique sur la spatule ou sur la paroi du bac pour la reprendre. Retire les objets du bac avant de le déplacer avec les deux mains libres. Si la spatule reste inaccessible, ouvre le tiroir **Découpe** sous la planche.

### Verser et récupérer

Avec la spatule chargée, vise la surface puis maintiens le clic gauche. L’anneau vert indique un récipient disponible, l’orange un dépôt hors cible ou un tube indisponible. Vise le plateau pour peser le broyat directement. Une spatule vide reprend jusqu’à 6 g en cliquant sur un dépôt de broyat. Une récupération hors coupelle laisse une trace dans le rapport. Avec la main vide, clique sur le dépôt pour le nettoyer et l’envoyer aux déchets.

Le jeu additionne la masse des dépôts sur le plateau à la charge de la balance. Les dépôts sur la coupelle et la planche suivent leur support. Ailleurs, ils restent au point visé. Les transferts sont discrets et les traces liquides ne simulent ni ruissellement ni mélange entre résidus. Les réactifs se renouvellent automatiquement. Le sachet et la pipette ISTD représentent à chaque dose un nouveau consommable prêt à l’emploi.

### Travail à froid et purification

Avant de broyer, le bouton CRYO sélectionne le broyage à froid. Chaque transfert de ce broyat dans V01 produit un dégazage simulé. Le compteur, les bulles et la pression indiquent son évolution. Une fermeture anticipée peut faire sauter le bouchon. Clique sur les projections avec la main vide pour les nettoyer. En cas de perte du bouchon, ouvre le tiroir **Flacons / Bouchons**. Les durées et pressions du jeu ne sont pas des consignes de laboratoire.

À gauche du broyeur, le bain de glace refroidit V01. Le pot HDPE au fond de la paillasse près de la balance reçoit le broyat d’une spatule chargée. Une spatule vide permet de le reprendre.

Le transfert direct dans le flacon reste possible. Pour purifier, distribue le prélèvement avec la micropipette dans le module d-SPE derrière la glace. Attends la fin de MIX et SPIN, change de cône et prélève sur le même module.

### Méthode et export

Dans J → Méthode, modifie la transition, la polarité, l’énergie de collision, le temps de mesure, le volume et les répétitions. Référence restaure les réglages de départ dans le formulaire. Appliquer les valide. Rincer réduit la charge de la colonne. L’écran LC-MS/MS permet d’accélérer la séquence. Après RUN et la fin des injections, ouvre **J → Télécharger le ZIP** et choisis le fichier à enregistrer. L’archive contient la méthode de la séquence (`V01.cod.xlsx`), les pesées disponibles (`batch_infos.json`) et un chromatogramme `.mzML.json` par injection de V01. Le bouton **CSV et JSON** conserve les traces et le résumé dans le répertoire utilisateur de Godot.

### Peser les morceaux

Le carnet note la découpe sans indiquer de masse. Pose un morceau seul sur le plateau à zéro ou dans la coupelle préalablement tarée. Dès que la lecture se stabilise, le carnet enregistre la pesée. Pour V01, les 10 g sont une consigne. La masse nette mesurée apparaît après la tare du tube vide et la stabilisation de la balance.

### Ajouter des morceaux en cours de broyage

Dépose les morceaux dans la cuve ouverte. Pour reprendre un morceau encore intact, vise-le et fais un clic gauche. Pour déplacer le broyeur, vise son socle. Le pourcentage indique la part de la masse en cuve déjà broyée. Ajouter un fruit fait donc baisser ce pourcentage, même si la quantité de purée reste identique.

Chaque morceau conserve son avancement. Le broyage peut être interrompu, puis repris avec d’autres fruits. Un fruit intact n’apporte aucun marqueur à la spatule tant qu’il reste solide. La sauvegarde conserve les positions, les formes et la fraction restante de chaque morceau.

### Découper à l’endroit choisi

Le viseur reste au centre. Le curseur libre est réservé aux menus et au carnet. Pour transporter une pomme dans la coupelle, vise le bord de la coupelle et fais un clic gauche.

Attrape un bord de la planche et déplace-la sur la paillasse. Pose la pomme où tu veux. L’anneau indique le point de chute et le nombre de centimètres indique la hauteur restante. Pour limiter le rebond, descends presque au contact avec Espace avant de poser. G permet aussi de laisser tomber le fruit de haut.

Pour aligner un fruit, prends-le avec un clic gauche et vise la planche. Maintiens ensuite le clic droit. La souris fait pivoter l’objet horizontalement sans déplacer la caméra. Sur une pomme entière ou un morceau, un mouvement vertical permet aussi de le basculer. Relâche pour garder l’objet en main. Fais ensuite un clic droit simple pour le poser. Les instruments restent droits et leurs supports peuvent imposer une orientation.

Prends le couteau avec un clic gauche. Le trait sur la planche indique l’axe de la lame. Vise le bord ou le centre du fruit. Un clic gauche donne un seul coup vertical puis la lame remonte. Pour une descente progressive, maintiens E ou utilise la molette ou Espace. La coupe dépend de la position réelle du tranchant. Une coupe décentrée donne deux masses différentes. Pour faire des quartiers, tourne la lame avec Maj + molette et recoupe les morceaux. Pour une tranche fine, coupe près du bord puis parallèlement à la première coupe. Pèse les morceaux pour le vérifier.

### Une façon de terminer la commande

1. **Réception.** Contrôler le colis, enregistrer le lot et ouvrir le sachet sur le plateau du laboratoire. La balance et la coupelle sont également utilisables en exercice libre.
2. **Mélange.** Placer les morceaux dans le broyeur de gauche. Rabattre le couvercle et maintenir MIX jusqu’à 100 %. Rouvrir le couvercle. Un mélange partiel peut donner un prélèvement biaisé.
3. **Prise d’essai.** Reculer pour voir le tiroir vert à droite de la balance. Sortir V01, le poser sur le plateau, retirer le bouchon par le dessus et tarer le tube ouvert, vide et stable. Une spatulée contient jusqu’à 6 g. Maintenir le clic sur le tube pour verser par gramme. Viser 10 g nets. Pour corriger un excès, vider la spatule dans le bac Déchets puis cliquer sur le tube avec la spatule vide pour retirer 1 g. Attendre la stabilisation et la fin du dégazage éventuel, reboucher et consigner la fiche au LIMS.
4. **Extraction simulée.** Emporter V01, faire demi-tour avec F et le poser sur le support vert. Déboucher. Viser l’ouverture avec la micropipette rose préchargée pour ajouter une dose de 50 µL d’ISTD dans le jeu. Maintenir le clic avec le flacon ambré à bouchon bleu pour verser 10 mL d’ACN et relâcher. Ajouter le sachet de sels orange.
5. **Séparation.** Refermer V01 et le poser sur le vortex bleu. Maintenir MIX. Placer ensuite le tube dans le logement vert du rotor. Utiliser CAPOT puis SPIN. À l’arrêt, rouvrir le capot et retirer le bouchon du tube.
6. **Transfert.** Prendre la micropipette puis X, E sur les cônes jaunes et C pour monter le cône. Prélever 1 mL en haut du tube puis cliquer sur le petit flacon LC. Viser trop bas entraîne de la matrice. Le réceptacle REBUT reçoit les cônes usagés et permet de vider un flacon ouvert.
7. **Mesure.** Fermer le flacon avec la capsule rouge et le déposer dans le rack bleu. Le portoir démarre vide. Avec Ctrl, ouvrir le placard LC sous l’écran et prendre les flacons BL, 50 et 150. Les poser sur le portoir. RUN tient compte des flacons présents au lancement. Retirer un flacon pour l’écarter de la série. Observer les deux pics, puis consulter le terminal LIMS sur la première paillasse.
8. **Décision.** Ouvrir J et choisir de transmettre ou de demander une reprise. La qualité de la mesure et le choix final comptent dans le score. Commande suivante libère V01 et conserve les autres arrivages. Après trois lots, une nouvelle livraison commence.

### Ce que mesure le jeu

Les trois pommes pèsent ensemble 562 g. Les portions et les transferts de broyat sont comptabilisés au gramme. Le tranchant divise un volume convexe approchant la silhouette du fruit. La masse est répartie selon le volume à densité uniforme. Chaque morceau doit peser au moins 1 g après arrondi. Chaque morceau tombe dans la cuve avec sa géométrie et se réduit à mesure que sa masse est transformée en purée. La spatule prélève uniquement la fraction broyée. Les sauvegardes antérieures au suivi individuel ne permettent pas de retrouver les différentes durées de broyage. Les concentrations du marqueur fictif varient entre les fruits. Une réception tardive affecte la traçabilité, sans changer directement la chimie. Un lot incomplet, une mauvaise homogénéisation ou un prélèvement à l’interface peuvent modifier la mesure. L’étalon interne corrige des pertes communes. Sans signal de référence exploitable, le rapport indique « non quantifiable ».

Le jeu utilise des paramètres pédagogiques et des signaux synthétiques. Les transferts sont discrétisés, les phases sont calculées et la flottabilité dans le broyat est approximative. Les calibrants sont fournis, les durées sont accélérées et la séparation est schématique. Cette simulation ne constitue pas un protocole de laboratoire. L’inventaire est fixe et certains éléments de décor ne sont pas manipulables.

### Sauvegarde

Échap permet de sauvegarder et de charger une partie locale. Un seul emplacement est disponible. La sauvegarde contient les positions, les masses, les données de l’analyse et l’état du carnet. Les gestes de main sont interrompus par la pause. La centrifugation et l’acquisition reprennent après chargement. Les meilleurs scores sont enregistrés séparément. Une relance du moteur n’ouvre pas automatiquement la sauvegarde.

## Fluidité

Appuyer sur **Échap** puis choisir **Options** ou appuyer sur **F2** pour ouvrir les options et mettre le jeu en pause. Sélectionner **Automatique**, **Vulkan**, **Direct3D 12** (Windows) ou **OpenGL**. Le menu indique quel moteur est actif. Échap ou Annuler revient au menu pause ou à la partie selon le point d’entrée, sans appliquer les changements.

Un changement de moteur nécessite une relance et remet la pesée à zéro. Le bouton **Appliquer et relancer** mémorise le choix pour les deux lanceurs et redémarre le jeu. Si le moteur cible est déjà actif, **Enregistrer** suffit.

En mode automatique, `Jouer.bat` utilise Vulkan en plein écran et `Jouer en fenetre.bat` démarre en Direct3D 12 avec la synchronisation verticale puis passe en fenêtre après la première image. Linux utilise OpenGL par défaut. F11 alterne entre fenêtre et plein écran en conservant le moteur actif.

Si un moteur empêche le démarrage, renommer `renderer.cfg` dans `%APPDATA%\Godot\app_userdata\Betalab · Le verger` sous Windows pour rétablir le mode automatique.

F3 affiche les images par seconde, la durée moyenne et la plus longue durée entre deux images sur la dernière période de mesure.

F5 bascule entre deux modes et mémorise le choix séparément pour chaque moteur de rendu.

- **Réactif** désactive la synchronisation verticale et vise deux calculs par rafraîchissement, entre 120 et 240 i/s. La caméra peut prendre en compte la souris plus souvent. Ce réglage consomme davantage et peut créer des déchirures de l’image.
- **Synchronisé** (par défaut) cale le rendu sur le rafraîchissement de l’écran.

F6 permet de comparer la souris directe et la souris lissée en vue subjective. Le mode lissé, activé par défaut, reporte une partie du déplacement sur l’image suivante pour atténuer les à-coups. Il ajoute environ 4 ms de retard moyen à 60 ou 120 i/s. La sensibilité reste identique et le choix est mémorisé.

F4 alterne entre le mode standard et le mode léger. Le mode léger réduit la résolution 3D et celle des ombres. Sur le web, les ombres directionnelles sont désactivées pour stabiliser l’éclairage du sol. Les commandes, la résolution de l’interface et la simulation physique restent identiques. Le jeu sélectionne automatiquement le mode léger sur les moteurs de rendu logiciel llvmpipe, softpipe et SwiftShader.

## Vérification

Depuis la racine du dépôt avec Godot installé dans le PATH, exécuter `godot --path game --headless --fixed-fps 120 --script res://tests/weigh.gd`. Les essais envoient des événements de souris dans la scène et attendent la réaction des corps physiques.

Pour mesurer le temps de rendu pendant un même mouvement de caméra, lancer `godot --path game --disable-vsync --script res://tests/frames.gd -- --normal`, puis remplacer `--normal` par `--low`.

Pour comparer les modes pendant une rotation simulée, lancer `godot --path game --script res://tests/pacing.gd -- --responsive`, puis remplacer `--responsive` par `--sync`. Ces paramètres ne modifient pas le choix enregistré. Le test mesure les intervalles entre 300 rendus dans Godot. Il ne mesure ni la latence de la souris physique ni les images réellement affichées par le moniteur.

Pour simuler une souris à 125 Hz à vitesse constante, lancer `godot --path game --headless --script res://tests/mouse.gd`. Le test compare la régularité des rotations à 60 et 120 i/s et vérifie l’angle final et l’arrêt.

Pour reproduire la marche latérale au clavier, lancer `godot --path game --script res://tests/walk.gd -- --sync --long`, puis remplacer `--sync` par `--responsive`. Pour le trajet du lanceur en fenêtre, utiliser `godot --path game --rendering-method mobile --rendering-driver d3d12 --script res://tests/walk.gd -- --sync --window`. Ajouter `--sprint` pour reproduire le trajet en sprint. Laisser la fenêtre active. Le test compare sur 1 440 images les intervalles entre rendus et la distance parcourue divisée par la vitesse de marche.


### Parcours de la mission

Depuis le dossier `game/`, le parcours complet se rejoue avec des événements de souris et un repositionnement de la caméra entre les postes.

```sh
./play.sh --headless --fixed-fps 120 --script res://tests/analysis.gd -- --full --excess --resume
./play.sh --headless --fixed-fps 120 --script res://tests/analysis.gd -- --faults
./play.sh --headless --fixed-fps 120 --script res://tests/freedom.gd
./play.sh --headless --fixed-fps 120 --script res://tests/cut.gd
./play.sh --headless --fixed-fps 120 --script res://tests/reception.gd
./play.sh --headless --fixed-fps 120 --script res://tests/hands.gd
```

Le premier test corrige un surdosage, sauvegarde puis recharge en cours de centrifugation et d’acquisition, rend le résultat et démarre un autre lot. Le deuxième manque volontairement le tube et omet l’ISTD. Les troisième et quatrième vérifient notamment la translation de la planche, la hauteur, la coupe hors centre, le bilan du marqueur et les erreurs de préparation. Le cinquième vérifie la réception, la chaîne du froid, les délais et une inversion d’étiquettes. Le dernier vérifie les échanges, la sauvegarde, le versement à deux mains et la prise de la balance.

Les essais `tests/traversal.gd`, `tests/traytest.gd` et `tests/supplies.gd` couvrent les passages entre les pièces, le réfrigérateur, les gestes à deux mains, les positions du portoir et le réapprovisionnement des tiroirs. En fenêtre, `./play.sh --fixed-fps 120 --script res://tests/inspect.gd` enregistre des vues de contrôle dans `/tmp` sous Linux.

## Références de conception

Les volumes du scénario s’inspirent d’un [exemple Agilent sur la pomme](https://www.agilent.com/cs/library/brochures/5990-4977EN.pdf#page=16) et des [kits QuEChERS en sachets](https://www.agilent.com/en/product/sample-preparation/quechers-kits-standards). L’exemple décrit une méthode avec GC/MS. Le jeu reste une adaptation pédagogique avec une chaîne LC-MS/MS et un marqueur fictif.

Pour la silhouette des appareils, les repères sont la [balance de précision](https://www.mt.com/gb/en/home/products/Laboratory_Weighing_Solutions/precision-balances.html), le [broyeur à couteaux](https://www.retsch.com/products/milling/knife-mills/gm-200/), le [vortex](https://documents.thermofisher.com/TFS-Assets/LPD/manuals/Operation%20Manual_Basic%20Vortex%20mixer_20210421.pdf#page=4), la [centrifugeuse de paillasse](https://documents.thermofisher.com/TFS-Assets/LPD/brochures/BRCFGTSCLINICALBENCH%201120%20Clinical-Centrifuge-Guide-ThermoScientific%20Web.pdf#page=10) et la [micropipette à volume réglable](https://www.eppendorf.com/product-media/doc/en/186591/Eppendorf_Liquid-Handling_Operating-manual_Research-plus_Eppendorf-Research-plus.pdf#page=15). Les modules LC et la source externe s’inspirent des [systèmes Agilent](https://www.agilent.com/cs/library/usermanuals/public/G5351-90005_Ultivo_Concepts.pdf#page=8) et de la [série TSQ](https://tools.thermofisher.com/content/sfs/manuals/TSQ_Series_Hardware.pdf#page=36). Les tailles, le rack et les commandes ont été adaptés à la prise en main au viseur.
