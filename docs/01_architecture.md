# Architecture N-Tiers Haute Disponibilité (HA)

## 1. Contexte et Objectifs

Ce projet a pour objectif la conception et le déploiement d'une infrastructure académique et professionnelle **N-tiers à haute disponibilité** (High Availability - HA) articulée autour d'un système de répartition de charge open source sous **Red Hat Enterprise Linux 9.5 (RHEL 9.5)**.

L'infrastructure vise à :
1. **Éliminer tout point unique de défaillance (Single Point of Failure - SPOF)** au niveau de la passerelle d'accès et des couches applicatives.
2. **Garantir la continuité de service** grâce à un basculement automatique et transparent (failover) piloté par le protocole VRRP (**Keepalived**).
3. **Distribuer efficacement les charges** entrantes sur le palier Web/Présentation via un proxy inverse et répartiteur performant (**HAProxy**).
4. **Isoler et segmenter les composants** selon le paradigme N-tiers à l'aide de **Docker & Docker Compose**.
5. **Maintenir un haut niveau de sécurité** opérationnelle avec **SELinux en mode Enforcing** et le pare-feu **firewalld** strictement configuré sans jamais abaisser les défenses du noyau.

---

## 2. Décomposition des Tiers

```
                       +-----------------------------------+
                       |      Clients / Navigateurs        |
                       +-----------------------------------+
                                         |
                                         v
                 [ VIP Flottante : 192.168.56.100 (ex.) ]
                                         |
     +-----------------------------------+-----------------------------------+
     |                                                                       |
     v                                                                       v
+-----------------------------+                         +-----------------------------+
|   LB-01 (Master VRRP)       |       VRRP Heartbeat    |   LB-02 (Backup VRRP)       |
|  - RHEL 9.5                 |<----------------------->|  - RHEL 9.5                 |
|  - Keepalived (Priorité 101)|   (Protocole IP 112)    |  - Keepalived (Priorité 100)|
|  - HAProxy (Port 80/443)    |                         |  - HAProxy (Port 80/443)    |
|  - firewalld / SELinux      |                         |  - firewalld / SELinux      |
+-----------------------------+                         +-----------------------------+
               \                                                       /
                \--------------------------+--------------------------/
                                           |
                                           v
                       +---------------------------------------+
                       |      TIER 1 : PRÉSENTATION / WEB      |
                       |  - Nginx Web-01 (Docker)              |
                       |  - Nginx Web-02 (Docker)              |
                       +---------------------------------------+
                                           |
                                           v
                       +---------------------------------------+
                       |      TIER 2 : MÉTIER / APPLICATION    |
                       |  - Backend API App-01 (Docker)        |
                       |  - Backend API App-02 (Docker)        |
                       +---------------------------------------+
                                           |
                                           v
                       +---------------------------------------+
                       |      TIER 3 : PERSISTANCE / DONNÉES   |
                       |  - Base de données PostgreSQL / MariaDB|
                       |  - Volume sécurisé persistant         |
                       +---------------------------------------+
```

### Tier 0 : Haute Disponibilité Réseau (VRRP / Keepalived)
- **Rôle** : Fournir une adresse IP Virtuelle (VIP) flottante partagée entre deux nœuds d'équilibrage de charge (`LB-01` et `LB-02`).
- **Protocole** : VRRP v2/v3 (Virtual Router Redundancy Protocol, protocole IP standardisé `112`).
- **Mécanisme** : Le nœud Master annonce régulièrement son état de vie ("heartbeat"). Un script de surveillance locale (`check_haproxy`) vérifie en continu le processus et le port de HAProxy. Si HAProxy ou le nœud Master faillit, le nœud Backup s'approprie immédiatement la VIP sans interruption pour les utilisateurs.

### Tier 0.5 : Répartition de Charge (HAProxy)
- **Rôle** : Répartiteur de charge applicatif (L7) et transport (L4).
- **Fonctionnalités** :
  - Terminaison de flux HTTP/HTTPS.
  - Sondes de santé actives (`health checks`) vers les serveurs du Tier 1.
  - Algorithmes de répartition configurables (`roundrobin`, `leastconn`, persistance de session `stick-table` ou cookies).
  - Tableau de bord de métriques sécurisé sur le port dédié `8404`.

### Tier 1 : Présentation / Web (Conteneurs Docker)
- Serveurs Web légers et rapides (Nginx) servant les contenus statiques ou routant les requêtes dynamiques vers le palier applicatif.
- Redondance N+1.

### Tier 2 : Traitement Métier / Applicatif (Conteneurs Docker)
- Services applicatifs exécutant la logique métier (API REST, middleware).
- Isolation sur un réseau Docker privé non accessible directement depuis l'extérieur.

### Tier 3 : Persistance / Données (Conteneurs Docker avec volumes)
- Base de données relationnelle sécurisée (PostgreSQL / MariaDB).
- Accessible exclusivement par les conteneurs du Tier 2 (Backend).

---

## 3. Matrice Réseau et Ports

| Source | Destination | Protocole / Port | Rôle / Justification |
| :--- | :--- | :--- | :--- |
| Clients Externes | VIP (LB-01 / LB-02) | TCP 80 (HTTP) | Trafic web public standard |
| Clients Externes | VIP (LB-01 / LB-02) | TCP 443 (HTTPS) | Trafic web sécurisé TLS |
| LB-01 | LB-02 (et inverse) | IP Proto 112 (VRRP) | Annonces de battement de cœur Keepalived |
| Admin / Superviseur | LB-01 / LB-02 | TCP 8404 | Dashboard statistique HAProxy (authentifié) |
| LB-01 / LB-02 | Tier 1 (Web nodes) | TCP 8080, 8081 | Distribution du trafic et health checks |
| Tier 1 | Tier 2 (App nodes) | TCP 3000, 5000 | Appels RPC / REST internes |
| Tier 2 | Tier 3 (Database) | TCP 5432 (PostgreSQL) | Requêtes SQL applicatives |

---

## 4. Politique de Sécurité RHEL 9.5

- **SELinux** :
  - Mode : **`Enforcing`**.
  - Permettre à HAProxy d'établir des connexions sortantes vers n'importe quel port avec le booléen :
    `setsebool -P haproxy_connect_any 1`
  - Permettre à Keepalived d'exécuter des scripts de vérification avec le contexte et les attributs corrects (`keepalived_unconfined_script_t` ou contexte adapté).
- **firewalld** :
  - Zone par défaut : `public`.
  - Autorisations explicites :
    - `firewall-cmd --permanent --add-service=http`
    - `firewall-cmd --permanent --add-service=https`
    - `firewall-cmd --permanent --add-protocol=vrrp` (crucial pour le protocole 112 de Keepalived)
    - `firewall-cmd --permanent --add-port=8404/tcp`
    - `firewall-cmd --reload`
