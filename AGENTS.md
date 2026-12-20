# Betalab

Ce dépôt contient deux sous-projets autonomes. Choisir le dossier selon la demande.

- `game/` contient le jeu Godot 4.8. La scène est dans `lab.tscn`, les scripts dans `scripts/` et les tests dans `tests/`. Depuis la racine, lancer `./game/play.sh`. Exemple de test avec `./game/play.sh --headless --fixed-fps 120 --script res://tests/mission.gd`. Vérifier les changements visuels en fenêtre.
- `web/` contient le simulateur Next.js et FastAPI, ses données, sa documentation et Docker Compose. Les instructions propres au web sont dans `web/AGENTS.md`.
- Les workflows GitHub Actions restent à la racine dans `.github/workflows/`.
