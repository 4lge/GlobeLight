# 🌍 GlobeLight – 3D-Globus für Sonne, Mond, Dämmerung # 🌍 GlobeLight – 3D-Globus für Sonne, Mond, Dämmerung & Finsternisse

[![Live Demo](https://img.shields.io/badge/Live_Demo-GitHub_Pages-brightgreen?logo=github)](https://4lge.github.io/GlobeLight/)
[![Dokumentation](https://img.shields.io/badge/Doku-Online_lesen-blue?logo=readthedocs)](https://4lge.github.io/GlobeLight/doku.html)
[![Release](https://img.shields.io/github/v/release/4lge/GlobeLight?color=gold&label=Release)](https://github.com/4lge/GlobeLight/releases)
[![Build Status](https://github.com/4lge/GlobeLight/actions/workflows/release.yml/badge.svg)](https://github.com/4lge/GlobeLight/actions/workflows/release.yml)
[![Plattformen](https://img.shields.io/badge/Plattformen-Web%20%7C%20Android%20%7C%20iOS%20%7C%20Linux%20%7C%20Win%20%7C%20macOS-purple)](https://github.com/4lge/GlobeLight/releases)

🚀 **Live-Demo (Web # 🌍 GlobeLight – 3D-Globus für Sonne, Mond, Dämmerung & Finsternisse PWA):** [https://github.io](https://github.io) · 📖 **Online-Dokumentation:** [doku.html](https://github.io)

Interaktive 3D-Globus-Web-App (und Multi-Plattform-App für **Android, Sailfish OS, iOS, Linux, Windows & macOS**) zur Echtzeit-Visualisierung von:

* **Tag-Nacht-Grenze & 5 Dämmerungsstufen:** Geometrische Grenze ($90{,}0^\circ$), Refraktionslinie / echter Sonnenauf- & -untergang ($90{,}833^\circ$), Bürgerliche ($6^\circ$), Nautische ($12^\circ$) und Astronomische Dämmerung ($18^\circ$).
* **Mondphase, Mond-Halbkugel & Horizontalparallaxe:** Korrigierter Mond-Horizontkreis ($89{,}88^\circ$) inklusive additivem Mondlicht zur direkten Darstellung der **mondfreien astronomischen Nacht**.
* **Sonnen- & Mondfinsternisse (`◀ SoFi ▶` / `◀ MoFi ▶`):** Kernschatten-Zentrallinie und Sichtbarkeitsgebiet auf Basis von NASA-JPL-Ephemeriden (`astronomy-engine`), optional gefiltert auf lokale Sichtbarkeit am gesetzten Kegel-Pin.
* **Referenzlinien, Spiralen & Städtelichter:** Äquator, Wendekreise, Polarkreise, 24h-Sonnenspirale, nördliche Tag-Nacht-Spirale inklusive Sprungstelle sowie zuschaltbare NASA-VIIRS-Städtelichter.
* **Standort-Kegel, Sonnenuhr (WOZ) & Zeitraffer:** Freie Standortwahl per Klick, Zonenzeit, Wahre Ortszeit (Sonnenuhr), Tageslänge sowie 24h-Tag- und 365T-Jahres-Zeitraffer.
* **100 % Offline & PWA-fähig:** Alle Erd-Texturen, Geodaten und Berechnungen laufen ohne externe CDN-Abhängigkeiten.

---

## 📦 Fertige Downloads (Releases)

Unter **[Releases](https://github.com)** stehen für jedes `v*`-Release fertige Pakete für alle Plattformen bereit:

* **Web / PWA:** `GlobeLight-web-pwa.zip` (für jeden Webserver oder Unterordner)
* **Android & Sailfish OS (AppSupport):** `GlobeLight-x.y.z.apk`
* **iOS (iPhone / iPad):** `GlobeLight-ios-signed.ipa` / `GlobeLight-ios-unsigned.ipa`
* **Linux Desktop:** `GlobeLight-x.y.z.AppImage` & `globelight_x.y.z_amd64.deb`
* **Windows Desktop:** `GlobeLight-x.y.z.exe` (Portable) & `GlobeLight Setup x.y.z.exe` (Installer)
* **macOS Desktop:** `GlobeLight-x.y.z.dmg` & `GlobeLight-x.y.z-mac.zip`

---

## 🛠️ Lokale Entwicklung & Eigenes Setup

### 1. Projekt klonen & starten
```bash
git clone https://github.com
cd GlobeLight
npm install
npm run dev -- --host
```

### 2. All-in-One Webserver-Installationsskript
Im Ordner `scripts/create-globus.sh` liegt ein eigenständiges Bash-Skript, das auf einem nackten Linux-Server automatisch `nvm`, Node.js LTS, alle Abhängigkeiten sowie die lokalen Erd-Texturen einrichtet und den Produktions-Build (`dist/`) erzeugt:
```bash
chmod +x scripts/create-globus.sh
./scripts/create-globus.sh GlobeLight
```

### 3. Desktop-Builds lokal erzeugen
```bash
npm run electron:dev   # Desktop-App lokal starten
npm run dist:linux     # Linux AppImage & DEB bauen
npm run dist:win       # Windows EXE bauen
npm run dist:mac       # macOS DMG & ZIP bauen
```
