# Politique de confidentialité / Privacy Policy — Indexocial

**Date d'entrée en vigueur / Effective Date :** 9 décembre 2026 / December 9, 2026

---

## Version Française

Indexocial (« nous », « notre » ou « l'Application ») est une initiative citoyenne indépendante et non gouvernementale offrant un répertoire bilingue de ressources communautaires, d'aide sociale et de fiches pratiques pour le Québec. Nous nous engageons fermement à protéger votre vie privée conformément aux lois applicables au Québec et au Canada, notamment la *Loi sur la protection des renseignements personnels dans le secteur privé* (Loi 25).

### 1. Principes fondamentaux et architecture axée sur la confidentialité
Indexocial repose sur des principes stricts de confidentialité dès la conception (Privacy by Design) et de minimisation des données :
* **Aucune création de compte ni inscription :** L'accès à l'intégralité des fonctionnalités de l'Application ne nécessite aucun compte, identifiant, mot de passe ni profil utilisateur.
* **Aucune collecte centralisée de données personnelles ou financières :** Nous ne collectons, n'enregistrons, ne vendons ni ne louons aucun renseignement personnel identifiable (nom, adresse courriel, numéro de téléphone, contacts, identifiants réseau) ni aucune donnée financière.
* **Aucun suivi ni publicité :** L'Application ne contient aucune publicité commerciale, aucun module d'analyse comportementale (analytics) et n'utilise pas l'identifiant publicitaire de l'appareil (AD_ID).
* **Stockage local sur l'appareil :**
  - Vos ressources enregistrées en favoris et vos groupes personnalisés ;
  - Vos notes écrites personnelles et vos enregistrements vocaux du dictaphone (`.m4a` / `.m4a.enc`) ;
  - Vos guides et fiches pratiques PDF téléchargés à la demande et conservés en cache local (`getApplicationDocumentsDirectory()`) ;
  - Vos préférences d'accessibilité (taille du texte, contraste, police) et vos réglages (Mode Secousse, Mode Basse Consommation de Données, Mode Batterie Faible).
  Toutes ces données sont stockées localement sur votre appareil et nous n'y avons aucun accès à distance. Notez que la sauvegarde système optionnelle d'Android/Google (Auto Backup) dépend des réglages de votre appareil et de votre compte système. Vous pouvez supprimer vos données locales à tout moment directement depuis l'Application ou en réinitialisant / désinstallant celle-ci.

### 2. Autorisations de l'appareil et services réseau HTTPS
L'Application demande des autorisations système et effectue des requêtes réseau uniquement lorsque cela est strictement nécessaire au fonctionnement des options sélectionnées par l'utilisateur :
* **Géolocalisation approximative (optionnelle) :**
  - *Alertes Météo Officielles :* Lors de la consultation des alertes météorologiques, une position approximative de l'appareil est transmise de manière éphémère à l'API publique d'Environnement et Changement climatique Canada (`api.weather.gc.ca`) pour retourner les alertes de votre zone.
  - *Filtrage par Région :* Dans l'assistant de tri, la localisation approximative peut servir localement à présélectionner votre région administrative du Québec.
  *Aucun historique de vos déplacements n'est enregistré, conservé ou profilé.*
* **Microphone (optionnel) :** Requis uniquement si vous choisissez d'utiliser le dictaphone intégré pour enregistrer des mémos vocaux personnels. Les fichiers audio sont sauvegardés localement sur votre appareil.
* **Requêtes réseau HTTPS sortantes :** Les requêtes réseau anonymes effectuées par l'Application (mise à jour différentielle des répertoires JSON et téléchargement à la demande des guides PDF via Cloudflare R2 avec repli sur GitHub Raw, flux RSS d'actualités publiques — via notre fonction Cloudflare Pages interne `/api/rss` sur la version Web PWA — et alertes météo ECCC) utilisent exclusivement le protocole sécurisé HTTPS. Aucune donnée d'identification personnelle ou de télémétrie n'est transmise lors de ces requêtes.

### 3. Guides PDF hors ligne et partages externes
* **Téléchargement à la demande et consultation locale :** Les guides et fiches pratiques PDF (droits des personnes itinérantes, réduction des méfaits, Charte des droits, normes du travail, fiches Naloxone INESSS) sont téléchargés via HTTPS à la première ouverture puis conservés localement sur votre appareil pour une consultation hors ligne ultérieure.
* **Services externes et appels :** Lorsque vous cliquez sur un lien web externe, un bouton d'appel téléphonique (ex. : 911, 988, 811, 211, SOS Violence Conjugale) ou un bouton de cartographie/itinéraire, vous quittez l'Application. L'action est prise en charge par l'application native de votre appareil (téléphone, navigateur web ou cartes), et les politiques de confidentialité de ces tiers s'appliquent.

### 4. Vos droits (Loi 25 — Québec & LPRPDE / PIPEDA — Canada)
Conformément aux lois applicables sur la protection des renseignements personnels :
* Vous conservez le contrôle absolu sur les autorisations système de votre appareil (géolocalisation, microphone) et pouvez les révoquer à tout moment via les paramètres de votre téléphone.
* Si vous communiquez volontairement avec nous par courriel (`contact@indexocial.com`), les renseignements transmis (adresse courriel, message) sont utilisés exclusivement pour répondre à votre demande. Vous disposez du droit d'accès, de rectification ou de suppression de ces échanges sur simple demande.

### 5. Confidentialité des mineurs
L'Application est un répertoire d'utilité publique destiné au grand public. Elle ne sollicite ni ne collecte sciemment aucune donnée personnelle auprès des mineurs de moins de 14 ans (conformément aux exigences de la Loi 25 du Québec).

### 6. Sécurité des données et chiffrement local optionnel par NIP
La conception d'Indexocial élimine le risque de fuite massive de données centralisée. Vos données personnelles restent protégées par les mécanismes de chiffrement et de sécurité natifs du système d'exploitation de votre appareil (Android / iOS).

En complément, vous pouvez choisir de chiffrer individuellement vos notes écrites et mémos vocaux localement (**AES-256-GCM** avec dérivation de clé **Argon2id** sur mobile / **PBKDF2-HMAC-SHA256** sur Web) à l'aide d'un NIP unique à 4 chiffres. Ce chiffrement s'effectue **100 % hors ligne sur votre appareil** : Indexocial n'a aucun accès à votre NIP ni à votre clé de chiffrement et ne peut en aucun cas les récupérer en cas d'oubli (seule une réinitialisation supprimant les éléments chiffrés est alors possible).

### 7. Modifications de cette politique
Nous pouvons réviser la présente Politique de confidentialité pour refléter l'évolution des fonctionnalités ou des obligations légales. Toute mise à jour sera publiée avec une date d'entrée en vigueur actualisée.

### 8. Responsable de la protection des renseignements personnels
Pour exercer vos droits ou pour toute question relative à la protection de la vie privée :
* **Responsable des données :** Éditeur d'Indexocial
* **Courriel :** contact@indexocial.com
* **Dépôt officiel :** `https://github.com/Iam-Mithra/INDEXOCIAL`
* **Application Web PWA :** `https://indexocial.pages.dev`

---

## English Version

Indexocial ("we", "our", or "the App") is an independent, non-governmental civic initiative providing a bilingual community resource, social assistance, and practical guide directory for Quebec. We are fully committed to protecting your privacy in compliance with applicable Quebec and Canadian privacy laws, including Quebec's *Act respecting the protection of personal information in the private sector* (Law 25).

### 1. Core Principles & Privacy-by-Design Architecture
Indexocial is built upon strict Privacy-by-Design and Data Minimization principles:
* **No Account Creation or Registration:** Accessing all features of the App requires no registration, user accounts, passwords, or personal profiles.
* **No Centralized PII or Financial Data:** We do not collect, store, sell, or rent any personally identifiable information (name, email address, phone number, contacts, network identifiers) or banking/financial details on external servers.
* **No Tracking or Advertising:** The App contains no commercial advertisements, no behavioral analytics SDKs, and does not access or use the device Advertising ID (AD_ID).
* **Local Device Storage:**
  - Your bookmarked resources and custom favorite groups;
  - Your personal written notes and voice dictaphone recordings (`.m4a` / `.m4a.enc`);
  - Your on-demand downloaded and locally cached PDF guides and factsheets (`getApplicationDocumentsDirectory()`);
  - Your accessibility preferences (font size, contrast, font style) and settings (Shake-to-Hide mode, Low Data mode, Low Battery mode).
  All of this data is stored locally on your device and we have zero remote access to it. Note that optional OS-level device backup (such as Android Auto Backup) is governed by your operating system and account settings. You can erase your local data at any time directly within the App or by clearing app data / uninstalling the App.

### 2. Device Permissions & HTTPS Network Requests
The App requests system permissions and makes network requests only when strictly necessary to operate user-selected features:
* **Approximate Geolocation (Optional):**
  - *Official Weather Alerts:* When checking severe weather alerts, your approximate device location is transmitted ephemerally to Environment and Climate Change Canada's public API (`api.weather.gc.ca`) to retrieve alerts for your area.
  - *Region Filtering:* In the triage wizard, approximate location may be used locally to pre-select your Quebec administrative region.
  *Your location history is never saved, logged, tracked, or profiled.*
* **Microphone (Optional):** Required only if you choose to use the built-in dictaphone to record personal voice memos. Audio files remain stored locally on your device.
* **Outgoing HTTPS Network Requests:** Anonymous network calls made by the App (delta-synced JSON resource updates and on-demand PDF guide downloads from Cloudflare R2 with GitHub Raw fallback, live public RSS news feeds — routed through our own first-party Cloudflare Pages Function `/api/rss` on the Web PWA — and ECCC weather alerts) use encrypted HTTPS exclusively. No personal telemetry or device identifiers are transmitted during these requests.

### 3. Offline PDF Guides & External Links
* **On-Demand Download & Local Caching:** PDF legal guides and factsheets (homelessness rights, harm reduction, Human Rights Charter, labor standards, INESSS Naloxone factsheets) are downloaded over HTTPS on first use and cached locally on your device for subsequent offline viewing.
* **External Services & Calls:** Tapping external web links, phone dialers (e.g., 911, 988, 811, 211, SOS Violence Conjugale), or mapping/navigation triggers your device's native applications (Phone, Web Browser, or Maps). Those third-party services' privacy policies apply once you leave the App.

### 4. Your Privacy Rights (Quebec Law 25 & PIPEDA)
Under applicable privacy laws:
* You maintain absolute control over device permissions (location, microphone) and can revoke them at any time in your phone settings.
* If you voluntarily contact us via email (`contact@indexocial.com`), your message and email address are used solely to process your request. You have the right to access, rectify, or request deletion of your correspondence at any time.

### 5. Children's Privacy
The App is a public utility directory intended for a general audience. It does not knowingly solicit or collect personal information from individuals under 14 years of age (in compliance with Quebec Law 25 requirements).

### 6. Data Security & Optional Local PIN Encryption
Indexocial's local-first architecture eliminates the risk of a centralized database breach. Your local data is protected by the operating system's native encryption and device security safeguards (Android / iOS).

Additionally, you may optionally encrypt individual written notes and voice recordings locally (**AES-256-GCM** with **Argon2id** key derivation on mobile / **PBKDF2-HMAC-SHA256** on Web) using a single 4-digit PIN. This encryption operates **100% offline on your device**: Indexocial has zero access to your PIN or encryption key and cannot recover them if forgotten (only a destructive reset erasing encrypted items is possible).

### 7. Policy Updates
We may update this Privacy Policy to reflect app enhancements or legal requirements. Revisions will be posted with an updated effective date.

### 8. Privacy Officer & Contact Information
For questions regarding your privacy or to exercise your rights:
* **Data Protection Officer:** Publisher of Indexocial
* **Email:** contact@indexocial.com
* **GitHub Repository:** `https://github.com/Iam-Mithra/INDEXOCIAL`
* **Web PWA Application:** `https://indexocial.pages.dev`
