# Rapport de sécurité — GLUCK ONE

**Statut : TERMINÉ PARTIELLEMENT — inspection locale réalisée, validation d'infrastructure bloquée par configuration humaine.**

## Résultats exécutés

- Gitleaks 8.30.1 : 0 détection dans les sources, configurations, tests, sauvegardes et documentation analysés. Les grands binaires/builds ne faisaient pas partie de ce scan ciblé.
- `pnpm audit --prod` : aucune vulnérabilité connue signalée.
- Tests backend après correction ciblée : 56 réussis, 0 échec, 1 avertissement de dépréciation Starlette/AnyIO.
- Vérifications antérieures documentées : Flutter analyse propre, 2 tests Flutter, compilation Admin réussie.

## Contrôles non exécutés

`pip-audit` n'a pas pu être installé après deux tentatives dans le contexte d'exécution; Bandit, Semgrep, Trivy et OWASP ZAP n'ont pas été exécutés. Il n'existe pas de serveur PostgreSQL/Supabase de test configuré : RLS, rôle SQL, migration distante, restauration et concurrence réelle du webhook ne sont pas validés. Aucun paiement réel ni test de brute force n'a été tenté.

## Risques restant ouverts

- `must_change_pin` est posé à la réinitialisation mais le client n'oblige pas l'utilisateur à changer son PIN.
- Le PIN client est numérique sur six chiffres; les politiques anti-essais/MFA de Supabase n'ont pas été vérifiées.
- SQLite locale ne montre pas de chiffrement explicite; politique de sauvegarde mobile et Windows à déterminer.
- L'isolation des routes dépend aussi des filtres du backend car sa connexion PostgreSQL est privilégiée; test inter-utilisateurs local réussi, test RLS réel manquant.
- L'API ne dispose pas de rate limiting applicatif observé.
- Les builds Android actuels utilisent une signature debug; ils ne sont pas aptes à la publication.

Consulter `AUDIT_SECURITE_APPROFONDI.md` pour les preuves, les niveaux et les corrections recommandées. GLUCK ONE n'est pas déclaré « 100 % sécurisé ».

## Audit indépendant — 2 novembre 2026

### Corrections vérifiées

- Le contrôle de quota inclut maintenant les ventes avec solde encore dû et refuse la création d’un nouveau crédit lorsque le plan a atteint `max_open_credits`. Test API local ajouté. Le règlement ultérieur des créances n’existe pas encore dans l’application; le plafond peut donc bloquer un commerçant tant qu’aucun mécanisme de clôture n’est livré.
- La confirmation d’une opération proposée par l’assistant applique maintenant le même contrôle de fonctionnalité de formule que la route de proposition. Test d’accès ajouté.
- L’activation manuelle relie l’enregistrement de paiement à l’abonnement et conserve plan et mois; test d’association ajouté pour rendre l’audit d’abonnement cohérent.
- Les montants YengaPay sont comparés en `Decimal` et refusent les fractions, booléens ou valeurs invalides au lieu de tronquer. Une erreur réseau indéterminée conserve l’intention en attente et retourne sa référence pour rapprochement, sans prétendre que le paiement a échoué ni réussi.
- Une configuration avec `APP_ENV=production` refuse SQLite, URL Supabase modèle/non HTTPS et CORS non HTTPS générique. Cela protège contre certains défauts de configuration, mais ne valide pas les secrets, l’infrastructure ni le déploiement effectif.

**Résultat des tests après corrections :** `pytest -q` — 73 réussis, 0 échec, 1 avertissement de dépréciation Starlette/AnyIO. Tests locaux seulement.

### Risques inchangés ou nouvellement explicités

- Les tests utilisent SQLite et ne prouvent pas les politiques RLS, les droits PostgreSQL, l’isolation multi-organisation sur Supabase ni le verrouillage concurrent réel des webhooks.
- Il n’y a pas de test sandbox YengaPay : credentials marchands absents. Les tests locaux valident signature et cas de montant, pas le contrat réel du compte. Les notifications autres que `payment.success` sont ignorées et doivent être rapprochées selon le contrat marchand. Un incident réseau d’intention nécessite un processus opérationnel de rapprochement par référence.
- Les quotas `voice_minutes` ne sont pas appliqués. Les fonctions PDF/image, alertes, rapports et usages associés aux formules ne sont pas toutes implémentées dans le produit.
- `must_change_pin` est exposé par l’API mais aucune contrainte côté client ne bloque la navigation; la réinitialisation ne constitue pas encore un cycle de récupération complet. Les protections contre essais de PIN, MFA, révocation et sessions doivent être éprouvées dans le vrai projet.
- Aucun rate limiting, exercice de sauvegarde/restauration, test de charge, audit de licences exhaustif, scan SAST complet ni contrôle externe n’est prouvé.
- Les sommes de source avant corrections sont conservées dans `backups/final_audit_20261102/MANIFEST_AVANT_CORRECTIONS.csv`.

**Décision : NON VALIDÉ pour données réelles ou lancement public.** Les corrections de code ne remplacent pas la configuration et les vérifications d’infrastructure indiquées dans `INTERVENTIONS_HUMAINES.md`.
