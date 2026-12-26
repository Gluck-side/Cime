# État de l’implémentation de la prospection CIME

Cette note décrit le socle de code ajouté à CIME. Il ne déclare pas le service opérationnel et ne confirme pas l’application de migrations sur un environnement hébergé.

## Parcours actuellement couvert par le code

- La console Super Admin peut créer et configurer des activités distinctes. Le modèle initial CIME reprend le lien public fourni, les cibles de Ouagadougou et Bobo-Dioulasso, les trois offres et le plafond de dix nouveaux dossiers quotidiens.
- Chaque activité est reliée à un espace CIME interne distinct. Les membres, invitations par e-mail et codes réutilisent les routes d’équipe déjà présentes. Une personne peut donc avoir une adhésion et un rôle différents dans chaque activité.
- Les quatre rôles d’activité ont des permissions personnalisables depuis la console Super Admin. Les droits sont vérifiés dans les routes FastAPI; les rôles d’un espace ordinaire restent inchangés.
- Les routes CRM permettent de créer, rechercher et mettre à jour des prospects, avec normalisation des numéros +226, dédoublonnage par activité, plafond quotidien et visibilité limitée par dossier attribué.
- L’espace de prospection CIME permet aux membres connectés de consulter les activités accessibles, les dossiers autorisés et les indicateurs disponibles. Les opt-out enregistrés ne peuvent pas être remis à l’état « accordé » dans le CRM.
- Les activités restent en mode d’autonomie `draft`. Le statut d’activité « brouillon » permet le travail humain; « pause » bloque l’ajout de dossiers.

## Ce qui n’est pas encore intégré

- La recherche en ligne et Google Maps, avec choix d’un fournisseur, contrôle des conditions de réutilisation et journal de provenance.
- Toute connexion à un WhatsApp Business réel, l’éligibilité WABA, l’envoi, les réponses entrantes, la mesure des coûts et la bascule entre les numéros d’activités. Le Sandbox Twilio existant n’est pas relié à ce CRM.
- Les rapports de messages envoyés, réponses, taux, coûts, alertes de seuil, budgets et synthèses hebdomadaires. Les indicateurs CRM actuellement calculés portent sur les dossiers enregistrés.
- Le parcours de suppression et de conservation des données lié aux obligations juridiques et à la politique de confidentialité publiée.
- L’application ou la vérification runtime de la migration Alembic et de la migration Supabase, ainsi que le build complet de la console.

## Fichiers principaux

- `gluck_one_backend/app/prospecting_routes.py` : API CRM limitée par activité.
- `gluck_one_backend/app/admin.py` : création et configuration Super Admin.
- `gluck_one_backend/app/workspace_routes.py` : permissions et invitation d’équipe CIME.
- `gluck_one_admin/src/ProspectingManager.tsx` : console de configuration et d’équipe.
- `gluck_one_admin/src/ProspectingWorkspace.tsx` : espace CRM des membres.
- `gluck_one_backend/alembic/versions/20261226120000_prospecting_foundation.py` et `supabase/migrations/20261226120000_prospecting_foundation.sql` : schéma et politiques RLS.
