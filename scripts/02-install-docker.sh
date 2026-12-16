#!/usr/bin/env bash
# ==============================================================================
# Script   : 02-install-docker.sh
# Objectif : Installation de Docker CE et Docker Compose Plugin sur RHEL 9
# Cible    : Red Hat Enterprise Linux 9.5 / 9.6
# Règles   : SELinux en Enforcing, firewalld actif, reproductibilité totale
# ==============================================================================

set -euo pipefail

TARGET_USER="${1:-${SUDO_USER:-wajdi17}}"

echo "========================================================================"
echo ">> [1/6] Vérification des privilèges administrateur"
echo "========================================================================"
if [ "$EUID" -ne 0 ]; then
    echo "Erreur : Ce script doit être exécuté avec les privilèges root (ex: sudo $0)." >&2
    exit 1
fi

echo ">> Utilisateur ciblé pour le groupe docker : ${TARGET_USER}"

echo "========================================================================"
echo ">> [2/6] Vérification de l'état de sécurité (SELinux & Firewalld)"
echo "========================================================================"
SELINUX_MODE=$(getenforce || echo "Inconnu")
echo "SELinux mode : ${SELINUX_MODE}"
if [ "${SELINUX_MODE}" != "Enforcing" ]; then
    echo "Attention : SELinux n'est pas en mode Enforcing."
fi

if systemctl is-active --quiet firewalld; then
    echo "Firewalld : ACTIF (respect des règles de sécurité)"
else
    echo "Démarrage et activation de firewalld..."
    systemctl enable --now firewalld
fi

echo "========================================================================"
echo ">> [3/6] Ajout du dépôt officiel Docker CE pour RHEL"
echo "========================================================================"
dnf install -y dnf-plugins-core
dnf config-manager --add-repo https://download.docker.com/linux/rhel/docker-ce.repo

echo "========================================================================"
echo ">> [4/6] Installation de Docker CE et Docker Compose Plugin"
echo "========================================================================"
# Note : sur RHEL 9, si podman/buildah ou runc sont déjà présents en conflit,
# l'option --allowerasing permet à dnf de résoudre proprement les dépendances
# du paquet containerd.io officiel.
dnf install -y --allowerasing \
    docker-ce \
    docker-ce-cli \
    containerd.io \
    docker-buildx-plugin \
    docker-compose-plugin

echo "========================================================================"
echo ">> [5/6] Configuration du service et permissions utilisateur"
echo "========================================================================"
echo "Activation et démarrage du démon Docker..."
systemctl daemon-reload
systemctl enable --now docker

# Création du groupe docker s'il n'existe pas déjà
if ! getent group docker >/dev/null; then
    groupadd docker
fi

# Ajout de l'utilisateur au groupe docker
if id "${TARGET_USER}" &>/dev/null; then
    usermod -aG docker "${TARGET_USER}"
    echo ">> L'utilisateur ${TARGET_USER} a été ajouté au groupe docker avec succès."
else
    echo ">> Avertissement : Utilisateur ${TARGET_USER} introuvable sur le système hôte."
fi

echo "========================================================================"
echo ">> [6/6] Validation de l'installation avec hello-world"
echo "========================================================================"
docker --version
docker compose version

echo "Lancement du conteneur de test hello-world..."
docker run --rm hello-world

echo "========================================================================"
echo ">> SUCCÈS : Docker CE et Docker Compose sont installés et validés !"
echo ">> Note : ${TARGET_USER} doit se reconnecter (ou lancer 'newgrp docker')"
echo ">> pour exécuter des commandes docker sans sudo."
echo "========================================================================"
