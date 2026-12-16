# Cahier de Recette et Tests de Validation (Failover & HA)

## 1. Objectifs des Tests

Valider expérimentalement :
1. **L'équilibrage de charge (Tier 1 & Tier 2)** : Répartition alternée des requêtes HTTP.
2. **La persistance des données (Tier 3)** : Enregistrement et lecture dans PostgreSQL à travers les nœuds applicatifs.
3. **Le basculement de la VIP en cas de panne de HAProxy** (panne applicative/service).
4. **Le basculement de la VIP en cas de panne du serveur Master** (panne système/réseau).
5. **La réintégration automatique (Failback)** lors du rétablissement du Master.

---

## 2. Procédure de Test 1 : Répartition de Charge

Depuis une machine cliente, exécuter une boucle de requêtes HTTP vers l'adresse VIP :

```bash
VIP="192.168.56.100"

for i in {1..10}; do
    curl -s http://${VIP}/ | grep -o 'Web-Node-0[1-2]'
done
```

**Résultat attendu :** Alternance équitable entre `Web-Node-01` et `Web-Node-02`.

---

## 3. Procédure de Test 2 : Validation N-Tiers (API et Base de Données)

Interrogation de l'endpoint applicatif :

```bash
curl -s http://${VIP}/api/info | jq .
```

**Résultat attendu :** Réponse JSON avec `database_tier3_status: "CONNECTED"` et incrémentation automatique du compteur `total_requests_recorded`.

---

## 4. Procédure de Test 3 : Simulation de Panne HAProxy (Master)

Sur **LB-01 (Master)** :
```bash
# Arrêt forcé de HAProxy
sudo systemctl stop haproxy
```

Sur **LB-02 (Backup)** :
```bash
# Observer l'attribution de la VIP
ip addr show
sudo journalctl -u keepalived -f
```

**Comportement attendu :**
1. Le script `check_haproxy.sh` de LB-01 renvoie un code de sortie `1`.
2. Keepalived soustrait le poids `weight -2` sur LB-01 (priorité passe de 101 à 99).
3. LB-02 (priorité 100) détecte l'absence ou la priorité inférieure du Master et bascule à l'état `MASTER`.
4. La VIP `192.168.56.100` est montée sur LB-02.
5. Les requêtes des clients continuent d'être servies sans interruption visible.

---

## 5. Procédure de Test 4 : Rétablissement du Master (Failback)

Sur **LB-01 (Master)** :
```bash
sudo systemctl start haproxy
```

**Comportement attendu :**
1. `check_haproxy.sh` repasse au statut OK (code 0).
2. La priorité de LB-01 redevient 101.
3. LB-01 réclame son rôle de `MASTER` et reprend la VIP.
4. LB-02 repasse automatiquement en mode `BACKUP`.
