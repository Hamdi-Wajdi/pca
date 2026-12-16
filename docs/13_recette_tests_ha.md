# Cahier de Recette et Procédure de Tests HA

Ce document spécifie les 5 scénarios de tests de validation de l'architecture N-tiers haute disponibilité, leurs commandes de vérification manuelles et leurs résultats attendus.

---

## Scénario 1 : Répartition de Charge (Load Balancing)

### 1.1 Description
Démontre que les requêtes successives adressées à la VIP sont réparties de manière équitable et alternée par HAProxy vers les serveurs Web Nginx et les réplicas applicatifs (Round-Robin).

### 1.2 Commande d'Exécution du Script
```bash
./tests/01_test_load_balancing.sh 192.168.15.200 12
```

### 1.3 Commandes de Vérification Manuelles
```bash
# Vérifier la répartition directe avec curl
for i in {1..6}; do
    curl -k -s https://192.168.15.200/ | grep -oP '(?<=class="badge">)[^<]+'
done

# Vérifier les compteurs de répartition en direct sur HAProxy
curl -s -u admin:AdminSecure2026! http://192.168.15.200:8404/stats | grep -E "(web01|web02)"
```

### 1.4 Résultat Attendu
- Alternance des instances ayant servi la requête ($1 \to 2 \to 3 \to 1 \dots$).
- Taux de répartition statistique proche de 50% sur chaque serveur Nginx et 33% sur chaque réplica Flask.
- 0% d'échec HTTP (100% de code `200 OK`).

---

## Scénario 2 : Panne d'un Serveur Applicatif (`docker stop`)

### 2.1 Description
Vérifie la résilience du Tier 2 lors du crash impromptu d'un réplica applicatif (`app01`). Nginx doit détecter la défaillance via ses sondes et réorienter instantanément les requêtes vers les survivants (`app02`, `app03`).

### 2.2 Commande d'Exécution du Script
```bash
./tests/02_test_app_failure.sh 192.168.15.200 app01
```

### 2.3 Commandes de Vérification Manuelles
```bash
# 1. Simuler la panne
docker stop app01

# 2. Vérifier l'état des conteneurs
docker ps --filter "name=app0"

# 3. Émettre des requêtes pendant la coupure
for i in {1..5}; do
    curl -k -s -o /dev/null -w "Code: %{http_code}\n" https://192.168.15.200/
done

# 4. Rétablir le réplica
docker start app01
```

### 2.4 Résultat Attendu
- Aucune erreur HTTP `502 Bad Gateway` ni `503 Service Unavailable`.
- Les requêtes sont absorbées de façon transparente par `app02` et `app03`.
- Dès son redémarrage, `app01` repasse `healthy` et réintègre le pool de charge sans rechargement de service.

---

## Scénario 3 : Panne du HAProxy Master (Basculement VRRP vers LB2)

### 3.1 Description
Valide le basculement transparent de l'adresse IP Virtuelle flottante (`192.168.15.200`) depuis le nœud MASTER (LB1) vers le nœud BACKUP (LB2) en cas d'arrêt du service HAProxy ou de coupure réseau du Master.

### 3.2 Commande d'Exécution du Script
```bash
./tests/03_test_lb_failover.sh 192.168.15.200 192.168.15.129 192.168.15.217
```

### 3.3 Commandes de Vérification Manuelles
```bash
# 1. Sur LB1 : Arrêter le démon HAProxy
sudo systemctl stop haproxy

# 2. Sur LB2 : Vérifier la prise de la VIP
ip addr show dev ens160
# Doit afficher : inet 192.168.15.200/24 scope global secondary ens160:vip

# 3. Sur LB2 : Vérifier les logs Keepalived
sudo journalctl -u keepalived -n 10 --no-pager
# Doit afficher : (VI_STATIC) Entering MASTER STATE

# 4. Depuis le poste client : Tester l'accès à la VIP
curl -k -I https://192.168.15.200/

# 5. Sur LB1 : Relancer HAProxy (Failback)
sudo systemctl start haproxy
```

### 3.4 Résultat Attendu
- Temps de convergence VRRP inférieur à 2 secondes.
- La VIP disparaît de LB1 et s'active sur LB2.
- Le service HTTPS reste accessible sans changement d'URL pour le client.
- Au redémarrage de HAProxy sur LB1, sa priorité repasse à 101 et il reprend la VIP (`preempt`).

---

## Scénario 4 : Panne d'un Nœud de Base de Données (Galera Quorum)

### 4.1 Description
Démontre que l'arrêt forcé d'un des 3 nœuds MariaDB Galera ne compromet ni les lectures ni les écritures transactionnelles grâce au maintien du quorum (2 nœuds actifs sur 3, majorité > 50%).

### 4.2 Commande d'Exécution du Script
```bash
./tests/04_test_database_failure.sh 192.168.15.200 mariadb-node2
```

### 4.3 Commandes de Vérification Manuelles
```bash
# 1. Couper le nœud 2
docker stop mariadb-node2

# 2. Vérifier la taille du cluster vue par le nœud 1 restant
docker exec -it mariadb-node1 mariadb -u root -pRootSuperSecurePassword2026! \
    -e "SHOW STATUS LIKE 'wsrep_cluster_size';"
# Doit afficher Value: 2

# 3. Effectuer une écriture et lecture via l'API
curl -k -s https://192.168.15.200/db | jq .

# 4. Relancer le nœud 2
docker start mariadb-node2
```

### 4.4 Résultat Attendu
- `status: "SUCCESS"` et enregistrement SQL validé avec un nouvel ID incrémenté.
- Aucune perte d'intégrité de données.
- Au redémarrage de `mariadb-node2`, le protocole Galera IST (Incremental State Transfer) synchronise automatiquement le nœud sans bloquer le cluster.

---

## Scénario 5 : Test de Charge Comparatif (Apache Benchmark - `ab`)

### 5.1 Description
Mesure et compare le comportement du cluster sous une charge soutenue (ex: 1000 requêtes avec 20 connexions concurrentes) en condition nominale versus en condition dégradée (1 réplica coupé).

### 5.2 Commande d'Exécution du Script
```bash
./tests/05_test_benchmark_ab_wrk.sh 192.168.15.200 1000 20
```

### 5.3 Commandes de Vérification Manuelles
```bash
# Exécution manuelle du benchmark
ab -k -n 1000 -c 20 https://192.168.15.200/

# Visualisation en temps réel de la charge sur HAProxy
# Ouvrir le navigateur sur http://192.168.15.200:8404/stats
```

### 5.4 Résultat Attendu
- **Condition nominale** : Débit élevé, latence faible, **0 requêtes échouées**.
- **Condition dégradée** : Légère augmentation de la latence, mais **0 requêtes échouées (0% packet loss)**.
- Démontre la résilience et l'élasticité de l'architecture N-tiers.
