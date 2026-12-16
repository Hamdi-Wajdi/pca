# Comparatif et Argumentaire Oral : Docker vs Podman sur RHEL 9

## 1. Contexte et Positionnement sur RHEL 9

Dans l'écosystème **Red Hat Enterprise Linux (RHEL 9)**, Red Hat a fait le choix stratégique de ne plus inclure le moteur Docker historique dans ses dépôts officiels par défaut, privilégiant sa propre suite d'outils conteneurs : **Podman**, **Buildah**, et **Skopeo**.

Cependant, dans de nombreux environnements d'entreprise et projets d'infrastructure de haute disponibilité, **Docker CE** reste largement utilisé pour des raisons de compatibilité d'écosystème (notamment avec Docker Compose et les chaînes CI/CD existantes).

---

## 2. Tableau Comparatif Synthétique

| Critère | Docker (Docker CE / Moby) | Podman (Pod Manager) |
| :--- | :--- | :--- |
| **Architecture** | **Client-Serveur avec Démon (`dockerd`)** | **Sans Démon (`daemonless`)** |
| **Privilèges par défaut** | Exécuté historiquement avec privilèges `root` | Conçu nativement pour le mode **Rootless** |
| **Gestion des processus** | Tous les conteneurs sont fils du démon `dockerd` | Chaque conteneur est un processus indépendant (`conmon` / `crun`) |
| **Intégration RHEL / systemd** | Démon supervisé par systemd ; conteneurs opaques | Génération directe d'unités de service systemd (`podman generate systemd` ou `quadlet`) |
| **Notion de Pods** | Non native (nécessite Kubernetes ou Docker Swarm) | **Native** (similaire aux Pods Kubernetes avec partage de namespace) |
| **Compatibilité CLI** | Standard de l'industrie (`docker run`, `docker compose`) | Alias direct possible (`alias docker=podman`), compatible OCI |
| **SELinux & Sécurité** | Nécessite des règles et booléens spécifiques | Intégration native et automatique avec les politiques SELinux RHEL |
| **Orchestration locale** | `docker compose` (v2 en plugin natif) | `podman-compose` ou lecture native de manifestes Kubernetes YAML |

---

## 3. Points Clés à Développer à l'Oral

Pour argumenter brillamment devant un jury ou des examinateurs, structurez votre réponse en **3 axes** :

### Axe 1 : L'Architecture (Démon centralisé vs Daemonless)
- **Ce qu'il faut dire :**
  > *"Docker repose sur un démon centralisé en arrière-plan (`dockerd`) exécuté avec des privilèges élevés. Si ce démon s'arrête ou plante, la gestion de tous les conteneurs est compromise, ce qui constitue un Single Point of Failure (SPOF) local.*
  > *À l'inverse, Podman adopte une architecture 'daemonless' : chaque conteneur est lancé comme un processus Linux standard supervisé par `conmon`. Il n'y a pas de démon unique en tâche de fond."*

### Axe 2 : La Sécurité (Rootless et intégration SELinux)
- **Ce qu'il faut dire :**
  > *"Sous RHEL 9, la sécurité est primordiale (SELinux en mode Enforcing). Podman a été conçu dès l'origine pour fonctionner en mode 'rootless', permettant à des utilisateurs sans privilèges de manipuler des conteneurs grâce aux namespaces utilisateurs du noyau Linux (User Namespaces).*
  > *Bien que Docker propose désormais un mode rootless, Docker sous RHEL 9 nécessite encore l'installation du dépôt externe Docker CE et des ajustements de droits (groupe `docker`), là où Podman est parfaitement pré-intégré dans les politiques SELinux `container-selinux` de Red Hat."*

### Axe 3 : La Justification de notre Choix (Pourquoi Docker CE dans ce projet ?)
- **Ce qu'il faut dire pour défendre le projet :**
  > *"Nous avons choisi d'installer Docker CE et Docker Compose officiel sur RHEL 9.5 pour plusieurs raisons précises :*
  > 1. *Garantir une compatibilité stricte à 100% avec les spécifications Docker Compose v2 pour orchestrer nos 3 tiers (Nginx, API Flask, PostgreSQL).*
  > 2. *Valider la robustesse de RHEL 9.5 face à des composants tiers : nous avons prouvé qu'il est possible d'intégrer Docker CE officiel tout en maintenant **SELinux en mode Enforcing** et **firewalld actif**, sans aucune compromission de sécurité.*
  > 3. *Dans une perspective de migration d'entreprise, les équipes disposent souvent de playbooks Docker existants ; nous montrons ici comment les intégrer proprement sur une distribution d'entreprise sécurisée."*

---

## 4. Synthèse pour les Questions / Réponses

- **Question du jury :** *"Pourquoi ne pas avoir utilisé Podman alors que c'est l'outil officiel de RHEL 9 ?"*
  - **Réponse :** *"Podman est un excellent outil, particulièrement adapté aux micro-services sans démon et aux pods Kubernetes locaux. Cependant, dans notre cahier des charges académique, l'objectif était d'éprouver la cohabitation entre un moteur conteneur standard de marché (Docker CE), un équilibreur de charge natif OS (HAProxy) et Keepalived sur RHEL 9.5 sans désactiver les mécanismes de sécurité du système hôte."*
