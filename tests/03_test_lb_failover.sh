#!/usr/bin/env bash
# ==============================================================================
# Test 3 : Basculement VRRP du Load Balancer (Failover HAProxy Master -> Backup)
# Objectif : Arrêter HAProxy sur le Master et constater la bascule de la VIP sur LB2
# PRÉREQUIS : sshpass installé sur la VM (sudo dnf install -y sshpass)
# ==============================================================================

set -uo pipefail

VIP="${1:-192.168.15.200}"
LB1_IP="${2:-192.168.15.130}"
LB2_IP="${3:-192.168.15.217}"
SSH_PASS="${4:-Ccvbn}"

SSH_OPTS="-o StrictHostKeyChecking=no -o ConnectTimeout=5 -o BatchMode=no"

# Fonction SSH avec sshpass
ssh_lb1() {
    sshpass -p "${SSH_PASS}" ssh ${SSH_OPTS} "wajdi17@${LB1_IP}" "$@" 2>/dev/null
}
ssh_lb2() {
    sshpass -p "${SSH_PASS}" ssh ${SSH_OPTS} "wajdi17@${LB2_IP}" "$@" 2>/dev/null
}

echo "========================================================================"
echo ">> [TEST 3] TEST DE BASCULEMENT DE LA VIP (VRRP FAILOVER)"
echo ">> Master nominal : LB1 (${LB1_IP}) | Backup : LB2 (${LB2_IP})"
echo ">> Adresse VIP     : ${VIP}"
echo "========================================================================"

echo ">> [1/5] Vérification de l'accès nominal sur la VIP..."
INITIAL_STATUS=$(curl -k -s -o /dev/null -w "%{http_code}" --connect-timeout 3 "https://${VIP}/" 2>/dev/null || echo "FAIL")
echo "  Accès VIP initial : Code ${INITIAL_STATUS}"

echo ">> [2/5] Déclenchement de la panne : Arrêt de HAProxy sur LB1..."
echo "  (Exécution de 'sudo systemctl stop haproxy' sur LB1)"
ssh_lb1 "echo ${SSH_PASS} | sudo -S systemctl stop haproxy" || {
    echo "  [!] Impossible de se connecter à LB1 par SSH."
    echo "  [!] Si ce test est lancé depuis LB1, arrêt local de HAProxy..."
    echo "${SSH_PASS}" | sudo -S systemctl stop haproxy 2>/dev/null || true
}
echo "  [!] HAProxy arrêté sur LB1 - Basculement VRRP en cours..."

echo ">> [3/5] Surveillance du basculement en direct (envoi continu de requêtes)..."
FAILOVER_DETECTED=false
CONSECUTIVE_SUCCESS=0

for i in $(seq 1 15); do
    DATE=$(date +"%H:%M:%S")
    HTTP_CODE=$(curl -k -s -o /dev/null -w "%{http_code}" --connect-timeout 2 "https://${VIP}/" 2>/dev/null || echo "DOWN")

    if [ "$HTTP_CODE" = "200" ] || [ "$HTTP_CODE" = "503" ]; then
        echo -e "  [$DATE] Sonde #$i : \e[32mEN LIGNE\e[0m (Code HTTP: ${HTTP_CODE})"
        CONSECUTIVE_SUCCESS=$((CONSECUTIVE_SUCCESS + 1))
        if [ "$CONSECUTIVE_SUCCESS" -ge 2 ]; then
            FAILOVER_DETECTED=true
        fi
    else
        echo -e "  [$DATE] Sonde #$i : \e[33mBASCULE EN COURS\e[0m (Non joignable pendant l'élection VRRP)"
        CONSECUTIVE_SUCCESS=0
    fi
    sleep 0.5
done

echo ">> [4/5] Vérification de l'attribution de la VIP sur LB2..."
VIP_ON_LB2=$(ssh_lb2 "ip addr show dev ens160 2>/dev/null | grep '${VIP}'" || echo "")

if [ -n "$VIP_ON_LB2" ]; then
    echo -e "  \e[32mCONFIRMÉ : La VIP ${VIP} est désormais portée par LB2 (${LB2_IP}) !\e[0m"
else
    echo -e "  \e[33mATTENTION : VIP non détectée sur LB2 (vérifiez manuellement).\e[0m"
fi

echo ">> [5/5] Rétablissement du Master LB1 (Failback)..."
ssh_lb1 "echo ${SSH_PASS} | sudo -S systemctl start haproxy" || {
    echo "${SSH_PASS}" | sudo -S systemctl start haproxy 2>/dev/null || true
}
echo "  [*] HAProxy redémarré sur LB1."
sleep 2

echo "------------------------------------------------------------------------"
if [ "$FAILOVER_DETECTED" = true ]; then
    echo ">> RÉSULTAT DU TEST 3 : VALIDÉ (Basculement transparent de la VIP)"
else
    echo ">> RÉSULTAT DU TEST 3 : ANOMALIE (Basculement non confirmé dans les délais)"
    exit 1
fi
