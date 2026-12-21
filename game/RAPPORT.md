# Betalab · comparaison du web et du jeu Godot

## Bilan

Le parcours pomme couvre la réception, la prise d’essai, l’extraction, le contrôle du signal et la décision. Le jeu reste autonome. La comparaison porte sur les services et la documentation de l’application web, puis sur l’exécution du jeu Godot. Je n’ai pas rejoué chaque action dans le navigateur ni vérifié une équivalence numérique entre les deux moteurs.

Le parcours complet automatisé, avec correction d’un excès de broyat et reprise de sauvegarde, donne **80,10 µg/kg** pour une référence simulée de **80,33 µg/kg**, sans écart signalé et avec **100/100**. Sans étalon interne, la mesure est non quantifiable. Ces chiffres décrivent le scénario testé.

## Fonctionnalités examinées

Les références web ci-dessous désignent les modules de `web/backend/app/services/domain_services/`, le moteur `physical_simulation_service.py` et les parcours de `web/docs/`.

| Domaine web | État dans Godot et changements | Limite actuelle |
| --- | --- | --- |
| Réception et LIMS | Trois commandes, contrôle du scellé, thermomètre, scan, étiquettes, délais et réfrigérateur existaient. Ajout du scan, de la mesure et de la pose d’étiquette entre les mains. | Trois clients et des lots fixes. Pas de génération arbitraire de commandes. |
| Balance de réception | Ajout du tapis de pesée, de la masse brute du colis ou du sachet, de la correction et de la confirmation du net dans le LIMS. | Détection par position et immobilité. Emballages du scénario prédéfinis. |
| Paillasse, équipements, déchets | Déplacement d’appareils, découpe, broyeur, récupération du broyat et bac physique conservés. Nouveaux rangements, archives et pot HDPE. | Inventaire prédéfini. La place disponible dépend des dimensions des objets et des tablettes. Pas de palette illimitée ni de corbeille universelle. |
| Broyage, glace et pression | CRYO facultatif, température, bain de glace, bulles, accumulation du CO₂ selon le volume libre, décompression, éjection, projections, nettoyage et pertes. | Modèle accéléré de V01. Le pot HDPE sert de réserve ouverte. Le CO₂ résiduel est attribué au transfert de broyat froid. Pas de thermodynamique complète du broyeur. |
| Balance analytique, liquides et spatule | Tare, lecture stable, correction, transferts et dépôts conservés. Débit variable à deux mains et dose unique de sels ou d’ISTD. | Résolution du broyat de 1 g et du versement d’ACN de 1 mL. Réactifs renouvelés automatiquement. |
| Vortex et centrifugation | Mélange, fuite, verrouillage, séparation, prélèvement haut ou bas. V01 doit être fermé pour démarrer la centrifugeuse. | Un seul tube de travail. Le joueur peut encore prélever trop tôt et en constater les conséquences. |
| Pipette et purification | Cône individuel, montage en main, pose horizontale, réutilisation et contamination. Ajout d’une station d-SPE avec agitation et centrifugation automatiques. | La station condense les gestes du second tube. Le transfert direct du parcours simplifié reste disponible. |
| Rack et séquence | Blanc, deux étalons activables, V01, une à cinq injections, prélèvement de volume, accélération et moyenne. | Rack fixe. Pas de chargement de racks entiers, de réordonnancement libre ni de séries multilot simultanées. Les prélèvements de la série sont comptabilisés dès RUN. |
| Méthodes, MRM et exports | Réglage de Q1, Q3, polarité, énergie, temps de mesure et volume. Signal de confirmation, rétention, encrassement, mémoire, rinçage, CSV par série et résumé JSON. | Un marqueur pédagogique et un ISTD. Pas du catalogue multi-analytes, des versions de méthodes ni des formats instrumentaux du web. Le graphe est schématique. Les aires calculées paramètrent les traces synthétiques. |
| Journal, sauvegarde et modes | Tutoriel contextuel, mode libre, exercice sur tube froid et conservation des réglages dans la partie. Les archives de réception suivent les commandes. | Les consommables et outils de préparation sont réinitialisés à la commande suivante. Les taches posées sont sauvegardées, les gouttes en vol et les vitesses instantanées ne le sont pas. |

## Incidents et qualité

Le bouchon est un corps rigide Godot. À l’éjection, les gouttes suivent une trajectoire balistique. Chaque segment est testé contre les collisions de la scène, y compris un volume sur la blouse. Les taches suivent les supports touchés. Les impacts dépendent de la distance et des obstacles. Il n’y a pas de simulation de ruissellement. La masse éjectée est comptée une seule fois dans les pertes, indépendamment du nombre de taches.

La matière entraînée à l’interface, la reprise de broyat hors coupelle, le contact avec la spatule souillée, le réemploi d’un cône et certaines projections peuvent contaminer le prélèvement. La matrice réduit différemment les deux réponses. Le rapport des aires compense les pertes communes, tandis qu’un ajout tardif d’étalon peut laisser un biais. La purification réduit une partie de la matrice et entraîne aussi une perte de récupération. Une erreur d’identité ou une blouse tachée modifie le contrôle qualité sans créer artificiellement du marqueur.

Les incidents sont des mécanismes de jeu. Aucun seuil de pression, délai, réglage instrumental ou coefficient ne doit servir de consigne réelle. Le risque de surpression lié à la sublimation du CO₂ est décrit par [Cornell EHS](https://coop.ehs.cornell.edu/research-safety/chemical-safety/specific-chemical-hazards/cryogenic-material-safety/dry-ice-tip-sheet). La préparation s’inspire du [guide QuEChERS d’Agilent](https://www.agilent.com/cs/library/brochures/gc-ms-ms-pesticide-residue-analysis-reference-guide-5994-7435en-agilent.pdf#page=85). Les choix de modélisation de la matrice s’appuient sur les observations de [Mol et coll. en LC-MS/MS](https://pmc.ncbi.nlm.nih.gov/articles/PMC2117333/). Ces références ne valident pas les paramètres du jeu.

## Rangements dans le décor

Les portes pivotent sur leur charnière et les tiroirs coulissent. Les objets posés sur les tablettes restent dans la scène. Le contenu suit le tiroir pendant son déplacement (0,36 s), puis la physique reprend. La pose vérifie l’encombrement avec des boîtes englobantes, ce qui peut refuser un espace étroit entre deux objets arrondis. Les anciennes sauvegardes conservent les bons classés et replacent le matériel de l’ancien inventaire à son emplacement initial.

Le classeur à soufflets possède trois intercalaires correspondant aux trois commandes. La caméra se rapproche et la feuille sélectionnée sort du classeur. Les autres bons restent masqués. La lecture se déroule dans la scène et le temps continue de passer. Ctrl sert désormais à s’accroupir. La molette et les touches Page haut et Page bas règlent toujours la hauteur de la main.

## Vérifications

Sur Godot 4.8 Linux, 24 scripts de test ont été exécutés, plus les variantes avec défauts et avec mission complète, excès et rechargement. Les nouveaux tests couvrent les mains et archives (`atelier.gd`), la pose accroupie, les portes, la lecture des bons et la récupération après sauvegarde (`storage.gd`), la pression (`practice.gd`), la réponse analytique (`chemistry.gd`), les équipements (`equipment.gd`) et le LIMS (`sequence.gd`). Les tests comparent notamment les volumes, la conservation de matière, les aires, le biais, la dégradation et les décisions.

Contrôles en fenêtre sous Linux avec rendu logiciel OpenGL. Inspection du mur derrière les armoires, de l’angle des paillasses, des rangements, de la pipette, des projections, du poste de réception, de la station froide et des écrans d’analyse. L’archive Windows contient le moteur local et les sources. Elle a été contrôlée par lecture et test d’intégrité, sans exécution sous Windows.
