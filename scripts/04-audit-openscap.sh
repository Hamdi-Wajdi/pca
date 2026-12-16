#!/usr/bin/env bash
# ==============================================================================
# Script   : 04-audit-openscap.sh
# Objectif : Exécution d'un audit de conformité OpenSCAP et génération HTML
# Profils  : cis (Level 1 Server) ou anssi (BP-028 Intermédiaire)
# Cible    : Red Hat Enterprise Linux 9.6
# ==============================================================================

set -euo pipefail

PROFILE_CHOICE="${1:-anssi}" # Valeur par défaut : anssi (ou cis)

DATASTREAM="/usr/share/xml/scap/ssg/content/ssg-rhel9-ds.xml"
REPORTS_DIR="${HOME}/PCA/reports"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")

mkdir -p "${REPORTS_DIR}"

if [ ! -f "${DATASTREAM}" ]; then
    echo ">> Installation des paquets requis OpenSCAP..."
    sudo dnf install -y openscap-scanner scap-security-guide
fi

case "${PROFILE_CHOICE}" in
    anssi|anssi_bp28_intermediary)
        PROFILE_ID="xccdf_org.ssgproject.content_profile_anssi_bp28_intermediary"
        PROFILE_NAME="ANSSI-BP-028 (Intermédiaire)"
        ;;
    cis|cis_server_l1)
        PROFILE_ID="xccdf_org.ssgproject.content_profile_cis_server_l1"
        PROFILE_NAME="CIS RHEL 9 Benchmark (Level 1 Server)"
        ;;
    cis_l2|cis_server_l2)
        PROFILE_ID="xccdf_org.ssgproject.content_profile_cis"
        PROFILE_NAME="CIS RHEL 9 Benchmark (Level 2 Server)"
        ;;
    *)
        echo "Erreur : Profil inconnu '${PROFILE_CHOICE}'." >&2
        echo "Usage: $0 [anssi|cis|cis_l2]" >&2
        exit 1
        ;;
esac

REPORT_HTML="${REPORTS_DIR}/rapport_${PROFILE_CHOICE}_${TIMESTAMP}.html"
RESULTS_XML="${REPORTS_DIR}/resultats_${PROFILE_CHOICE}_${TIMESTAMP}.xml"

echo "========================================================================"
echo ">> Début de l'audit OpenSCAP"
echo ">> Profil sélectionné : ${PROFILE_NAME}"
echo ">> Identifiant SCAP    : ${PROFILE_ID}"
echo ">> Rapport HTML cible  : ${REPORT_HTML}"
echo "========================================================================"

# Exécution de l'évaluation OpenSCAP
# Note : oscap renvoie le code 2 en cas d'au moins une règle FAIL (comportement standard)
set +e
sudo oscap xccdf eval \
    --profile "${PROFILE_ID}" \
    --report "${REPORT_HTML}" \
    --results "${RESULTS_XML}" \
    "${DATASTREAM}"
EXIT_CODE=$?
set -e

echo "========================================================================"
if [ ${EXIT_CODE} -eq 0 ] || [ ${EXIT_CODE} -eq 2 ]; then
    echo ">> Audit achevé avec succès !"
    echo ">> Rapport de conformité HTML généré dans :"
    echo "   ${REPORT_HTML}"
    echo ">> Fichier de résultats XML :"
    echo "   ${RESULTS_XML}"
else
    echo ">> Erreur lors de l'exécution de l'audit (Code retour: ${EXIT_CODE})." >&2
fi
echo "========================================================================"
