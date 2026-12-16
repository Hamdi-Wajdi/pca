/**
 * Dashboard JavaScript - Rafraîchissement automatique de l'état des 4 Tiers
 * Exécute un fetch('/api/tiers-status') toutes les 2 secondes
 */

document.addEventListener('DOMContentLoaded', () => {
    // Éléments du DOM pour chaque tier
    const tiers = {
        tier0: {
            pill: document.getElementById('pillTier0'),
            dot: document.getElementById('dotTier0'),
            label: document.getElementById('labelTier0'),
            details: document.getElementById('detailsTier0'),
            lastCheck: document.getElementById('lastCheckTier0')
        },
        tier1: {
            pill: document.getElementById('pillTier1'),
            dot: document.getElementById('dotTier1'),
            label: document.getElementById('labelTier1'),
            details: document.getElementById('detailsTier1'),
            lastCheck: document.getElementById('lastCheckTier1')
        },
        tier2: {
            pill: document.getElementById('pillTier2'),
            dot: document.getElementById('dotTier2'),
            label: document.getElementById('labelTier2'),
            activeNode: document.getElementById('activeNodeTier2'),
            details: document.getElementById('detailsTier2'),
            lastCheck: document.getElementById('lastCheckTier2')
        },
        tier3: {
            pill: document.getElementById('pillTier3'),
            dot: document.getElementById('dotTier3'),
            label: document.getElementById('labelTier3'),
            clusterSize: document.getElementById('clusterSizeTier3'),
            quorumState: document.getElementById('quorumStateTier3'),
            details: document.getElementById('detailsTier3'),
            lastCheck: document.getElementById('lastCheckTier3')
        }
    };

    const globalIndicator = document.getElementById('globalClusterStatus');
    const globalDot = document.getElementById('globalDot');
    const globalLabel = document.getElementById('globalStatusLabel');

    function updateTierUI(tierKey, isUp, labelText) {
        const el = tiers[tierKey];
        if (!el) return;

        if (isUp) {
            el.pill.className = 'tier-indicator indicator-up';
            el.dot.className = 'dot-pulse-green';
            el.label.textContent = labelText || 'UP';
        } else {
            el.pill.className = 'tier-indicator indicator-down';
            el.dot.className = 'dot-pulse-red';
            el.label.textContent = labelText || 'DOWN';
        }

        const timeStr = new Date().toLocaleTimeString();
        if (el.lastCheck) el.lastCheck.textContent = `Vérifié à ${timeStr}`;
    }

    async function fetchTiersHealth() {
        try {
            const response = await fetch('/api/tiers-status', {
                method: 'GET',
                headers: { 'Accept': 'application/json' },
                cache: 'no-cache'
            });

            if (!response.ok) {
                throw new Error(`HTTP ${response.status}`);
            }

            const data = await response.json();
            const t = data.tiers;
            let allHealthy = true;

            // 1. Tier 0 : Load Balancer
            const t0Up = (t.tier0_lb && t.tier0_lb.status === 'UP');
            updateTierUI('tier0', t0Up, t0Up ? 'UP' : 'DOWN');
            if (t.tier0_lb.details) tiers.tier0.details.textContent = t.tier0_lb.details;
            if (!t0Up) allHealthy = false;

            // 2. Tier 1 : Nginx Web
            const t1Up = (t.tier1_web && t.tier1_web.status === 'UP');
            updateTierUI('tier1', t1Up, t1Up ? 'UP' : 'DOWN');
            if (t.tier1_web.details) tiers.tier1.details.textContent = t.tier1_web.details;
            if (!t1Up) allHealthy = false;

            // 3. Tier 2 : Applicatif Flask
            const t2Up = (t.tier2_app && t.tier2_app.status === 'UP');
            updateTierUI('tier2', t2Up, t2Up ? 'UP' : 'DOWN');
            if (t.tier2_app.serviced_by) {
                tiers.tier2.activeNode.textContent = t.tier2_app.serviced_by;
            }
            if (t.tier2_app.details) tiers.tier2.details.textContent = t.tier2_app.details;
            if (!t2Up) allHealthy = false;

            // 4. Tier 3 : MariaDB Galera
            const t3Up = (t.tier3_db && t.tier3_db.status === 'UP');
            updateTierUI('tier3', t3Up, t3Up ? 'UP' : 'DOWN');
            if (t.tier3_db.cluster_size !== undefined) {
                tiers.tier3.clusterSize.textContent = `${t.tier3_db.cluster_size} / 3 Nœuds`;
            }
            if (t.tier3_db.quorum) {
                tiers.tier3.quorumState.textContent = t.tier3_db.quorum;
                tiers.tier3.quorumState.className = t.tier3_db.quorum === 'Primary' ? 'badge bg-success' : 'badge bg-danger';
            }
            if (t.tier3_db.details) tiers.tier3.details.textContent = t.tier3_db.details;
            if (!t3Up) allHealthy = false;

            // Statut Global
            if (allHealthy) {
                globalIndicator.className = 'tier-indicator indicator-up';
                globalDot.className = 'dot-pulse-green';
                globalLabel.textContent = 'Cluster Opérationnel (100% Nominatif)';
            } else {
                globalIndicator.className = 'tier-indicator indicator-down';
                globalDot.className = 'dot-pulse-red';
                globalLabel.textContent = 'Alerte : Défaillance Détectée sur un Tier';
            }

        } catch (error) {
            console.error('Erreur lors de la récupération des sondes de santé:', error);
            // Si la requête échoue totalement (ex: Nginx ou HAProxy indisponible)
            updateTierUI('tier0', false, 'DOWN');
            updateTierUI('tier1', false, 'DOWN');
            updateTierUI('tier2', false, 'DOWN');
            updateTierUI('tier3', false, 'DOWN');

            globalIndicator.className = 'tier-indicator indicator-down';
            globalDot.className = 'dot-pulse-red';
            globalLabel.textContent = 'Cluster Injoignable';
        }
    }

    // Premier appel immédiat
    fetchTiersHealth();

    // Rafraîchissement automatique strict toutes les 2 secondes (2000 ms)
    setInterval(fetchTiersHealth, 2000);
});
