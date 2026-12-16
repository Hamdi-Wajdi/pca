# Guide : Configuration du Nom de Domaine (DNS) et Certificat SSL de Confiance

## 1. Pourquoi le navigateur affichait-il "Non sécurisé" ?

Deux éléments techniques sont indispensables pour qu'un navigateur web affiche une connexion chiffrée avec le cadenas sécurisé :
1. **Un nom de domaine valide (FQDN)** : Les navigateurs modernes (Chrome, Edge, Firefox) exigent un nom d'hôte correspondant aux extensions **SAN (Subject Alternative Name)** du certificat X.509, et non une simple adresse IP brute.
2. **Une Autorité de Certification (CA) reconnue** : Un certificat auto-signé isolé n'est pas reconnu par le magasin de certificats du système d'exploitation client (Windows).

---

## 2. Architecture PKI Déployée

Nous avons mis en place une véritable mini-PKI dédiée au projet :
- **Root CA** : `PCA-Root-CA` (Certificat racine [config/ssl/pca-root-ca.crt](file:///c:/Users/lenovo/Downloads/PCA/config/ssl/pca-root-ca.crt))
- **Certificat Serveur** : Signé par `PCA-Root-CA`, avec les extensions SAN suivantes :
  - `DNS:pca.local`
  - `DNS:*.pca.local`
  - `DNS:lb.pca.local`
  - `IP:192.168.15.200` (VIP)
  - `IP:192.168.15.217` (LB2)
  - `IP:192.168.15.129` (LB1)

---

## 3. Procédure pour Obtenir le Cadenas Sécurisé sous Windows

### Étape 1 : Déclarer le Nom de Domaine dans le fichier `hosts` de Windows

Ouvrez un terminal **PowerShell en tant qu'Administrateur** sur votre PC Windows et exécutez :

```powershell
Add-Content -Path "C:\Windows\System32\drivers\etc\hosts" -Value "`n192.168.15.217  pca.local lb.pca.local`n192.168.15.200  pca.local lb.pca.local"
```
*(Ou ouvrez le Bloc-notes en mode Administrateur, éditez `C:\Windows\System32\drivers\etc\hosts` et ajoutez `192.168.15.217 pca.local`).*

---

### Étape 2 : Importer la Root CA dans le Magasin de Confiance Windows

Pour que Windows et vos navigateurs fassent confiance à ce certificat :

#### Option A (Automatique en PowerShell Administrateur) :
```powershell
Import-Certificate -FilePath "C:\Users\lenovo\Downloads\PCA\config\ssl\pca-root-ca.crt" -CertStoreLocation Cert:\LocalMachine\Root
```

#### Option B (Graphique via l'explorateur Windows) :
1. Allez dans le dossier `C:\Users\lenovo\Downloads\PCA\config\ssl\`.
2. Double-cliquez sur **`pca-root-ca.crt`**.
3. Cliquez sur **"Installer un certificat..."**.
4. Sélectionnez **"Ordinateur local"** $\to$ Suivant.
5. Cochez **"Placer tous les certificats dans le magasin suivant"**, cliquez sur **Parcourir**, et sélectionnez **"Autorités de certification racines de confiance"**.
6. Cliquez sur **Suivant** puis **Terminer**.

---

### Étape 3 : Navigation avec Cadenas Sécurisé

Ouvrez votre navigateur Chrome ou Edge et accédez à :
👉 **`https://pca.local/`**

Le site s'affiche avec son nom de domaine officiel `pca.local` et le cadenas **"Connexion sécurisée"**.
