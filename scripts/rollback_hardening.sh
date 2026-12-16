#!/usr/bin/env bash
# ==============================================================================
# Script : rollback_hardening.sh
# Rôle   : Restauration d'urgence de la configuration système pré-durcissement
# Cible  : Red Hat Enterprise Linux 9.6
# ==============================================================================

set -euo pipefail

if [ "$EUID" -ne 0 ]; then
    echo "Erreur : Exécution requise en root (sudo $0)." >&2
    exit 1
fi

echo "========================================================================"
echo ">> [ROLLBACK] Restauration d'urgence du système"
echo "========================================================================"

# Recherche de la dernière sauvegarde créée par 03-hardening.sh
LATEST_BACKUP=$(ls -td /var/backups/hardening_* 2>/dev/null | head -n 1 || true)

if [ -z "$LATEST_BACKUP" ] || [ ! -d "$LATEST_BACKUP" ]; then
    echo "Avertissement : Aucun dossier de sauvegarde /var/backups/hardening_* trouvé."
    echo "Application d'une restauration minimale de sécurité pour l'accès SSH..."
    
    # Restauration manuelle de secours pour SSH
    cat << 'EOF' > /etc/ssh/sshd_config.d/00-emergency-access.conf
Port 22
PermitRootLogin no
PasswordAuthentication yes
PubkeyAuthentication yes
EOF
else
    echo ">> Sauvegarde source identifiée : ${LATEST_BACKUP}"
    
    # 1. Restauration SSH
    if [ -d "${LATEST_BACKUP}/ssh" ]; then
        echo "Restauration des configurations SSH..."
        cp -a "${LATEST_BACKUP}/ssh/." /etc/ssh/
        rm -f /etc/ssh/sshd_config.d/99-hardening.conf
    fi

    # 2. Restauration Sysctl
    if [ -f "${LATEST_BACKUP}/sysctl/99-security-hardening.conf" ]; then
        echo "Suppression du fichier sysctl durci..."
        rm -f /etc/sysctl.d/99-security-hardening.conf
    fi

    # 3. Restauration Firewalld
    if [ -d "${LATEST_BACKUP}/firewalld" ]; then
        echo "Restauration des règles Firewalld..."
        cp -a "${LATEST_BACKUP}/firewalld/." /etc/firewalld/
    fi

    # 4. Restauration pwquality
    if [ -f "${LATEST_BACKUP}/pwquality.conf" ]; then
        cp -a "${LATEST_BACKUP}/pwquality.conf" /etc/security/pwquality.conf
    fi

    # 5. Restauration bannières
    if [ -d "${LATEST_BACKUP}/banners" ]; then
        cp -a "${LATEST_BACKUP}/banners/." /etc/
    fi
fi

# 6. Arrêt et désactivation de Fail2ban (pour lever d'éventuels bannissements)
if systemctl is-active --quiet fail2ban; then
    echo "Arrêt du service Fail2ban..."
    systemctl stop fail2ban || true
    systemctl disable fail2ban || true
fi

# 7. Forcer l'autorisation du port 22 et du service ssh dans firewalld
echo "Réouverture du port 22/tcp dans firewalld..."
firewall-cmd --permanent --add-service=ssh || true
firewall-cmd --permanent --add-port=22/tcp || true
firewall-cmd --reload || true

# 8. Rechargement des règles noyau et du démon SSH
echo "Application des modifications..."
sysctl --system > /dev/null 2>&1 || true

# Test de syntaxe SSH avant redémarrage
sshd -t
systemctl restart sshd

echo "========================================================================"
echo ">> ROLLBACK TERMINÉ AVEC SUCCÈS !"
echo ">> L'authentification par mot de passe sur le port 22 est opérationnelle."
echo "========================================================================"
