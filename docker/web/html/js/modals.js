/**
 * modals.js - Gestion interactive des modales pour Test SQL et Sondes de Santé
 * Évite le renvoi vers des onglets JSON bruts et assure la cohérence du site
 */

document.addEventListener('DOMContentLoaded', () => {
    // -------------------------------------------------------------------------
    // 1. Mise à jour dynamique du lien de Supervision HAProxy (:8404)
    // -------------------------------------------------------------------------
    const statsNavBtns = document.querySelectorAll('.stats-link-nav');
    const targetHost = window.location.hostname || 'pca.local';
    statsNavBtns.forEach(btn => {
        btn.href = `https://${targetHost}:8404/stats`;
    });

    // -------------------------------------------------------------------------
    // 2. Gestion des Modales (Ouverture / Fermeture)
    // -------------------------------------------------------------------------
    const sqlModal = document.getElementById('sqlModal');
    const healthModal = document.getElementById('healthModal');

    function openModal(modal) {
        if (modal) {
            modal.classList.add('show');
            document.body.style.overflow = 'hidden';
        }
    }

    function closeModal(modal) {
        if (modal) {
            modal.classList.remove('show');
            document.body.style.overflow = '';
        }
    }

    // Fermeture en cliquant sur le fond (backdrop) ou les boutons fermer
    [sqlModal, healthModal].forEach(modal => {
        if (!modal) return;
        modal.addEventListener('click', (e) => {
            if (e.target === modal) {
                closeModal(modal);
            }
        });
    });

    document.querySelectorAll('.btn-close-modal, .btn-modal-dismiss').forEach(btn => {
        btn.addEventListener('click', () => {
            closeModal(sqlModal);
            closeModal(healthModal);
        });
    });

    // Échap pour fermer
    document.addEventListener('keydown', (e) => {
        if (e.key === 'Escape') {
            closeModal(sqlModal);
            closeModal(healthModal);
        }
    });

    // -------------------------------------------------------------------------
    // 3. Logique du Test SQL (/db)
    // -------------------------------------------------------------------------
    const openSqlBtns = document.querySelectorAll('.open-sql-modal-btn');
    const executeSqlBtn = document.getElementById('executeSqlBtn');
    const modalSqlStatusBadge = document.getElementById('modalSqlStatusBadge');
    const modalSqlInsertedId = document.getElementById('modalSqlInsertedId');
    const modalSqlTotalRows = document.getElementById('modalSqlTotalRows');
    const modalSqlAppNode = document.getElementById('modalSqlAppNode');
    const modalSqlLatency = document.getElementById('modalSqlLatency');
    const modalSqlTableBody = document.getElementById('modalSqlTableBody');

    async function executeSqlTest() {
        if (!modalSqlStatusBadge) return;
        modalSqlStatusBadge.className = 'badge bg-warning';
        modalSqlStatusBadge.textContent = 'Transaction en cours...';
        if (executeSqlBtn) executeSqlBtn.disabled = true;

        const start = performance.now();
        try {
            const resp = await fetch('/db', { cache: 'no-cache' });
            const latency = Math.round(performance.now() - start);
            const data = await resp.json();

            if (data.status === 'SUCCESS') {
                modalSqlStatusBadge.className = 'badge bg-success';
                modalSqlStatusBadge.textContent = 'Transaction Validée (Quorum OK)';
            } else {
                modalSqlStatusBadge.className = 'badge bg-danger';
                modalSqlStatusBadge.textContent = 'Erreur SQL';
            }

            if (modalSqlInsertedId && data.write_operation) {
                modalSqlInsertedId.textContent = `#${data.write_operation.inserted_id}`;
            }
            if (modalSqlTotalRows && data.read_operation) {
                modalSqlTotalRows.textContent = `${data.read_operation.total_records_in_db} tx`;
            }
            if (modalSqlAppNode) {
                modalSqlAppNode.textContent = data.serviced_by_app_node || 'Inconnu';
            }
            if (modalSqlLatency) {
                modalSqlLatency.textContent = `(Temps d'aller-retour : ${latency} ms)`;
            }

            // Remplissage du tableau d'historique
            if (modalSqlTableBody && data.read_operation && data.read_operation.recent_history) {
                modalSqlTableBody.innerHTML = '';
                data.read_operation.recent_history.forEach(row => {
                    const tr = document.createElement('tr');
                    tr.innerHTML = `
                        <td class="text-warning fw-bold">#${row.id}</td>
                        <td class="text-muted">${row.created_at || '--'}</td>
                        <td><span class="badge bg-secondary">${row.container_hostname || '--'}</span></td>
                        <td class="text-info">${row.client_ip || '--'}</td>
                    `;
                    modalSqlTableBody.appendChild(tr);
                });
            }

        } catch (err) {
            console.error('Erreur SQL test:', err);
            modalSqlStatusBadge.className = 'badge bg-danger';
            modalSqlStatusBadge.textContent = 'Échec de connexion';
            if (modalSqlTableBody) {
                modalSqlTableBody.innerHTML = '<tr><td colspan="4" class="text-center text-danger">Impossible de contacter le cluster MariaDB Galera</td></tr>';
            }
        } finally {
            if (executeSqlBtn) executeSqlBtn.disabled = false;
        }
    }

    openSqlBtns.forEach(btn => {
        btn.addEventListener('click', (e) => {
            e.preventDefault();
            openModal(sqlModal);
            executeSqlTest();
        });
    });

    if (executeSqlBtn) {
        executeSqlBtn.addEventListener('click', executeSqlTest);
    }

    // -------------------------------------------------------------------------
    // 4. Logique de la Sonde Santé (/api/health)
    // -------------------------------------------------------------------------
    const openHealthBtns = document.querySelectorAll('.open-health-modal-btn');
    const executeHealthBtn = document.getElementById('executeHealthBtn');
    const modalHealthStatusBadge = document.getElementById('modalHealthStatusBadge');
    const modalHealthState = document.getElementById('modalHealthState');
    const modalHealthHostname = document.getElementById('modalHealthHostname');
    const modalHealthTimestamp = document.getElementById('modalHealthTimestamp');
    const modalHealthLatency = document.getElementById('modalHealthLatency');

    async function executeHealthTest() {
        if (!modalHealthStatusBadge) return;
        modalHealthStatusBadge.className = 'badge bg-warning';
        modalHealthStatusBadge.textContent = 'Sonde en cours...';
        if (executeHealthBtn) executeHealthBtn.disabled = true;

        const start = performance.now();
        try {
            const resp = await fetch('/api/health', { cache: 'no-cache' });
            const latency = Math.round(performance.now() - start);
            const data = await resp.json();

            if (data.status === 'UP') {
                modalHealthStatusBadge.className = 'badge bg-success';
                modalHealthStatusBadge.textContent = 'Réplica Sain';
                modalHealthState.className = 'metric-val text-success';
                modalHealthState.textContent = 'UP (En ligne)';
            } else {
                modalHealthStatusBadge.className = 'badge bg-danger';
                modalHealthStatusBadge.textContent = 'Anomalie';
                modalHealthState.className = 'metric-val text-danger';
                modalHealthState.textContent = 'DOWN';
            }

            if (modalHealthHostname) {
                modalHealthHostname.textContent = data.container_hostname || 'Inconnu';
            }
            if (modalHealthTimestamp) {
                modalHealthTimestamp.textContent = data.timestamp || new Date().toISOString();
            }
            if (modalHealthLatency) {
                modalHealthLatency.textContent = `${latency} ms`;
            }

        } catch (err) {
            console.error('Erreur sonde health:', err);
            modalHealthStatusBadge.className = 'badge bg-danger';
            modalHealthStatusBadge.textContent = 'Échec sonde';
            modalHealthState.className = 'metric-val text-danger';
            modalHealthState.textContent = 'HORS SERVICE';
        } finally {
            if (executeHealthBtn) executeHealthBtn.disabled = false;
        }
    }

    openHealthBtns.forEach(btn => {
        btn.addEventListener('click', (e) => {
            e.preventDefault();
            openModal(healthModal);
            executeHealthTest();
        });
    });

    if (executeHealthBtn) {
        executeHealthBtn.addEventListener('click', executeHealthTest);
    }
});
