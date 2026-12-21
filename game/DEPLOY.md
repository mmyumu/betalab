# BetaLab 3D

[BetaLab 3D](https://betalab3d.mmyumu.fr/) sert le jeu Godot. Cliquer pour capturer la souris. F4 alterne entre les deux niveaux de qualité.

Les deux instances Normandy suivent `main` dans le dépôt `mmyumu/betalab`.

| Instance | Sources | Construction |
| --- | --- | --- |
| `betalab@3d` | `game/` | `game/Dockerfile` et `game/compose.yml` |
| `betalab` | `web/` | `web/backend/Dockerfile` et `web/frontend/Dockerfile` |

`normandy.json` (version 2) déclare les deux applications, `web` et `game`, chacune par son fichier Compose. Normandy écrit la recette de chaque instance à chaque commit et ne reconstruit que les services dont les fichiers ont changé : une modification de `game/` ne touche pas `betalab`, une modification de `web/frontend` ne reconstruit que le frontend. Les images, noms de conteneurs, réseaux et valeurs de production sont réglés dans Normandy, pas dans le dépôt.

Le premier build télécharge les modèles Godot 4.8 (environ 1,35 Go). Docker conserve la couche pour les builds suivants.

Pour tester depuis la racine du dépôt avec Docker, lancer `docker build -t betalab3d-local game` puis `docker run --rm -p 127.0.0.1:8080:80 betalab3d-local` et ouvrir http://127.0.0.1:8080/.
