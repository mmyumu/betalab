# Betalab · Du verger au résultat

La version Godot propose une boucle de jeu complète pour trois lots de pommes. Le laboratoire reste accessible avant la réception. Le carnet sépare la traçabilité, les erreurs de préparation et le résultat instrumental.

| Domaine | Disponible dans le jeu | Vérification |
| --- | --- | --- |
| Réception et prise en main | Cartons, bons, contrôle du scellé et de la température, scan LIMS, étiquettes, froid, planche mobile, prise avec hauteur réglable, coupe décentrée et pesée libre | `reception.gd`, `cut.gd`, `freedom.gd`, `weigh.gd` |
| Organisation | Déplacement des appareils, pesée directe, reprise du broyat et nettoyage | `bench.gd` |
| Paysage | 3 paysages, 4 saisons et 4 éclairages | `check_views.gd` |
| Cuve | Corps rigides, purée et solides simultanés, ajouts successifs et prélèvement | `mixer.gd`, `mixer_pieces.gd` |
| Préparation | Broyage complet ou partiel, tube, bouchon, tare, spatule et bac de rebut | `mission.gd` |
| Extraction | Doseurs, versement libre, vortex, centrifugeuse, micropipette, choix de la phase, flacon LC | `analysis.gd` |
| Mesure et décision | Rack, blanc, deux étalons, injection, tracé, rapport LIMS, transmission ou reprise | `analysis.gd -- --full` |
| Suivi | Carnet, masquage des consignes, sauvegarde locale, changement de commande, meilleur score | `freedom.gd`, `analysis.gd -- --resume` |

## Choix de simulation

- La planche est un corps rigide qui coulisse sur la paillasse avant. La hauteur de la main est mesurée par rapport au support. Le plan du tranchant et sa position effective déterminent la coupe. Les coupes successives conservent les faces précédentes et répartissent la masse selon le volume de chaque portion. Le clic gauche prend et utilise, le droit pose. La coupelle maintient ses fruits pendant le transport.
- Le lot d’origine pèse 562 g. Les portions transférées alimentent des bilans de broyat et de marqueur. L’aliquote dépend des fruits mis au broyeur et du degré de mélange. Une mauvaise réception a un effet documentaire.
- L’extraction et les aires de pics utilisent des coefficients pédagogiques. Le modèle distingue les pertes communes, l’ajout tardif de l’étalon interne et le prélèvement de matrice. Une injection sans référence exploitable ne produit pas de concentration.
- Les objets d’un poste sont réutilisables. Les réactifs sont des doseurs à réserve simplifiée. Les cônes, le flacon et les étalons du rack ont des interactions dédiées. Le décor et les autres façades de meubles restent fixes.

## Extensions possibles

- Déformations, écoulement continu des poudres et simulation détaillée des éclaboussures.
- Stocks de consommables, plusieurs tubes et échantillons simultanés, autres matrices et commandes à délai.
- Froid, évaporation, nettoyage d’extrait et préparation manuelle des niveaux d’étalonnage.
- Plusieurs transitions et composés, intégration interactive des pics et méthodes chromatographiques avancées.

Les règles de jeu et les limites sont décrites dans le [guide](README.md).
