# Betalab

Deux simulateurs de laboratoire indépendants partagent ce dépôt GitHub.

| Sous-projet | Contenu | Démarrage depuis la racine |
| --- | --- | --- |
| [Jeu 3D](game/README.md) | Godot 4.8, GDScript, simulation locale | Linux `./game/play.sh` · Windows `game\Jouer.bat` |
| [Application web](web/README.md) | Next.js et API FastAPI | `docker compose -f web/compose.yml up --build` |

## Jeu

Ouvre `game/project.godot` avec Godot 4.8 ou utilise le lanceur de ton système. Les lanceurs cherchent le moteur dans `game/.godot-bin/` puis dans le PATH. Les distributions locales sont dans `game/dist/`.

## Web

Pour le développement local, ouvre deux terminaux depuis la racine du dépôt.

```sh
cd web/backend
uv sync
uv run uvicorn app.main:app --reload
```

```sh
cd web/frontend
pnpm install
pnpm dev
```

Ouvre ensuite [localhost:3000](http://localhost:3000). Les fichiers Compose, les scripts de génération et la documentation de l’application sont dans `web/`.
