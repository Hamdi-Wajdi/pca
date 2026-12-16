# Durcissement du Système (Hardening) - RHEL 9.6

## 1. Objectifs de Sécurité

Le durcissement (ou *system hardening*) applique le principe de défense en profondeur sur l'hôte **Red Hat Enterprise Linux 9.6** :
1. **Verrouillage de l'accès SSH** : Clés cryptographiques exclusivement, interdiction formelle du login root, limitation stricte des tentatives d'authentification.
2. **Filtrage réseau Firewalld** : Fermeture de tous les flux non autorisés, isolation des interfaces.
3. **Maintien de SELinux en mode Enforcing** : Confinement obligatoire de tous les démons applicatifs.
4. **Détection et blocage des attaques par force brute (Fail2ban)** : Surveillance des journaux systemd avec bannissement automatique IP.
5. **Maintien en conditions de sécurité (dnf-automatic)** : Application automatique des correctifs et failles critiques (CVE).
6. **Durcissement de la pile réseau (Kernel Sysctl)** : Protection contre le spoofing IP, les attaques SYN flood, les attaques ICMP et préservation ciblée du routage Docker/HAProxy.
7. **Traçabilité et audit (auditd)** : Journalisation immuable des modifications de comptes et de privilèges.
8. **Complexité des mots de passe (pwquality)** : Règle de robustesse pour les comptes locaux.
9. **Avertissement légal (Banner)** : Notification légale préalable à toute tentative de connexion.

---

## 2. Analyse des Risques de Verrouillage SSH (Lockout)

> [!CAUTION]
> Modifier la configuration SSH et de pare-feu sur un serveur distant comporte des risques majeurs d'isolement définitif si les précautions suivantes ne sont pas respectées.

| Risque Identifié | Mécanisme de Défaillance | Conséquence Immédiate | Mesure Préventive Obligatoire |
| :--- | :--- | :--- | :--- |
| **Désactivation des mots de passe sans clé déployée** | `PasswordAuthentication no` appliqué alors que `~/.ssh/authorized_keys` est vide ou absent | **Perte totale d'accès SSH** pour tous les comptes utilisateurs. | Le script vérifie la présence d'au moins une clé publique dans `authorized_keys` avant d'appliquer la directive. |
| **Interdiction du root direct** | `PermitRootLogin no` combiné à un utilisateur standard non membre de `sudoers` ou sans mot de passe | Impossibilité d'élever ses privilèges pour administrer la machine. | Validation préalable que l'utilisateur appartient au groupe `wheel` / `sudo`. |
| **Changement de port SSH sans accord SELinux** | Modifier la directive `Port` dans `/etc/ssh/sshd_config` sans déclarer le port dans la politique SELinux | SELinux bloque l'appel système `bind()` ; **sshd refuse de démarrer**. | Exécuter `semanage port -a -t ssh_port_t -p tcp <PORT>` **avant** de recharger `sshd`. |
| **Changement de port SSH sans règle Firewalld** | Le nouveau port n'est pas ouvert dans la zone `public` | Les paquets TCP SYN sont rejetés ou ignorés silencieusement. | Exécuter `firewall-cmd --permanent --add-port=<PORT>/tcp` **avant** d'appliquer la configuration. |
| **Bannissement de l'administrateur par Fail2ban** | Fail2ban interprète les tests de connexion comme une attaque | L'adresse IP de votre poste de travail est bloquée au niveau de `nftables`. | Inscrire le sous-réseau d'administration (`192.168.15.0/24` ou IP fixe) dans la directive `ignoreip` de `jail.local`. |
| **Coupure réseau des conteneurs Docker** | Désactiver `net.ipv4.ip_forward = 0` | Docker ne peut plus acheminer les paquets entre les conteneurs et l'extérieur. | Préserver expressément `net.ipv4.ip_forward = 1` requis pour le fonctionnement des tiers Docker. |

---

## 3. Stratégie de Sauvegarde et Procédure de Rollback

Avant toute modification, le script effectue une sauvegarde horodatée complète dans `/var/backups/hardening_<TIMESTAMP>/` comprenant :
- `/etc/ssh/sshd_config` et `/etc/ssh/sshd_config.d/`
- `/etc/firewalld/`
- `/etc/sysctl.d/`
- `/etc/security/pwquality.conf`
- `/etc/security/login.defs`
- `/etc/audit/rules.d/`
- `/etc/issue`, `/etc/issue.net`, `/etc/motd`

### Procédure de Rollback Automatisée (`scripts/rollback_hardening.sh`)
En cas de dysfonctionnement ou de comportement imprévu, le script de rollback :
1. Restaure l'ensemble des fichiers de configuration depuis la dernière sauvegarde.
2. Rétablit `PasswordAuthentication yes` et le port SSH `22`.
3. Réapplique les règles de pare-feu initiales.
4. Recharge les démons `sshd`, `firewalld` et `sysctl`.

### Règle d'or absolue pour l'exécution
> [!IMPORTANT]
> **Ne fermez jamais votre session SSH courante** après avoir exécuté un script de durcissement. Ouvrez un second terminal séparé pour valider l'accès avec clé avant de clore la session existante. En cas d'échec sur la session de test, la session existante permet de lancer le rollback sans dépendre de la console physique.
