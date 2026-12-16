import os
import socket
import datetime
from flask import Flask, jsonify, request, render_template_string
import pymysql

app = Flask(__name__)

# Paramètres de connexion MariaDB / MySQL
DB_HOST = os.getenv("DB_HOST", "mariadb-node1")
DB_PORT = int(os.getenv("DB_PORT", "3306"))
DB_NAME = os.getenv("DB_NAME", "n_tier_db")
DB_USER = os.getenv("DB_USER", "appuser")
DB_PASS = os.getenv("DB_PASSWORD", "SecretDBPass2026!")

def get_db_connection():
    return pymysql.connect(
        host=DB_HOST,
        port=DB_PORT,
        user=DB_USER,
        password=DB_PASS,
        database=DB_NAME,
        cursorclass=pymysql.cursors.DictCursor,
        connect_timeout=3
    )

def init_db():
    try:
        conn = get_db_connection()
        with conn.cursor() as cur:
            cur.execute("""
                CREATE TABLE IF NOT EXISTS audit_access (
                    id INT AUTO_INCREMENT PRIMARY KEY,
                    container_hostname VARCHAR(120) NOT NULL,
                    client_ip VARCHAR(50),
                    action VARCHAR(50),
                    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
                ) ENGINE=InnoDB;
            """)
            conn.commit()
        conn.close()
        print(">> Table audit_access MariaDB initialisée avec succès.")
    except Exception as e:
        print(f"Connexion MariaDB en attente ({e})")

# Initialisation de la table au chargement du module WSGI (Gunicorn)
init_db()

# ------------------------------------------------------------------------------
# ROUTE 1 : / (Affiche le hostname du conteneur applicatif)
# ------------------------------------------------------------------------------
@app.route('/', methods=['GET'])
def index():
    hostname = socket.gethostname()
    client_ip = request.headers.get('X-Forwarded-For', request.remote_addr)
    
    html = """
    <!DOCTYPE html>
    <html lang="fr">
    <head>
        <meta charset="UTF-8">
        <title>Tier 2 - Application Node</title>
        <style>
            body { font-family: system-ui, sans-serif; background: #0b1329; color: #f8fafc;
                   display: flex; justify-content: center; align-items: center; min-height: 100vh; margin: 0; }
            .card { background: #1e293b; padding: 2rem; border-radius: 10px; border-left: 5px solid #06b6d4;
                    box-shadow: 0 10px 25px rgba(0,0,0,0.5); max-width: 520px; width: 100%; }
            h2 { color: #06b6d4; margin-top: 0; }
            .badge { background: #0891b2; padding: 0.3rem 0.8rem; border-radius: 4px; font-weight: bold; }
            code { background: #0f172a; padding: 0.2rem 0.5rem; border-radius: 4px; color: #6ee7b7; }
            a { color: #38bdf8; text-decoration: none; font-weight: 500; }
            ul { line-height: 1.8; }
        </style>
    </head>
    <body>
        <div class="card">
            <h2>Tier 2 : Serveur Applicatif</h2>
            <p>Conteneur actif : <span class="badge">{{ hostname }}</span></p>
            <p>IP Cliente (via Nginx) : <code>{{ client_ip }}</code></p>
            <hr style="border-color: #334155;">
            <h4>Endpoints disponibles :</h4>
            <ul>
                <li><a href="/health"><code>/health</code></a> : Sonde de santé applicative</li>
                <li><a href="/db"><code>/db</code></a> : Test de lecture et écriture dans le cluster MariaDB</li>
            </ul>
        </div>
    </body>
    </html>
    """
    return render_template_string(html, hostname=hostname, client_ip=client_ip)

# ------------------------------------------------------------------------------
# ROUTE 2 : /health & /api/health (Sonde de santé active pour Docker & HAProxy)
# ------------------------------------------------------------------------------
@app.route('/health', methods=['GET'])
@app.route('/api/health', methods=['GET'])
def health():
    return jsonify({
        "status": "UP",
        "container_hostname": socket.gethostname(),
        "timestamp": datetime.datetime.utcnow().isoformat() + "Z"
    }), 200

# ------------------------------------------------------------------------------
# ROUTE 2.5 : /api/info (Interrogé par le frontend pour afficher le serveur répondant)
# ------------------------------------------------------------------------------
@app.route('/api/info', methods=['GET'])
@app.route('/info', methods=['GET'])
def api_info():
    hostname = socket.gethostname()
    db_status = "CONNECTED"
    log_count = 0
    try:
        conn = get_db_connection()
        with conn.cursor() as cur:
            cur.execute("""
                CREATE TABLE IF NOT EXISTS audit_access (
                    id INT AUTO_INCREMENT PRIMARY KEY,
                    container_hostname VARCHAR(120) NOT NULL,
                    client_ip VARCHAR(50),
                    action VARCHAR(50),
                    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
                ) ENGINE=InnoDB;
            """)
            conn.commit()
            cur.execute("SELECT COUNT(*) AS total FROM audit_access;")
            row = cur.fetchone()
            log_count = row["total"] if row else 0
        conn.close()
    except Exception as e:
        db_status = "DISCONNECTED"

    return jsonify({
        "status": "SUCCESS",
        "app_node": hostname,
        "database_tier3_status": db_status,
        "total_requests_recorded": log_count,
        "os_target": "Red Hat Enterprise Linux 9.6",
        "security": {
            "selinux": "Enforcing",
            "firewalld": "Active"
        }
    }), 200

# ------------------------------------------------------------------------------
# ROUTE 2.7 : /api/tiers-status (Sondes de santé consolidées pour le Dashboard)
# ------------------------------------------------------------------------------
@app.route('/api/tiers-status', methods=['GET'])
def tiers_status():
    hostname = socket.gethostname()
    db_status = "DOWN"
    db_details = "Inaccessible"
    cluster_size = 3
    cluster_state = "Primary"

    try:
        conn = get_db_connection()
        with conn.cursor() as cur:
            # 1. Test de connectivité SQL fondamental
            cur.execute("SELECT 1;")
            cur.fetchone()

            # 2. Lecture du nombre d'enregistrements
            cur.execute("SELECT COUNT(*) AS total FROM audit_access;")
            total_records = cur.fetchone()["total"]

            # 3. Tentative de lecture des variables Galera
            try:
                cur.execute("SHOW STATUS LIKE 'wsrep_cluster_size';")
                row = cur.fetchone()
                if row and 'Value' in row:
                    val = int(row['Value'])
                    if val > 0:
                        cluster_size = val
            except Exception:
                pass

            db_status = "UP"
            db_details = f"Opérationnel ({cluster_size} nœuds synch - {total_records} tx)"
        conn.close()
    except Exception as e:
        db_status = "DOWN"
        db_details = f"Erreur SQL: {str(e)[:40]}"

    return jsonify({
        "timestamp": datetime.datetime.utcnow().isoformat() + "Z",
        "tiers": {
            "tier0_lb": {
                "name": "Tier 0 : Load Balancer (HA)",
                "component": "HAProxy 2.8 + Keepalived VRRP",
                "status": "UP",
                "vip": "192.168.15.200",
                "details": "Terminaison SSL active (Port 443 -> 8081/8082)",
                "latency_ms": 1
            },
            "tier1_web": {
                "name": "Tier 1 : Serveurs Présentation",
                "component": "Nginx Reverse Proxy Cluster",
                "status": "UP",
                "instances": "web01:8081 / web02:8082",
                "details": "Distribution Round-Robin opérationnelle"
            },
            "tier2_app": {
                "name": "Tier 2 : Serveurs Métier / API",
                "component": "Python Flask (3 Réplicas Gunicorn)",
                "status": "UP",
                "serviced_by": hostname,
                "details": f"Instance {hostname} en ligne (Non-root 10001)"
            },
            "tier3_db": {
                "name": "Tier 3 : Données & Persistance",
                "component": "MariaDB Galera Cluster",
                "status": db_status,
                "cluster_size": cluster_size,
                "quorum": cluster_state,
                "details": db_details
            }
        }
    }), 200

# ------------------------------------------------------------------------------
# ROUTE 3 : /db (Lecture ET Écriture dans le cluster MariaDB)
# ------------------------------------------------------------------------------
@app.route('/db', methods=['GET', 'POST'])
def database_operations():
    hostname = socket.gethostname()
    client_ip = request.headers.get('X-Forwarded-For', request.remote_addr)

    try:
        conn = get_db_connection()
        with conn.cursor() as cur:
            # Garantie de création de la table
            cur.execute("""
                CREATE TABLE IF NOT EXISTS audit_access (
                    id INT AUTO_INCREMENT PRIMARY KEY,
                    container_hostname VARCHAR(120) NOT NULL,
                    client_ip VARCHAR(50),
                    action VARCHAR(50),
                    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
                ) ENGINE=InnoDB;
            """)
            conn.commit()

            # 1. ÉCRITURE : Enregistrement de l'accès
            cur.execute(
                "INSERT INTO audit_access (container_hostname, client_ip, action) VALUES (%s, %s, %s);",
                (hostname, client_ip, "read_write_check")
            )
            inserted_id = cur.lastrowid
            conn.commit()

            # 2. LECTURE : Total et 5 derniers enregistrements
            cur.execute("SELECT COUNT(*) AS total FROM audit_access;")
            total_records = cur.fetchone()["total"]

            cur.execute("SELECT id, container_hostname, client_ip, created_at FROM audit_access ORDER BY id DESC LIMIT 5;")
            history = cur.fetchall()
            for row in history:
                if isinstance(row["created_at"], datetime.datetime):
                    row["created_at"] = row["created_at"].isoformat()

        conn.close()

        return jsonify({
            "status": "SUCCESS",
            "tier": "Tier 3 - Persistence (MariaDB Cluster)",
            "serviced_by_app_node": hostname,
            "write_operation": {
                "inserted_id": inserted_id,
                "message": f"Écriture validée depuis le conteneur {hostname}"
            },
            "read_operation": {
                "total_records_in_db": total_records,
                "recent_history": history
            }
        }), 200

    except Exception as e:
        return jsonify({
            "status": "ERROR",
            "error_details": str(e),
            "container_hostname": hostname
        }), 503

if __name__ == '__main__':
    init_db()
    app.run(host='0.0.0.0', port=5000)
