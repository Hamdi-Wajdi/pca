# Prérequis et Sécurisation RHEL 9.5

## 1. Introduction

Red Hat Enterprise Linux 9.5 intègre par défaut des mécanismes de protection stricts au niveau du noyau et de la pile réseau. Pour assurer le bon fonctionnement de Keepalived, de HAProxy et de Docker **sans jamais dégrader la sécurité globale**, certains paramètres doivent être explicitement configurés.

---

## 2. Paramétrage Kernel (Sysctl) pour la Haute Disponibilité

### 2.1 Liaison IP Non Locale (`net.ipv4.ip_nonlocal_bind`)
Sur une architecture active/passive avec Keepalived, l'adresse IP Virtuelle (VIP) n'est active que sur une seule machine à la fois (le Master). Cependant, le service HAProxy doit pouvoir démarrer et écouter sur cette VIP même sur le serveur de secours (Backup), sans déclencher l'erreur `cannot bind socket: Cannot assign requested address`.

Le paramètre noyau `net.ipv4.ip_nonlocal_bind = 1` autorise les processus à se lier à des adresses IP qui ne sont pas encore présentes sur l'interface réseau locale.

### 2.2 Routage IP (`net.ipv4.ip_forward`)
Nécessaire pour le fonctionnement des ponts réseaux Docker et le routage des paquets :
`net.ipv4.ip_forward = 1`

### Configuration persistante dans `/etc/sysctl.d/99-haproxy-ha.conf` :
```ini
net.ipv4.ip_nonlocal_bind = 1
net.ipv4.ip_forward = 1
```

Activation immédiate sans redémarrage :
```bash
sudo sysctl --system
```

---

## 3. SELinux en mode Enforcing

Le mode SELinux doit impérativement rester **Enforcing**.

### 3.1 Vérification de l'état
```bash
sestatus
```
Le résultat doit afficher : `SELinux status: enabled` et `Current mode: enforcing`.

### 3.2 Booléens requis pour HAProxy
Par défaut, SELinux restreint les ports auxquels HAProxy peut se connecter en tant que client. Pour lui permettre d'équilibrer la charge vers n'importe quel port applicatif ou conteneur :
```bash
sudo setsebool -P haproxy_connect_any 1
```

### 3.3 Ports non standards (si applicable)
Si HAProxy écoute sur un port d'administration comme le port `8404` (statistiques) :
```bash
sudo semanage port -a -t http_port_t -p tcp 8404 || sudo semanage port -m -t http_port_t -p tcp 8404
```

### 3.4 Exécution des scripts de santé Keepalived
Pour que Keepalived puisse exécuter des scripts de vérification (health check scripts) dans `/usr/libexec/keepalived/` ou `/etc/keepalived/` :
```bash
sudo setsebool -P keepalived_unconfined_script_t 1 2>/dev/null || true
```
Appliquer également le bon contexte sur le script de check :
```bash
sudo restorecon -Rv /etc/keepalived/
```

---

## 4. Pare-feu Firewalld

RHEL 9.5 utilise `nftables` via le démon `firewalld`.

### 4.1 Règle VRRP pour Keepalived
VRRP utilise le protocole IP numéro 112 (pas un simple port TCP/UDP). Sans cette règle, les nœuds Master et Backup ne s'entendent pas et entrent en état de "Split-Brain" (chacun prenant la VIP).

```bash
# Autorisation du protocole VRRP
sudo firewall-cmd --permanent --add-protocol=vrrp
```

### 4.2 Services Web et Statistiques
```bash
# Autorisation des flux Web entrants
sudo firewall-cmd --permanent --add-service=http
sudo firewall-cmd --permanent --add-service=https

# Autorisation de la page de statistiques HAProxy
sudo firewall-cmd --permanent --add-port=8404/tcp

# Rechargement à chaud
sudo firewall-cmd --reload

# Contrôle des règles actives
sudo firewall-cmd --list-all
```

---

## 5. Gestionnaire de Paquets (DNF) et Dépôts

Sur RHEL 9.5, les paquets Keepalived et HAProxy sont fournis directement par les dépôts AppStream officiels de Red Hat.

```bash
# Mise à jour de l'index des paquets
sudo dnf check-update || true

# Installation des paquets HAProxy et Keepalived
sudo dnf install -y haproxy keepalived psmisc policycoreutils-python-utils
```

### Dépôt Docker CE officiel
```bash
sudo dnf config-manager --add-repo https://download.docker.com/linux/rhel/docker-ce.repo
sudo dnf install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo systemctl enable --now docker
```
