# Configuration HAProxy : Terminaison SSL & Répartition de Charge

## 1. Principes et Rôle dans l'Architecture

HAProxy agit en tant que **Load Balancer frontal de couche 7 (L7)**.
Il reçoit les flux chiffrés des clients, décharge le chiffrement cryptographique (**SSL Termination**), inspecte les en-têtes HTTP, et distribue les requêtes vers les serveurs Web Nginx (**Tier 1**).

---

## 2. Comparatif des Algorithmes : Round-Robin vs Least Connections

### 2.1 Algorithme Round-Robin (`balance roundrobin`)
- **Fonctionnement** : Distribue les requêtes de manière strictement séquentielle et cyclique sur chaque serveur disponible (Serveur 1, puis Serveur 2, puis Serveur 1, etc.).
- **Cas d'usage idéal** :
  - Requêtes homogènes en temps de traitement (pages web statiques, requêtes API rapides et similaires).
  - Serveurs disposant d'une puissance matérielle identique.
- **Limites** : Si une requête lourde mobilise le Serveur 1 pendant plusieurs secondes, Round-Robin continuera de lui attribuer de nouvelles requêtes selon son tour, risquant de saturer ce serveur alors que le Serveur 2 est inactif.

### 2.2 Algorithme Least Connections (`balance leastconn`)
- **Fonctionnement** : HAProxy compte le nombre exact de connexions concurrentes ouvertes vers chaque backend. La prochaine requête est envoyée au serveur qui a **le plus petit nombre de connexions actives** à l'instant T.
- **Cas d'usage idéal** :
  - Sessions de longue durée (WebSockets, téléchargements de fichiers, transactions SQL complexes, appels d'API avec temps de calcul variable).
  - Hétérogénéité des temps de réponse applicatifs.
- **Recommandation** :
  - **Round-Robin** pour le palier Web / Présentation (Nginx statique / proxy).
  - **Leastconn** pour le palier Métier / Base de données (requêtes applicatives asynchrones).

---

## 3. Rôle de l'Option `forwardfor`

Lorsqu'un load balancer traite une requête, l'adresse IP source vue par le serveur backend (Nginx) devient l'adresse IP du load balancer (ex: `127.0.0.1`), effaçant l'adresse IP d'origine du visiteur.

La directive :
```haproxy
option forwardfor except 127.0.0.0/8
```
- Insère l'en-tête HTTP standard `X-Forwarded-For: <IP_CLIENT>` dans la requête transmise.
- Permet aux serveurs Nginx et aux conteneurs de journaliser la véritable IP du client (essentiel pour la traçabilité, la sécurité et la détection d'intrusions).

---

## 4. Terminaison SSL (SSL Termination)

- **Principe** : Le certificat SSL/TLS réside exclusivement sur HAProxy.
- **Avantages majeurs** :
  1. **Gestion centralisée des certificats** : un seul certificat à renouveler sur le load balancer frontal plutôt que sur chaque conteneur.
  2. **Soulagement CPU des serveurs Web** : Les opérations cryptographiques lourdes (négociation TLS, chiffrement/déchiffrement) sont gérées par HAProxy, libérant des cycles CPU pour l'applicatif.
  3. **Inspection et routage applicatif L7** : Permet à HAProxy de lire les URLs en clair pour appliquer des règles de routage ou bloquer des attaques avant transmission.

---

## 5. Sécurité RHEL 9.6 : SELinux et Firewalld

- **SELinux (Mode Enforcing)** :
  Par défaut, la politique SELinux interdit au processus `haproxy` d'initier des connexions TCP sortantes vers des ports applicatifs locaux.
  Le booléen persistant :
  ```bash
  sudo setsebool -P haproxy_connect_any 1
  ```
  autorise HAProxy à communiquer avec les conteneurs Nginx sur les ports `8081` et `8082` sans jamais désactiver SELinux.
- **Firewalld** :
  Ouverture stricte des ports :
  ```bash
  sudo firewall-cmd --permanent --add-service=http
  sudo firewall-cmd --permanent --add-service=https
  sudo firewall-cmd --permanent --add-port=8404/tcp
  sudo firewall-cmd --reload
  ```
