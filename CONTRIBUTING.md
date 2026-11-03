# Contribuer à GLUCK ONE

## Préserver le projet

- Garder Flutter/Dart, FastAPI, React/TypeScript et PostgreSQL/Supabase tant qu'une raison vérifiée ne justifie pas un changement.
- Modifier le périmètre le plus petit possible et conserver une copie avant tout changement structurel.
- Ne jamais inclure `.env`, clé de publication Android, clé de service Supabase, données utilisateur ou packages locaux dans un commit.
- Les builds et les sauvegardes locales sont ignorés par Git; ils restent sur le poste.

## Vérifications locales

Depuis la racine du projet :

```powershell
Push-Location .\gluck_one_backend
python -m pytest -q -p no:cacheprovider
Pop-Location

Push-Location .\gluck_one_admin
pnpm install --frozen-lockfile
pnpm audit --prod
pnpm run build
Pop-Location

Push-Location .\gluck_one_app
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
Pop-Location
```

Le workflow `.github/workflows/ci.yml` exécute ces contrôles, Bandit, pip-audit et Gitleaks sur GitHub Actions. Les tests PostgreSQL/RLS en environnement Supabase réel et les paiements réels restent exclus de la CI.

## Branches et revue

Utiliser `develop` pour l'intégration, `feature/*` pour les fonctions et `fix/*` pour les corrections. Ouvrir une Pull Request vers `develop` avec les résultats de tests et les risques non couverts. Ne pas fusionner dans `main` ni pousser avec `--force` sans validation humaine.
