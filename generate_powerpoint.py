import os
from pptx import Presentation
from pptx.util import Inches, Pt
from pptx.dml.color import RGBColor
from pptx.enum.text import PP_ALIGN
from pptx.enum.shapes import MSO_SHAPE

def create_deck():
    prs = Presentation()
    prs.slide_width = Inches(13.333)
    prs.slide_height = Inches(7.5) # 16:9 Widescreen

    # Palette Couleurs Dark Modern
    BG_DARK = RGBColor(15, 23, 42)      # #0F172A Deep Navy
    CARD_BG = RGBColor(30, 41, 59)      # #1E293B Slate Dark
    ACCENT_CYAN = RGBColor(56, 189, 248) # #38BDF8 Sky Blue
    ACCENT_GREEN = RGBColor(16, 185, 129)# #10B981 Emerald
    ACCENT_AMBER = RGBColor(245, 158, 11)# #F59E0B Amber
    TEXT_WHITE = RGBColor(248, 250, 252) # #F8FAFC
    TEXT_MUTED = RGBColor(148, 163, 184) # #94A3B8
    BORDER_COLOR = RGBColor(51, 65, 85)  # #334155

    blank_layout = prs.slide_layouts[6]

    def set_slide_background(slide):
        bg = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, 0, 0, prs.slide_width, prs.slide_height)
        bg.fill.solid()
        bg.fill.fore_color.rgb = BG_DARK
        bg.line.fill.background() # No border
        return bg

    def add_header(slide, title_text, category_text="ARCHITECTURE & SOUTENANCE TECHNIQUE"):
        # Category Pill
        cat_box = slide.shapes.add_textbox(Inches(0.8), Inches(0.4), Inches(11.7), Inches(0.4))
        tf_cat = cat_box.text_frame
        tf_cat.word_wrap = True
        p_cat = tf_cat.paragraphs[0]
        p_cat.text = category_text.upper()
        p_cat.font.size = Pt(11)
        p_cat.font.bold = True
        p_cat.font.color.rgb = ACCENT_CYAN
        p_cat.font.name = "Segoe UI"

        # Main Title
        title_box = slide.shapes.add_textbox(Inches(0.8), Inches(0.7), Inches(11.7), Inches(0.8))
        tf = title_box.text_frame
        tf.word_wrap = True
        p = tf.paragraphs[0]
        p.text = title_text
        p.font.size = Pt(26)
        p.font.bold = True
        p.font.color.rgb = TEXT_WHITE
        p.font.name = "Segoe UI"

    # =========================================================================
    # SLIDE 1 : TITRE & SOUTENANCE
    # =========================================================================
    s1 = prs.slides.add_slide(blank_layout)
    set_slide_background(s1)

    # Decorative Box
    box_s1 = s1.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(1.5), Inches(1.2), Inches(10.33), Inches(5.1))
    box_s1.fill.solid()
    box_s1.fill.fore_color.rgb = CARD_BG
    box_s1.line.color.rgb = ACCENT_CYAN
    box_s1.line.width = Pt(1.5)

    tb_s1 = s1.shapes.add_textbox(Inches(1.8), Inches(1.5), Inches(9.7), Inches(4.5))
    tf1 = tb_s1.text_frame
    tf1.word_wrap = True

    p = tf1.paragraphs[0]
    p.text = "PLAN DE CONTINUITÉ D'ACTIVITÉ (PCA)"
    p.font.size = Pt(14)
    p.font.bold = True
    p.font.color.rgb = ACCENT_CYAN
    p.alignment = PP_ALIGN.CENTER

    p2 = tf1.add_paragraph()
    p2.text = "Architecture N-Tiers Haute Disponibilité"
    p2.font.size = Pt(32)
    p2.font.bold = True
    p2.font.color.rgb = TEXT_WHITE
    p2.alignment = PP_ALIGN.CENTER
    p2.space_before = Pt(15)

    p3 = tf1.add_paragraph()
    p3.text = "Basée sur Load Balancing Open Source & Red Hat Enterprise Linux 9.6"
    p3.font.size = Pt(18)
    p3.font.color.rgb = ACCENT_GREEN
    p3.alignment = PP_ALIGN.CENTER
    p3.space_before = Pt(10)

    p4 = tf1.add_paragraph()
    p4.text = "HAProxy 2.8  •  Keepalived (VRRP Proto 112)  •  Nginx Cluster  •  Flask API  •  MariaDB Galera"
    p4.font.size = Pt(13)
    p4.font.color.rgb = TEXT_MUTED
    p4.alignment = PP_ALIGN.CENTER
    p4.space_before = Pt(25)

    p5 = tf1.add_paragraph()
    p5.text = "Démonstration Technique & Soutenance de Projet"
    p5.font.size = Pt(13)
    p5.font.bold = True
    p5.font.color.rgb = TEXT_WHITE
    p5.alignment = PP_ALIGN.CENTER
    p5.space_before = Pt(35)

    # =========================================================================
    # SLIDE 2 : CONTEXTE & OBJECTIFS PCA (RTO / RPO)
    # =========================================================================
    s2 = prs.slides.add_slide(blank_layout)
    set_slide_background(s2)
    add_header(s2, "Contexte, Problématique & Objectifs du PCA", "1. CADRE DU PROJET")

    def add_card(slide, x, y, w, h, title, items, badge=""):
        card = slide.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(x), Inches(y), Inches(w), Inches(h))
        card.fill.solid()
        card.fill.fore_color.rgb = CARD_BG
        card.line.color.rgb = BORDER_COLOR
        card.line.width = Pt(1)

        tb = slide.shapes.add_textbox(Inches(x + 0.2), Inches(y + 0.2), Inches(w - 0.4), Inches(h - 0.4))
        tf = tb.text_frame
        tf.word_wrap = True

        p0 = tf.paragraphs[0]
        p0.text = title
        p0.font.size = Pt(16)
        p0.font.bold = True
        p0.font.color.rgb = ACCENT_CYAN

        for item in items:
            pi = tf.add_paragraph()
            pi.text = "• " + item
            pi.font.size = Pt(13)
            pi.font.color.rgb = TEXT_WHITE
            pi.space_before = Pt(8)
        return card

    add_card(s2, 0.8, 1.7, 3.7, 5.0, "Les Enjeux Entreprise", [
        "Coût critique des temps d'arrêt non planifiés (Downtime).",
        "Obligation légale de protection et continuité des données.",
        "Vulnérabilité aux pannes matérielles, réseau et logicielles.",
        "Nécessité d'une infrastructure résiliente automatisée sans intervention humaine."
    ])

    add_card(s2, 4.8, 1.7, 3.7, 5.0, "Objectifs Métriques (SLA)", [
        "RTO (Recovery Time Objective) : < 1 seconde sur coupure Load Balancer.",
        "RTO = 0 s sur panne applicative (failover masqué en direct).",
        "RPO (Recovery Point Objective) : 0 transaction perdue (zéro perte de données).",
        "Disponibilité cible : 99.99% (Tolérance totale aux pannes simples)."
    ])

    add_card(s2, 8.8, 1.7, 3.7, 5.0, "Contraintes Clés", [
        "Red Hat Enterprise Linux 9.6 en mode strict.",
        "SELinux maintenu impérativement en 'Enforcing'.",
        "Filtrage Firewalld actif avec protocoles précis.",
        "Isolation réseau Docker N-Tiers (internal: true).",
        "Déploiement distribué sur 2 machines virtuelles."
    ])

    # =========================================================================
    # SLIDE 3 : ARCHITECTURE GLOBALE 4 TIERS DISTRIBUÉE
    # =========================================================================
    s3 = prs.slides.add_slide(blank_layout)
    set_slide_background(s3)
    add_header(s3, "Architecture Globale N-Tiers Distribuée (Multi-VM)", "2. CONCEPTION TECHNIQUE")

    tiers_data = [
        ("Tier 0 : Ingress & Résilience", "HAProxy 2.8 & Keepalived VRRP", [
            "VIP Flottante : 192.168.15.200 (Protocole 112).",
            "LB1 Master (192.168.15.130) & LB2 Backup (192.168.15.217).",
            "Terminaison SSL/TLS 1.3, Répartition Round-Robin.",
            "Supervision sécurisée sur le port 8404."
        ], ACCENT_CYAN),
        ("Tier 1 : Serveurs Web Présentation", "Nginx Cluster (Alpine Linux)", [
            "2 Instances : web01 (Port 8081) & web02 (Port 8082).",
            "Service direct des assets (HTML5, CSS, JS local).",
            "Reverse-Proxy et rejeu transparent 'proxy_next_upstream'."
        ], ACCENT_GREEN),
        ("Tier 2 : Traitement Métier & API", "Python 3.11 / Flask & Gunicorn", [
            "3 Réplicas applicatifs (app01, app02, app03).",
            "Sécurité : Exécution sous utilisateur non-root (UID 10001).",
            "Healthchecks automatiques avec start_period sécurisé."
        ], ACCENT_AMBER),
        ("Tier 3 : Données & Persistance", "MariaDB Galera Cluster 10.11", [
            "3 Nœuds synchrones répliqués (node1, node2, node3).",
            "Quorum majoritaire (2/3) : Protection absolue anti-Split-Brain.",
            "Réseau isolé 'db-net' avec isolation stricte (internal: true)."
        ], RGBColor(239, 68, 68))
    ]

    for idx, (t_title, t_sub, t_bullets, col) in enumerate(tiers_data):
        x = 0.8 + idx * 2.95
        card = s3.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(x), Inches(1.7), Inches(2.8), Inches(5.1))
        card.fill.solid()
        card.fill.fore_color.rgb = CARD_BG
        card.line.color.rgb = col
        card.line.width = Pt(1.5)

        tb = s3.shapes.add_textbox(Inches(x + 0.15), Inches(1.85), Inches(2.5), Inches(4.8))
        tf = tb.text_frame
        tf.word_wrap = True

        p = tf.paragraphs[0]
        p.text = t_title
        p.font.size = Pt(13)
        p.font.bold = True
        p.font.color.rgb = col

        p_sub = tf.add_paragraph()
        p_sub.text = t_sub
        p_sub.font.size = Pt(11)
        p_sub.font.bold = True
        p_sub.font.color.rgb = TEXT_MUTED
        p_sub.space_before = Pt(4)

        for b in t_bullets:
            pi = tf.add_paragraph()
            pi.text = "• " + b
            pi.font.size = Pt(11)
            pi.font.color.rgb = TEXT_WHITE
            pi.space_before = Pt(8)

    # =========================================================================
    # SLIDE 4 : TIER 0 - KEEPALIVED & BASCULEMENT VRRP
    # =========================================================================
    s4 = prs.slides.add_slide(blank_layout)
    set_slide_background(s4)
    add_header(s4, "Tier 0 : Haute Disponibilité Frontale via Keepalived & VRRP", "3. CŒUR DU LOAD BALANCER")

    add_card(s4, 0.8, 1.7, 5.7, 5.0, "Configuration & Élection VRRP", [
        "VIP Flottante : 192.168.15.200 configurée sur l'interface ens160.",
        "Protocole Réseau : VRRP (IP Protocol 112, non bloqué par firewalld).",
        "LB1 (Master) : Priorité nominale 101, émet les annonces VRRP toutes les 1s.",
        "LB2 (Backup) : Priorité nominale 100, en écoute passive passive.",
        "Authentification VRRP : Mot de passe partagé chiffré dans keepalived.conf.",
        "Liaison IP Non-locale : net.ipv4.ip_nonlocal_bind = 1 actif pour binder sur la VIP avant promotion."
    ])

    add_card(s4, 6.8, 1.7, 5.7, 5.0, "Mécanisme de Détection & Bascule Instantanée", [
        "Sonde active chk_haproxy : Exécute /etc/keepalived/check_haproxy.sh toutes les 2s.",
        "Pénalité Dynamique : Si HAProxy ne répond plus, la priorité de LB1 chute de 2 (101 -> 99).",
        "Prise de Contrôle : LB2 (priorité 100 > 99) prend possession de la VIP en < 1 seconde.",
        "Gratuitous ARP : Diffusion immédiate pour mettre à jour la table MAC des routeurs/PC.",
        "Failback Transparent : Dès que HAProxy sur LB1 est réparé, LB1 redevient Master sans coupure."
    ])

    # =========================================================================
    # SLIDE 5 : HAPROXY & TERMINAISON SSL/TLS
    # =========================================================================
    s5 = prs.slides.add_slide(blank_layout)
    set_slide_background(s5)
    add_header(s5, "Tier 0 & 1 : Équilibrage de Charge & Terminaison SSL", "4. ROUTAGE ET SÉCURITÉ TLS")

    add_card(s5, 0.8, 1.7, 5.7, 5.0, "Politique Cryptographique & Terminaison SSL", [
        "Terminaison SSL : Prise en charge sur HAProxy port 443 (haproxy.pem).",
        "Conformité RHEL 9 : ssl-default-bind-ciphers PROFILE=SYSTEM.",
        "Protocoles autorisés : TLSv1.2 et TLSv1.3 stricts.",
        "Sécurisation des sessions : no-tls-tickets contre les attaques de rejeu.",
        "En-têtes transmis : X-Forwarded-Proto https et X-Forwarded-For transmis à Nginx.",
        "Redirection automatique : Port 80 redirigé vers 443 en 301 permanent."
    ])

    add_card(s5, 6.8, 1.7, 5.7, 5.0, "Distribution Multi-Hôtes & Sessions", [
        "Algorithme : Round-Robin équitable alternant entre VM 1 et VM 2.",
        "web01 : 192.168.15.130:8081 (sur VM 1).",
        "web02 : 192.168.15.217:8082 (sur VM 2).",
        "Persistance de Session : Cookie inséré 'SERVERID' pour traçabilité.",
        "Sonde de santé active : option httpchk GET /nginx-health (inter 2000 rise 2 fall 3).",
        "Supervision HAProxy : Dashboard chiffré sur https://pca.local:8404/stats."
    ])

    # =========================================================================
    # SLIDE 6 : TIER 2 & TIER 3 - PERSISTANCE & GALERA QUORUM
    # =========================================================================
    s6 = prs.slides.add_slide(blank_layout)
    set_slide_background(s6)
    add_header(s6, "Tiers 2 & 3 : Traitement Métier & Quorum MariaDB Galera", "5. DISPONIBILITÉ DES DONNÉES")

    add_card(s6, 0.8, 1.7, 5.7, 5.0, "Tier 2 : Masquage Transparent de Panne (Nginx/Flask)", [
        "3 Réplicas applicatifs : app01, app02, app03 conteneurisés.",
        "Sécurité Conteneur : Utilisateur dédié appuser (UID 10001 non-root).",
        "Failover Applicatif Immédiat : Directive Nginx proxy_next_upstream error timeout http_500 http_502 http_503.",
        "Impact Utilisateur : 0 seconde d'interruption en cas de crash d'un réplica Flask (requête rejouée instantanément)."
    ])

    add_card(s6, 6.8, 1.7, 5.7, 5.0, "Tier 3 : Quorum & Réplication Synchrone Galera", [
        "Architecture Multi-Maîtres : 3 nœuds MariaDB synchronisés par certification wsrep.",
        "Protection Anti-Split-Brain : Règle du quorum majoritaire (Floor(N/2) + 1 = 2).",
        "Tolérance : Perte de 1 nœud sans coupure (état Primary préservé avec 2 nœuds actifs).",
        "Resynchronisation après reprise :",
        "   - IST (Incremental State Transfer) via le cache circulaire gcache.",
        "   - SST (State Snapshot Transfer) automatique si arrêt prolongé.",
        "Objectif RPO = 0 : Aucune transaction validée (COMMIT) n'est perdue."
    ])

    # =========================================================================
    # SLIDE 7 : SÉCURITÉ EN PROFONDEUR (DEFENSE IN DEPTH)
    # =========================================================================
    s7 = prs.slides.add_slide(blank_layout)
    set_slide_background(s7)
    add_header(s7, "Sécurité en Profondeur : RHEL 9, SELinux & Réseau", "6. CYBERSÉCURITÉ ET CONFORMITÉ")

    add_card(s7, 0.8, 1.7, 3.7, 5.0, "SELinux & Pare-feu", [
        "SELinux maintenu en 'Enforcing' (aucune baisse de sécurité).",
        "Booléen dédié : setsebool -P haproxy_connect_any 1.",
        "Étiquetage port SELinux : semanage port -a -t http_port_t 8404.",
        "Firewalld actif : Autorisation stricte HTTP, HTTPS, Port 8404 et protocole VRRP 112."
    ])

    add_card(s7, 4.8, 1.7, 3.7, 5.0, "Segmentation Réseau Docker", [
        "frontend-net : Exposition sécurisée de Nginx vers HAProxy.",
        "backend-net : Dialogue privé Nginx vers Flask (isolé du web).",
        "db-net (internal: true) : Dialogue exclusif Flask vers MariaDB.",
        "La base de données est physiquement injoignable depuis l'extérieur ou le tier web."
    ])

    add_card(s7, 8.8, 1.7, 3.7, 5.0, "PKI & Chiffrement X.509", [
        "Autorité de Certification (PKI locale) : PCA-Root-CA (RSA 4096-bit).",
        "Certificat Serveur SAN : Couvre pca.local, *.pca.local et les adresses IP du cluster.",
        "Import Windows automatique : Déploiement dans le magasin 'Autorités de confiance'."
    ])

    # =========================================================================
    # SLIDE 8 : TABLEAU COMPARATIF DES CHOIX TECHNIQUES
    # =========================================================================
    s8 = prs.slides.add_slide(blank_layout)
    set_slide_background(s8)
    add_header(s8, "Justification des Choix Technologiques Face au Jury", "7. JUSTIFICATION ARCHITECTURE")

    add_card(s8, 0.8, 1.7, 3.7, 5.0, "HAProxy vs Nginx / Traefik", [
        "HAProxy : Choisi pour le Tier 0 pour ses performances pures, son proxying TCP/HTTP de référence mondiale et son dashboard live.",
        "Nginx : Préféré en Tier 1 pour servir les fichiers statiques HTML/CSS et sa directive proxy_next_upstream éprouvée.",
        "Traefik : Écarté car orienté microservices dynamiques, moins adapté à un contrôle fin système RHEL/VRRP."
    ])

    add_card(s8, 4.8, 1.7, 3.7, 5.0, "Keepalived (VRRP)", [
        "Standard ouvert RFC 5798 (VRRPv2/v3).",
        "Ultra-léger en mémoire (< 15 Mo de RAM).",
        "Support natif du script_security et intégration étroite avec systemd.",
        "Alternative Pacemaker/Corosync écartée car trop complexe pour un simple basculement de VIP."
    ])

    add_card(s8, 8.8, 1.7, 3.7, 5.0, "MariaDB Galera vs PostgreSQL", [
        "Galera : Vraie réplication Multi-Maîtres synchrone (écritures possibles sur n'importe quel nœud).",
        "Zéro temps de basculement (pas d'élection de maître comme dans patroni/pgpool).",
        "Quorum natif automatique sans outil tiers.",
        "PostgreSQL standard : Asynchrone par défaut (risque de perte de données RPO > 0)."
    ])

    # =========================================================================
    # SLIDE 9 : MATRICE DES TESTS DE VALIDATION
    # =========================================================================
    s9 = prs.slides.add_slide(blank_layout)
    set_slide_background(s9)
    add_header(s9, "Matrice des Tests de Validation & Preuves de Résilience", "8. RÉSULTATS & QUALIFICATION")

    add_card(s9, 0.8, 1.7, 5.7, 5.0, "Scénarios Validés sur le Banc d'Essai", [
        "Test 1 - Répartition de Charge : 10 requêtes consécutives alternées équitablement entre VM 1 et VM 2.",
        "Test 2 - Panne Applicative : docker stop app01 -> Trafic repris instantanément par app02/03 (100% succès HTTP 200).",
        "Test 3 - Panne Load Balancer : systemctl stop haproxy sur LB1 -> VIP basculée sur LB2 en < 1 seconde (15/15 requêtes réussies).",
        "Test 4 - Panne Base de Données : docker stop mariadb-node2 -> Quorum 2/3 maintenu, transactions SQL validées.",
        "Test 5 - Test de Charge : Benchmarks ab (ApacheBench) confirmant 0% d'erreurs sous forte concurrence."
    ])

    add_card(s9, 6.8, 1.7, 5.7, 5.0, "Outils de Test Fournis", [
        "tests/01_test_load_balancing.sh : Vérification Round-Robin.",
        "tests/02_test_app_failure.sh : Coupure réplica Flask.",
        "tests/03_test_lb_failover.sh : Basculement VRRP en direct.",
        "tests/04_test_database_failure.sh : Crash nœud Galera & écritures SQL.",
        "tests/05_test_benchmark_ab_wrk.sh : Mesure de latence et débit.",
        "tests/demo.sh : Script interactif avec couleurs et pauses pour la soutenance orale de 5 minutes !"
    ])

    # =========================================================================
    # SLIDE 10 : DASHBOARD & SUPERVISION TEMPS RÉEL
    # =========================================================================
    s10 = prs.slides.add_slide(blank_layout)
    set_slide_background(s10)
    add_header(s10, "Interface Web & Dashboard de Supervision en Temps Réel", "9. INTERFACE UTILISATEUR")

    add_card(s10, 0.8, 1.7, 5.7, 5.0, "Fonctionnalités de l'Interface Visuelle", [
        "Zéro dépendance externe : Bootstrap 5 et scripts hébergés localement (aucun CDN requis).",
        "Page d'Accueil dynamique (https://pca.local/) : Affiche en direct le nom du conteneur répondeur avec une couleur unique par réplica.",
        "Dashboard Santé 4 Tiers (/dashboard) : Rafraîchissement automatique toutes les 2 secondes via /api/tiers-status.",
        "Pastilles pulsées dynamiques : Vert (UP) / Rouge (DOWN) pour chaque tier d'architecture."
    ])

    add_card(s10, 6.8, 1.7, 5.7, 5.0, "Interactivité Intégrée (Sans Quitter le Site)", [
        "Modale Test SQL (/db) : Déclenche une transaction réelle en base, affiche l'ID inséré et l'historique des requêtes.",
        "Modale Sonde (/health) : Affiche l'état de santé instantané du réplica actif.",
        "Supervision HAProxy (:8404) : Lien direct HTTPS chiffré vers la console de statistiques HAProxy.",
        "Cohérence complète : Navigation fluide sous thème sombre sans quitter la présentation."
    ])

    # =========================================================================
    # SLIDE 11 : CONCLUSION & PERSPECTIVES INDUSTRIELLES
    # =========================================================================
    s11 = prs.slides.add_slide(blank_layout)
    set_slide_background(s11)
    add_header(s11, "Bilan du Projet & Perspectives Industrielles", "10. CONCLUSION")

    add_card(s11, 0.8, 1.7, 5.7, 5.0, "Objectifs Pleinement Atteints", [
        "Plan de Continuité d'Activité opérationnel de bout en bout.",
        "Élimination totale des Single Points of Failure (SPOF) matériels et logiciels.",
        "RTO < 1s et RPO = 0 garantis par la conception.",
        "Sécurité de niveau entreprise (RHEL 9, SELinux Enforcing, chiffrement TLS 1.3).",
        "Projet entièrement documenté et reproductible par scripts d'automatisation."
    ])

    add_card(s11, 6.8, 1.7, 5.7, 5.0, "Évolutions & Perspectives Futures", [
        "Migration vers un orchestrateur de conteneurs de production : Kubernetes ou Red Hat OpenShift.",
        "Industrialisation du déploiement via Ansible et pipelines CI/CD GitOps (ArgoCD).",
        "Multi-Site / GSLB (Global Server Load Balancing) pour résister à la perte complète d'un datacenter.",
        "Monitoring avancé avec la stack Prometheus & Grafana."
    ])

    # Save presentation
    output_path = r"c:\Users\lenovo\Downloads\PCA\presentation_soutenance_pca.pptx"
    prs.save(output_path)
    print(f"Presentation saved successfully to: {output_path}")

if __name__ == "__main__":
    create_deck()
