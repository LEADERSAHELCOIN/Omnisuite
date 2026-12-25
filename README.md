# Omnisuite

Omnisuite est une maquette fonctionnelle, responsive et installable (PWA) pour la réservation de voyages et la gestion d'une compagnie de transport. L'interface est en français et ses données de démonstration sont situées en Afrique de l'Ouest.

## Lancer en local

À la racine du projet, démarrez un serveur HTTP statique, par exemple :

```sh
python3 -m http.server 4173
```

Ouvrez ensuite `http://localhost:4173`. Le service worker et l'installation PWA nécessitent `localhost` ou HTTPS. Aucun outil de compilation ni dépendance npm n'est requis.

Sur un téléphone, ne saisissez pas `localhost:4173`. Depuis ce même réseau Wi-Fi, trouvez l'adresse IP de l'ordinateur (par exemple `192.168.1.24`) et ouvrez `http://192.168.1.24:4173`. Lancez alors le serveur sur toutes les interfaces :

```sh
python3 -m http.server 4173 --bind 0.0.0.0
```

Le téléphone et l'ordinateur doivent être sur le même réseau et le pare-feu doit autoriser le port 4173.

## Publication sur GitHub Pages

Le dépôt contient un workflow GitHub Actions qui publie automatiquement les fichiers statiques à chaque poussée sur `main`. L'application peut ensuite être ouverte depuis la page publique GitHub Pages du dépôt, sans `localhost`.

## Aperçu des fonctions de démonstration

- Portail public de recherche, compagnies et réservation avec sélection de siège et billet QR visuel.
- Espaces société par rôle, tableau de bord, équipe, statuts, flotte, discussions, signalements et réunions.
- Formules d'abonnement et devise FCFA / USD, ainsi que configuration de moyens de paiement par pays.
- Mise en cache PWA et file IndexedDB pour les messages et signalements hors ligne.
- Formulaire de création de compagnie avec import de logo (PNG/JPG/WebP, 500 Ko max) et affichage sur le billet de démonstration.

## Préparer la base Supabase

Le schéma PostgreSQL complet est dans [`supabase/schema.sql`](supabase/schema.sql). Si le fichier est trop long à copier sur téléphone, utilisez les [8 parties numérotées](supabase/parts/README.md) et exécutez-les une par une dans l'ordre. Sur un nouveau projet Supabase, ouvrez **SQL Editor** et attendez la confirmation de réussite de chaque partie avant de passer à la suivante. Il crée les tables des sociétés, invitations, membres, agences, flotte, trajets, réservations, paiements, présence/GPS, colis, discussions, réunions, fret, abonnements, règles RLS, stockage des logos et publication Realtime. Il est destiné à une base neuve et n'est pas une migration à rejouer sur une base déjà initialisée.

La création d'une compagnie réelle doit d'abord authentifier l'utilisateur avec Supabase Auth, appeler `create_company_with_owner(...)`, puis téléverser le logo dans le bucket `company-logos` sous le chemin `<company_id>/logo.png` et enregistrer ce chemin dans `companies.logo_path`. Le stockage fournit ensuite l'URL publique du logo du billet. Les employés rejoignent par `create_company_invite(...)` et `accept_company_invite(...)`; le jeton brut ne doit être transmis qu'au membre invité.

Le formulaire actuel conserve le logo uniquement dans le navigateur : **il n'envoie pas encore les données à Supabase**. Il faudra le connecter à Supabase Auth, Storage et aux tables avant d'utiliser les comptes ou données réelles.

## Limites importantes

Cette version est un prototype front-end : l'authentification, les paiements, le QR, le suivi GPS, les données cartographiques et la synchronisation sont simulés. Les données de démonstration sont stockées localement dans le navigateur. **Ce stockage ne constitue pas une isolation multi-sociétés ni une protection des comptes.** Ne l'utilisez pas avec des données personnelles ou pour des opérations réelles. Un déploiement opérationnel nécessite un serveur d'identité et une base de données avec autorisations appliquées côté serveur (notamment des politiques de cloisonnement par `company_id`), ainsi que des prestataires de paiement et de cartographie configurés.
