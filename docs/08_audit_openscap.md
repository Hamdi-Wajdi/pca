# Audit de Conformité de Sécurité avec OpenSCAP sous RHEL 9

## 1. Introduction à OpenSCAP et SCAP Security Guide (SSG)

**OpenSCAP** est le cadre d'évaluation et d'audit de sécurité standardisé (Security Content Automation Protocol) certifié par le NIST et nativement intégré par Red Hat dans RHEL.
Le paquet `scap-security-guide` fournit les politiques et référentiels de sécurité pré-compilés sous forme de flux de données XCCDF :
`/usr/share/xml/scap/ssg/content/ssg-rhel9-ds.xml`

---

## 2. Choix du Profil de Sécurité : ANSSI vs CIS Benchmark

Sur RHEL 9, deux référentiels majeurs sont particulièrement reconnus en milieu académique et professionnel :

### 2.1 Recommandations ANSSI (Guide BP-028)
L'**ANSSI** (Agence Nationale de la Sécurité des Systèmes d'Information) définit le guide de bonnes pratiques de configuration d'un système GNU/Linux (BP-028) selon 4 niveaux :
- `anssi_bp28_minimal` : Niveau minimal d'hygiène informatique.
- `anssi_bp28_intermediary` : **Niveau intermédiaire (Recommandé pour notre architecture N-tiers)**. Offre un excellent équilibre entre durcissement élevé (SSH, PAM, auditd, sysctl) et opérabilité des services (HAProxy, Keepalived, Docker).
- `anssi_bp28_enhanced` & `anssi_bp28_high` : Niveaux renforcé et élevé (chiffrement complet, séparation drastique des partitions, politiques SELinux MLS).

### 2.2 CIS Benchmark (Center for Internet Security)
Le **CIS** est la référence internationale pour l'évaluation de conformité :
- `cis_server_l1` : **CIS Level 1 - Server (Recommandé en entreprise)**. Réduit la surface d'attaque sans impacter la disponibilité opérationnelle.
- `cis` : **CIS Level 2 - Server**. Exigences renforcées (défense en profondeur extrême).

---

## 3. Commandes d'Évaluation et Génération de Rapports HTML

### 3.1 Lister les profils disponibles
```bash
oscap info /usr/share/xml/scap/ssg/content/ssg-rhel9-ds.xml
```

### 3.2 Audit de Conformité ANSSI Intermédiaire avec Rapport HTML
```bash
sudo oscap xccdf eval \
    --profile xccdf_org.ssgproject.content_profile_anssi_bp28_intermediary \
    --report /tmp/rapport_conformite_anssi.html \
    --results /tmp/resultats_anssi.xml \
    /usr/share/xml/scap/ssg/content/ssg-rhel9-ds.xml
```

### 3.3 Audit de Conformité CIS Level 1 avec Rapport HTML
```bash
sudo oscap xccdf eval \
    --profile xccdf_org.ssgproject.content_profile_cis_server_l1 \
    --report /tmp/rapport_conformite_cis.html \
    --results /tmp/resultats_cis.xml \
    /usr/share/xml/scap/ssg/content/ssg-rhel9-ds.xml
```

---

## 4. Analyse et Interprétation des Résultats

L'outil évalue chaque règle et attribue un statut :
- **Pass** : La règle est respectée (ex: SELinux en mode enforcing, sshd désactivant root login).
- **Fail** : Écart constaté par rapport au standard (ex: partitionnement spécifique manquant).
- **Not Applicable** : Règle non pertinente pour le rôle ou les composants installés.

Le rapport HTML généré est interactif, lisible dans n'importe quel navigateur, et fournit :
1. Le score global de conformité (en pourcentage).
2. La liste détaillée des règles testées.
3. La description de chaque vulnérabilité et la commande de remédiation préconisée par l'ANSSI / CIS.
