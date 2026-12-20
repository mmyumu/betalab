# Betalab

Betalab est un simulateur de laboratoire. L’utilisateur prépare un échantillon, le manipule sur la paillasse et suit son analyse LC-MS/MS.

## Repères

- `backend/` contient l’API FastAPI. Les objets métier vivent dans `app/domain/` et les services de simulation dans `app/services/`.
- `frontend/` contient l’application Next.js et TypeScript. La scène est dans `src/components/`, le client API et les calculs de rendu dans `src/lib/`.
- Le serveur conserve l’état de l’expérience. Le navigateur anime les gestes et affiche leur résultat. Les types et la conversion des réponses API sont maintenus à la main.

## Développement

Depuis `backend/`, lancer `uv run uvicorn app.main:app --reload`. Depuis `frontend/`, lancer `pnpm dev`, puis ouvrir http://localhost:3000.

Choisir les vérifications adaptées au changement. Pour une interaction, essayer le geste dans le navigateur. Les commandes disponibles sont `uv run pytest` côté serveur et `pnpm test`, `pnpm test:e2e` et `pnpm build` côté interface.
