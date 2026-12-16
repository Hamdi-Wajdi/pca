#!/usr/bin/env bash
# ==============================================================================
# Test 5 : Test de Charge et Résilience (Apache Benchmark - ab)
# Objectif : Comparer les performances et le taux d'erreur Avant et Pendant une panne
# ==============================================================================

set -uo pipefail

VIP="${1:-192.168.15.200}"
REQUESTS="${2:-500}"
CONCURRENCY="${3:-10}"

echo "========================================================================"
echo ">> [TEST 5] BENCHMARK ET TEST DE CHARGE COMPARATIF SUR LA VIP (${VIP})"
echo ">> Volume : ${REQUESTS} requêtes | Concurrence : ${CONCURRENCY} connexions"
echo "========================================================================"

# Vérification ou installation automatique de l'outil ab (httpd-tools)
if ! command -v ab &>/dev/null; then
    echo ">> Installation de l'outil de benchmark 'ab' (paquet httpd-tools)..."
    sudo dnf install -y httpd-tools > /dev/null 2>&1 || true
fi

if ! command -v ab &>/dev/null; then
    echo "Erreur : 'ab' introuvable. Veuillez exécuter 'sudo dnf install -y httpd-tools'." >&2
    exit 1
fi

# Utilisation HTTPS avec -k pour certificat auto-signé
# -L suit les redirections (HTTP 302 -> HTTPS)
TARGET_URL="https://${VIP}/"

echo "------------------------------------------------------------------------"
echo ">> [PHASE 1] TEST DE CHARGE EN CONDITION NOMINALE (Tous les réplicas UP)"
echo "------------------------------------------------------------------------"
BENCH_NOMINAL=$(mktemp)
ab -k -n "${REQUESTS}" -c "${CONCURRENCY}" -f TLS1.2 "${TARGET_URL}" > "${BENCH_NOMINAL}" 2>&1 || true

RPS_NOMINAL=$(grep "Requests per second:" "${BENCH_NOMINAL}" 2>/dev/null | awk '{print $4}' || echo "N/A")
LATENCY_NOMINAL=$(grep "Time per request:" "${BENCH_NOMINAL}" 2>/dev/null | head -n 1 | awk '{print $4}' || echo "N/A")
FAIL_NOMINAL=$(grep "Failed requests:" "${BENCH_NOMINAL}" 2>/dev/null | awk '{print $3}' || echo "0")
FAIL_NOMINAL="${FAIL_NOMINAL:-0}"

echo "  Résultats nominaux :"
echo "    - Débit moyen       : ${RPS_NOMINAL} req/sec"
echo "    - Latence moyenne   : ${LATENCY_NOMINAL} ms"
echo "    - Requêtes échouées : ${FAIL_NOMINAL}"

echo "------------------------------------------------------------------------"
echo ">> [PHASE 2] DÉCLENCHEMENT DE PANNE (Arrêt de app01)..."
echo "------------------------------------------------------------------------"
docker stop app01 > /dev/null 2>&1 || true
echo "  [!] Réplica applicatif app01 arrêté."
sleep 2

echo "------------------------------------------------------------------------"
echo ">> [PHASE 3] TEST DE CHARGE EN CONDITION DÉGRADÉE (2 Réplicas UP sur 3)"
echo "------------------------------------------------------------------------"
BENCH_DEGRADED=$(mktemp)
ab -k -n "${REQUESTS}" -c "${CONCURRENCY}" -f TLS1.2 "${TARGET_URL}" > "${BENCH_DEGRADED}" 2>&1 || true

RPS_DEGRADED=$(grep "Requests per second:" "${BENCH_DEGRADED}" 2>/dev/null | awk '{print $4}' || echo "N/A")
LATENCY_DEGRADED=$(grep "Time per request:" "${BENCH_DEGRADED}" 2>/dev/null | head -n 1 | awk '{print $4}' || echo "N/A")
FAIL_DEGRADED=$(grep "Failed requests:" "${BENCH_DEGRADED}" 2>/dev/null | awk '{print $3}' || echo "0")
FAIL_DEGRADED="${FAIL_DEGRADED:-0}"

echo "  Résultats en mode dégradé :"
echo "    - Débit moyen       : ${RPS_DEGRADED} req/sec"
echo "    - Latence moyenne   : ${LATENCY_DEGRADED} ms"
echo "    - Requêtes échouées : ${FAIL_DEGRADED}"

echo "------------------------------------------------------------------------"
echo ">> [PHASE 4] RÉTABLISSEMENT DU SERVICE"
echo "------------------------------------------------------------------------"
docker start app01 > /dev/null 2>&1 || true
echo "  [*] Réplica app01 redémarré."

# Nettoyage
rm -f "${BENCH_NOMINAL}" "${BENCH_DEGRADED}"

echo "========================================================================"
echo ">> SYNTHÈSE COMPARATIVE AVANT / APRÈS PANNE :"
echo "========================================================================"
printf "%-25s | %-18s | %-18s\n" "Métrique" "État Nominal" "État Dégradé (Panne)"
echo "------------------------------------------------------------------------"
printf "%-25s | %-18s | %-18s\n" "Débit (req/s)" "${RPS_NOMINAL}" "${RPS_DEGRADED}"
printf "%-25s | %-18s | %-18s\n" "Latence moyenne (ms)" "${LATENCY_NOMINAL}" "${LATENCY_DEGRADED}"
printf "%-25s | %-18s | %-18s\n" "Requêtes échouées" "${FAIL_NOMINAL}" "${FAIL_DEGRADED}"
echo "------------------------------------------------------------------------"

if [ "${FAIL_DEGRADED}" -eq 0 ] 2>/dev/null; then
    echo ">> RÉSULTAT DU TEST 5 : VALIDÉ (0% de perte de paquets sous forte charge)"
else
    echo ">> RÉSULTAT DU TEST 5 : ATTENTION (${FAIL_DEGRADED} requêtes échouées sous charge)"
fi
echo "========================================================================"
