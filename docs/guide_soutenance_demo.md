# Guide Pratique de Soutenance & Démonstration en Direct (Jury Technique)

Ce guide vous donne la marche à suivre exacte et le **discours mot à mot** pour réussir votre soutenance et impressionner votre jury.

---

## 📁 1. Fichiers et Supports Fournis

* **Présentation PowerPoint** : `presentation_soutenance_pca.pptx` (à la racine de votre projet).
* **Script interactif de démonstration** : `tests/demo.sh` (sur vos VM Linux).
* **Interface Web & Dashboard** : `https://pca.local/` et `https://pca.local/dashboard`.

---

## ⏱️ 2. Déroulement Chronométré de votre Soutenance (15 à 20 Minutes)

| Étape | Durée | Activité |
| :--- | :--- | :--- |
| **Partie 1 : Diaporama** | **7 - 8 min** | Présentation des slides PowerPoint (Contexte, Architecture 4 Tiers, Sécurité, Justification des choix). |
| **Partie 2 : Démonstration Live** | **5 min** | Démonstration dynamique des pannes et du basculement en direct. |
| **Partie 3 : Questions / Réponses** | **5 - 7 min** | Réponses aux questions techniques du jury. |

---

## 🖥️ 3. Préparation Technique Avant d'Entrer en Salle (Checklist 2 Minutes)

Sur votre PC Windows :
1. **Démarrer les 2 VM dans VMware** :
   * VM 1 : `LB1` (`192.168.15.130`)
   * VM 2 : `LB2` (`192.168.15.217`)
2. **Ouvrir votre navigateur** avec deux onglets prêts :
   * Onglet 1 : `https://pca.local/` (Page d'accueil & test de répartition)
   * Onglet 2 : `https://pca.local/dashboard` (Supervision live des 4 Tiers)
3. **Ouvrir un terminal (PowerShell ou SSH)** connecté à `LB1` (`192.168.15.130`) :
   * Se placer dans `cd ~/PCA`.

---

## 🗣️ 4. Le Discours Mot à Mot (Ce qu'il faut dire au Jury)

### Introduction (Slide 1 & 2)
> *"Bonjour à tous. Je vais vous présenter aujourd'hui mon projet de fin d'études portant sur la mise en œuvre d'un Plan de Continuité d'Activité (PCA) à travers une architecture N-Tiers de haute disponibilité basée sur des solutions open source robustes et déployée sous Red Hat Enterprise Linux 9.6.*  
> *Dans les systèmes d'information critiques, une interruption de service se chiffre en milliers d'euros par minute et met en péril l'intégrité des données. Notre objectif a donc été d'éliminer chaque point unique de défaillance (SPOF) afin de garantir un temps de reprise (RTO) inférieur à 1 seconde et une perte de données nulle (RPO = 0)."*

### Présentation de l'Architecture (Slide 3 à 8)
> *"Pour répondre à cette exigence, nous avons conçu une architecture étanche en 4 Tiers distribuée sur deux machines virtuelles distinctes :*  
> *1. **Au Tier 0 (Ingress)** : Nous utilisons le protocole standardisé VRRP (protocole IP 112) via Keepalived pour partager une IP Virtuelle flottante (192.168.15.200) entre nos deux VM. En tête, HAProxy 2.8 assure la terminaison TLS 1.3 renforcée et équilibre la charge en Round-Robin entre les deux serveurs physiques.*  
> *2. **Au Tier 1 (Présentation)** : Deux reverse-proxies Nginx servent les contenus et gèrent le rejeu transparent des requêtes via la directive `proxy_next_upstream`.*  
> *3. **Au Tier 2 (Métier)** : Trois réplicas Flask sous serveur WSGI Gunicorn sont exécutés sous un utilisateur non-root dédié (`appuser` UID 10001) selon le principe du moindre privilège.*  
> *4. **Au Tier 3 (Données)** : Un cluster MariaDB Galera à 3 nœuds assure une réplication synchrone multi-maîtres. La règle du quorum majoritaire (2/3 nœuds actifs) élimine tout risque de Split-Brain et assure le RPO = 0.*  
> *Enfin, côté cybersécurité, **SELinux est impérativement maintenu en mode Enforcing**, le pare-feu firewalld est actif, et les conteneurs de base de données sont confinés sur un réseau Docker interne sans accès internet."*

---

## 🎬 5. Le Guide de la Démonstration en Direct (5 Minutes)

### Scène 1 : La Répartition de Charge Réelle (1 min)
1. **Montrer la page `https://pca.local/`** :
   * *"Vous pouvez observer ici notre page d'accueil. Chaque requête interrogée affiche la couleur et le nom du conteneur applicatif ayant traité la demande."*
2. **Cliquer sur le bouton "Tester la Répartition (Requête manuelle)"** :
   * *"Observez dans le journal en direct : la requête #1 est traitée par `app01` sur la VM 1, la requête #2 par `app02` sur la VM 2. La charge est répartie équitablement sans saturation."*

### Scène 2 : La Persistance SQL sans quitter l'interface (1 min)
1. **Cliquer sur "Test SQL (/db)" dans la barre de navigation** :
   * La modale sombre s'ouvre.
2. **Commenter** :
   * *"Ici, une modale interactive envoie une transaction d'écriture et de lecture réelle sur le cluster MariaDB Galera. Nous voyons l'ID de transaction généré, le réplica actif et le temps de latence (2 ms). Toutes les écritures sont immédiatement répliquées sur les 3 nœuds du cluster."*

### Scène 3 : La Simulation de Panne Applicative (1 min)
1. **Dans votre terminal**, stopper un conteneur Flask :
   ```bash
   docker stop app01
   ```
2. **Retourner sur le navigateur** et cliquer sur "Tester la Répartition" ou ouvrir la modale SQL :
   * *"Le conteneur `app01` est maintenant arrêté. Pourtant, l'utilisateur ne subit aucune erreur 502 Bad Gateway. Nginx a détecté l'anomalie en quelques millisecondes et a immédiatement redirigé la transaction vers les réplicas survivants `app02` et `app03`. Le RTO est de 0 seconde."*
3. **Redémarrer le conteneur** :
   ```bash
   docker start app01
   ```

### Scène 4 : Le Clou du Spectacle – Crash de la Machine Virtuelle Complète (2 min)
1. **Afficher l'écran du Dashboard** : `https://pca.local/dashboard`
   * *"Voici notre tableau de bord de supervision des 4 tiers, actualisé toutes les 2 secondes avec ses pastilles pulsées vertes."*
2. **Dans le terminal**, couper brutalement HAProxy sur le Master (ou éteindre la VM 1 dans VMware) :
   ```bash
   sudo systemctl stop haproxy
   ```
3. **Observer le Dashboard en direct sous les yeux du jury** :
   * *"Regardez le tableau de bord : la sonde de Keepalived a détecté l'arrêt de HAProxy en 2 secondes. La priorité de LB1 a chuté de 101 à 99. La VM 2 (LB2, priorité 100) a immédiatement pris la VIP flottante 192.168.15.200.*  
   *Le dashboard continue de s'actualiser sans jamais planter, les requêtes continuent d'être servies. C'est la preuve de la résilience complète de notre architecture multi-machines."*
4. **Rallumer le service sur le Master** :
   ```bash
   sudo systemctl start haproxy
   ```
   * *"Dès que le Master est rétabli, il reprend automatiquement la VIP sans perturber les clients en cours de navigation."*

---

## 🏆 6. Conclusion de votre Présentation
> *"En conclusion, cette architecture N-Tiers démontre qu'avec des briques open source éprouvées (HAProxy, Keepalived, Nginx, Galera), une rigueur système sous RHEL 9 (SELinux en Enforcing) et une segmentation réseau étanche, il est tout à fait possible de concevoir une infrastructure d'entreprise hautement disponible, tolérante aux pannes et prête pour la production.*  
> *Je vous remercie pour votre attention et je me tiens à votre disposition pour vos questions."*
