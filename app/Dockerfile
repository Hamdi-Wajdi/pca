# ==============================================================================
# Dockerfile : API Légère et Sécurisée (Tier 2 Applicatif)
# Base       : python:3.11-slim (Empreinte minimale, pas de compilateur inutile)
# Sécurité   : Exécution sous utilisateur dédié non-root (UID 10001)
# ==============================================================================

FROM python:3.11-slim

# Optimisations d'exécution Python en conteneur
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /app

# Création d'un utilisateur et d'un groupe non-root dédiés
RUN groupadd -g 10001 appgroup && \
    useradd -u 10001 -g appgroup -s /sbin/nologin -M -d /app appuser

# Copie et installation des dépendances Python
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copie du code applicatif
COPY app.py .

# Attribution des droits restreints
RUN chown -R appuser:appgroup /app

# Basculement définitif vers l'utilisateur non-root
USER appuser

# Port d'écoute du service
EXPOSE 5000

# Commande de démarrage avec le serveur de production Gunicorn (2 workers légers)
CMD ["gunicorn", "--bind", "0.0.0.0:5000", "--workers", "2", "--access-logfile", "-", "app:app"]
