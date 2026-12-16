#!/usr/bin/env bash
# ==============================================================================
# Script : setup_rhel_host.sh
# Rôle   : Préparation de l'hôte RHEL 9.5 pour la Haute Disponibilité (HA)
# OS     : Red Hat Enterprise Linux 9.5
# Règles : SELinux en Enforcing et Firewalld actif (aucune désactivation)
# ==============================================================================

set -euo pipefail

echo "========================================================================"
echo ">> [1/5] Vérification des privilèges administrateur"
echo "========================================================================"
if [ "$EUID" -ne 0 ]; then
    echo "Erreur : Ce script doit être exécuté avec les privilèges root (sudo)." >&2
    exit 1
fi

echo "========================================================================"
echo ">> [2/5] Installation des paquets requis via DNF"
echo "========================================================================"
dnf install -y \
    haproxy \
    keepalived \
    psmisc \
    policycoreutils-python-utils \
    curl \
    iproute \
    bind-utils

echo "========================================================================"
echo ">> [3/5] Configuration des paramètres Kernel (sysctl)"
echo "========================================================================"
cat << 'EOF' > /etc/sysctl.d/99-haproxy-ha.conf
# Autoriser le bind sur une IP non locale (VIP flottante)
net.ipv4.ip_nonlocal_bind = 1
# Activer le routage de paquets
net.ipv4.ip_forward = 1
EOF

sysctl --system

echo "========================================================================"
echo ">> [4/5] Sécurisation SELinux (Mode Enforcing préservé)"
echo "========================================================================"
CURRENT_SELINUX=$(getenforce)
echo "État actuel de SELinux : ${CURRENT_SELINUX}"

# Autoriser HAProxy à se connecter en sortie à n'importe quel port
echo "Activation du booléen SELinux haproxy_connect_any..."
setsebool -P haproxy_connect_any 1

# Autoriser Keepalived à exécuter les scripts de check
setsebool -P keepalived_unconfined_script_t 1 2>/dev/null || true

echo "========================================================================"
echo ">> [5/5] Configuration du pare-feu Firewalld"
echo "========================================================================"
systemctl enable --now firewalld

echo "Ouverture des flux dans firewalld..."
# Trafic Web
firewall-cmd --permanent --add-service=http
firewall-cmd --permanent --add-service=https

# Protocole VRRP (IP 112) pour Keepalived
firewall-cmd --permanent --add-protocol=vrrp

# Interface de statistiques HAProxy
firewall-cmd --permanent --add-port=8404/tcp

# Application des changements
firewall-cmd --reload

echo "Règles firewalld actives :"
firewall-cmd --list-all

echo "========================================================================"
echo ">> Succès : Préparation de l'hôte RHEL 9.5 terminée avec succès !"
echo "========================================================================"
