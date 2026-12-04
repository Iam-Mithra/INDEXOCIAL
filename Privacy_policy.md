# Politique de confidentialité / Privacy Policy — Indexocial

**Date d'entrée en vigueur / Effective Date :** 29 novembre 2026 / November 29, 2026

---

## Version Française

Indexocial (« nous », « notre » ou « l'Application ») est une initiative citoyenne indépendante et non gouvernementale offrant un répertoire bilingue de ressources communautaires, d'aide sociale et de fiches pratiques pour le Québec. Nous nous engageons fermement à protéger votre vie privée conformément aux lois applicables au Québec et au Canada, notamment la *Loi sur la protection des renseignements personnels dans le secteur privé* (Loi 25).

### 1. Principes fondamentaux et architecture axée sur la confidentialité
Indexocial repose sur des principes stricts de confidentialité dès la conception (Privacy by Design) et de minimisation des données :
* **Aucune création de compte ni inscription :** L'accès à l'intégralité des fonctionnalités de l'Application ne nécessite aucun compte, identifiant, mot de passe ni profil utilisateur.
* **Aucune collecte centralisée de données personnelles ou financières :** Nous ne collectons, n'enregistrons, ne vendons ni ne louons aucun renseignement personnel identifiable (nom, adresse courriel, numéro de téléphone, contacts, identifiants réseau) ni aucune donnée financière.
* **Aucun suivi ni publicité :** L'Application ne contient aucune publicité commerciale, aucun module d'analyse comportementale (analytics) et n'utilise pas l'identifiant publicitaire de l'appareil (AD_ID).
* **Stockage 100 % local sur l'appareil :** 
  - Vos ressources enregistrées en favoris et vos groupes personnalisés ;
  - Vos notes écrites personnelles et vos enregistrements vocaux du dictaphone (`.m4a`) ;
  - Vos guides et fiches pratiques PDF enregistrés ou téléchargés localement (`getApplicationDocumentsDirectory()`) ;
  - Vos préférences d'accessibilité (taille du texte, contraste, police) et vos réglages (Mode Secousse, Mode Basse Consommation de Données, Mode Batterie Faible).
  Toutes ces données sont stockées exclusivement dans la mémoire interne de votre appareil. Nous n'y avons aucun accès à distance. Vous pouvez les supprimer à tout moment directement depuis l'Application ou en réinitialisant / désinstallant celle-ci.

### 2. Autorisations de l'appareil et services réseau HTTPS
L'Application demande des autorisations système et effectue des requêtes réseau uniquement lorsque cela est strictement nécessaire au fonctionnement des options sélectionnées par l'utilisateur :
* **Géolocalisation (optionnelle) :** 
  - *Alertes Météo Officielles :* Lors de la consultation des alertes météorologiques, la position géographique de l'appareil est transmise de manière éphémère à l'API publique d'Environnement et Changement climatique Canada (`api.weather.gc.ca`) pour retourner les alertes de votre zone.
  - *Filtrage par Région :* Dans l'assistant de tri, la localisation peut servir localement à présélectionner votre région administrative du Québec.
  *Aucun historique de vos déplacements n'est enregistré, conservé ou profilé.*
* **Microphone (optionnel) :** Requis uniquement si vous choisissez d'utiliser le dictaphone intégré pour enregistrer des mémos vocaux personnels. Les fichiers audio `.m4a` sont sauvegardés uniquement sur votre appareil.
* **Requêtes réseau HTTPS sortantes :** Les requêtes réseau anonymes effectuées par l'Application (mise à jour des répertoires JSON, flux RSS d'actualités publiques, alertes météo ECCC et téléchargement de secours de guides PDF depuis le dépôt GitHub Raw) utilisent exclusivement le protocole sécurisé HTTPS. Aucune donnée d'identification personnelle ou de télémétrie n'est transmise lors de ces requêtes.

### 3. Guides PDF hors ligne et partages externes
* **Consultation locale :** Les guides et fiches pratiques PDF (droits des personnes itinérantes, réduction des méfaits, Charte des droits, normes du travail, fiches Naloxone INESSS) sont pré-embarqués dans l'Application ou téléchargés localement pour une consultation hors ligne sécurisée.
* **Services externes et appels :** Lorsque vous cliquez sur un lien web externe, un bouton d'appel téléphonique (ex. : 911, 988, 811, 211, SOS Violence Conjugale) ou un bouton de cartographie/itinéraire, vous quittez l'Application. L'action est prise en charge par l'application native de votre appareil (téléphone, navigateur web ou cartes), et les politiques de confidentialité de ces tiers s'appliquent.

### 4. Vos droits (Loi 25 — Québec & LPRPDE / PIPEDA — Canada)
Conformément aux lois applicables sur la protection des renseignements personnels :
* Vous conservez le contrôle absolu sur les autorisations système de votre appareil (géolocalisation, microphone) et pouvez les révoquer à tout moment via les paramètres de votre téléphone.
* Si vous communiquez volontairement avec nous par courriel (`IamMithra@proton.me`), les renseignements transmis (adresse courriel, message) sont utilisés exclusivement pour répondre à votre demande. Vous disposez du droit d'accès, de rectification ou de suppression de ces échanges sur simple demande.

### 5. Confidentialité des mineurs
L'Application est un répertoire d'utilité publique destiné au grand public. Elle ne sollicite ni ne collecte sciemment aucune donnée personnelle auprès des mineurs de moins de 14 ans (conformément aux exigences de la Loi 25 du Québec).

### 6. Sécurité des données
La conception d'Indexocial élimine le risque de fuite massive de données centralisée. Vos données personnelles restent protégées par les mécanismes de chiffrement et de sécurité natifs du système d'exploitation de votre appareil (Android / iOS).

### 7. Modifications de cette politique
Nous pouvons réviser la présente Politique de confidentialité pour refléter l'évolution des fonctionnalités ou des obligations légales. Toute mise à jour sera publiée avec une date d'entrée en vigueur actualisée.

### 8. Responsable de la protection des renseignements personnels
Pour exercer vos droits ou pour toute question relative à la protection de la vie privée :
* **Responsable des données :** Éditeur d'Indexocial
* **Courriel :** IamMithra@proton.me
* **Dépôt officiel :** `https://github.com/Iam-Mithra/INDEXOCIAL`

---

## English Version

Indexocial ("we", "our", or "the App") is an independent, non-governmental civic initiative providing a bilingual community resource, social assistance, and practical guide directory for Quebec. We are fully committed to protecting your privacy in compliance with applicable Quebec and Canadian privacy laws, including Quebec's *Act respecting the protection of personal information in the private sector* (Law 25).

### 1. Core Principles & Privacy-by-Design Architecture
Indexocial is built upon strict Privacy-by-Design and Data Minimization principles:
* **No Account Creation or Registration:** Accessing all features of the App requires no registration, user accounts, passwords, or personal profiles.
* **No Centralized PII or Financial Data:** We do not collect, store, sell, or rent any personally identifiable information (name, email address, phone number, contacts, network identifiers) or banking/financial details on external servers.
* **No Tracking or Advertising:** The App contains no commercial advertisements, no behavioral analytics SDKs, and does not access or use the device Advertising ID (AD_ID).
* **100% Local Device Storage:** 
  - Your bookmarked resources and custom favorite groups;
  - Your personal written notes and voice dictaphone recordings (`.m4a`);
  - Your locally cached or downloaded PDF guides and factsheets (`getApplicationDocumentsDirectory()`);
  - Your accessibility preferences (font size, contrast, font style) and settings (Shake-to-Hide mode, Low Data mode, Low Battery mode).
  All of this data is stored exclusively on your device's internal storage. We have no remote access to your data. You can erase it at any time directly within the App or by clearing data / uninstalling the App.

### 2. Device Permissions & HTTPS Network Requests
The App requests system permissions and makes network requests only when strictly necessary to operate user-selected features:
* **Geolocation (Optional):** 
  - *Official Weather Alerts:* When checking severe weather alerts, your device location is transmitted ephemerally to Environment and Climate Change Canada's public API (`api.weather.gc.ca`) to retrieve alerts for your current area.
  - *Region Filtering:* In the triage wizard, location may be used locally to pre-select your Quebec administrative region.
  *Your location history is never saved, logged, tracked, or profiled.*
* **Microphone (Optional):** Required only if you choose to use the built-in dictaphone to record personal voice memos. Audio files (`.m4a`) remain stored exclusively on your device.
* **Outgoing HTTPS Network Requests:** Anonymous network calls made by the App (updating JSON resource files, live public RSS news feeds, ECCC weather alerts, and PDF guide fallback downloads from GitHub Raw) use encrypted HTTPS protocol exclusively. No personal telemetry or device identifiers are transmitted during these requests.

### 3. Offline PDF Guides & External Links
* **Local Consultation:** PDF legal guides and factsheets (homelessness rights, harm reduction, Human Rights Charter, labor standards, INESSS Naloxone factsheets) are pre-packaged or locally cached for secure offline viewing.
* **External Services & Calls:** Tapping external web links, phone dialers (e.g., 911, 988, 811, 211, SOS Violence Conjugale), or mapping/navigation triggers your device's native applications (Phone, Web Browser, or Maps). Those third-party services' privacy policies apply once you leave the App.

### 4. Your Privacy Rights (Quebec Law 25 & PIPEDA)
Under applicable privacy laws:
* You maintain absolute control over device permissions (location, microphone) and can revoke them at any time in your phone settings.
* If you voluntarily contact us via email (`IamMithra@proton.me`), your message and email address are used solely to process your request. You have the right to access, rectify, or request deletion of your correspondence at any time.

### 5. Children's Privacy
The App is a public utility directory intended for a general audience. It does not knowingly solicit or collect personal information from individuals under 14 years of age (in compliance with Quebec Law 25 requirements).

### 6. Data Security
Indexocial's local-first architecture eliminates the risk of a centralized database breach. Your local data is protected by the operating system's native encryption and device security safeguards (Android / iOS).

### 7. Policy Updates
We may update this Privacy Policy to reflect app enhancements or legal requirements. Revisions will be posted with an updated effective date.

### 8. Privacy Officer & Contact Information
For questions regarding your privacy or to exercise your rights:
* **Data Protection Officer:** Publisher of Indexocial
* **Email:** IamMithra@proton.me
* **GitHub Repository:** `https://github.com/Iam-Mithra/INDEXOCIAL`
* **Web PWA Application:** `https://indexocial.netlify.app`
