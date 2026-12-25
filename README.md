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

## Limites importantes

Cette version est un prototype front-end : l'authentification, les paiements, le QR, le suivi GPS, les données cartographiques et la synchronisation sont simulés. Les données de démonstration sont stockées localement dans le navigateur. **Ce stockage ne constitue pas une isolation multi-sociétés ni une protection des comptes.** Ne l'utilisez pas avec des données personnelles ou pour des opérations réelles. Un déploiement opérationnel nécessite un serveur d'identité et une base de données avec autorisations appliquées côté serveur (notamment des politiques de cloisonnement par `company_id`), ainsi que des prestataires de paiement et de cartographie configurés.
