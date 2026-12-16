# Architecture Technique : Infrastructure N-Tiers Haute Disponibilité

Ce document constitue le dossier d'architecture de référence du projet académique **"Mise en place d'une architecture N-tiers de haute disponibilité basée sur un load balancer open source"** déployée sur **Red Hat Enterprise Linux (RHEL 9.6)**.

---

## 1. Schéma Global de l'Architecture

### 1.1 Diagramme Détaillé des Flux et Composants

```
                                      [ CLIENTS EXTERNES ]
                                                |
                                                v  (HTTPS : 443 / HTTP : 80)
                              +------------------------------------+
                              |     VIP Flottante (VRRP Proto 112) |
                              |           192.168.15.200           |
                              +------------------------------------+
                                                |
                 +------------------------------+------------------------------+
                 |                                                             |
                 v                                                             v
+---------------------------------+                           +---------------------------------+
|        LB1 (MASTER VRRP)        |      Annonces VRRP 1s     |        LB2 (BACKUP VRRP)        |
|  - IP : 192.168.15.129          |<=========================>|  - IP : 192.168.15.217          |
|  - Keepalived (Priorité 101)    |    (Multicast 224.0.0.18) |  - Keepalived (Priorité 100)    |
|  - HAProxy 2.8 (Terminaison SSL)|                           |  - HAProxy 2.8 (Terminaison SSL)|
|  - Sondes de santé locales      |                           |  - Sondes de santé locales      |
|  - SELinux Enforcing / Firewall |                           |  - SELinux Enforcing / Firewall |
+---------------------------------+                           +---------------------------------+
                 \                                                             /
                  \-----------------------------+-----------------------------/
                                                |
                                                v
=================================================================================================
                                    ENVIRONNEMENT CONTENEURISÉ
=================================================================================================
                                                |
                                                v
                                         [ frontend-net ]
                                                |
                        +-----------------------+-----------------------+
                        |                                               |
                        v                                               v
             +---------------------+                         +---------------------+
             |    web01 (Nginx)    |                         |    web02 (Nginx)    |
             |   Port hôte: 8081   |                         |   Port hôte: 8082   |
             +---------------------+                         +---------------------+
                        \                                               /
                         \----------------------+----------------------/
                                                |
                                                v
                                         [ backend-net ]
                                                |
                        +-----------------------+-----------------------+
                        |                       |                       |
                        v                       v                       v
             +---------------------+ +---------------------+ +---------------------+
             |    app01 (Flask)    | |    app02 (Flask)    | |    app03 (Flask)    |
             |  Port interne 5000  | |  Port interne 5000  | |  Port interne 5000  |
             |   UID non-root 10001| |   UID non-root 10001| |   UID non-root 10001|
             +---------------------+ +---------------------+ +---------------------+
                        \                       |                       /
                         \----------------------+----------------------/
                                                |
                                                v
                                      [ db-net (internal) ]
                                                |
                        +-----------------------+-----------------------+
                        |                       |                       |
                        v                       v                       v
             +---------------------+ +---------------------+ +---------------------+
             |    mariadb-node1    |<==== Réplication =====>|    mariadb-node2    |
             |      (Volume 1)     |     Galera Synchrone  |      (Volume 2)     |
             +---------------------+ +---------------------+ +---------------------+
                        ^                                               ^
                        |============= Réplication Galera ==============|
                        v                                               v
             +---------------------+
             |    mariadb-node3    |
             |      (Volume 3)     |
             +---------------------+
```

---

## 2. Plan d'Adressage IP et Matrice Réseau

| Composant | Hôte / Nœud | Interface / Réseau | Adresse IP / Port | Rôle & Justification |
| :--- | :--- | :--- | :--- | :--- |
| **VIP Flottante** | Virtuelle (VRRP) | `ens160:vip` | `192.168.15.200:443, 80` | Point d'entrée unique et résilient pour les clients |
| **Nœud LB1** | RHEL 9.6 Physique/VM | `ens160` | `192.168.15.129` | Nœud Master VRRP (Priorité 101) & HAProxy actif |
| **Nœud LB2** | RHEL 9.6 Physique/VM | `ens160` | `192.168.15.217` | Nœud Backup VRRP (Priorité 100) & HAProxy passif |
| **Stats HAProxy** | LB1 / LB2 | `ens160` | `TCP 8404` | Dashboard d'administration sécurisé |
| **VRRP Heartbeat** | LB1 $\leftrightarrow$ LB2 | Multicast `224.0.0.18` | `Protocole IP 112` | Échange continu d'état de vie entre les répartiteurs |
| **web01 (Tier 1)** | Conteneur Docker | `frontend-net` / Hôte | `127.0.0.1:8081` | Premier serveur Web Nginx (Reverse Proxy) |
| **web02 (Tier 1)** | Conteneur Docker | `frontend-net` / Hôte | `127.0.0.1:8082` | Deuxième serveur Web Nginx (Reverse Proxy) |
| **app01..03 (Tier 2)** | Conteneurs Docker | `backend-net` | `app01..03:5000` | 3 réplicas API Python Flask (Non-root UID 10001) |
| **MariaDB (Tier 3)** | Conteneurs Docker | `db-net (internal)` | `mariadb-node1..3:3306` | Cluster Galera multi-master à réplication synchrone |

---

## 3. Justification Comparative des Choix Technologiques

### 3.1 Load Balancer : HAProxy vs Nginx vs Traefik

| Critère | HAProxy (Choisi pour Tier 0) | Nginx (Choisi pour Tier 1) | Traefik |
| :--- | :--- | :--- | :--- |
| **Rôle Principal** | **Répartiteur pur et optimiseur de flux (L4/L7)** | Serveur Web, Reverse Proxy et cache | Proxy inverse dynamique pour microservices |
| **Performance pure** | **Exceptionnelle** (moteur événementiel mono/multi-thread optimisé, latence ultra-faible) | Excellente, mais orientée service de contenu statique et proxy | Bonne, mais écrite en Go (empreinte mémoire et garbage collection) |
| **Surveillance de santé** | **Sondes actives très granulaires** (`httpchk`, `tcp-check`, gestion dynamique des poids) | Sondes passives basiques en version Open Source (actives réservées à Nginx Plus payant) | Découverte de services dynamique via API Docker |
| **Observabilité** | Dashboard natif complet (`:8404`), métriques temps réel et socket d'administration CLI | Logs verbeux, métriques avancées limitées en version gratuite | Dashboard graphique élégant orienté conteneurs |
| **Sécurité noyau** | Chroot natif, drop privilèges utilisateur, intégration stricte SELinux RHEL | Exécution multi-processus standard | Processus dynamique nécessitant un accès au socket `/var/run/docker.sock` (risque de sécurité) |

> **Arbitrage architectural :**  
> Nous avons retenu **HAProxy** en frontal (Tier 0) pour sa robustesse éprouvée, sa terminaison SSL centralisée, ses sondes actives gratuites et son tableau de bord complet sans licence commerciale. **Nginx** est conservé au Tier 1 pour assainir les flux HTTP et distribuer les requêtes vers les applications.

---

### 3.2 Haute Disponibilité Réseau : Keepalived (VRRP)

- **Pourquoi Keepalived ?**  
  Keepalived implémente le standard ouvert **VRRP (RFC 5798)**. Contrairement à des solutions plus lourdes comme Pacemaker/Corosync conçues pour le clustering de stockage complexe (fencing STONITH), Keepalived est léger, ultra-spécialisé dans la gestion d'adresses IP virtuelles flottantes, et s'interface parfaitement avec HAProxy grâce aux scripts de surveillance (`vrrp_script` / `track_script`).
- **Élimination du SPOF :** Si le processus HAProxy ou le système d'exploitation du Master est défaillant, la priorité VRRP diminue immédiatement (`weight -2`), provoquant l'appropriation de la VIP par LB2 en moins de 2 secondes.

---

### 3.3 Base de Données : MariaDB Galera Cluster vs PostgreSQL

| Critère | MariaDB Galera Cluster (Choisi) | PostgreSQL (Streaming Replication) |
| :--- | :--- | :--- |
| **Type de Réplication** | **Synchrone Multi-Master Actif/Actif** | Asynchrone (ou synchrone Primaire / Secondaire Actif/Passif) |
| **Point Unique d'Écriture** | **Aucun** : tous les nœuds acceptent les écritures | **Oui** : le Primaire seul écrit ; les Répliques sont en lecture seule |
| **Tolérance de Panne** | Automatique et instantanée (pas de bascule applicative requise) | Nécessite un orchestrateur externe (Patroni, repmgr) pour promouvoir un nœud |
| **Perte de données (RPO)** | **RPO = 0** : aucune transaction validée n'est perdue | RPO > 0 en asynchrone ; latence accrue en synchrone bi-nœud |
| **Gestion du Quorum** | **Native** (3 nœuds garantissent l'absence de Split-Brain par vote majoritaire > 50%) | Nécessite un arbitre externe (witness) pour éviter le split-brain |

> **Arbitrage architectural :**  
> Le cluster **MariaDB Galera à 3 nœuds** a été sélectionné car il garantit une réplication multi-maître sans SPOF applicatif et prévient tout Split-Brain grâce à son mécanisme de quorum natif.

---

## 4. Mesures de Sécurité Appliquées

1. **SELinux Strict en Mode `Enforcing`** :
   - Aucun abaissement de sécurité : `setenforce 1` permanent.
   - Booléen `haproxy_connect_any = 1` activé pour autoriser le relayage vers les ports applicatifs.
   - Booléen `keepalived_unconfined_script_t = 1` pour permettre l'exécution des sondes de suivi.
   - Contextes de fichiers restaurés avec `restorecon -Rv`.
2. **Filtrage Granulaire Firewalld** :
   - Ouverture exclusive des flux nécessaires : HTTP (80/tcp), HTTPS (443/tcp), Stats (8404/tcp).
   - **Autorisation spécifique du protocole IP numéro 112 (VRRP)** pour éliminer tout risque de Split-Brain.
3. **Segmentation Réseau Conteneurisée (Défense en Profondeur)** :
   - `frontend-net` : Accessible uniquement par HAProxy et Nginx.
   - `backend-net` : Sas étanche entre Nginx et les conteneurs Flask.
   - `db-net (internal: true)` : **Isolation totale du stockage**. Aucun conteneur Web ni entité externe ne peut router de paquets vers la base de données.
4. **Moindre Privilège dans les Conteneurs** :
   - L'API s'exécute avec un utilisateur dédié sans privilège (`UID 10001`).
5. **Gestion Sécurisée des Secrets** :
   - Aucun mot de passe inscrit dans les manifestes Compose. Fichier `.env` isolé et protégé par `.gitignore`.
6. **Durcissement Noyau (Kernel Sysctl)** :
   - Protection anti-spoofing (`rp_filter = 1`), protection contre le déni de service SYN flood (`tcp_syncookies = 1`), rejet des redirections ICMP malveillantes.
   - Préservation contrôlée de `net.ipv4.ip_nonlocal_bind = 1` pour la liaison VIP.

---

## 5. Procédure de Déploiement Reproductible

### Étape 1 : Préparation de l'Hôte RHEL 9.6 (Sur LB1 et LB2)
```bash
sudo ./scripts/setup_rhel_host.sh
sudo ./scripts/setup_docker.sh
```

### Étape 2 : Déploiement des Tiers Applicatifs (Sur l'Hôte Docker)
```bash
cd docker
cp .env.example .env   # Adapter les mots de passe si nécessaire
sudo docker compose build
sudo docker compose up -d
sudo docker compose ps
```

### Étape 3 : Déploiement de HAProxy avec Terminaison SSL
```bash
sudo ./scripts/05-setup-haproxy.sh
```

### Étape 4 : Déploiement de Keepalived (VRRP)
- **Sur LB1 (Master)** :
  ```bash
  sudo ./scripts/06-setup-keepalived.sh master ens160 192.168.15.200
  ```
- **Sur LB2 (Backup)** :
  ```bash
  sudo ./scripts/06-setup-keepalived.sh backup ens160 192.168.15.200
  ```

---

## 6. Matrice des Scénarios de Test et Recette

| # | Scénario de Test | Déclencheur / Action | Résultat Attendu | Commande de Vérification |
| :---: | :--- | :--- | :--- | :--- |
| **1** | **Répartition de Charge** | Rafale de requêtes curl vers la VIP | Alternance cyclique entre les nœuds Nginx et Flask (100% de succès HTTP 200) | `./tests/01_test_load_balancing.sh 192.168.15.200` |
| **2** | **Crash Réplica App** | `docker stop app01` | Continuité transparente : Nginx redirige instantanément vers `app02` et `app03` sans perte de session | `./tests/02_test_app_failure.sh 192.168.15.200` |
| **3** | **Basculement VIP VRRP** | `systemctl stop haproxy` sur LB1 | La VIP migre sur LB2 en < 2 secondes ; le trafic HTTPS continue d'aboutir ; failback nominal au rétablissement | `./tests/03_test_lb_failover.sh 192.168.15.200` |
| **4** | **Panne Nœud MariaDB** | `docker stop mariadb-node2` | Quorum maintenu (2/3) : écritures et lectures SQL ininterrompues via `/db` ; resynchronisation automatique au redémarrage | `./tests/04_test_database_failure.sh 192.168.15.200` |
| **5** | **Test de Charge & Résilience**| Injection de 1000 req / 20 conc (`ab`) avant et pendant panne | Taux d'échec de 0% (aucune requête perdue), stabilité du débit sous contrainte | `./tests/05_test_benchmark_ab_wrk.sh 192.168.15.200` |
