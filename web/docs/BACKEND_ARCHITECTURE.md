# Backend Architecture

## Vue D'ensemble

Le backend suit une architecture en couches simple:

```text
Frontend / User
      |
      v
FastAPI routes
      |
      v
Pydantic schemas
      |
      v
Application services
      |
      v
Domain model
      |
      v
Signal simulation
```

Dans le code du projet, cela correspond a:

- `backend/app/api/experiments.py`
- `backend/app/schemas/experiment.py`
- `backend/app/services/experiment_service.py`
- `backend/app/domain/models.py`
- `backend/app/services/simulation_service.py`

## Workflow Typique

Quand le frontend appelle un endpoint:

1. la route FastAPI recoit la requete HTTP
2. Pydantic valide la forme des donnees entrantes
3. la route appelle un service applicatif
4. le service manipule les objets du domaine
5. le service retourne un resultat
6. la route renvoie une reponse JSON conforme au schema

Exemple concret:

1. `POST /experiments/{experiment_id}/commands`
2. `ExperimentCommandEnvelope` valide `type` et `payload`
3. `ExperimentService.apply_command(...)` est appele
4. le service met a jour l'`Experiment`, ses `containers`, son `rack` ou ses `runs`
5. un `ExperimentSchema` est renvoye par l'API

## Role Des Modules

### `api`

Responsabilite:

- exposer les endpoints HTTP
- convertir les erreurs Python en statuts HTTP
- appeler les services applicatifs

Ce module ne doit pas porter la logique metier principale.

### `schemas`

Responsabilite:

- decrire les entrees et sorties de l'API
- valider les donnees HTTP
- serialiser les reponses JSON

Le projet utilise `Pydantic` dans cette couche.

`Pydantic` est une librairie Python qui permet de definir des modeles de donnees valides.
Dans ce projet, elle sert surtout a:

- verifier les payloads recus par l'API
- garantir la structure des reponses
- convertir les objets Python en JSON propre

### `services`

Responsabilite:

- implementer les cas d'usage
- orchestrer le workflow metier
- coordonner plusieurs objets du domaine

Exemples dans ce projet:

- creer un experiment
- appliquer une commande utilisateur
- transferer une preparation en vial
- lancer une sequence de runs

`experiment_service.py` est la couche applicative principale.

`simulation_service.py` est un service plus specialise:

- generation des pics gaussiens
- calcul des points de chromatogramme
- calcul des `area` et `height` par transition

### `domain`

Responsabilite:

- definir les objets metier centraux
- porter le vocabulaire du domaine
- contenir, a terme, les invariants et regles metier intrinsiques

Exemples:

- `Experiment`
- `ExperimentStatus`
- `Container`
- `Rack`
- `Molecule`
- `Run`

## Domain Vs Services

Difference simple:

- `domain` = ce que le systeme manipule
- `services` = ce que le systeme fait

Autrement dit:

- `domain` porte les concepts metier
- `services` portent les actions metier

Exemples:

- "un container ne doit pas depasser sa capacite" est une regle naturelle du domaine
- "quand on lance `run_sequence`, il faut parcourir le rack, creer les runs et simuler les transitions" releve du service

Dans l'etat actuel du projet, une partie de l'intelligence metier vit encore dans `services`, ce qui est normal pour une V1.
Si le projet grossit, les regles metier pures pourront remonter progressivement dans `domain`.

## Parallele Avec MVC

L'analogie MVC peut aider, mais elle est imparfaite:

- `domain` ressemble au `Model`
- `api` ressemble au `Controller`
- `services` correspondent plutot a une couche applicative intermediaire

Il vaut mieux penser ce backend comme:

- une API
- une couche de services applicatifs
- un modele de domaine

plutot que comme un MVC strict.

## Matière et transferts

Le serveur conserve deux quantités pour chaque constituant. Le volume nominal et la masse nominale servent aux gestes et à l'affichage. Le volume et la masse effectivement délivrés alimentent les calculs de concentration, de température et de pression. Le client ne reçoit pas les erreurs cachées.

- `app/domain/matter.py` calcule le volume occupé, les proportions des solutions et les répartitions. Les restes d'arrondi vont aux constituants ayant les plus grands restes, dans la limite de la quantité disponible.
- `app/services/helpers/material_transfer.py` prélève et dépose une portion. La pipette conserve sa portion entre les commandes et introduit une incertitude sur le prélèvement. Le versement libre fractionne directement la matière disponible. La commande valide les deux récipients et applique les changements ensemble.
- `app/services/helpers/produce_canonical.py` gère les fractions solides et leur provenance. Le mouillage d'une fraction partagée lui donne un état distinct pour que son évolution ne modifie pas le stock sec.
- `app/services/helpers/extract.py` établit la composition de l'extrait. Après séparation, le prélèvement réduit la quantité dissoute restante et laisse le culot dans le tube. La pesée d'origine reste attachée aux portions.
- `PhysicalSimulationService` fait évoluer le système entre les gestes. Le volume que la matière déplace sert aussi au calcul de pression.

Le modèle suppose des volumes additifs. Il attribue 2 mL à 1 g de poudre et 1 mL à 1 g de matrice en suspension. Pour une poudre sèche tassée, le volume accessible au gaz a un plancher de 5 % de la capacité du récipient. Ces valeurs sont des hypothèses de simulation. Le geste de versement transmet une quantité au serveur à la fin du geste. Le rendu des particules reste visuel.

Les scénarios de conservation et de dilution sont dans `backend/tests/test_matter.py`. Le parcours de versement puis de reprise après sauvegarde est dans `frontend/e2e/studio.spec.ts`.

### Pertes et étalon interne

Chaque expérience conserve une liste `material_losses`. Une entrée décrit la cause, le récipient source, les masses sorties par lot et les volumes sortis par solution. SQLite conserve aussi les quantités réelles cachées et la masse équivalente d’échantillon dissous. Seules les quantités nominales alimentent le bilan du cahier. Le chargement d’une ancienne partie initialise une liste vide.

Le moteur enregistre les pertes par surpression, ouverture sous pression, vortex ou centrifugation sans bouchon et mise au rebut de poudre sur la spatule. Un versement assisté normal ne crée aucune perte. Le bilan ne comprend ni les prélèvements de l’instrument ni les pertes de rendement chimique.

En V1, un cycle ouvert éjecte par convention 95 % de la phase mobile à la fin du cycle. Le vortex entraîne aussi la matrice suspendue. La centrifugeuse conserve le culot. Ce paramètre de jeu est commun aux deux incidents. Il reste à calibrer. La comptabilité des masses et volumes est indépendante du rendu futur des éclaboussures.

La perte homogène d’une fraction du liquide diminue la quantité disponible sans changer sa concentration. Le rendement d’extraction reste celui tiré pendant la préparation. Une dose d’ISTD ajoutée après extraction apparaît au détecteur et subit les effets de matrice, sans subir le rendement d’extraction antérieur. Si deux doses sont ajoutées de part et d’autre de l’extraction, le moteur pondère leur contribution d’après leurs volumes réels. Le calcul du rapport et la quantification restent du ressort de l’analyse des résultats.
