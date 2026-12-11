# ⚜️ INDEXOCIAL QC — Répertoire d'Aide Sociale & d'Urgence du Québec (v2.3.0+9)

> ⚠️ **AVIS IMPORTANT (NON GOUVERNEMENTAL) :** Indexocial est une application indépendante et n’est affiliée, associée, approuvée ou représentée par aucun gouvernement ni organisme gouvernemental (y compris le gouvernement du Québec ou le gouvernement du Canada). Cette application ne fournit ni ne traite aucun service gouvernemental officiel et ne remplace pas les services d’urgence ni les professionnels de la santé ou du droit.

**INDEXOCIAL // QC** est un répertoire communautaire et citoyen bilingue (français / anglais) conçu pour aider à repérer rapidement des organismes communautaires, lignes d’écoute, refuges, ressources d’aide alimentaire, soutien en santé mentale, aide juridique et services publics à travers le Québec.

🌐 **Application Web & PWA en direct** : [https://indexocial.com](https://indexocial.com)  
📱 **Description courte Play Store** : *Appli indépendante (non officielle) : ressources sociales et urgences au QC.*

---

## 🏛️ Sources Officielles

Les informations publiques et alertes mentionnées dans l’application proviennent de sources officielles :
- **Gouvernement du Québec / Info-Social 811** : [https://www.quebec.ca](https://www.quebec.ca) et [Info-Social 811](https://www.quebec.ca/sante/trouver-une-ressource/info-social-811)
- **Tribunal administratif du logement (TAL)** : [https://www.tal.gouv.qc.ca](https://www.tal.gouv.qc.ca)
- **Ligne d’aide en cas de crise de suicide (988 — Gouvernement du Canada)** : [https://988.ca](https://988.ca) et [https://www.canada.ca](https://www.canada.ca)
- **Environnement et Changement climatique Canada (ECCC — Alertes météo)** : [https://meteo.gc.ca](https://meteo.gc.ca)
- **Répertoire communautaire 211 Québec** *(organisme communautaire, non gouvernemental)* : [https://www.211qc.ca](https://www.211qc.ca)

> 🚨 *En cas d’urgence vitale ou de danger immédiat, composez immédiatement le 911. Les horaires, critères d’admissibilité et services des organismes évoluent rapidement : vérifiez toujours les informations directement auprès de l’organisme ou du service officiel concerné.*

---

## 📱 Aperçu des Fonctionnalités Principales

### 🏠 1. Répertoire d'Aide & Assistant d'Orientation Intégré
- **6 000+ Ressources Communautaires** : Répertoire complet pré-chargé hors-ligne via 18 jeux de données régionaux sous `assets/` chargés en parallèle (`Future.wait`).
- **Filtre GPS « MON SECTEUR »** : Détection automatique de la région administrative du Québec par coordonnées GPS (`geolocator`), évaluant Laval avant Montréal pour éviter tout chevauchement.
- **Recherche Intelligente & Tri Alphabétique** : Recherche instantanée sans lag (clés de tri pré-calculées $O(1)$) ordonnée par Lettres (`A-Z`), Chiffres (`0-9`), puis Symboles (`#`).
- **Glisser-pour-rafraîchir (Pull-to-Refresh)** : Mettre à jour les bases de données distantes en parallèle (`Future.wait`) depuis GitHub sans bloquer l'interface.

### 🚨 2. Lignes d'Urgence & Mode « Urgence Discrète » (✕ HIDE)
- **Accès 1-Tap aux Numéros d'Urgence** : Boutons directs pour le **911** (Urgence), **811** (Info-Santé / Info-Social), **988** (Ligne de crise du suicide) et **211** (Soutien communautaire).
- **Mode Urgence Discrète (✕ HIDE)** : Bouton rouge en en-tête et **détection de secousse du téléphone** (`sensors_plus`) redirigeant immédiatement l'utilisateur vers `Google.ca` pour masquer l'application en cas de besoin de confidentialité ou de sécurité personnelle.

### ⭐ 3. Favoris, Exportation PDF & Code QR vCard
- **Dossiers de Favoris Personnalisés** : Création de dossiers nommés (Logement, Santé, Famille) et classement rapide.
- **Exportation PDF Multi-Pages** : Génération d'un document PDF formaté A4 (`pdf` & `printing`) prêt à être imprimé ou partagé hors-ligne.
- **Génération de Code QR vCard** : Génération hors-ligne d'un code QR vCard (`qr_flutter`) scannable avec l'appareil photo d'un téléphone pour enregistrer une ressource directement dans ses contacts système.

### 🎙️ 4. Carnet de Notes, Dictaphone Privé & Chiffrement Optionnel par NIP
- **Mémos Vocaux Confidentiels** : Enregistreur vocal intégré (`record` & `audioplayers`) stockant les fichiers audio localement sur l'appareil. La suppression d'une note demande confirmation et efface définitivement le fichier `.m4a` (ou `.m4a.enc`) du disque.
- **Chiffrement Individuel Optionnel (NIP 4 chiffres, AES-256-GCM)** : Notes non chiffrées par défaut ; chaque note ou mémo vocal peut être chiffré ou déchiffré individuellement avec un NIP unique à 4 chiffres (PBKDF2-HMAC-SHA256, 100 % hors ligne, titre visible avec cadenas, avertissement avec barre de confirmation à maintenir 5 secondes de gauche à droite). Inclut le changement de NIP, le retrait complet du chiffrement (déchiffre tout sans perte) et la réinitialisation destructive en cas d'oubli du NIP.
- **Notes Écrites & Édition** : Prise de notes (rendez-vous, numéros de dossier) avec possibilité de modifier le titre et les détails à tout moment.
- **Exportation Presse-Papier** : Copie intégrale des notes non chiffrées en un seul clic (les notes verrouillées sont automatiquement exclues).

### 📚 5. Guides, Fiches Pratiques & Feuille de Partage Dediée
- **20 Guides Juridiques et Logement** : Fiches pratiques synthétiques pour Éducaloi, le Tribunal administratif du logement (TAL), le Protecteur du citoyen, les normes du travail, etc.
- **Lecteur PDF Intégré avec Zoom Tactile (`InteractiveViewer`)** : Zoom fluide par pincement (Pinch-to-Zoom de 0.8x à 5.0x) et défilement panoramique sur mobile et web.
- **Feuille de Partage Dediée (Share Sheet)** : Bouton de partage ouvrant un panneau modal avec options pour Messenger, SMS/Texto, Courriel, Partage Système Natif et Copie du lien PDF direct.
- **Flux RSS / Atom XML en Direct** : Analyseur XML client léger (`xml`) mettant en cache les 3 articles les plus récents par source avec proxy CORS automatique sur le Web (`api.allorigins.win`).

### 🌤️ 6. Alertes Météorologiques Extrêmes ECCC
- **Intégration GeoMet d'Environnement Canada** : Détection et affichage bilingue (FR/EN) en temps réel des avertissements météo graves (froid extrême, vagues de chaleur, tempêtes, verglas) filtrés selon la position GPS de l'utilisateur.

### ⚜️ 7. Menu Secret des Thèmes (Easter Egg)
- **Menu Secret 10-Taps** : Tapez 10 fois sur le logo `INDEXOCIAL // QC` en haut à gauche pour déverrouiller 6 palettes de couleurs exclusives, dont le thème officiel **Québec Fleurdelisé** (`#2B6CB0`).

---

## 🛠️ Architecture & Stack Technique

| Composant | Technologie / Paquet | Rôle / Description |
| :--- | :--- | :--- |
| **Framework** | Flutter 3.x / Dart 3.14+ | Développement UI multiplateforme réactif (Android & Web PWA) |
| **Design System** | Material 3 (`material_ui`) | Palette civique (Jaune Signal `#FFE600`, Vermillon `#FF3B30`, Sombre/Clair, 6 Thèmes) |
| **Hébergement Web** | Cloudflare Pages (`indexocial.com` / `indexocial.pages.dev`) | Déploiement PWA avec en-têtes sécurité (`web/_headers`) et routage SPA (`web/_redirects`) |
| **Persistance Locale** | `shared_preferences`, `path_provider` | Stockage hors-ligne des favoris, notes, réglages et cache JSON/XML |
| **Chiffrement Local** | `cryptography` (AES-256-GCM, PBKDF2) | Chiffrement optionnel 100 % hors-ligne des notes et mémos vocaux par NIP à 4 chiffres |
| **Réseau & XML** | `http`, `xml`, `connectivity_plus` | Synchro Cloudflare R2 / GitHub, détection Wi-Fi, alertes ECCC et analyse RSS/Atom XML |
| **Audio & Dictaphone** | `record` (v7.2.0), `audioplayers` | Enregistrement et lecture de mémos vocaux confidentiels |
| **Capteurs & GPS** | `geolocator`, `sensors_plus` (v7.1.1) | Géolocalisation pour le triage/météo et détection de secousse (Quick Hide) |
| **Exportation & Partage** | `pdf`, `printing`, `qr_flutter`, `share_plus` (v13.3.1) | Export PDF A4 avec zoom, codes QR vCard et Share Sheet |

---

## 📄 Structure des Données Régionales

Les ressources de l'application sont réparties sur 18 fichiers JSON sous `assets/`. Voici la structure d'une ressource :

```json
{
  "id": "QC-01",
  "nameFr": "211 QUÉBEC - CENTRE D'ASSISTANCE COMMUNAUTAIRE",
  "nameEn": "211 QUEBEC - COMMUNITY ASSISTANCE CENTER",
  "categoryIds": ["FOOD", "HOUSING", "SENIORS", "HEALTH"],
  "region": "PROVINCIAL (TOUT LE QUÉBEC)",
  "phone": "211",
  "website": "https://www.211qc.ca",
  "address": "Québec, QC",
  "descFr": "Service d'information et de référence gratuit, confidentiel et disponible 24/7 vers les organismes communautaires et sociaux du Québec.",
  "descEn": "Free, confidential 24/7 information and referral service connecting citizens to Quebec community and social support.",
  "tags": ["211", "urgence", "répertoire", "communautaire"]
}
```

---

## 🚀 Installation & Lancement du Projet

### Prérequis
- Flutter SDK v3.14 ou supérieur
- Dart SDK v3.14 ou supérieur
- Android Studio ou Visual Studio Code
- JDK 17+

### Procédure de Lancement

1. **Cloner le dépôt** :
   ```bash
   git clone https://github.com/Iam-Mithra/INDEXOCIAL.git
   cd INDEXOCIAL
   ```

2. **Installer les dépendances** :
   ```bash
   flutter pub get
   ```

3. **Vérifier l'analyse statique du code** :
   ```bash
   flutter analyze
   ```

4. **Générer le bundle de release signé (Android)** :
   ```bash
   flutter build appbundle --release
   ```

5. **Générer le build Web Release (PWA)** :
   ```bash
   flutter build web --release
   ```

---

## 🔒 Confidentialité & Indépendance

- **Initiative Indépendante** : INDEXOCIAL est un outil d'orientation citoyen indépendant et non gouvernemental. Il n'est affilié à aucun ministère ni gouvernement (Québec ou Canada).
- **Respect Absolu de la Vie Privée** : Aucun suivi, aucun cookie de pistage, aucune collecte de données analytiques. Toutes les notes, favoris et enregistrements vocaux restent strictly confinés sur la mémoire locale de l'appareil de l'utilisateur.

---

## ✉️ Support & Contacts

- **Support technique** : `support@indexocial.com`
- **Contact général & juridique** : `contact@indexocial.com`
- **Dépôt GitHub** : `https://github.com/Iam-Mithra/INDEXOCIAL`
- **Site Web PWA** : `https://indexocial.com`
