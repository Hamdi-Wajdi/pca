#!/usr/bin/env bash
# ==============================================================================
# Script   : 07-generate-pki.sh
# Objectif : Création d'une Autorité de Certification (CA) et certificat SAN pour pca.local
# Cible    : Red Hat Enterprise Linux 9.6 & Windows Trust
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SSL_DIR="${SCRIPT_DIR}/../config/ssl"
mkdir -p "${SSL_DIR}"
cd "${SSL_DIR}"

echo "========================================================================"
echo ">> [1/5] Création de l'Autorité de Certification Racine (Root CA)"
echo "========================================================================"
# Génération de la clé privée de la CA
openssl genrsa -out pca-root-ca.key 4096 2>/dev/null

# Génération du certificat racine CA (validité 10 ans)
openssl req -x509 -new -nodes -key pca-root-ca.key -sha256 -days 3650 \
    -subj "/C=FR/ST=IDF/L=Paris/O=PCA Root Authority/CN=PCA-Root-CA" \
    -out pca-root-ca.crt 2>/dev/null

echo ">> CA Racine générée : ${SSL_DIR}/pca-root-ca.crt"

echo "========================================================================"
echo ">> [2/5] Création de la Clé et CSR du Serveur avec SAN (pca.local)"
echo "========================================================================"
# Clé privée du serveur
openssl genrsa -out server.key 2048 2>/dev/null

# CSR avec configuration SAN
openssl req -new -key server.key -out server.csr -config openssl.cnf 2>/dev/null

echo "========================================================================"
echo ">> [3/5] Signature du Certificat Serveur par la CA Racine"
echo "========================================================================"
# Fichier d'extensions pour la signature
cat << 'EOF' > v3.ext
authorityKeyIdentifier=keyid,issuer
basicConstraints=CA:FALSE
keyUsage = digitalSignature, nonRepudiation, keyEncipherment, dataEncipherment
subjectAltName = @alt_names

[alt_names]
DNS.1 = pca.local
DNS.2 = *.pca.local
DNS.3 = lb.pca.local
DNS.4 = lb1.pca.local
DNS.5 = lb2.pca.local
IP.1  = 192.168.15.200
IP.2  = 192.168.15.217
IP.3  = 192.168.15.129
EOF

openssl x509 -req -in server.csr -CA pca-root-ca.crt -CAkey pca-root-ca.key \
    -CAcreateserial -out server.crt -days 825 -sha256 -extfile v3.ext 2>/dev/null

echo "========================================================================"
echo ">> [4/5] Assemblage du Bundle PEM pour HAProxy"
echo "========================================================================"
# HAProxy attend : clé privée + certificat serveur + chaîne CA
cat server.crt server.key pca-root-ca.crt > haproxy.pem

# Si exécuté en root sur la machine RHEL, installer dans /etc/haproxy/certs/
if [ "$EUID" -eq 0 ]; then
    echo "Installation du certificat dans /etc/haproxy/certs/haproxy.pem..."
    mkdir -p /etc/haproxy/certs
    cp haproxy.pem /etc/haproxy/certs/haproxy.pem
    chmod 600 /etc/haproxy/certs/haproxy.pem
    restorecon -Rv /etc/haproxy/certs/ 2>/dev/null || true
    systemctl reload haproxy
    echo ">> HAProxy rechargé avec le nouveau certificat SAN !"
fi

echo "========================================================================"
echo ">> SUCCÈS : PKI ET CERTIFICATS GÉNÉRÉS AVEC SUCCÈS !"
echo ">> Fichier pour Windows : ${SSL_DIR}/pca-root-ca.crt"
echo "========================================================================"
