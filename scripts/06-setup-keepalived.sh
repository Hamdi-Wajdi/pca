#!/usr/bin/env bash
# ==============================================================================
# Script   : 06-setup-keepalived.sh
# Objectif : Déploiement et sécurisation de Keepalived (VRRP HA) sur RHEL 9.6
# Usage    : sudo ./06-setup-keepalived.sh [master|backup] [INTERFACE] [VIP]
# Exemple  : sudo ./06-setup-keepalived.sh master ens160 192.168.15.200
# ==============================================================================

set -euo pipefail

ROLE="${1:-master}"
INTERFACE="${2:-ens160}"
VIP="${3:-192.168.15.200}"

if [ "$EUID" -ne 0 ]; then
    echo "Erreur : Ce script doit être exécuté avec les privilèges root (sudo $0)." >&2
    exit 1
fi

if [[ "$ROLE" != "master" && "$ROLE" != "backup" ]]; then
    echo "Erreur : Le rôle doit être 'master' ou 'backup'." >&2
    echo "Usage  : $0 [master|backup] [interface] [VIP]" >&2
    exit 1
fi

echo "========================================================================"
echo ">> [1/6] Configuration Keepalived : Rôle=${ROLE^^} | Interface=${INTERFACE} | VIP=${VIP}"
echo "========================================================================"

echo ">> [2/6] Installation des paquets via DNF..."
dnf install -y keepalived psmisc policycoreutils-python-utils

echo ">> [3/6] Activation de la liaison IP non locale dans le Kernel (sysctl)..."
cat << 'EOF' > /etc/sysctl.d/99-keepalived-ha.conf
# Permet à HAProxy et Keepalived de se lier à une VIP flottante non encore présente
net.ipv4.ip_nonlocal_bind = 1
net.ipv4.ip_forward = 1
EOF
sysctl --system > /dev/null

echo ">> [4/6] Sécurisation SELinux & Règle Firewalld pour le protocole VRRP..."
# Autorisation des scripts Keepalived sous SELinux Enforcing
setsebool -P keepalived_unconfined_script_t 1 2>/dev/null || true

# Autorisation du protocole IP numéro 112 (VRRP) dans firewalld
systemctl enable --now firewalld
echo "Ajout du protocole VRRP dans firewalld..."
firewall-cmd --permanent --add-protocol=vrrp
firewall-cmd --reload
echo "Vérification du protocole dans firewalld :"
firewall-cmd --list-protocols

echo ">> [5/6] Déploiement des fichiers de configuration..."
mkdir -p /etc/keepalived

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${SCRIPT_DIR}/../config/keepalived"

if [ "$ROLE" == "master" ]; then
    SRC_CONF="${CONFIG_DIR}/keepalived-lb1-master.conf"
    [ ! -f "$SRC_CONF" ] && SRC_CONF="${SCRIPT_DIR}/keepalived-lb1-master.conf"
    cp "$SRC_CONF" /etc/keepalived/keepalived.conf
else
    SRC_CONF="${CONFIG_DIR}/keepalived-lb2-backup.conf"
    [ ! -f "$SRC_CONF" ] && SRC_CONF="${SCRIPT_DIR}/keepalived-lb2-backup.conf"
    cp "$SRC_CONF" /etc/keepalived/keepalived.conf
fi

# Ajustement automatique de l'interface et de la VIP selon l'environnement
sed -i "s/interface ens160/interface ${INTERFACE}/g" /etc/keepalived/keepalived.conf
sed -i "s/dev ens160/dev ${INTERFACE}/g" /etc/keepalived/keepalived.conf
sed -i "s/ens160:vip/${INTERFACE}:vip/g" /etc/keepalived/keepalived.conf
sed -i "s/192.168.15.200/${VIP}/g" /etc/keepalived/keepalived.conf

# Déploiement du script de surveillance
CHECK_SCRIPT_SRC="${CONFIG_DIR}/check_haproxy.sh"
[ ! -f "$CHECK_SCRIPT_SRC" ] && CHECK_SCRIPT_SRC="${SCRIPT_DIR}/check_haproxy.sh"
cp "$CHECK_SCRIPT_SRC" /etc/keepalived/check_haproxy.sh
chmod 755 /etc/keepalived/check_haproxy.sh
chown root:root /etc/keepalived/check_haproxy.sh

chmod 644 /etc/keepalived/keepalived.conf
chown root:root /etc/keepalived/keepalived.conf

# Application des contextes de sécurité SELinux stricts
restorecon -Rv /etc/keepalived/

echo ">> [6/6] Démarrage du démon Keepalived..."
systemctl daemon-reload
systemctl enable --now keepalived
systemctl restart keepalived

sleep 2
echo "Statut du service Keepalived :"
systemctl is-active keepalived && echo ">> Keepalived est ACTIF !"

echo "État des adresses IP sur ${INTERFACE} :"
ip addr show dev "${INTERFACE}"
