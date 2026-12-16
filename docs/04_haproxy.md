# Configuration et Déploiement de HAProxy

## 1. Rôle dans l'Architecture

HAProxy est le répartiteur de charge de couche 7 (HTTP) et couche 4 (TCP).
Dans notre infrastructure N-tiers, il assure :
1. La réception des requêtes arrivant sur l'adresse IP Virtuelle (VIP).
2. L'aiguillage intelligent :
   - Les requêtes génériques vers le **Tier 1 (Nginx Web Servers)** via l'algorithme `roundrobin`.
   - Les requêtes préfixées par `/api` directement vers le **Tier 2 (App Servers)** via `leastconn`.
3. La surveillance de santé active (`health check`) : retrait automatique d'une instance défaillante du pool en moins de 4 secondes.
4. Un tableau de bord de supervision sécurisé sur le port `8404`.

---

## 2. Structure du fichier `haproxy.cfg`

Le fichier `/etc/haproxy/haproxy.cfg` est découpé en 4 sections :
- **global** : Paramètres système (chroot, utilisateur sans privilège, socket d'administration).
- **defaults** : Délais d'expiration (`timeouts`), modes et gestion des logs.
- **frontend** : Points d'écoute réseau recevant le trafic client.
- **backend** : Groupes de serveurs cibles vers lesquels le trafic est relayé.

---

## 3. Configuration des Sondes de Santé (`httpchk`)

HAProxy interroge périodiquement les serveurs cibles :
```haproxy
option httpchk GET /health
http-check expect status 200
```
- `inter 2000` : Intervalle de vérification de 2 secondes.
- `fall 2` : Le serveur est déclaré DOWN après 2 échecs consécutifs.
- `rise 2` : Le serveur est réintégré après 2 succès consécutifs.

---

## 4. Tableau de bord des statistiques

Accessible à l'URL `http://<IP_VIP>:8404/stats` :
- Authentification protégée : identifiant `admin` / mot de passe configuré.
- Fournit l'état en temps réel des nœuds (UP/DOWN), le nombre de requêtes traitées, le débit réseau et les temps de réponse.

---

## 5. Commandes de gestion sous RHEL 9.5

```bash
# Vérifier la syntaxe du fichier de configuration avant rechargement
sudo haproxy -c -f /etc/haproxy/haproxy.cfg

# Activer et démarrer le service HAProxy
sudo systemctl enable --now haproxy

# Recharger la configuration sans interruption de service
sudo systemctl reload haproxy

# Consulter le statut et les journaux
sudo systemctl status haproxy
sudo journalctl -u haproxy -n 50 --no-pager
```
