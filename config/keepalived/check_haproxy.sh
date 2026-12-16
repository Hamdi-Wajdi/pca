#!/usr/bin/env bash
# ==============================================================================
# Script de surveillance de HAProxy pour Keepalived (vrrp_script)
# Code 0 = Service opérationnel (HAProxy OK)
# Code 1 = Service défaillant (Bascule VRRP déclenchée)
# ==============================================================================

# 1. Vérification de l'existence du processus HAProxy
if ! /usr/bin/killall -0 haproxy 2>/dev/null; then
    exit 1
fi

# 2. Vérification de la disponibilité locale du service HAProxy (port 80 ou stats 8404)
if ! curl -sf -o /dev/null --connect-timeout 1 http://127.0.0.1:8404/stats -u admin:AdminSecure2026!; then
    # Si le port stats ne répond pas, tentative sur le port 80
    if ! curl -sf -o /dev/null --connect-timeout 1 http://127.0.0.1:80; then
        exit 1
    fi
fi

exit 0
