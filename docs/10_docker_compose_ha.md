# Architecture Déployée (Docker Compose N-Tiers HA)

## 1. Vue d'Ensemble des Composants

L'orchestration [docker/docker-compose.yml](file:///c:/Users/lenovo/Downloads/PCA/docker/docker-compose.yml) met en œuvre une infrastructure complète découpée en 3 tiers isolés :
- **Tier 1 (Présentation)** : 2 conteneurs Nginx en reverse proxy (`web01`, `web02`).
- **Tier 2 (Application)** : 3 réplicas de l'API Python Flask (`app01`, `app02`, `app03`) équipés de sondes de santé (`healthchecks`).
- **Tier 3 (Persistance)** : Cluster de base de données MariaDB Galera à 3 nœuds (`mariadb-node1`, `mariadb-node2`, `mariadb-node3`) avec volumes persistants indépendants.

---

## 2. Justification des Choix : Impact sur la Disponibilité et la Sécurité

### 2.1 Deux Conteneurs Nginx en Reverse Proxy (Tier 1)
- **Gain de Disponibilité** :
  - **Élimination du SPOF Web** : Si un conteneur Nginx subit un incident ou est redémarré lors d'une mise à jour, l'autre instance continue d'acheminer le trafic.
  - **Distribution par HAProxy** : En amont sur l'hôte RHEL 9.6, HAProxy répartit les requêtes des clients vers ces deux instances sur les ports `8081` et `8082`.
- **Gain de Sécurité** :
  - **Terminaison et filtrage** : Nginx assainit les requêtes HTTP, masque la topologie interne du cluster et bloque les requêtes malformées avant qu'elles n'atteignent le code applicatif.
  - Nginx ne possède aucun accès direct aux volumes de base de données ni au réseau `db-net`.

---

### 2.2 Trois Réplicas Applicatifs avec Healthchecks (Tier 2)
- **Gain de Disponibilité** :
  - **Redondance N+2** : Deux nœuds applicatifs peuvent tomber simultanément sans interrompre le service.
  - **Sondes de santé actives (`healthchecks`)** : Docker surveille en permanence l'état de l'application via `http://localhost:5000/health`. Nginx utilise la directive `proxy_next_upstream` : si une instance devient instable, la requête client est automatiquement re-routée vers une instance saine en moins de 3 secondes.
- **Gain de Sécurité** :
  - **Moindre privilège** : L'API s'exécute sous un utilisateur dédié non-root (`UID 10001`).
  - **Isolation intermédiaire** : Le Tier 2 sert de sas étanche. C'est le seul composant habilité à communiquer à la fois avec Nginx et la base de données.

---

### 2.3 Cluster MariaDB Galera à 3 Nœuds (Tier 3)
- **Gain de Disponibilité** :
  - **Multi-Master Actif/Actif** : Chaque nœud peut traiter des écritures et des lectures.
  - **Réplication synchrone (RPO = 0)** : Aucune perte de données en cas de crash brutal d'un nœud, car une transaction est validée par certification sur tous les nœuds avant validation finale.
  - **Quorum et prévention du Split-Brain** : Avec un nombre impair de 3 nœuds, en cas de coupure réseau d'un nœud, les deux nœuds restants conservent la majorité stricte (> 50%) et continuent de fonctionner sans risque de désynchronisation de données.
  - **Volumes persistants dédiés** : Les données survivent au cycle de vie des conteneurs (`mariadb_data_node1`, `mariadb_data_node2`, `mariadb_data_node3`).
- **Gain de Sécurité** :
  - **Réseau interne isolé (`internal: true`)** : Les nœuds MariaDB n'ont aucun accès sortant vers Internet et ne sont joignables que depuis `db-net`.
  - Pas d'exposition de ports sur l'hôte : la base de données est complètement invisible depuis l'extérieur de la machine virtuelle.

---

### 2.4 Segmentation Réseau Étanchée (`frontend-net`, `backend-net`, `db-net`)
- **Gain de Sécurité (Défense en Profondeur)** :
  - Si un attaquant parvient à compromettre un serveur Web (Tier 1), **il lui est techniquement impossible d'adresser ou scanner les nœuds MariaDB** car ils ne partagent aucun réseau commun.
  - La base de données ne peut recevoir de paquets TCP que sur le port `3306` provenant exclusivement des conteneurs du Tier 2.

```
+-------------------------------------------------------------+
|                          HÔTE RHEL                          |
|             (HAProxy + Keepalived VIP 80/443)               |
+-------------------------------------------------------------+
                               |
                        [frontend-net]
                               |
               +---------------+---------------+
               |                               |
       +---------------+               +---------------+
       | web01 (Nginx) |               | web02 (Nginx) |
       +---------------+               +---------------+
               |                               |
                        [backend-net]
                               |
        +--------------+---------------+--------------+
        |                              |              |
+---------------+              +---------------+ +---------------+
| app01 (Flask) |              | app02 (Flask) | | app03 (Flask) |
+---------------+              +---------------+ +---------------+
        |                              |              |
                          [db-net] (internal)
                               |
        +--------------+---------------+--------------+
        |                              |              |
+---------------+              +---------------+ +---------------+
| mariadb-node1 |<=== Galera ==| mariadb-node2 |=| mariadb-node3 |
+---------------+  Replication +---------------+ +---------------+
  (Volume Node1)                 (Volume Node2)   (Volume Node3)
```

---

### 2.5 Gestion Sécurisée des Secrets via `.env`
- **Gain de Sécurité** :
  - Aucun mot de passe ni identifiant critique n'est inscrit en dur dans le fichier `docker-compose.yml`.
  - Permet d'injecter des mots de passe différents selon les environnements (Dev, Test, Prod) sans modifier le fichier d'orchestration.
  - Le fichier `.env` est exclu du contrôle de version git (`.gitignore`), garantissant la confidentialité des identifiants d'administration.
