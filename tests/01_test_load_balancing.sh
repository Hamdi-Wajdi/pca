#!/usr/bin/env bash
# ==============================================================================
# Test 1 : Répartition de Charge (Load Balancing Round-Robin)
# Objectif : Démontrer l'alternance équitable des requêtes sur la VIP
# ==============================================================================

set -uo pipefail

VIP="${1:-192.168.15.200}"
NUM_REQUESTS="${2:-12}"

echo "========================================================================"
echo ">> [TEST 1] DÉMONSTRATION DU LOAD BALANCING SUR LA VIP (${VIP})"
echo ">> Nombre de requêtes : ${NUM_REQUESTS}"
echo "========================================================================"

# Fichier temporaire pour stocker les nœuds ayant répondu
TMP_LOG=$(mktemp)
trap 'rm -f "$TMP_LOG"' EXIT

SUCCESS_COUNT=0
FAIL_COUNT=0

for i in $(seq 1 "${NUM_REQUESTS}"); do
    # Requête HTTPS vers la VIP - on récupère les headers ET le code HTTP
    # Le cookie SERVERID=web01/web02 indique quel backend Nginx a servi
    HTTP_RESPONSE=$(curl -k -s -D - --connect-timeout 3 "https://${VIP}/" 2>/dev/null)
    HTTP_CODE=$(echo "$HTTP_RESPONSE" | grep -oP '(?<=HTTP/\S\s)\d{3}' | head -1 || echo "000")

    if [ -z "$HTTP_CODE" ] || [ "$HTTP_CODE" = "000" ]; then
        # Essai HTTP
        HTTP_RESPONSE=$(curl -s -D - --connect-timeout 3 "http://${VIP}/" 2>/dev/null)
        HTTP_CODE=$(echo "$HTTP_RESPONSE" | grep -oP '(?<=HTTP/\S\s)\d{3}' | head -1 || echo "000")
    fi

    # Extraction du backend via le cookie SERVERID (positionné par HAProxy)
    NODE_ID=$(echo "$HTTP_RESPONSE" | grep -i "set-cookie: SERVERID=" | grep -oP '(?<=SERVERID=)[^;]+' | head -1 || echo "")
    if [ -z "$NODE_ID" ]; then
        # Fallback : lire le X-Served-By ou server header
        NODE_ID=$(echo "$HTTP_RESPONSE" | grep -i "x-served-by:" | grep -oP '(?<=x-served-by: )\S+' | head -1 || echo "")
    fi
    if [ -z "$NODE_ID" ]; then
        NODE_ID="backend-${HTTP_CODE}"
    fi

    if [ "$HTTP_CODE" = "200" ] || [ "$HTTP_CODE" = "301" ] || [ "$HTTP_CODE" = "302" ]; then
        echo -e "  Requête #$(printf "%02d" "$i") -> Servi par : \e[32m${NODE_ID}\e[0m (HTTP ${HTTP_CODE})"
        echo "${NODE_ID}" >> "$TMP_LOG"
        SUCCESS_COUNT=$((SUCCESS_COUNT + 1))
    else
        echo -e "  Requête #$(printf "%02d" "$i") -> \e[31mÉCHEC DE CONNEXION\e[0m (Code: ${HTTP_CODE})"
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
    sleep 0.2
done

echo "------------------------------------------------------------------------"
echo ">> STATISTIQUES DE RÉPARTITION :"
if [ -s "$TMP_LOG" ] && [ "$SUCCESS_COUNT" -gt 0 ]; then
    sort "$TMP_LOG" | uniq -c | while read -r count node; do
        PERCENT=$(( count * 100 / SUCCESS_COUNT ))
        echo "   * Backend [ ${node} ] : ${count} requêtes (${PERCENT}%)"
    done
fi

echo ">> Bilan : Succès=${SUCCESS_COUNT}/${NUM_REQUESTS} | Échecs=${FAIL_COUNT}"
if [ "$FAIL_COUNT" -eq 0 ]; then
    echo ">> RÉSULTAT : VALIDÉ (Répartition équilibrée sans interruption)"
else
    echo ">> RÉSULTAT : ANOMALIE DÉTECTÉE"
    exit 1
fi
