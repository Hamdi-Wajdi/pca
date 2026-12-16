#!/usr/bin/env bash
# ==============================================================================
# Script : test_failover.sh
# Rôle   : Test automatisé du load balancing et du basculement VIP
# Usage  : ./test_failover.sh [VIP]
# ==============================================================================

set -euo pipefail

VIP="${1:-192.168.56.100}"

echo "========================================================================"
echo ">> [TEST 1] Vérification de l'accès à la VIP ($VIP)..."
echo "========================================================================"
if ! curl --connect-timeout 2 -sf "http://$VIP" > /dev/null; then
    echo "ERREUR : La VIP $VIP n'est pas joignable sur le port 80 !" >&2
    exit 1
fi
echo "OK : VIP accessible !"

echo "========================================================================"
echo ">> [TEST 2] Test de répartition Round-Robin (10 requêtes)"
echo "========================================================================"
for i in {1..10}; do
    RESPONSE=$(curl -s "http://$VIP" | grep -o 'Web-Node-0[1-2]' || echo "Erreur")
    echo "  Requête #$i -> Nœud servi : $RESPONSE"
    sleep 0.3
done

echo "========================================================================"
echo ">> [TEST 3] Test du palier Applicatif et Base de données (API /api/info)"
echo "========================================================================"
API_RESPONSE=$(curl -s "http://$VIP/api/info")
echo "Réponse de l'API :"
echo "$API_RESPONSE"

echo "========================================================================"
echo ">> [TEST 4] Test continu pendant une simulation de panne (Ctrl+C pour quitter)"
echo ">> Provoquez un crash de HAProxy ou Keepalived sur le Master maintenant."
echo "========================================================================"
COUNT=1
while true; do
    DATE=$(date +"%T")
    HTTP_CODE=$(curl -o /dev/null -s -w "%{http_code}" --connect-timeout 1 "http://$VIP" || echo "FAIL")
    if [ "$HTTP_CODE" == "200" ]; then
        echo "[$DATE] Requête #$COUNT : SUCCÈS (HTTP 200)"
    else
        echo "[$DATE] Requête #$COUNT : DÉFAILLANCE (Code: $HTTP_CODE)"
    fi
    COUNT=$((COUNT+1))
    sleep 0.5
done
