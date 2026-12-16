# ==============================================================================
# Script : install_cert_windows.ps1
# Rôle   : Ajout du domaine pca.local dans hosts et import du certificat SSL
# Usage  : Clic droit -> Exécuter avec PowerShell (en tant qu'Administrateur)
# ==============================================================================

# 1. Vérification des privilèges Administrateur
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Warning "Ce script nécessite des droits Administrateur. Relance automatique avec élévation..."
    Start-Process powershell -Verb RunAs -ArgumentList "-File `"$PSCommandPath`""
    exit
}

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ProjectRoot = Split-Path -Parent $ScriptDir
$CertPath = Join-Path $ProjectRoot "config\ssl\pca-root-ca.crt"
$HostsFile = "C:\Windows\System32\drivers\etc\hosts"

Write-Host "========================================================================" -ForegroundColor Cyan
Write-Host ">> [1/2] Configuration du Nom de Domaine pca.local dans le fichier hosts" -ForegroundColor Cyan
Write-Host "========================================================================" -ForegroundColor Cyan

$hostsContent = Get-Content $HostsFile -Raw -ErrorAction SilentlyContinue
if ($hostsContent -notmatch "pca\.local") {
    $hostsEntries = "`r`n# --- Projet PCA Haute Disponibilite ---`r`n192.168.15.217  pca.local lb.pca.local`r`n192.168.15.200  pca.local lb.pca.local`r`n"
    Add-Content -Path $HostsFile -Value $hostsEntries
    Write-Host ">> Entrée 'pca.local' ajoutée avec succès dans $HostsFile !" -ForegroundColor Green
} else {
    Write-Host ">> Le domaine 'pca.local' est déjà présent dans $HostsFile." -ForegroundColor Yellow
}

Write-Host "========================================================================" -ForegroundColor Cyan
Write-Host ">> [2/2] Importation de l'Autorite de Certification (Root CA) dans Windows" -ForegroundColor Cyan
Write-Host "========================================================================" -ForegroundColor Cyan

if (Test-Path $CertPath) {
    Import-Certificate -FilePath $CertPath -CertStoreLocation "Cert:\LocalMachine\Root" | Out-Null
    Write-Host ">> Certificat Racine importé avec succès dans 'Autorités de certification racines de confiance' !" -ForegroundColor Green
} else {
    Write-Host "Erreur : Certificat introuvable à l'emplacement : $CertPath" -ForegroundColor Red
    exit 1
}

Write-Host "========================================================================" -ForegroundColor Green
Write-Host ">> CONFIGURATION TERMINÉE AVEC SUCCÈS !" -ForegroundColor Green
Write-Host ">> Vous pouvez maintenant ouvrir votre navigateur sur :" -ForegroundColor Green
Write-Host "   https://pca.local/" -ForegroundColor Yellow
Write-Host "   https://pca.local/db" -ForegroundColor Yellow
Write-Host "========================================================================" -ForegroundColor Green
Read-Host "Appuyez sur Entree pour quitter..."
