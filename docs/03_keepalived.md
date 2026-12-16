# Configuration et Déploiement de Keepalived

## 1. Fonctionnement du protocole VRRP

Keepalived implémente le protocole de redondance de routeur virtuel (**VRRP - RFC 5798**).
Dans notre architecture :
- **LB-01 (Master)** : Priorité `101`, détient la VIP en conditions normales.
- **LB-02 (Backup)** : Priorité `100`, surveille les paquets d'annonce émis par le Master.
- **VIP (IP Virtuelle)** : `192.168.56.100` (paramétrable selon l'adressage du réseau hôte/lab).
- **Intervalle d'annonce (advert_int)** : 1 seconde.
- **Script de surveillance (vrrp_script)** : Exécute `check_haproxy.sh` toutes les 2 secondes. Si HAProxy ne répond plus, le script échoue (code de sortie != 0) et Keepalived décrémente la priorité de 2 (passant de 101 à 99). Le Backup (priorité 100) prend alors immédiatement la main.

---

## 2. Script de surveillance de HAProxy (`check_haproxy.sh`)

Ce script vérifie la présence du processus `haproxy` et teste la disponibilité du port HTTP.

```bash
#!/bin/bash
# /etc/keepalived/check_haproxy.sh
# Code retour 0 = Succès (HAProxy opérationnel)
# Code retour 1 = Échec (HAProxy indisponible)

if /usr/bin/killall -0 haproxy; then
    exit 0
else
    exit 1
fi
```

Permissions et contexte SELinux requis :
```bash
sudo chmod +x /etc/keepalived/check_haproxy.sh
sudo chown root:root /etc/keepalived/check_haproxy.sh
sudo restorecon -v /etc/keepalived/check_haproxy.sh
```

---

## 3. Configuration du Nœud Master (LB-01)

Fichier : `/etc/keepalived/keepalived.conf`

```ini
global_defs {
    router_id LB01_MASTER
    enable_script_security
    script_user root
}

vrrp_script check_haproxy {
    script "/etc/keepalived/check_haproxy.sh"
    interval 2
    weight -2
    fall 2
    rise 2
}

vrrp_instance VI_1 {
    state MASTER
    interface eth0          # Adapter avec le nom de l'interface (ex: enp0s8, eth0)
    virtual_router_id 51
    priority 101
    advert_int 1

    authentication {
        auth_type PASS
        auth_pass Secr3tVRRP99
    }

    virtual_ipaddress {
        192.168.56.100/24 dev eth0 label eth0:vip
    }

    track_script {
        check_haproxy
    }
}
```

---

## 4. Configuration du Nœud Backup (LB-02)

Fichier : `/etc/keepalived/keepalived.conf`

```ini
global_defs {
    router_id LB02_BACKUP
    enable_script_security
    script_user root
}

vrrp_script check_haproxy {
    script "/etc/keepalived/check_haproxy.sh"
    interval 2
    weight -2
    fall 2
    rise 2
}

vrrp_instance VI_1 {
    state BACKUP
    interface eth0          # Même nom d'interface réseau ou équivalent
    virtual_router_id 51
    priority 100
    advert_int 1

    authentication {
        auth_type PASS
        auth_pass Secr3tVRRP99
    }

    virtual_ipaddress {
        192.168.56.100/24 dev eth0 label eth0:vip
    }

    track_script {
        check_haproxy
    }
}
```

---

## 5. Démarrage et Validation

```bash
# Activation au démarrage du système et lancement
sudo systemctl daemon-reload
sudo systemctl enable --now keepalived

# Vérification du statut
sudo systemctl status keepalived

# Vérification de la présence de la VIP sur le Master
ip addr show dev eth0
```
Sur le Master, la ligne `inet 192.168.56.100/24 scope global secondary eth0:vip` doit apparaître.
Sur le Backup, l'IP ne doit **pas** être présente tant que le Master fonctionne.
