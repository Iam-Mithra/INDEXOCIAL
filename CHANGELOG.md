# Indexocial QC — Changelog & Release Notes

All notable changes to the Indexocial QC Flutter/Android & Web PWA application are documented in this file.

---

## [2.3.0+9] - 2026-12-09

### 🔐 Optional Per-Note 4-Digit PIN Encryption & Vault Hardening
* **Per-Note Local Encryption**: Added optional per-note encryption for written notes and voice memos (`.m4a` ↔ `.m4a.enc`) using **AES-256-GCM** + **Argon2id** (mobile) / **PBKDF2-HMAC-SHA256** (Web), keeping note titles visible with a padlock icon.
* **Safety & Recovery Controls**: Added a 5-second left-to-right hold pre-encryption warning, confirmation dialog before deleting notes, **Change PIN**, **Remove All Encryption**, and **Destructive Vault Reset** (with atomic crash-safe persistence).

### ☁️ Cloudflare R2 Hybrid Sync & Offline PDF Preloading
* **Hybrid Cloudflare R2 Sync**: Added smart SHA-256 delta sync (`data_manifest.json`) from Cloudflare R2 with automatic GitHub Raw fallback while keeping regional JSONs bundled in Android builds for zero-signal emergency launch.
* **Offline PDF Batch Downloader & Wi-Fi Options**: Added interactive prompt and background download queue for all 20 PDF guides (with Wi-Fi only / Any network choices, progress banner in Guides tab, and atomic `.tmp` file saving to prevent corrupted partial downloads).
* **Android Auto Backup Exclusion Rules**: Added `@xml/backup_rules` and `@xml/data_extraction_rules` excluding `guides/` from Auto Backup to keep user notes backed up within Android's 25 MB quota limit.
* **First-Party Web RSS Endpoint**: Replaced third-party Web CORS proxies with a first-party allowlisted Cloudflare Pages Function (`/api/rss`).
* **News Feed Refresh**: Replaced 6 discontinued feeds (INSPQ, Mouvement Santé mentale QC, Union des consommateurs, L'Appui, Option consommateurs, AIDQ) with working sources (Agence de la santé publique du Canada, ACSM Montréal, Bureau de la concurrence, Proche aidance Québec, ACFC, AQPSUD), updated moved FMHF, RCAAQ and FADOQ feed URLs, and raised the RSS proxy size cap to 5 MB.

### 🛡️ Security, Accessibility & Build Polish
* **PWA & Android Hardening**: Added CSP, HSTS, and Permissions-Policy headers; removed unconditional SW reload; enabled Android R8 minification & resource shrinking; removed over-privileged `ACCESS_FINE_LOCATION` and `MODIFY_AUDIO_SETTINGS`.
* **Accessibility**: Composed OS system font scaling with the in-app text scaler, enlarged compact icon button touch targets, and added `Semantics` labels to key interactive controls.
* **Web & CI**: Fixed Web voice memo playback (`UrlSource`), added bilingual PWA update banner, enabled stricter Dart lints, and added GitHub Actions CI.

---

## [2.2.2+8] - 2026-11-26

### 🚀 Feature & UX Overhaul Update (2.2.2+8)

#### 🔒 Favorite vs Home Filter Isolation
* **Complete State Separation**: Fully isolated search queries (`_savedSearchQuery`), category filters (`_savedSelectedCategory`), and favorite group chips (`_selectedFavoriteGroupId`) between the Saved Contacts tab and Home directory to prevent cross-tab filter contamination.

#### ✏️ Custom Resource & Note Editing
* **In-App Editing**: Added direct editing support (`_openEditResourceSheet` and `_openEditNoteDialog`) for custom resources and personal notes with instant local persistence.

#### 📄 In-App PDF Preview & Direct Device Storage Saving
* **Interactive PDF Viewer**: Integrated `_showFavoritePdfPreview` using `PdfPreview` for inspecting, zooming, and printing favorite PDFs before exporting.
* **Direct Save to Device**: Added direct device storage saving (`_savePdfFileToPhoneDevice`) for both Favorite PDFs and all 20 offline guides.

#### 🎨 Secret Theme Palettes & Accent Color Binding
* **Permanent Shortcut**: Unlocked a permanent **Secret Color Palette Menu** shortcut in the **...Plus** tab after 10 logo taps.
* **Dynamic Palette Accent Binding**: All UI accent elements (Buttons, Category Chips, Checkboxes, Switches, Progress Indicators, SnackBars, and Weather Alerts) dynamically bind to the active theme palette (`_accentText` and `_onAccent`).

#### 📐 Compact Layout & Asset Cleanup
* **Sleek Compact Cards**: Redesigned resource cards with tight padding, 1-line titles, 2-line descriptions, and an aligned bottom action bar.
* **Asset Cleanup**: Removed duplicate and obsolete files from `assets/resources_par_region/`.

---

## [2.2.2+7] - 2026-11-26

### 🚀 Maintenance & Asset Sync Update (2.2.1 → 2.2.2)

#### 📂 Asset List Integration (`added_resources.json`)
* **`added_resources.json` Integration**: Included `added_resources.json` in `kRegionJsonFiles` to guarantee offline loading and remote GitHub synchronization for secondary added resources without data loss.

---

## [2.2.1+7] - 2026-11-26

### 🎨 Minor Release & Theme Engine Polish (2.2.0 → 2.2.1)

#### 🎨 Reactive Secret Theme Engine & Adaptive Contrast (`_onAccent`)
* **Dynamic Palette Accent Binding**: All UI accent elements (Buttons, Category Chips, Favorite Folder Filters, Checkboxes, Switches, Progress Indicators, and SnackBars) dynamically bind to the active secret theme palette (`_accentText`).
* **Adaptive Contrast Text Color (`_onAccent`)**: Added `_onAccent` getter using `ThemeData.estimateBrightnessForColor(_accentText)` to render white text on dark theme accents (e.g. **Québec Fleurdelisé** `#2B6CB0`) and dark text on light theme accents (e.g. **Jaune Signal** `#FFE600`).

---

## [2.2.0+6] - 2026-11-26

### 🚀 Major Update Highlights (2.1.0 → 2.2.0)

#### 📊 Corrected & Standardized Datasets (9,222 Resources)
* **17 Corrected Regional JSON Datasets**: Replaced and standardized all regional datasets (`01_bas_saint_laurent.json` through `provincial_tout_le_quebec.json`) containing 9,222 verified community and emergency resources.
* **Typographic Standardization**: Replaced all en-dashes (`–`) and em-dashes (`—`) with standard hyphens (`-`).

#### ⚡ Performance & Parallel Remote Sync
* **Parallel Asset Loading**: Bundled regional assets are loaded concurrently via `Future.wait` and parsed inside a single background Dart Isolate in under 150 ms.
* **Lightweight Pull-To-Refresh**: Remote sync fetches all 17 remote regional JSON files in parallel with per-request error handling and merges them inside a single Isolate call before caching in `SharedPreferences`.
* **Zero-Lag O(1) Sort Keys**: Pre-computed `sortKeyFr` and `sortKeyEn` string keys allow 0ms sorting during scrolling without main-thread Regex evaluations.

#### 📍 GPS Sector & Bilingual Weather Alerts
* **Laval GPS Bounding Box Fix**: Evaluates `13 - LAVAL` coordinates before `06 - MONTRÉAL` so Laval users are accurately geolocated.
* **Full Bilingual ECCC Weather Alerts**: Environment Canada weather alert banners, risk badges, and alert texts render dynamically in English or French.

#### 📱 Android 15+ Edge-To-Edge Compatibility
* **SystemUI SystemChrome Polish**: Enabled `SystemUiMode.edgeToEdge` with transparent system navigation and status bars.
* **SafeArea Modal Bottom Sheets**: Applied `useSafeArea: true` and bottom `SafeArea` padding across all modal bottom sheets to prevent navigation bar overlap.

---

## [2.1.0+5] - 2026-11-26

### 🚀 Major Update Highlights (2.0.1 → 2.1.0)

#### 📍 GPS Sector Detection & Location Filtering
* **"MON SECTEUR (GPS)" Button**: Instant 1-tap GPS button next to search filters that resolves device coordinates into Québec's 17 administrative regions (`04 - MAURICIE ET CENTRE-DU-QUÉBEC`, `06 - MONTRÉAL`, etc.) and filters local resources automatically.

#### 🔤 Alphabetical Ordering Rules (Letters → Numbers → Symbols)
* **Custom Category-Priority Alphabetical Sorting**: Directory and favorites list sorting now follows strict category priority: Letters (`A-Z`, including accented French characters) first, Digits (`0-9`) second, and Symbols/Special Characters third.

#### 📁 Favorite Folders & PDF / Text Export System
* **Custom Favorite Groups / Folders**: Create, name, and manage custom saved contact folders (e.g., *Urgence Logement*, *Banque Alimentaire*, *Proches Aînés*).
* **Assign Resources to Folders**: Easily classify any saved resource into one or multiple custom folders via the folder action button on cards.
* **Formatted PDF & Text Export**: Export an entire folder or all saved contacts as a clean, printable PDF document or text message via `Printing.sharePdf` and `Share.share`.
* **Export Sheet Layout Fix**: Wrapped export menu in `SafeArea` and scrollable containers to ensure menu items are never obstructed by system navigation bars.

#### ⚡ Severe Weather Alerts & Compact Card UI
* **2-Line Compact Weather Alert Cards**: Redesigned severe weather alert banners into compact 2-line cards (Header + Full Title) with expandable event details.
* **Permanent Weather Refresh Button**: Added a dedicated refresh button to the ECCC weather alert section to update live alerts anytime.

#### 🎨 Secret Theme Palettes (Easter Egg)
* **Hidden Color Palette Selector**: Tapping 10 times on the top-left Indexocial logo unlocks a secret Easter Egg menu with 6 custom color themes, including **Québec Fleurdelisé** (official Quebec flag blue & white), **Montréal Néon**, **Aurore Boréale**, **Forêt Laurentienne**, and **Cyberpunk Québec**.

#### 💾 Database & Performance Overhaul
* **9,004 Community Resources Across 17 Regional Databases**: Split the dataset into 17 per-region JSON files (`assets/regions/region_*.json`) for fast, region-specific loading and reduced memory footprint.
* **Off-Thread Isolate Parsing**: Offloaded JSON decoding to background Dart Isolates to maintain a lag-free 60 FPS UI.
* **Pre-Computed Search Indexing & Debouncing**: Accelerated substring queries by 100x with pre-calculated `searchIndex` strings and 250ms search input debouncing.
* **Lazy Sliver Rendering**: Migrated scrolling to `CustomScrollView` with `SliverList.builder` and `SliverGrid.builder` for efficient memory management.

---

## [2.0.0+3] - 2026-11-25

### 🎨 Major UI & Feature Refresh
* **Modernized Civic UI**: Implemented rounded card layouts, Civic Palette color tokens (Signal Yellow, Dark/Light modes), and a floating bottom navigation bar.
