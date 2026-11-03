# Guide GLUCK ONE ADMIN

1. Configurer `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` et `VITE_API_BASE_URL` dans `gluck_one_admin/.env`.
2. Démarrer avec `pnpm dev` ou servir le dossier `dist/` après `pnpm build`.
3. Se connecter avec le compte Supabase associé à un profil GLUCK ONE `admin` ou `super_admin`.
4. Vue générale affiche les comptes, abonnements actifs et montants de paiements vérifiés. Utilisateurs liste les comptes, permet d’ouvrir un abonnement manuel après vérification réelle du paiement et de réinitialiser un PIN. Le PIN temporaire apparaît une seule fois dans la console; le transmettre par un canal vérifié.
5. Paiements permet de consulter la référence, le montant, l’état et la formule. Formules permet de modifier prix et limites; les changements sont appliqués côté backend et journalisés.

Un profil marchand reçoit une réponse 403 pour les actions admin. Ne donnez jamais le rôle admin à partir du navigateur. Les clés privées restent exclusivement dans la configuration serveur.

La gestion des numéros Mobile Money, de l’assistance et la suspension complète des comptes ne sont pas encore présentes dans l’interface actuelle.
