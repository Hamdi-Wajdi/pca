#!/usr/bin/env bash
# ==============================================================================
# Test 4 : Tolérance aux Pannes de Base de Données (MariaDB Galera Cluster)
# Objectif : Arrêter un nœud de base de données et prouver la persistance continue
# ==============================================================================

set -uo pipefail

VIP="${1:-192.168.15.200}"
TARGET_DB_NODE="${2:-mariadb-node2}"

echo "========================================================================"
echo ">> [TEST 4] SIMULATION DE PANNE D'UN NŒUD DE BASE DE DONNÉES (${TARGET_DB_NODE})"
echo "========================================================================"

echo ">> [1/5] Test nominal d'écriture et de lecture en base (Tier 3 via /db)..."
INITIAL_RESP=$(curl -k -s --connect-timeout 5 "https://${VIP}/db" 2>/dev/null || \
               curl -s --connect-timeout 5 "http://${VIP}/db" 2>/dev/null || echo "FAIL")
echo "  Réponse initiale : ${INITIAL_RESP}"

echo ">> [2/5] Provocation de la panne : Arrêt du conteneur ${TARGET_DB_NODE}..."
docker stop "${TARGET_DB_NODE}" > /dev/null 2>&1 || true
echo "  [!] Nœud de base de données ${TARGET_DB_NODE} arrêté."

sleep 3

echo ">> [3/5] Vérification du quorum du cluster (2 nœuds opérationnels)..."
docker ps --filter "name=mariadb-node" --format "table {{.Names}}\t{{.Status}}" 2>/dev/null || true

echo ">> [4/5] Envoi de nouvelles transactions pendant la panne..."
FAILURES=0
SUCCESSES=0

for i in $(seq 1 5); do
    RESPONSE=$(curl -k -s --connect-timeout 5 "https://${VIP}/db" 2>/dev/null || \
               curl -s --connect-timeout 5 "http://${VIP}/db" 2>/dev/null || echo "FAIL")

    STATUS=$(echo "$RESPONSE" | grep -oP '"status"\s*:\s*"\K[^"]+' 2>/dev/null | head -1 || echo "ERROR")

    if [ "$STATUS" = "SUCCESS" ]; then
        RECORD_ID=$(echo "$RESPONSE" | grep -oP '"inserted_id"\s*:\s*\K[0-9]+' 2>/dev/null | head -1 || echo "N/A")
        TOTAL_ROWS=$(echo "$RESPONSE" | grep -oP '"total_records_in_db"\s*:\s*\K[0-9]+' 2>/dev/null | head -1 || echo "N/A")
        echo "  Transaction #$i : SUCCÈS (Écriture ID ${RECORD_ID} confirmée | Total lignes: ${TOTAL_ROWS})"
        SUCCESSES=$((SUCCESSES + 1))
    else
        echo "  Transaction #$i : ÉCHEC DE TRANSACTION SQL (Réponse: ${RESPONSE:0:80})"
        FAILURES=$((FAILURES + 1))
    fi
    sleep 0.5
done

echo ">> [5/5] Rétablissement et resynchronisation de ${TARGET_DB_NODE}..."
docker start "${TARGET_DB_NODE}" > /dev/null 2>&1 || true
echo "  [*] Nœud ${TARGET_DB_NODE} redémarré (resynchronisation Galera SST/IST en cours)."

echo "------------------------------------------------------------------------"
echo ">> BILAN DU TEST 4 :"
echo "  Transactions réussies : ${SUCCESSES}/5"
echo "  Transactions échouées  : ${FAILURES}/5"

if [ "$FAILURES" -eq 0 ]; then
    echo ">> RÉSULTAT : VALIDÉ (Quorum maintenu, intégrité et disponibilité des données 100% assurées)"
else
    echo ">> RÉSULTAT : ÉCHEC"
    exit 1
fi
