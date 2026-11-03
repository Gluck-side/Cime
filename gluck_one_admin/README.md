# GLUCK ONE ADMIN

Console indépendante React + TypeScript. Authentification Supabase par e-mail/mot de passe; toutes les autorisations et modifications restent vérifiées par le backend. L’interface expose les statistiques, les comptes, l’activation manuelle d’un abonnement et l’édition des limites et prix.

## Lancer en développement

1. Installer Node.js 20.19+ ou 22.12+ et pnpm/npm.
2. Copier `.env.example` vers `.env` et renseigner l’URL Supabase, la clé publique anon et l’URL du backend.
3. Depuis ce dossier : `pnpm install`, puis `pnpm dev`.
4. Se connecter avec un compte Supabase dont le profil GLUCK ONE porte le rôle `admin` ou `super_admin`.

Générer les fichiers à publier avec `pnpm build`; le résultat vérifié sort dans `dist/`. La clé `service_role` et les clés YengaPay ne sont jamais utilisées côté navigateur.

## Limites de cette première version

Le frontend couvre la vue générale, les comptes, l’historique des paiements, la réinitialisation PIN via le backend, l’activation manuelle par référence vérifiée par un humain et les formules. La gestion des moyens de paiement Mobile Money et les tickets de support restent à raccorder. Le backend contrôle les rôles et journalise les changements de formule, activations et réinitialisations PIN.
