#!/usr/bin/env bash
# ==============================================================================
# Script : setup_docker.sh
# Rôle   : Installation officielle de Docker CE et Docker Compose sur RHEL 9.5
# ==============================================================================

set -euo pipefail

if [ "$EUID" -ne 0 ]; then
    echo "Erreur : Ce script doit être exécuté avec les privilèges root (sudo)." >&2
    exit 1
fi

echo ">> Configuration du dépôt Docker CE officiel pour RHEL..."
dnf config-manager --add-repo https://download.docker.com/linux/rhel/docker-ce.repo

echo ">> Installation du moteur Docker et du plugin Docker Compose..."
dnf install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

echo ">> Activation et démarrage du service Docker..."
systemctl enable --now docker

echo ">> Version de Docker installée :"
docker --version
docker compose version

echo ">> Succès : Docker et Docker Compose sont opérationnels !"
