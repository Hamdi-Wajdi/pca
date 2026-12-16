#!/usr/bin/env bash
# ==============================================================================
# Script   : 05-setup-haproxy.sh
# Objectif : Installation et configuration sécurisée de HAProxy avec Terminaison SSL
# Cible    : Red Hat Enterprise Linux 9.6
# Règles   : SELinux Enforcing préservé, Firewalld actif
# ==============================================================================

set -euo pipefail

if [ "$EUID" -ne 0 ]; then
    echo "Erreur : Ce script doit être exécuté avec les privilèges root (sudo $0)." >&2
    exit 1
fi

echo "========================================================================"
echo ">> [1/6] Installation du paquet HAProxy et OpenSSL"
echo "========================================================================"
dnf install -y haproxy openssl policycoreutils-python-utils

echo "========================================================================"
echo ">> [2/6] Sécurisation SELinux (Mode Enforcing conservé)"
echo "========================================================================"
echo "SELinux actuel : $(getenforce)"

# Autoriser HAProxy à se connecter aux serveurs d'arrière-plan (ports 8081, 8082, etc.)
echo "Activation du booléen haproxy_connect_any..."
setsebool -P haproxy_connect_any 1

# Autoriser le port de statistiques dans la politique SELinux http_port_t
echo "Déclaration du port de statistiques 8404 dans SELinux..."
semanage port -a -t http_port_t -p tcp 8404 2>/dev/null || \
semanage port -m -t http_port_t -p tcp 8404 2>/dev/null || true

echo "========================================================================"
echo ">> [3/6] Configuration du Pare-feu Firewalld"
echo "========================================================================"
systemctl enable --now firewalld

echo "Ouverture des ports HTTP (80), HTTPS (443) et Statistiques (8404)..."
firewall-cmd --permanent --add-service=http
firewall-cmd --permanent --add-service=https
firewall-cmd --permanent --add-port=8404/tcp
firewall-cmd --reload

echo "Règles firewalld vérifiées :"
firewall-cmd --list-all

echo "========================================================================"
echo ">> [4/6] Génération du Certificat SSL/TLS Auto-signé pour HAProxy"
echo "========================================================================"
CERTS_DIR="/etc/haproxy/certs"
mkdir -p "${CERTS_DIR}"

# HAProxy requiert la clé privée et le certificat public dans le même fichier .pem
echo "Génération de la paire de clés RSA 2048 bits et certificat X.509..."
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout "${CERTS_DIR}/haproxy.key" \
    -out "${CERTS_DIR}/haproxy.crt" \
    -subj "/C=FR/ST=IDF/L=Paris/O=Projet-PCA/CN=pca-cluster.local" \
    2>/dev/null

cat "${CERTS_DIR}/haproxy.crt" "${CERTS_DIR}/haproxy.key" > "${CERTS_DIR}/haproxy.pem"

chmod 600 "${CERTS_DIR}/haproxy.key" "${CERTS_DIR}/haproxy.pem"
chmod 644 "${CERTS_DIR}/haproxy.crt"
chown -R root:root "${CERTS_DIR}"

echo "Certificat combiné créé dans : ${CERTS_DIR}/haproxy.pem"

echo "========================================================================"
echo ">> [5/6] Déploiement de la configuration haproxy.cfg"
echo "========================================================================"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_SRC="${SCRIPT_DIR}/../config/haproxy/haproxy.cfg"

if [ -f "${CONFIG_SRC}" ]; then
    cp "${CONFIG_SRC}" /etc/haproxy/haproxy.cfg
else
    # Si exécuté directement depuis le dossier distant
    cp "${SCRIPT_DIR}/haproxy.cfg" /etc/haproxy/haproxy.cfg 2>/dev/null || true
fi

chmod 644 /etc/haproxy/haproxy.cfg
chown root:root /etc/haproxy/haproxy.cfg

# Restauration des contextes de sécurité SELinux stricts
restorecon -Rv /etc/haproxy/

echo "Vérification de la syntaxe de la configuration HAProxy..."
haproxy -c -f /etc/haproxy/haproxy.cfg

echo "========================================================================"
echo ">> [6/6] Activation et Démarrage du Service HAProxy"
echo "========================================================================"
systemctl daemon-reload
systemctl enable --now haproxy
systemctl restart haproxy

echo "Vérification de l'état du service :"
systemctl is-active haproxy && echo ">> HAProxy est ACTIF et OPÉRATIONNEL !"
