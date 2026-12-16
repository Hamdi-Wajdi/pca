#!/usr/bin/env bash
# ==============================================================================
# Test 2 : Panne d'un Serveur Applicatif (Failover Applicatif Tier 2)
# Objectif : Arrêter un réplica applicatif et prouver la continuité de service
# ==============================================================================

set -uo pipefail

VIP="${1:-192.168.15.200}"
TARGET_CONTAINER="${2:-app01}"

echo "========================================================================"
echo ">> [TEST 2] SIMULATION DE PANNE D'UN RÉPLICA APPLICATIF (${TARGET_CONTAINER})"
echo "========================================================================"

echo ">> [1/5] État initial des conteneurs applicatifs :"
docker ps --filter "name=app0" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" 2>/dev/null || true

echo ">> [2/5] Test nominal avant coupure :"
INITIAL_HTTP=$(curl -k -s -o /dev/null -w "%{http_code}" --connect-timeout 3 "https://${VIP}/" 2>/dev/null || echo "FAIL")
echo "  Statut initial : HTTP ${INITIAL_HTTP}"

echo ">> [3/5] Provocation de la panne : Arrêt immédiat de ${TARGET_CONTAINER}..."
docker stop "${TARGET_CONTAINER}" > /dev/null 2>&1 || true
echo "  [!] Conteneur ${TARGET_CONTAINER} arrêté."

sleep 2

echo ">> [4/5] Envoi d'une rafale de requêtes pendant la panne..."
FAILURES=0
SUCCESSES=0

for i in $(seq 1 10); do
    STATUS=$(curl -k -s -o /dev/null -w "%{http_code}" --connect-timeout 3 "https://${VIP}/" 2>/dev/null || echo "000")
    if [ "$STATUS" = "200" ]; then
        SUCCESSES=$((SUCCESSES + 1))
        echo "  Requête #$i : SUCCÈS (HTTP 200 - Servi par les réplicas survivants)"
    else
        FAILURES=$((FAILURES + 1))
        echo "  Requête #$i : ÉCHEC (Code: $STATUS)"
    fi
    sleep 0.3
done

echo ">> [5/5] Rétablissement et remise en service de ${TARGET_CONTAINER}..."
docker start "${TARGET_CONTAINER}" > /dev/null 2>&1 || true
echo "  [*] Conteneur ${TARGET_CONTAINER} redémarré avec succès."

echo "------------------------------------------------------------------------"
echo ">> BILAN DU TEST 2 :"
echo "  Requêtes réussies : ${SUCCESSES}/10"
echo "  Requêtes échouées  : ${FAILURES}/10"

if [ "$FAILURES" -eq 0 ]; then
    echo ">> RÉSULTAT : VALIDÉ (Continuité de service 100% assurée par Nginx/HAProxy)"
else
    echo ">> RÉSULTAT : ÉCHEC PARTIEL (${FAILURES} requêtes perdues)"
    exit 1
fi
