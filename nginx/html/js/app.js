/**
 * Application Frontend - Surveillance Haute Disponibilité en Temps Réel
 * Interroge l'endpoint /api/info sans dépendance externe
 */

document.addEventListener('DOMContentLoaded', () => {
    const serverCard = document.getElementById('serverCard');
    const nodeBadge = document.getElementById('nodeBadge');
    const dbStatusBadge = document.getElementById('dbStatusBadge');
    const totalRequestsElem = document.getElementById('totalRequests');
    const latencyElem = document.getElementById('latencyVal');
    const refreshBtn = document.getElementById('refreshBtn');
    const autoRefreshToggle = document.getElementById('autoRefreshToggle');
    const terminalLogs = document.getElementById('terminalLogs');

    let requestCount = 0;
    let autoRefreshInterval = null;

    // Palette de couleurs pour différencier visuellement chaque serveur répondant
    const colorThemes = [
        { name: 'cyan', class: 'color-cyan', color: '#06b6d4', textClass: 'text-info' },
        { name: 'emerald', class: 'color-emerald', color: '#10b981', textClass: 'text-success' },
        { name: 'violet', class: 'color-violet', color: '#8b5cf6', textClass: 'text-warning' },
        { name: 'amber', class: 'color-amber', color: '#f59e0b', textClass: 'text-warning' },
        { name: 'rose', class: 'color-rose', color: '#f43f5e', textClass: 'text-danger' }
    ];

    // Algorithme de hachage stable pour associer chaque hostname à une couleur unique
    function getNodeTheme(hostname) {
        if (!hostname) return colorThemes[0];
        let hash = 0;
        for (let i = 0; i < hostname.length; i++) {
            hash = hostname.charCodeAt(i) + ((hash << 5) - hash);
        }
        const index = Math.abs(hash) % colorThemes.length;
        return colorThemes[index];
    }

    // Fonction d'interrogation de l'API (/api/info)
    async function fetchServerInfo() {
        const startTime = performance.now();
        requestCount++;

        try {
            const response = await fetch('/api/info', {
                method: 'GET',
                headers: { 'Accept': 'application/json' },
                cache: 'no-cache'
            });

            const latency = Math.round(performance.now() - startTime);
            latencyElem.textContent = `${latency} ms`;

            if (!response.ok) {
                throw new Error(`Erreur HTTP: ${response.status}`);
            }

            const data = await response.json();
            const hostname = data.app_node || 'Inconnu';
            const theme = getNodeTheme(hostname);

            // Mise à jour de la couleur de la carte
            colorThemes.forEach(t => serverCard.classList.remove(t.class));
            serverCard.classList.add(theme.class);

            // Mise à jour des informations textuelles
            nodeBadge.textContent = hostname;
            nodeBadge.style.backgroundColor = theme.color;
            nodeBadge.style.color = '#ffffff';

            // Statut de la base de données
            if (data.database_tier3_status === 'CONNECTED' || data.database_tier3_status === 'SUCCESS') {
                dbStatusBadge.textContent = 'CONNECTÉ (MariaDB Quorum)';
                dbStatusBadge.className = 'badge bg-success';
            } else {
                dbStatusBadge.textContent = data.database_tier3_status || 'ATTENTE';
                dbStatusBadge.className = 'badge bg-warning';
            }

            // Compteur de requêtes
            if (data.total_requests_recorded !== undefined) {
                totalRequestsElem.textContent = data.total_requests_recorded;
            }

            // Ajout d'une ligne dans le journal en direct
            addLogEntry(hostname, latency, theme.color, '200 OK');

        } catch (error) {
            console.error('Erreur de communication avec l\'API:', error);
            nodeBadge.textContent = 'Indisponible';
            nodeBadge.style.backgroundColor = '#ef4444';
            dbStatusBadge.textContent = 'DÉCONNECTÉ';
            dbStatusBadge.className = 'badge bg-danger';
            addLogEntry('Erreur de connexion', 0, '#ef4444', 'FAIL');
        }
    }

    function addLogEntry(node, latency, color, status) {
        const timeStr = new Date().toLocaleTimeString();
        const entry = document.createElement('div');
        entry.className = 'log-entry';
        entry.innerHTML = `
            <span>[${timeStr}] Requête #${requestCount} &rarr; <strong style="color:${color}">${node}</strong></span>
            <span><span class="text-muted">${latency}ms</span> <span class="badge ${status === '200 OK' ? 'bg-success' : 'bg-danger'}">${status}</span></span>
        `;
        terminalLogs.insertBefore(entry, terminalLogs.firstChild);

        // Limiter à 10 entrées visibles
        while (terminalLogs.children.length > 10) {
            terminalLogs.removeChild(terminalLogs.lastChild);
        }
    }

    // Gestion du bouton de rafraîchissement manuel
    refreshBtn.addEventListener('click', () => {
        refreshBtn.disabled = true;
        fetchServerInfo().finally(() => {
            setTimeout(() => { refreshBtn.disabled = false; }, 300);
        });
    });

    // Gestion de l'actualisation automatique (toutes les 2.5 secondes)
    function toggleAutoRefresh() {
        if (autoRefreshToggle.checked) {
            autoRefreshInterval = setInterval(fetchServerInfo, 2500);
        } else {
            clearInterval(autoRefreshInterval);
        }
    }

    autoRefreshToggle.addEventListener('change', toggleAutoRefresh);

    // Premier appel immédiat au chargement
    fetchServerInfo();
    toggleAutoRefresh();
});
