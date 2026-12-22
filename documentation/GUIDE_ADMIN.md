# Guide GLUCK ONE ADMIN

1. Configurer `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` et `VITE_API_BASE_URL` dans `gluck_one_admin/.env`.
2. Démarrer avec `pnpm dev` ou servir le dossier `dist/` après `pnpm build`.
3. Se connecter avec le compte Supabase associé à un profil GLUCK ONE `admin` ou `super_admin`.
4. Vue générale affiche les comptes, abonnements actifs et montants de paiements vérifiés. Utilisateurs liste les comptes, permet d’ouvrir un abonnement manuel après vérification réelle du paiement et de réinitialiser un PIN. Le PIN temporaire apparaît une seule fois dans la console; le transmettre par un canal vérifié.
5. Paiements permet de consulter la référence, le montant, l’état et la formule. Formules permet de modifier prix et limites; les changements sont appliqués côté backend et journalisés.

Un profil marchand reçoit une réponse 403 pour les actions admin. Ne donnez jamais le rôle admin à partir du navigateur. Les clés privées restent exclusivement dans la configuration serveur.

La gestion des numéros Mobile Money et la suspension complète des comptes ne sont pas encore présentes dans l’interface actuelle. Le numéro WhatsApp Business d’assistance est configurable par le Super Administrateur dans les paramètres plateforme.

## Préparation au lancement

L’onglet **Préparation lancement** rassemble les contrôles disponibles dans la session : santé API/base, profil et rôle, configuration des formules et du prestataire, numéro WhatsApp. Les autres contrôles indiquent explicitement s’ils ne sont pas connectés à la console ou s’ils exigent une validation externe.

Le verdict est volontairement conservateur : un état vert d’API n’atteste pas la sécurité RLS, un paiement Sandbox, une sauvegarde restaurable ou un build mobile/desktop. Les états « BLOQUÉ » et « NON VÉRIFIÉ » affichent la source et l’action corrective. Aucun contrôle de l’onglet ne déclenche une migration, un paiement, une restauration ou un déploiement.
