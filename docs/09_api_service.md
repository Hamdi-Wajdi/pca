# Spécification et Documentation de l'API (Tier 2)

## 1. Description du Service

L'API hébergée dans `app/` constitue le **Tier 2 (Applicatif)** de notre architecture haute disponibilité.
Elle a été conçue pour démontrer de manière transparente :
1. **L'équilibrage de charge** via HAProxy grâce à l'affichage dynamique du `hostname` du conteneur ayant traité la requête.
2. **La surveillance d'état de santé (Healthcheck)** utilisée par les sondes `httpchk` de HAProxy.
3. **L'interaction bidirectionnelle (Lecture et Écriture)** avec la base de données PostgreSQL (**Tier 3**).

---

## 2. Spécification des Endpoints

### 2.1 `GET /` : Identification du Conteneur
- **Description** : Renvoie une page HTML/texte identifiant formellement l'instance de conteneur (`socket.gethostname()`) et l'adresse IP cliente (extraite via l'en-tête `X-Forwarded-For` positionné par HAProxy).
- **Code HTTP** : `200 OK`

### 2.2 `GET /health` : Sonde de Santé HAProxy
- **Description** : Endpoint ultra-léger sans requête en base de données, destiné aux vérifications haute fréquence (toutes les 2 secondes par HAProxy).
- **Format de réponse** : JSON
- **Exemple de payload** :
  ```json
  {
    "status": "UP",
    "container_hostname": "a1b2c3d4e5f6",
    "timestamp": "2026-11-18T00:58:00.000Z"
  }
  ```
- **Code HTTP** : `200 OK`

### 2.3 `GET /db` ou `POST /db` : Opérations Base de Données (Tier 3)
- **Description** :
  - **Écriture** : Insère automatiquement un enregistrement d'accès dans la table `audit_access` (ID généré, nom du conteneur, IP cliente, horodatage).
  - **Lecture** : Récupère le nombre total de lignes enregistrées et les 5 derniers accès.
- **Format de réponse** : JSON
- **Exemple de payload** :
  ```json
  {
    "status": "SUCCESS",
    "tier": "Tier 3 - Persistence (PostgreSQL)",
    "serviced_by_container": "app01",
    "write_operation": {
      "inserted_id": 42,
      "recorded_at": "2026-11-18T00:58:01.123456",
      "message": "Écriture validée depuis le conteneur app01"
    },
    "read_operation": {
      "total_records_in_db": 42,
      "last_5_entries": [ ... ]
    }
  }
  ```
- **Code HTTP** : `200 OK` (ou `503 Service Unavailable` en cas de coupure de la base).

---

## 3. Sécurité du Dockerfile

Le Dockerfile applique les recommandations de sécurité CIS et de conteneurisation moderne :
- **Image de base minimale** : `python:3.11-slim` (pas d'outils de compilation inutiles dans l'image finale).
- **Utilisateur non-root** : Création d'un groupe et d'un utilisateur `appuser` (UID `10001`). Aucun processus conteneurisé ne s'exécute en root.
- **Serveur WSGI de production** : Exécution via `gunicorn` (2 workers) plutôt que le serveur de développement Flask.
