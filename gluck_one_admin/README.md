# CIME — Supercontrôle privé

Console indépendante React + TypeScript destinée à être utilisée depuis le poste privé du Super Administrateur. Le serveur local écoute uniquement sur `127.0.0.1`; ne publiez pas le dossier `dist/` et ne l’exposez pas sur une adresse réseau publique. La session Supabase reste en mémoire et une reconnexion est demandée après le rechargement de la page. Toutes les autorisations et modifications restent vérifiées par le backend. L’interface expose les statistiques, les comptes, l’activation manuelle d’un abonnement et l’édition des limites et prix.

## Lancer en développement

1. Installer Node.js 20.19+ ou 22.12+ et pnpm/npm.
2. Copier `.env.example` vers `.env` et renseigner l’URL Supabase, la clé publique anon et l’URL du backend.
3. Depuis ce dossier : `pnpm install`, puis `pnpm dev`. Le serveur n’est accessible que sur cet ordinateur à `http://127.0.0.1:5173`.
4. Se connecter avec un compte Supabase dont le profil CIME porte le rôle `admin` ou `super_admin`.

Pour vérifier le paquet localement, `pnpm build` génère `dist/`, puis `pnpm preview` le sert également uniquement sur `127.0.0.1`. Ne déployez pas ce dossier comme un site statique public. La clé `service_role` et les clés YengaPay ne sont jamais utilisées côté navigateur.

Le véritable Admin refuse aussi de s’ouvrir lorsque le navigateur n’utilise pas `localhost`, `127.0.0.1` ou `::1`. Cette vérification côté client ajoute une protection contre une publication accidentelle; elle ne remplace pas le retrait du service public Render déjà existant ni les contrôles d’accès backend. La maquette de présentation est conservée dans `prototypes/` et n’est pas incluse dans le dossier `public/` du build.

## Limites de cette première version

Le frontend couvre la vue générale, les comptes, l’historique des paiements, la réinitialisation PIN via le backend, l’activation manuelle par référence vérifiée par un humain, les formules et les coordonnées publiques d’assistance (WhatsApp et e-mail). L’adresse de connexion n’est pas modifiée par ces coordonnées publiques. La gestion des moyens de paiement Mobile Money et les tickets de support restent à raccorder. Le backend contrôle les rôles et journalise les changements de formule, activations et réinitialisations PIN.
