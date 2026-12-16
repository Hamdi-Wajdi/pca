# Projet PCA : Architecture N-Tiers Haute Disponibilité

Ce projet académique implémente une **infrastructure N-tiers hautement disponible** basée sur **Keepalived**, **HAProxy** et **Docker** sous **Red Hat Enterprise Linux 9.5 (RHEL 9.5)**.

---

## 🖼️ Schéma d'Architecture

<p align="center">
  <img src="Architecture%20web%20haute%20disponibilit%C3%A9%20en%20quatre%20niveaux.png"
       alt="Architecture web haute disponibilité en quatre niveaux"
       width="100%">
</p>

> Ce schéma illustre les quatre niveaux de l'architecture : équilibrage de charge (Keepalived/HAProxy), tier Web (Nginx), tier Applicatif (API Flask) et tier Base de données (MySQL).

---

## 🔒 Règles de Sécurité Respectées
- **SELinux** : Strictement configuré en mode **`Enforcing`** (avec application des booléens et contextes requis).
- **firewalld** : Démon actif en permanence (ouverture du protocole VRRP 112 et des ports HTTP/HTTPS/Stats).
- **Reproductibilité intégrale** : Scripts automatisés (`scripts/`) et fichiers de configuration types (`config/`).

---

## 📂 Structure du Répertoire

```text
PCA/
├── docs/                      # Documentation complète pas à pas
│   ├── 01_architecture.md     # Spécification et décomposition N-tiers & HA
│   ├── 02_prerequis_rhel9.md   # Prérequis DNF, Sysctl, SELinux et firewalld
│   ├── 03_keepalived.md       # Configuration VRRP (Master / Backup / VIP)
│   ├── 04_haproxy.md          # Répartition de charge L7/L4 et dashboard
│   ├── 05_docker_services.md  # Conteneurisation des tiers Web, App et DB
│   └── 06_validation_tests.md # Cahier de recette et tests de basculement (Failover)
├── config/                    # Fichiers de configuration des services
│   ├── keepalived/            # keepalived-master.conf, backup.conf, check script
│   └── haproxy/               # haproxy.cfg optimisé
├── docker/                    # Déploiement multi-conteneurs
│   ├── app/                   # Tier 2 : API Flask REST & sondes
│   ├── web/                   # Tier 1 : Nginx & page statique
│   └── docker-compose.yml     # Orchestration des réseaux isolés et volumes
└── scripts/                   # Scripts d'automatisation
    ├── setup_rhel_host.sh     # Installation dnf, sysctl, firewalld, SELinux
    ├── setup_docker.sh        # Installation officielle Docker CE sur RHEL 9.5
    ├── deploy_ha.sh           # Déploiement automatique selon le rôle (master/backup)
    └── test_failover.sh       # Script de test de charge et basculement
```

---

## 🚀 Guide de Démarrage Rapide

### 1. Sur les deux nœuds (Master et Backup)
Exécuter la préparation système RHEL 9.5 et l'installation de Docker :
```bash
sudo ./scripts/setup_rhel_host.sh
sudo ./scripts/setup_docker.sh
```

### 2. Démarrage des conteneurs applicatifs (Tier 1, 2 et 3)
```bash
cd docker
sudo docker compose up -d
```

### 3. Déploiement de la Haute Disponibilité
- **Sur le nœud Master (LB-01)** :
  ```bash
  sudo ./scripts/deploy_ha.sh master eth0 192.168.56.100
  ```
- **Sur le nœud Backup (LB-02)** :
  ```bash
  sudo ./scripts/deploy_ha.sh backup eth0 192.168.56.100
  ```

### 4. Supervision & Tests
- Tableau de bord HAProxy : `http://192.168.56.100:8404/stats` (Identifiants : `admin` / `AdminSecure2026!`)
- Test de basculement continu :
  ```bash
  ./scripts/test_failover.sh 192.168.56.100
  ```