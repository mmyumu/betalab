# BetaLab 3D

https://betalab3d.mmyumu.fr/ sert le jeu Godot. Cliquer pour capturer la souris. F4 alterne entre les deux niveaux de qualité.

Normandy suit la branche `betalab3d` du dépôt `mmyumu/betalab` pour l’instance `betalab@3d`. La recette `game/betalab@3d.json` est installée dans `/etc/normandy-deploy/` sur pi5 et le VPS. Le VPS construit l’image amd64 et installe `game/compose.yml`. Le proxy nginx du VPS rejoint `betalab3d:80` sur le réseau Docker `internal`. L’instance historique `betalab` conserve sa propre recette.

Pour publier la prochaine version, reporter les modifications de `game/` sur la branche `betalab3d`, puis pousser cette branche. Vérifier la mission de déploiement dans Normandy. Le premier build télécharge les modèles Godot 4.8 (environ 1,35 Go). Docker conserve la couche pour les builds suivants.

Pour tester depuis la racine du dépôt avec Docker, lancer `docker build -t betalab3d-local game` puis `docker run --rm -p 127.0.0.1:8080:80 betalab3d-local` et ouvrir http://127.0.0.1:8080/.
