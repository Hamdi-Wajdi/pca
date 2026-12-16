# Frontend Moderne N-Tiers (Tier 1 Web Nginx)

## 1. Description du Frontend

L'interface web du projet, hébergée dans `nginx/html/`, offre une visualisation moderne en temps réel du cluster haute disponibilité :
- **Framework CSS** : Bootstrap v5.3 (embarqué en local dans `css/bootstrap.min.css`, **strictement aucun CDN ni dépendance externe** pour fonctionner en environnement isolé / air-gapped).
- **Thème** : Thème sombre (*Dark Mode*) adapté aux environnements d'administration système avec palette Slate/Cyan/Emerald.
- **Responsive Design** : Adapté aux écrans mobiles, tablettes et grands moniteurs grâce au système de grille fluide.

---

## 2. Structure des Fichiers dans `nginx/html/`

```text
nginx/html/
├── index.html              # Page d'accueil avec Navbar, Héro et Carte interactive
├── css/
│   ├── bootstrap.min.css   # Bootstrap 5 local sans CDN
│   └── style.css           # Thème sombre, animations pulse et styles dynamiques
└── js/
    └── app.js              # Script d'interrogation /api/info et coloration par serveur
```

---

## 3. Fonctionnalités Interactives

### 3.1 Carte Dynamique et Couleurs par Serveur
Le script JavaScript `js/app.js` interroge périodiquement l'endpoint `/api/info` de l'application Flask (Tier 2).
À chaque réponse :
1. Il extrait le nom du conteneur applicatif ayant traité la requête (`app_node` : `app01`, `app02`, `app03` ou identifiant de conteneur).
2. Un algorithme de hachage stable applique une **couleur distincte et unique** pour chaque serveur :
   - Serveur 1 : Halo et bordure **Cyan** (`#06b6d4`)
   - Serveur 2 : Halo et bordure **Émeraude** (`#10b981`)
   - Serveur 3 : Halo et bordure **Violette** (`#8b5cf6`)
   - Serveurs additionnels : **Ambre** ou **Rose**
3. Le badge d'identification se met à jour instantanément avec la couleur dédiée.

### 3.2 Métriques en Direct
- **Latence aller-retour** : Mesurée avec l'API `performance.now()` à chaque appel AJAX.
- **Transactions SQL** : Nombre total d'écritures persistées dans le cluster MariaDB Galera (Tier 3).
- **Statut MariaDB** : Badge dynamique vert (`CONNECTÉ`) ou rouge (`DÉCONNECTÉ`).

### 3.3 Journal d'Équilibrage Round-Robin
Une console visuelle intégrée enregistre les 10 dernières requêtes avec :
- Horodatage précis
- Numéro d'itération
- Serveur répondant mis en valeur par sa couleur
- Code de statut HTTP (200 OK)
- Option d'**auto-rafraîchissement toutes les 2,5 secondes** ou déclenchement manuel.
