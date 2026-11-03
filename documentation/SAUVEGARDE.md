# Sauvegarde et restauration

## PostgreSQL/Supabase

En production, planifier des sauvegardes PostgreSQL et conserver les clés de chiffrement et secrets séparément de ces sauvegardes. Limiter l’accès aux exports, chiffrer les copies hors site et consigner la durée de rétention. Avant mise en service, restaurer une sauvegarde sur une base isolée, appliquer les migrations et vérifier comptes, opérations et contraintes RLS. Les options de sauvegarde gérées par Supabase dépendent du plan choisi.

## SQLite local

Quitter complètement l’application. Copier le fichier `gluck_one_<identifiant>.sqlite` depuis le dossier de support applicatif vers une archive chiffrée. Ne partagez pas ce fichier : il contient les opérations commerciales locales. Pour restaurer, fermer l’application, placer la copie dans son dossier support et conserver une copie de l’ancien fichier. La fonction de restauration intégrée n’est pas encore disponible.
