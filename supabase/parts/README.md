# Schéma Supabase en 8 parties

Copiez et exécutez les fichiers ci-dessous **dans l'ordre, une partie à la fois**, dans le SQL Editor du même projet Supabase. Attendez la confirmation de succès avant de passer à la suivante. Ne relancez pas une partie déjà exécutée : ces scripts créent les objets et ne sont pas des migrations réexécutables.

1. [Partie 1 — Types et tables de société](01-types-and-company-tables.sql)
2. [Partie 2 — Réservations, paiements et opérations](02-bookings-and-operations-tables.sql)
3. [Partie 3 — Discussions, réunions et fret](03-discussions-and-freight-tables.sql)
4. [Partie 4 — Fonctions de sécurité, société et invitations](04-security-helpers-and-company-rpcs.sql)
5. [Partie 5 — Réservation et préparation RLS](05-booking-rpc-and-rls-setup.sql)
6. [Partie 6 — Règles d'accès société et billetterie](06-company-and-booking-policies.sql)
7. [Partie 7 — Règles d'accès opérations et discussion](07-operations-and-discussion-policies.sql)
8. [Partie 8 — Logos, permissions API et temps réel](08-storage-grants-and-realtime.sql)

Le schéma complet en un fichier reste disponible dans [`../schema.sql`](../schema.sql).
