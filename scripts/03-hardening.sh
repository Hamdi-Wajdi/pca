#!/usr/bin/env bash
# ==============================================================================
# Script   : 03-hardening.sh
# Objectif : Durcissement de sécurité (Security Hardening) de RHEL 9.6
# Auteur   : Projet PCA - Architecture HA N-Tiers
# Règles   : SELinux en Enforcing, firewalld actif, sauvegarde et rollback natif
# ==============================================================================

set -euo pipefail

TARGET_USER="${1:-${SUDO_USER:-wajdi17}}"
SSH_PORT="${2:-22}"

TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
BACKUP_DIR="/var/backups/hardening_${TIMESTAMP}"

echo "========================================================================"
echo ">> [1/11] Vérifications préalables et Sécurité Anti-Lockout"
echo "========================================================================"
if [ "$EUID" -ne 0 ]; then
    echo "Erreur : Ce script doit être exécuté avec les privilèges root (sudo $0)." >&2
    exit 1
fi

echo "Utilisateur administrateur cible : ${TARGET_USER}"
echo "Port SSH cible                  : ${SSH_PORT}"

# Vérification impérative de l'existence de clés SSH autorisées
USER_HOME=$(getent passwd "${TARGET_USER}" | cut -d: -f6)
AUTHORIZED_KEYS="${USER_HOME}/.ssh/authorized_keys"

if [ ! -f "${AUTHORIZED_KEYS}" ] || [ ! -s "${AUTHORIZED_KEYS}" ]; then
    echo "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
    echo "DANGER CRITIQUE DE VERROUILLAGE SSH (LOCKOUT) :"
    echo "Le fichier '${AUTHORIZED_KEYS}' est vide ou introuvable pour '${TARGET_USER}'."
    echo "Désactiver l'authentification par mot de passe sans clé publique configurée"
    echo "bloquera irrémédiablement tout accès distant à la machine !"
    echo "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
    echo "Veuillez déployer votre clé publique (ssh-copy-id ${TARGET_USER}@<IP>)"
    echo "ou passer par une étape préalable avant de désactiver le mot de passe."
    echo "Le durcissement est interrompu par mesure de sécurité."
    exit 2
fi

echo ">> Clé(s) SSH publique(s) détectée(s) pour ${TARGET_USER} dans ${AUTHORIZED_KEYS} : OK."

echo "========================================================================"
echo ">> [2/11] Création de la sauvegarde pré-durcissement (${BACKUP_DIR})"
echo "========================================================================"
mkdir -p "${BACKUP_DIR}/ssh" "${BACKUP_DIR}/firewalld" "${BACKUP_DIR}/sysctl" "${BACKUP_DIR}/banners"

cp -a /etc/ssh/. "${BACKUP_DIR}/ssh/"
cp -a /etc/firewalld/. "${BACKUP_DIR}/firewalld/"
[ -f /etc/security/pwquality.conf ] && cp -a /etc/security/pwquality.conf "${BACKUP_DIR}/"
[ -f /etc/sysctl.d/99-security-hardening.conf ] && cp -a /etc/sysctl.d/99-security-hardening.conf "${BACKUP_DIR}/sysctl/"
[ -f /etc/issue.net ] && cp -a /etc/issue.net "${BACKUP_DIR}/banners/"
[ -f /etc/motd ] && cp -a /etc/motd "${BACKUP_DIR}/banners/"

echo "Sauvegarde complète effectuée avec succès."

echo "========================================================================"
echo ">> [3/11] Configuration de la Bannière Légale"
echo "========================================================================"
cat << 'EOF' > /etc/issue.net
*******************************************************************************
                            AVERTISSEMENT LÉGAL
           ACCÈS STRICTEMENT RÉSERVÉ AU PERSONNEL AUTORISÉ
Tout accès non autorisé, tentative d'intrusion ou utilisation abusive de ce
système fera l'objet de poursuites judiciaires conformément aux lois en vigueur.
Toutes les actions sont enregistrées, auditées et surveillées en permanence.
*******************************************************************************
EOF

cp /etc/issue.net /etc/motd

echo "========================================================================"
echo ">> [4/11] Durcissement SSH (OpenSSH RHEL 9)"
echo "========================================================================"
# Configuration modulaire dans /etc/ssh/sshd_config.d/
cat << EOF > /etc/ssh/sshd_config.d/99-hardening.conf
# Port d'écoute
Port ${SSH_PORT}

# Interdiction de connexion directe en root
PermitRootLogin no

# Authentification par clés cryptographiques uniquement
PasswordAuthentication no
PubkeyAuthentication yes
AuthenticationMethods publickey

# Nombre de tentatives et délais
MaxAuthTries 3
LoginGraceTime 30
ClientAliveInterval 300
ClientAliveCountMax 2

# Bannière d'avertissement
Banner /etc/issue.net

# Protocol et X11
X11Forwarding no
MaxStartups 10:30:100
EOF

chmod 600 /etc/ssh/sshd_config.d/99-hardening.conf

# Si un port personnalisé est utilisé, adapter SELinux et Firewalld AVANT redémarrage
if [ "${SSH_PORT}" != "22" ]; then
    echo "Configuration de SELinux pour le port SSH ${SSH_PORT}..."
    semanage port -a -t ssh_port_t -p tcp "${SSH_PORT}" 2>/dev/null || \
    semanage port -m -t ssh_port_t -p tcp "${SSH_PORT}"
    
    echo "Ouverture du port SSH ${SSH_PORT}/tcp dans firewalld..."
    firewall-cmd --permanent --add-port="${SSH_PORT}/tcp"
fi

echo "========================================================================"
echo ">> [5/11] Durcissement Firewalld (Politique restrictive)"
echo "========================================================================"
systemctl enable --now firewalld

# Suppression des services inutiles par défaut dans la zone public
firewall-cmd --permanent --remove-service=cockpit 2>/dev/null || true
firewall-cmd --permanent --remove-service=dhcpv6-client 2>/dev/null || true

# Autorisation stricte des seuls flux légitimes du projet
firewall-cmd --permanent --add-service=ssh
if [ "${SSH_PORT}" != "22" ]; then
    firewall-cmd --permanent --add-port="${SSH_PORT}/tcp"
fi
firewall-cmd --permanent --add-service=http
firewall-cmd --permanent --add-service=https
firewall-cmd --permanent --add-protocol=vrrp
firewall-cmd --permanent --add-port=8404/tcp

firewall-cmd --reload
echo "Règles actives après durcissement :"
firewall-cmd --list-all

echo "========================================================================"
echo ">> [6/11] Maintien strict de SELinux en mode Enforcing"
echo "========================================================================"
sed -i 's/^SELINUX=.*/SELINUX=enforcing/' /etc/selinux/config
CURRENT_SELINUX=$(getenforce)
if [ "${CURRENT_SELINUX}" != "Enforcing" ]; then
    setenforce 1
fi
echo "SELinux est garanti en mode Enforcing : $(getenforce)"

echo "========================================================================"
echo ">> [7/11] Durcissement Kernel Sysctl (Réseau & Anti-Spoofing)"
echo "========================================================================"
cat << 'EOF' > /etc/sysctl.d/99-security-hardening.conf
# Protection contre le spoofing IP (Reverse Path Filtering)
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1

# Protection contre les attaques SYN Flood
net.ipv4.tcp_syncookies = 1

# Rejet des paquets de redirection ICMP
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.default.send_redirects = 0

# Rejet du routage par la source (Source Routing)
net.ipv4.conf.all.accept_source_route = 0
net.ipv4.conf.default.accept_source_route = 0

# Ignorer les broadcasts ICMP (anti Smurf)
net.ipv4.icmp_echo_ignore_broadcasts = 1

# Ignorer les messages d'erreur ICMP factices
net.ipv4.icmp_ignore_bogus_error_responses = 1

# Journalisation des paquets suspects (martians)
net.ipv4.conf.all.log_martians = 1
net.ipv4.conf.default.log_martians = 1

# EXCEPTION DOCUMENTÉE : Préservation du routage requis par Docker et Keepalived
net.ipv4.ip_forward = 1
net.ipv4.ip_nonlocal_bind = 1
EOF

sysctl --system > /dev/null

echo "========================================================================"
echo ">> [8/11] Installation et Configuration de Fail2ban"
echo "========================================================================"
dnf install -y epel-release || true
dnf install -y fail2ban fail2ban-firewalld

cat << EOF > /etc/fail2ban/jail.local
[DEFAULT]
bantime  = 1h
findtime = 10m
maxretry = 3
banaction = firewallcmd-rich-rules[actiontype=<multiport>]
backend = systemd
# Exemption du réseau local et de la boucle locale pour éviter tout auto-bannissement
ignoreip = 127.0.0.1/8 ::1 192.168.15.0/24 192.168.56.0/24

[sshd]
enabled = true
port    = ${SSH_PORT}
EOF

systemctl enable --now fail2ban

echo "========================================================================"
echo ">> [9/11] Mises à jour automatiques de sécurité (dnf-automatic)"
echo "========================================================================"
dnf install -y dnf-automatic

sed -i 's/^upgrade_type =.*/upgrade_type = security/' /etc/dnf/automatic.conf
sed -i 's/^apply_updates =.*/apply_updates = yes/' /etc/dnf/automatic.conf

systemctl enable --now dnf-automatic.timer

echo "========================================================================"
echo ">> [10/11] Politique de complexité des mots de passe (pwquality)"
echo "========================================================================"
dnf install -y libpwquality

cat << 'EOF' > /etc/security/pwquality.conf
# Longueur minimale de 12 caractères
minlen = 12
# Au moins 1 chiffre
dcredit = -1
# Au moins 1 majuscule
ucredit = -1
# Au moins 1 minuscule
lcredit = -1
# Au moins 1 caractère spécial
ocredit = -1
# Nombre maximal de tentatives
retry = 3
# Vérification du dictionnaire
dictcheck = 1
EOF

echo "========================================================================"
echo ">> [11/11] Surveillance et Traçabilité (auditd) & Nettoyage des services"
echo "========================================================================"
systemctl enable --now auditd

# Règles d'audit de sécurité
cat << 'EOF' > /etc/audit/rules.d/99-hardening.rules
# Surveillance des fichiers de configuration critiques
-w /etc/passwd -p wa -k identity_changes
-w /etc/shadow -p wa -k identity_changes
-w /etc/group -p wa -k identity_changes
-w /etc/sudoers -p wa -k sudoers_changes
-w /etc/ssh/sshd_config -p wa -k sshd_config_changes
-w /etc/selinux/config -p wa -k selinux_changes
EOF

augenrules --load 2>/dev/null || true

# Désactivation et masquage des services inutiles
echo "Désactivation des services superflus..."
for SVC in cups avahi-daemon bluetooth rpcbind; do
    if systemctl list-unit-files "${SVC}.service" &>/dev/null; then
        systemctl disable --now "${SVC}" 2>/dev/null || true
        systemctl mask "${SVC}" 2>/dev/null || true
    fi
done

# Vérification finale de la syntaxe SSH
echo "Vérification de la syntaxe SSH..."
sshd -t
systemctl restart sshd

echo "========================================================================"
echo ">> DURCISSEMENT TERMINÉ AVEC SUCCÈS !"
echo ">> Sauvegarde conservée dans : ${BACKUP_DIR}"
echo ">> En cas de problème, exécutez : sudo ./scripts/rollback_hardening.sh"
echo "========================================================================"
