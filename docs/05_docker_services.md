# Déploiement des Tiers Conteneurisés (Docker Compose)

## 1. Vue d'Ensemble des Services

Les couches Web, Applicative et Persistance sont conteneurisées avec Docker et coordonnées via `docker-compose.yml`.

```text
               [ HAProxy (Hôte RHEL 9.5) ]
                     |               |
       (Port 8081)   |               |   (Port 8082)
                     v               v
           +----------------+  +----------------+
           |     web01      |  |     web02      |   Tier 1 (Nginx)
           +----------------+  +----------------+
                     |                 |
       (Port 3001)   |                 |   (Port 3002)
                     v                 v
           +----------------+  +----------------+
           |     app01      |  |     app02      |   Tier 2 (Flask API)
           +----------------+  +----------------+
                     \                 /
                      \               /
                       v             v
                    +-------------------+
                    |    db_postgres    |            Tier 3 (PostgreSQL 15)
                    +-------------------+
```

---

## 2. Segmentation des Réseaux Internes

Pour respecter le modèle de sécurité en profondeur (Defense in Depth) :
- `web-net` : Réseau dédié aux conteneurs Nginx (Tier 1).
- `app-net` : Réseau applicatif pour le traitement des requêtes métier.
- `db-net` : Réseau réservé exclusivement aux échanges entre le backend (Tier 2) et la base de données (Tier 3). **Le Tier 1 et l'extérieur ne peuvent pas joindre la base de données directement.**

---

## 3. Commandes de Déploiement sur RHEL 9.5

```bash
# Se placer dans le répertoire docker
cd docker

# Construction des images personnalisées (Tier 2)
sudo docker compose build

# Démarrage de tous les services en tâche de fond
sudo docker compose up -d

# Vérification de l'état des conteneurs
sudo docker compose ps

# Consultation des logs applicatifs
sudo docker compose logs -f app01 app02
```

---

## 4. Endpoints Disponibles pour HAProxy

| Service | Endpoint | Méthode | Code HTTP | Rôle |
| :--- | :--- | :--- | :--- | :--- |
| web01 / web02 | `/` | GET | `200` | Sonde de santé et affichage page Web |
| app01 / app02 | `/api/health` | GET | `200` | Sonde de santé HAProxy (`httpchk`) |
| app01 / app02 | `/api/info` | GET | `200` | Écriture & lecture SQL (Tier 3) |
