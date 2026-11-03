# Guide de configuration

## Backend

Copier `.env.example` vers `.env`, puis définir l’URL PostgreSQL/Supabase, le mode de vérification JWT asymétrique, les origines CORS autorisées et, si besoin, la clé service-role uniquement dans l’environnement serveur. Ne publiez jamais `.env`.

## Client et Admin

Les clients utilisent seulement l’URL Supabase, une clé publique et l’URL de l’API. Les paramètres client sont fournis au build Flutter par `--dart-define`; l’Admin lit ses variables `VITE_*` à la compilation. Recompiler après changement d’URL.

## Paiements et contact

Voir [`YENGAPAY.md`](YENGAPAY.md) pour les variables sandbox et l’URL webhook. Aucun secret marchand n’est livré. Aucun numéro WhatsApp Business n’est fourni; l’assistance WhatsApp n’est pas activée et aucun numéro ne doit être inventé. La configuration des numéros Mobile Money manuels est décrite dans [`MOBILE_MONEY.md`](MOBILE_MONEY.md) comme fonctionnalité à développer.
