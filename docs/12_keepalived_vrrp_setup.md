# Configuration Haute Disponibilité VRRP (Keepalived) sur RHEL 9.6

## 1. Principes du Protocole VRRP

Le protocole **VRRP (Virtual Router Redundancy Protocol - RFC 5798)** permet à plusieurs nœuds de partager une seule adresse IP Virtuelle (VIP) flottante :
- **LB1 (MASTER)** : Priorité `101`. En fonctionnement normal, LB1 émet des paquets de battement de cœur (heartbeats) multicast sur le protocole IP numéro 112 toutes les secondes.
- **LB2 (BACKUP)** : Priorité `100`. LB2 écoute les annonces de LB1. Tant qu'il reçoit des paquets d'une priorité supérieure à la sienne, il reste passif.
- **VIP Partagée** : `192.168.15.200/24`.

---

## 2. Détection de Panne et Basculement (`track_script`)

Keepalived exécute périodiquement le script `/etc/keepalived/check_haproxy.sh` :
```ini
vrrp_script chk_haproxy {
    script "/etc/keepalived/check_haproxy.sh"
    interval 2
    weight -2
    fall 2
    rise 2
}
```

### Mécanisme de calcul des priorités :
1. **État Nominal** :
   - LB1 : Priorité = `101`
   - LB2 : Priorité = `100`
   - Résultat : **LB1 est MASTER** et détient l'adresse `192.168.15.200`.

2. **Panne de HAProxy sur LB1** :
   - Le script de surveillance échoue sur LB1.
   - Keepalived applique la pénalité `weight -2` : la priorité effective de LB1 chute à $101 - 2 = 99$.
   - LB2 (priorité `100`) constate que sa priorité est désormais supérieure ($100 > 99$) et passe instantanément à l'état **MASTER**.
   - La VIP `192.168.15.200` bascule sur l'interface réseau de LB2. Le trafic client continue d'être servi sans interruption.

3. **Rétablissement de HAProxy sur LB1 (Failback)** :
   - Le script repasse à 0 (succès).
   - La priorité de LB1 remonte à `101`.
   - LB1 redevient MASTER et récupère la VIP (`preempt`).

---

## 3. Sécurité RHEL 9.6 : Firewalld & SELinux

### 3.1 Règle Pare-feu Firewalld
> [!IMPORTANT]
> VRRP n'utilise ni TCP ni UDP, mais le **protocole IP numéro 112**.
> Si ce protocole n'est pas ouvert sur les deux machines, LB2 ne recevra jamais les annonces de LB1 et s'appropriera aussi la VIP, provoquant un incident critique de **Split-Brain**.

Commande obligatoire appliquée :
```bash
sudo firewall-cmd --permanent --add-protocol=vrrp
sudo firewall-cmd --reload
```

### 3.2 SELinux en mode Enforcing
Pour que le démon Keepalived puisse exécuter le script de surveillance sans violation de politique SELinux :
```bash
sudo setsebool -P keepalived_unconfined_script_t 1
sudo restorecon -Rv /etc/keepalived/
```

### 3.3 Paramètre Kernel Sysctl (`ip_nonlocal_bind`)
Permet à HAProxy de démarrer et d'écouter sur la VIP même sur le nœud Backup où l'adresse IP n'est pas encore montée physiquement :
```ini
# /etc/sysctl.d/99-keepalived-ha.conf
net.ipv4.ip_nonlocal_bind = 1
```
