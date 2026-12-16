#!/usr/bin/env bash
# ==============================================================================
# Script : deploy_ha.sh
# Usage  : sudo ./deploy_ha.sh [master|backup] [INTERFACE_RESEAU] [VIP]
# Exemple: sudo ./deploy_ha.sh master eth0 192.168.56.100
# ==============================================================================

set -euo pipefail

ROLE="${1:-}"
INTERFACE="${2:-eth0}"
VIP="${3:-192.168.56.100}"

if [ "$EUID" -ne 0 ]; then
    echo "Erreur : Exécution requise en root / sudo." >&2
    exit 1
fi

if [[ "$ROLE" != "master" && "$ROLE" != "backup" ]]; then
    echo "Usage: $0 [master|backup] [interface] [VIP]" >&2
    exit 1
fi

echo "========================================================================"
echo ">> Déploiement HA : Rôle=$ROLE | Interface=$INTERFACE | VIP=$VIP"
echo "========================================================================"

# 1. Configuration HAProxy
echo ">> [1/4] Installation de haproxy.cfg..."
cp ../config/haproxy/haproxy.cfg /etc/haproxy/haproxy.cfg
chown root:root /etc/haproxy/haproxy.cfg
chmod 644 /etc/haproxy/haproxy.cfg

# Vérification syntaxique de HAProxy
haproxy -c -f /etc/haproxy/haproxy.cfg

# 2. Configuration Keepalived
echo ">> [2/4] Installation de la configuration Keepalived ($ROLE)..."
mkdir -p /etc/keepalived

if [ "$ROLE" == "master" ]; then
    cp ../config/keepalived/keepalived-master.conf /etc/keepalived/keepalived.conf
else
    cp ../config/keepalived/keepalived-backup.conf /etc/keepalived/keepalived.conf
fi

# Remplacement de l'interface et de la VIP selon l'environnement
sed -i "s/interface eth0/interface $INTERFACE/g" /etc/keepalived/keepalived.conf
sed -i "s/dev eth0/dev $INTERFACE/g" /etc/keepalived/keepalived.conf
sed -i "s/192.168.56.100/$VIP/g" /etc/keepalived/keepalived.conf

# 3. Installation du script de check
echo ">> [3/4] Installation du script check_haproxy.sh..."
cp ../config/keepalived/check_haproxy.sh /etc/keepalived/check_haproxy.sh
chmod +x /etc/keepalived/check_haproxy.sh
chown root:root /etc/keepalived/check_haproxy.sh

# Restauration des contextes SELinux stricts
restorecon -Rv /etc/keepalived/
restorecon -Rv /etc/haproxy/

# 4. Redémarrage des services
echo ">> [4/4] Démarrage des démons système..."
systemctl daemon-reload
systemctl enable --now haproxy
systemctl restart haproxy

systemctl enable --now keepalived
systemctl restart keepalived

echo "========================================================================"
echo ">> Déploiement achevé !"
echo ">> Statut des services :"
systemctl is-active haproxy && echo "  - HAProxy    : ACTIF"
systemctl is-active keepalived && echo "  - Keepalived : ACTIF"
echo "========================================================================"
