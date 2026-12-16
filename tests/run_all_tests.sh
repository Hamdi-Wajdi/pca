#!/usr/bin/env bash
# ==============================================================================
# Suite Globale de Tests de Recette et Validation HA N-Tiers
# ==============================================================================

# NE PAS utiliser set -e ici pour que les tests continuent même si l'un échoue
set -uo pipefail

VIP="${1:-192.168.15.200}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

PASS_COUNT=0
FAIL_COUNT=0
RESULTS=()

run_test() {
    local test_num="$1"
    local test_name="$2"
    shift 2
    echo ""
    echo ">> [${test_num}/5] Lancement ${test_name}..."
    echo "========================================================================"
    if bash "$@"; then
        PASS_COUNT=$((PASS_COUNT + 1))
        RESULTS+=("  ✅ [${test_num}/5] ${test_name} : VALIDÉ")
    else
        FAIL_COUNT=$((FAIL_COUNT + 1))
        RESULTS+=("  ❌ [${test_num}/5] ${test_name} : ÉCHEC")
    fi
}

echo "========================================================================"
echo ">> LANCEMENT DE LA SUITE COMPLÈTE DE TESTS DE HAUTE DISPONIBILITÉ"
echo ">> Cible VIP : ${VIP}"
echo "========================================================================"

run_test "1" "Test 1 : Répartition de charge" \
    "${SCRIPT_DIR}/01_test_load_balancing.sh" "${VIP}" 10

run_test "2" "Test 2 : Tolérance aux pannes applicatives" \
    "${SCRIPT_DIR}/02_test_app_failure.sh" "${VIP}" app01

run_test "3" "Test 3 : Basculement VRRP Load Balancer" \
    "${SCRIPT_DIR}/03_test_lb_failover.sh" "${VIP}"

run_test "4" "Test 4 : Tolérance aux pannes de base de données" \
    "${SCRIPT_DIR}/04_test_database_failure.sh" "${VIP}" mariadb-node2

run_test "5" "Test 5 : Test de charge comparatif (Apache Benchmark)" \
    "${SCRIPT_DIR}/05_test_benchmark_ab_wrk.sh" "${VIP}" 500 10

echo ""
echo "========================================================================"
echo ">> RAPPORT FINAL DE LA SUITE DE TESTS :"
echo "========================================================================"
for result in "${RESULTS[@]}"; do
    echo "$result"
done
echo ""
echo "  Total : ${PASS_COUNT} réussi(s) / $((PASS_COUNT + FAIL_COUNT)) tests"
echo "========================================================================"

if [ "$FAIL_COUNT" -eq 0 ]; then
    echo ">> TOUS LES TESTS DE HAUTE DISPONIBILITÉ ONT ÉTÉ VALIDÉS AVEC SUCCÈS !"
else
    echo ">> ${FAIL_COUNT} TEST(S) EN ÉCHEC - Vérifiez les logs ci-dessus."
    exit 1
fi
echo "========================================================================"
