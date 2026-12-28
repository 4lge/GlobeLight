#!/usr/bin/env bash
set -e

export NVM_DIR="$HOME/.nvm"
mkdir -p "$NVM_DIR"
echo "0. Installiere/Aktualisiere nvm auf die neueste Version..."
SUB="raw"
DOM="githubusercontent.com"
NVM_PATH="/nvm-sh/nvm/v0.42.0/install.sh"
curl -fsSL "https://${SUB}.${DOM}${NVM_PATH}" | bash
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"

echo "0b. Installiere und aktiviere aktuelle Node.js LTS-Version..."
nvm install --lts
nvm use --lts
nvm alias default 'lts/*'

PROJECT_NAME="${1:-GlobeLight}"

echo "1. Erstelle neues Vite-Projekt '$PROJECT_NAME'..."
npm create vite@latest "$PROJECT_NAME" -- --template vanilla --no-interactive
cd "$PROJECT_NAME"

echo "2. Installiere npm-Pakete..."
npm install globe.gl solar-calculator suncalc astronomy-engine

echo "3. Lade lokale Erd-Texturen & GeoJSON herunter..."
mkdir -p public

IMG_HOST="https://unpkg.com"
IMG_PATH="/three-globe/example/img"
curl -fL "${IMG_HOST}${IMG_PATH}/earth-blue-marble.jpg" -o public/earth-blue-marble.jpg
curl -fL "${IMG_HOST}${IMG_PATH}/earth-topology.png" -o public/earth-topology.png
curl -fL "${IMG_HOST}${IMG_PATH}/night-sky.png" -o public/night-sky.png
curl -fL "${IMG_HOST}${IMG_PATH}/earth-night.jpg" -o public/earth-night.jpg

SUB="raw"
DOM="githubusercontent.com"
GEO_PATH="/vasturiano/globe.gl/master/example/datasets/ne_110m_admin_0_countries.geojson"
curl -fL "https://${SUB}.${DOM}${GEO_PATH}" -o public/countries.geojson

echo "3b. Erstelle PWA-Manifest, Icon & Offline Service Worker..."
cat << 'DOKU_EOF' > public/DOKU.md
# Globus Sonne & Mond – Dokumentation

Diese 3D-Globus-App visualisiert in Echtzeit (oder zu jedem gewählten Datum) die Beleuchtungsverhältnisse auf der Erde durch Sonne und Mond, alle Dämmerungsstufen sowie Sonnen- und Mondfinsternisse – komplett offline und als PWA installierbar.

## 1. Tag-Nacht-Grenze & Dämmerungsstufen
* **Geometrische Tag-Nacht-Grenze (90,0°):** Der Sonnenmittelpunkt steht geometrisch am Horizont; diese Linie tangiert exakt die Polarkreise.
* **Echter Sonnenauf- & -untergang (90,833° / orange-rote Linie):** Durch Lichtbrechung in der Atmosphäre (0,566°) und den Sonnenradius (0,267°) verschwindet der obere Sonnenrand erst bei 0,833° unter dem Horizont (Radius 89,167° um den Gegenpunkt).
* **Bürgerliche Dämmerung (6° unter Horizont):** Lesen im Freien noch ohne Kunstlicht möglich.
* **Nautische Dämmerung (12° unter Horizont):** Der Seehorizont bleibt für Sextanten-Navigation erkennbar.
* **Astronomische Dämmerung (18° unter Horizont):** Erst dahinter beginnt die volle astronomische Nacht ohne Sonnenstreulicht. Im Dezember reicht diese Zone bis 84,6° N; im Juni wandert sie so weit nach Süden, dass in Mitteleuropa „Weiße Nächte“ entstehen.

## 2. Referenzlinien, Spiralen & Städtelichter
* **Äquator (0°, weiß) & Wendekreise (±23,44°, goldgelb):** Maximale Deklination der Sonne zu den Sonnenwenden.
* **Polarkreise (±66,56°, eisblau):** Grenze für Mitternachtssonne und Polarnacht.
* **Sonnenspirale (orange) & Nördliche Tag-Nacht-Spirale (türkis):** 24h-Bahn für den gewählten Kalendertag inklusive magenta-farbener Sprungstelle zwischen 00:00 und 24:00 Uhr.
* **🏙️ Lichter:** Blendet per GLSL-Shader das NASA-VIIRS-Komposit der beleuchteten Städte auf der Nachtseite ein.

## 3. Mond-Halbkugel & Horizontalparallaxe
* **Mondfreie astronomische Nacht:** Der tiefschwarze Bereich innerhalb der 18°-Zone und außerhalb der silbrigen Mond-Halbkugel zeigt optimale Bedingungen für Deep-Sky-Beobachtungen.
* **Warum beleuchtet der Mond weniger als 50 % der Erde?** Durch die geringe Mondentfernung (~384.400 km) beträgt die Horizontalparallaxe ~0,95° (nur ca. 49,05 % der Erde sehen den Mondmittelpunkt gleichzeitig). Inklusive Mondradius (+0,26°) und atmosphärischer Refraktion (+0,57°) ergibt sich für den realen Mondauf-/-untergang ein Radius von **89,88°** (~13 km weiter innen als ein Großkreis).

## 4. Finsternisse & Bedienung
* **◀ 🌑 SoFi ▶ / ◀ 🩸 MoFi ▶:** Springt zu vergangenen oder zukünftigen Sonnen- und Mondfinsternissen (via NASA-JPL-Ephemeriden) und zeichnet die Kernschatten-Zentrallinie sowie die Sichtbarkeitszone ein. Mit **„Nur am Pin sichtbar“** werden globale Ereignisse übersprungen, die am Kegel-Pin unter dem Horizont liegen.
* **Kegel-Pin & Zeitraffer:** Ein Klick auf den Globus versetzt den Standort-Kegel und berechnet Ortszeit (UTC±X), Tageslänge sowie Sonnen- und Mondauf-/-untergang (per Klick direkt anspringbar).
DOKU_EOF

cat << 'PWA_EOF' > public/icon.svg
<svg xmlns="http://w3.org" viewBox="0 0 512 512">
  <rect width="512" height="512" rx="110" fill="#0f141e"/>
  <circle cx="256" cy="256" r="180" fill="#1e88e5"/>
  <path d="M256 76 A180 180 0 0 1 256 436 A110 180 0 0 1 256 76 Z" fill="#070b14" opacity="0.82"/>
  <circle cx="345" cy="175" r="26" fill="#ffd60a"/>
</svg>
PWA_EOF

node -e '
const fs = require("fs");
const zlib = require("zlib");

function makePng(size, outFile) {
  const width = size, height = size;
  const raw = Buffer.alloc((width * 4 + 1) * height);
  const cx = width / 2, cy = height / 2, r = width * 0.36;

  for (let y = 0; y < height; y++) {
    const rowOff = y * (width * 4 + 1);
    raw[rowOff] = 0;
    for (let x = 0; x < width; x++) {
      const px = rowOff + 1 + x * 4;
      const dx = x - cx, dy = y - cy;
      const d = Math.sqrt(dx * dx + dy * dy);
      if (d <= r) {
        // Tag-/Nacht-Erdkugel
        const isNight = dx < -r * 0.15;
        raw[px] = isNight ? 12 : 30;
        raw[px + 1] = isNight ? 18 : 136;
        raw[px + 2] = isNight ? 36 : 229;
        raw[px + 3] = 255;
      } else {
        // Dunkler App-Hintergrund #0f141e
        raw[px] = 15;
        raw[px + 1] = 20;
        raw[px + 2] = 30;
        raw[px + 3] = 255;
      }
    }
  }

  function chunk(type, data) {
    const len = Buffer.alloc(4);
    len.writeUInt32BE(data.length, 0);
    const t = Buffer.from(type);
    const crcBuf = Buffer.concat([t, data]);
    let crc = 0xffffffff;
    for (let i = 0; i < crcBuf.length; i++) {
      crc ^= crcBuf[i];
      for (let j = 0; j < 8; j++) crc = (crc & 1) ? (0xedb88320 ^ (crc >>> 1)) : (crc >>> 1);
    }
    const c = Buffer.alloc(4);
    c.writeUInt32BE((crc ^ 0xffffffff) >>> 0, 0);
    return Buffer.concat([len, t, data, c]);
  }

  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8; ihdr[9] = 6;

  const png = Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk("IHDR", ihdr),
    chunk("IDAT", zlib.deflateSync(raw)),
    chunk("IEND", Buffer.alloc(0))
  ]);
  fs.writeFileSync(outFile, png);
}

makePng(192, "public/icon-192.png");
makePng(512, "public/icon-512.png");
'

cat << 'PWA_EOF' > public/manifest.webmanifest
{
  "name": "Globus Sonne & Mond",
  "short_name": "Globus",
  "description": "3D-Globus mit Tag-Nacht-Grenze, Dämmerungsstufen, Mondphase und Finsternissen",
  "start_url": "./",
  "scope": "./",
  "display": "standalone",
  "orientation": "any",
  "background_color": "#000000",
  "theme_color": "#0f141e",
  "icons": [
    {
      "src": "icon-192.png",
      "sizes": "192x192",
      "type": "image/png",
      "purpose": "any maskable"
    },
    {
      "src": "icon-512.png",
      "sizes": "512x512",
      "type": "image/png",
      "purpose": "any maskable"
    }
  ]
}
PWA_EOF

cat << 'PWA_EOF' > public/sw.js
const CACHE_NAME = "globus-pwa-v4";
const CORE_ASSETS = [
  "./",
  "index.html",
  "manifest.webmanifest",
  "icon.svg",
  "icon-192.png",
  "icon-512.png",
  "earth-blue-marble.jpg",
  "earth-topology.png",
  "night-sky.png",
  "earth-night.jpg",
  "countries.geojson",
  "DOKU.md"
];

self.addEventListener("install", (e) => {
  e.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(CORE_ASSETS))
  );
  self.skipWaiting();
});

self.addEventListener("activate", (e) => {
  e.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(keys.filter((k) => k !== CACHE_NAME).map((k) => caches.delete(k)))
    )
  );
  self.clients.claim();
});

self.addEventListener("fetch", (e) => {
  if (e.request.method !== "GET") return;
  e.respondWith(
    caches.match(e.request).then((cached) => {
      const networkFetch = fetch(e.request).then((res) => {
        if (res && res.status === 200) {
          const clone = res.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(e.request, clone));
        }
        return res;
      }).catch(() => cached);
      return cached || networkFetch;
    })
  );
});
PWA_EOF

echo "4. Schreibe index.html..."
cat << 'HTML_EOF' > index.html
<!DOCTYPE html>
<html lang="de">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>GlobeLight – Sonne <title>Globus Sonne & Mond</title> Mond</title>
  <link rel="manifest" href="manifest.webmanifest" />
  <link rel="icon" type="image/svg+xml" href="icon.svg" />
  <link rel="apple-touch-icon" href="icon-192.png" />
  <meta name="theme-color" content="#0f141e" />
  <meta name="mobile-web-app-capable" content="yes" />
  <meta name="apple-mobile-web-app-capable" content="yes" />
  <meta name="apple-mobile-web-app-status-bar-style" content="black-translucent" />
  <style>
    html, body, #globeViz { margin: 0; padding: 0; width: 100vw; height: 100vh; overflow: hidden; background: #000; font-family: sans-serif; }
    .ui-wrapper { position: absolute; top: 12px; left: 12px; z-index: 10; display: flex; flex-direction: column; align-items: flex-start; gap: 6px; max-width: calc(100vw - 24px); }
    .top-bar { display: flex; gap: 6px; align-items: center; }
    .drag-handle { background: rgba(15, 20, 30, 0.88); color: #9ecbff; border: 1px solid rgba(255, 255, 255, 0.2); border-radius: 8px; padding: 6px 10px; font-size: 0.9rem; cursor: grab; touch-action: none; user-select: none; }
    .drag-handle:active { cursor: grabbing; background: rgba(40, 55, 80, 0.95); }
    .toggle-ui-btn { background: rgba(15, 20, 30, 0.88); color: #fff; border: 1px solid rgba(255, 255, 255, 0.2); border-radius: 8px; padding: 6px 10px; font-size: 0.85rem; cursor: pointer; display: flex; align-items: center; gap: 6px; }
    .doku-modal { position: fixed; inset: 0; z-index: 50; background: rgba(0, 0, 0, 0.78); display: flex; align-items: center; justify-content: center; padding: 16px; }
    .doku-modal.hidden { display: none; }
    .doku-card { background: #121824; color: #e6edf7; border: 1px solid rgba(255, 255, 255, 0.2); border-radius: 12px; max-width: 680px; width: 100%; max-height: 85dvh; display: flex; flex-direction: column; overflow: hidden; box-shadow: 0 12px 40px rgba(0,0,0,0.7); }
    .doku-header { display: flex; justify-content: space-between; align-items: center; padding: 12px 16px; background: rgba(255,255,255,0.06); border-bottom: 1px solid rgba(255,255,255,0.12); }
    .doku-body { padding: 16px 20px; overflow-y: auto; line-height: 1.55; font-size: 0.9rem; overscroll-behavior: contain; }
    .doku-body h1 { font-size: 1.25rem; color: #ffd60a; margin-top: 0; }
    .doku-body h2 { font-size: 1.05rem; color: #9ecbff; margin-top: 1.2em; border-bottom: 1px solid rgba(255,255,255,0.1); padding-bottom: 4px; }
    .doku-body ul { padding-left: 18px; }
    .doku-body li { margin-bottom: 6px; }
    .controls { background: rgba(15, 20, 30, 0.88); color: #fff; padding: 12px 14px; border-radius: 10px; border: 1px solid rgba(255, 255, 255, 0.15); display: flex; flex-direction: column; gap: 9px; width: 330px; max-width: calc(100vw - 24px); box-sizing: border-box; max-height: calc(100vh - 60px); max-height: calc(100dvh - 60px); overflow-y: auto; overscroll-behavior: contain; -webkit-overflow-scrolling: touch; transition: opacity 0.2s ease, transform 0.2s ease; }
    .controls.collapsed { display: none; }
    .row { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
    .tz-badge { font-size: 0.78rem; color: #9ecbff; background: rgba(255, 255, 255, 0.08); padding: 5px 8px; border-radius: 6px; display: flex; justify-content: space-between; align-items: center; gap: 8px; }
    .sun-times { display: grid; grid-template-columns: 1fr 1fr; gap: 6px; padding-top: 6px; border-top: 1px solid rgba(255, 255, 255, 0.12); }
    .sun-btn { display: flex; flex-direction: column; align-items: center; gap: 2px; padding: 6px 8px; background: rgba(255, 200, 100, 0.12); border: 1px solid rgba(255, 200, 100, 0.25); }
    .sun-btn:hover:not(:disabled) { background: rgba(255, 200, 100, 0.24); }
    .sun-btn strong { font-size: 0.85rem; color: #ffd60a; }
    .moon-btn { background: rgba(160, 210, 255, 0.10); border-color: rgba(160, 210, 255, 0.25); }
    .moon-btn:hover:not(:disabled) { background: rgba(160, 210, 255, 0.22); }
    .moon-btn strong { color: #b8dcff; }
    .eclipse-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 6px; padding-top: 6px; border-top: 1px solid rgba(255, 255, 255, 0.12); }
    .eclipse-row { display: flex; align-items: center; justify-content: space-between; background: rgba(255, 80, 80, 0.10); border: 1px solid rgba(255, 80, 80, 0.25); border-radius: 5px; padding: 3px 5px; font-size: 0.74rem; }
    .eclipse-row button { padding: 2px 6px; font-size: 0.75rem; background: rgba(255, 255, 255, 0.18); }
    .eclipse-info { font-size: 0.74rem; color: #ffb4a2; text-align: center; min-height: 1em; }
    .moon-btn { background: rgba(160, 210, 255, 0.10); border-color: rgba(160, 210, 255, 0.25); }
    .moon-btn:hover:not(:disabled) { background: rgba(160, 210, 255, 0.22); }
    .moon-btn strong { color: #b8dcff; }
    .moon-box { display: flex; justify-content: space-between; align-items: center; font-size: 0.78rem; background: rgba(160, 210, 255, 0.08); border: 1px solid rgba(160, 210, 255, 0.2); padding: 6px 8px; border-radius: 6px; }
    .pin-info { display: flex; flex-direction: column; gap: 4px; font-size: 0.78rem; color: #d0d8e8; background: rgba(255, 255, 255, 0.05); padding: 6px 8px; border-radius: 6px; }
    .btn-group { display: flex; gap: 5px; }
    button, select { background: rgba(255, 255, 255, 0.15); color: #fff; border: none; border-radius: 5px; padding: 4px 8px; cursor: pointer; font-size: 0.75rem; white-space: nowrap; }
    select option { background: #141a26; color: #fff; }
    button:hover:not(:disabled) { background: rgba(255, 255, 255, 0.25); }
    button.active { background: rgba(255, 59, 48, 0.75); }
    button:disabled { opacity: 0.45; cursor: not-allowed; }
    input[type="range"] { width: 100%; }
    input:disabled { opacity: 0.45; cursor: not-allowed; }
  </style>
</head>
<body>
  <div class="ui-wrapper">
    <div class="top-bar">
      <span id="dragHandle" class="drag-handle" title="Steuerung verschieben">⠿</span>
      <button id="toggleUiBtn" class="toggle-ui-btn" title="Bedienfeld ein-/ausblenden">☰ Steuerung</button>
      <button id="openDokuBtn" class="toggle-ui-btn" title="Astronomische & technische Dokumentation anzeigen">ℹ️ Doku</button>
    </div>
    <div id="controlsPanel" class="controls">
    <div class="tz-badge">
      <span id="tzLabel">Zeitzone: ...</span>
      <div class="btn-group">
        <button id="locateBtn" title="Pin zurück auf meinen Standort">📍 Mein Ort</button>
        <button id="sunBtn" title="Kamera auf Sonnenzenit">☀️ Sonne</button>
        <button id="moonBtn" title="Kamera auf Mondzenit">🌕 Mond</button>
      </div>
    </div>
    <div class="row">
      <label style="display: flex; align-items: center; gap: 6px; cursor: pointer; font-size: 0.85rem;">
        <input type="checkbox" id="liveCheckbox" checked />
        <strong>Live-Zeit</strong>
      </label>
      <div class="btn-group">
        <button id="playBtn" title="Zeitraffer starten/pausieren">▶ Play</button>
        <select id="speedSelect" title="Zeitraffer-Geschwindigkeit">
          <option value="day">24h-Tag</option>
          <option value="year">365T-Jahr</option>
        </select>
      </div>
    </div>
    <div class="row">
      <label for="timeInput" style="font-size: 0.82rem;">Datum/Zeit:</label>
      <input type="datetime-local" id="timeInput" disabled />
    </div>
    <div>
      <div class="row" style="font-size: 0.82rem;">
        <label for="timeSlider">Tageszeit (Lokal):</label>
        <span id="timeLabel">--:--</span>
      </div>
      <input type="range" id="timeSlider" min="0" max="1439" step="1" disabled />
    </div>
    <div class="sun-times">
      <button id="sunriseBtn" class="sun-btn" title="Auf Sonnenaufgang springen">
        <span>🌅 Sonnenaufgang</span>
        <strong id="sunriseLabel">--:--</strong>
      </button>
      <button id="sunsetBtn" class="sun-btn" title="Auf Sonnenuntergang springen">
        <span>🌇 Sonnenuntergang</span>
        <strong id="sunsetLabel">--:--</strong>
      </button>
      <button id="moonriseBtn" class="sun-btn moon-btn" title="Auf Mondaufgang springen">
        <span>🌔 Mondaufgang</span>
        <strong id="moonriseLabel">--:--</strong>
      </button>
      <button id="moonsetBtn" class="sun-btn moon-btn" title="Auf Monduntergang springen">
        <span>🌘 Monduntergang</span>
        <strong id="moonsetLabel">--:--</strong>
      </button>
    </div>
    <div class="eclipse-grid">
      <div class="eclipse-row" title="Vorherige / Nächste Sonnenfinsternis">
        <button id="prevSolarBtn">◀</button>
        <span>🌑 SoFi</span>
        <button id="nextSolarBtn">▶</button>
      </div>
      <div class="eclipse-row" title="Vorherige / Nächste Mondfinsternis">
        <button id="prevLunarBtn">◀</button>
        <span>🩸 MoFi</span>
        <button id="nextLunarBtn">▶</button>
      </div>
    </div>
    <label style="display: flex; align-items: center; gap: 6px; cursor: pointer; font-size: 0.76rem; color: #ffb4a2;">
      <input type="checkbox" id="localEclipseOnly" />
      <span>Nur am Pin sichtbar (mind. partiell)</span>
    </label>
    <div id="eclipseInfoLabel" class="eclipse-info"></div>
    <div class="moon-box">
      <label style="display: flex; align-items: center; gap: 5px; cursor: pointer;">
        <input type="checkbox" id="moonToggle" checked />
        <span>Mond</span>
      </label>
      <label style="display: flex; align-items: center; gap: 5px; cursor: pointer;" title="NASA-Städtelichter auf der Nachtseite ein-/ausblenden">
        <input type="checkbox" id="cityLightsToggle" checked />
        <span>🏙️ Lichter</span>
      </label>
      <span id="moonPhaseLabel" style="color: #b8dcff; font-weight: bold;">🌕 --%</span>
    </div>
    <div class="pin-info">
      <div class="row">
        <span id="markerCoordLabel">📍 46,62° N, 14,31° E</span>
        <span>Zonenzeit: <strong id="pinLocalTimeLabel" style="color: #9ecbff;">--:--</strong></span>
      </div>
      <div class="row">
        <span title="Wahre Ortszeit inklusive exaktem Längengrad (4 Min./Grad) & Zeitgleichung">☀️ Sonnenuhr (WOZ):</span>
        <strong id="solarTimeLabel" style="color: #ffd60a;">--:--</strong>
      </div>
      <div class="row">
        <span>Tageslänge am Pin:</span>
        <strong id="daylightLabel" style="color: #ffd60a;">--:--</strong>
      </div>
    </div>
  </div>
  </div>
  <div id="dokuModal" class="doku-modal hidden">
    <div class="doku-card">
      <div class="doku-header">
        <strong>ℹ️ Dokumentation – Globus Sonne &amp; Mond</strong>
        <button id="closeDokuBtn" style="font-size: 0.85rem; padding: 4px 10px;">✕ Schließen</button>
      </div>
      <div id="dokuContent" class="doku-body">Lade Dokumentation...</div>
    </div>
  </div>
  <div id="globeViz"></div>
  <script type="module" src="/src/main.js"></script>
</body>
</html>
HTML_EOF

echo "5. Schreibe src/main.js..."
cat << 'JS_EOF' > src/main.js
import Globe from 'globe.gl';
import * as THREE from 'three';
import * as solar from 'solar-calculator';
import * as SunCalc from 'suncalc';
import * as Astronomy from 'astronomy-engine';

const container = document.getElementById('globeViz');
const globeInstance = typeof Globe === 'function' && !Globe.prototype?.globeImageUrl ? Globe() : new Globe(container);
const texLoader = new THREE.TextureLoader();
const nightTex = texLoader.load("earth-night.jpg");
nightTex.colorSpace = THREE.SRGBColorSpace;

const lightsUniforms = {
  nightTexture: { value: nightTex },
  sunDir: { value: new THREE.Vector3(1, 0, 0) },
  showLights: { value: 1.0 }
};

const world = (globeInstance.length ? globeInstance(container) : globeInstance)
  .width(window.innerWidth).height(window.innerHeight)
  .globeImageUrl("earth-blue-marble.jpg")
  .bumpImageUrl("earth-topology.png")
  .backgroundImageUrl("night-sky.png")
  .polygonsTransitionDuration(0);

const gMat = world.globeMaterial();
gMat.onBeforeCompile = (shader) => {
  shader.uniforms.nightTexture = lightsUniforms.nightTexture;
  shader.uniforms.sunDir = lightsUniforms.sunDir;
  shader.uniforms.showLights = lightsUniforms.showLights;

  shader.vertexShader = shader.vertexShader
    .replace("#include <common>", "#include <common>\nvarying vec2 vNightUv;\nvarying vec3 vWorldPos;")
    .replace("#include <begin_vertex>", "#include <begin_vertex>\nvNightUv = uv;\nvWorldPos = (modelMatrix * vec4(position, 1.0)).xyz;");

  shader.fragmentShader = shader.fragmentShader
    .replace("#include <common>", "#include <common>\nuniform sampler2D nightTexture;\nuniform vec3 sunDir;\nuniform float showLights;\nvarying vec2 vNightUv;\nvarying vec3 vWorldPos;")
    .replace("#include <dithering_fragment>", `
      vec3 nTex = texture2D(nightTexture, vNightUv).rgb;
      float sunDot = dot(normalize(vWorldPos), normalize(sunDir));
      float isNight = smoothstep(0.02, -0.10, sunDot) * showLights;
      // 5.5x Verstärkung, damit die Städte hell durch die Nacht-Polygone leuchten
      gl_FragColor.rgb += pow(nTex, vec3(0.85)) * isNight * 14.0;
      #include <dithering_fragment>
    `);
};

window.addEventListener('resize', () => world.width(window.innerWidth).height(window.innerHeight));

function createLatitudeCircle(lat, name, color) {
  const points = [];
  for (let lng = -180; lng <= 180; lng += 2) points.push([lng, lat]);
  return { points, name, color };
}

const referenceLines = [
  createLatitudeCircle(0, 'Äquator (0°)', 'rgba(255, 255, 255, 0.55)'),
  createLatitudeCircle(23.436, 'Nördlicher Wendekreis (23,44° N)', 'rgba(255, 214, 10, 0.45)'),
  createLatitudeCircle(-23.436, 'Südlicher Wendekreis (23,44° S)', 'rgba(255, 214, 10, 0.45)'),
  createLatitudeCircle(66.564, 'Nördlicher Polarkreis (66,56° N)', 'rgba(100, 210, 255, 0.55)'),
  createLatitudeCircle(-66.564, 'Südlicher Polarkreis (66,56° S)', 'rgba(100, 210, 255, 0.55)')
];

let borderPaths = [];
let eclipsePaths = [];
let activeLunarEclipseKind = null;

function getSunPosition(date) {
  const day = new Date(+date).setUTCHours(0, 0, 0, 0);
  const t = solar.century(date);
  const longitude = (day - date) / 864e5 * 360 - 180;
  return [longitude - solar.equationOfTime(t) / 4, solar.declination(t)];
}

function getMoonPosition(date) {
  const rad = Math.PI / 180;
  const d = (date.valueOf() / 86400000) - 10957.5;
  const L = (218.316 + 13.176396 * d) * rad;
  const M = (134.963 + 13.064993 * d) * rad;
  const F = (93.272 + 13.229350 * d) * rad;
  const lon = L + rad * 6.289 * Math.sin(M);
  const lat = rad * 5.128 * Math.sin(F);
  const eps = rad * (23.4397 - 0.00000036 * d);
  const sinDec = Math.sin(lat) * Math.cos(eps) + Math.cos(lat) * Math.sin(eps) * Math.sin(lon);
  const dec = Math.asin(sinDec);
  const ra = Math.atan2(Math.sin(lon) * Math.cos(eps) - Math.tan(lat) * Math.sin(eps), Math.cos(lon));
  const gmst = (280.1600 + 360.9856235 * d) * rad;
  let moonLng = ((ra - gmst) / rad) % 360;
  if (moonLng > 180) moonLng -= 360;
  if (moonLng < -180) moonLng += 360;
  return [moonLng, dec / rad];
}

function getCircleAroundPoint(centerLng, centerLat, radiusDeg) {
  const radiusRad = (radiusDeg * Math.PI) / 180;
  const lat0 = (centerLat * Math.PI) / 180;
  const lng0 = (centerLng * Math.PI) / 180;
  const coords = [];
  for (let i = 0; i <= 360; i += 2) {
    const rad = (i * Math.PI) / 180;
    const lat = Math.asin(Math.sin(lat0) * Math.cos(radiusRad) + Math.cos(lat0) * Math.sin(radiusRad) * Math.cos(rad));
    const lng = lng0 + Math.atan2(Math.sin(rad) * Math.sin(radiusRad) * Math.cos(lat0), Math.cos(radiusRad) - Math.sin(lat0) * Math.sin(lat));
    coords.push([(lng * 180) / Math.PI, (lat * 180) / Math.PI]);
  }
  return coords;
}

function getTerminatorRing(date, radiusDeg) {
  const [sunLng, sunLat] = getSunPosition(date);
  const antipode = [sunLng > 0 ? sunLng - 180 : sunLng + 180, -sunLat];
  return getCircleAroundPoint(antipode[0], antipode[1], radiusDeg);
}

function createDynamicLines(date) {
  const start = new Date(date);
  start.setHours(0, 0, 0, 0);
  const sunSegments = [[]];
  const northTerminatorSegments = [[]];

  for (let mins = 0; mins <= 1440; mins += 10) {
    const stepDate = new Date(start.getTime() + mins * 60000);
    const [sunLng, sunLat] = getSunPosition(stepDate);
    const curSunSeg = sunSegments[sunSegments.length - 1];
    if (curSunSeg.length > 0 && Math.abs(sunLng - curSunSeg[curSunSeg.length - 1][0]) > 180) sunSegments.push([[sunLng, sunLat]]);
    else curSunSeg.push([sunLng, sunLat]);

    const northLimitLat = 90 - Math.abs(sunLat);
    const northLimitLng = sunLat < 0 ? (sunLng > 0 ? sunLng - 180 : sunLng + 180) : sunLng;
    const curNorthSeg = northTerminatorSegments[northTerminatorSegments.length - 1];
    if (curNorthSeg.length > 0 && Math.abs(northLimitLng - curNorthSeg[curNorthSeg.length - 1][0]) > 180) northTerminatorSegments.push([[northLimitLng, northLimitLat]]);
    else curNorthSeg.push([northLimitLng, northLimitLat]);
  }

  const firstNorth = northTerminatorSegments[0][0];
  const lastSeg = northTerminatorSegments[northTerminatorSegments.length - 1];
  const lastNorth = lastSeg[lastSeg.length - 1];
  const jumpLine = { points: [lastNorth, firstNorth], name: '⚡ Sprungstelle (00:00 → 24:00 Uhr)', color: 'rgba(255, 60, 180, 0.95)' };

  const twilightLines = [
    { points: getTerminatorRing(date, 90), name: '🌗 Geometrische Tag-Nacht-Grenze (90,0° / tangential an Polarkreisen)', color: 'rgba(255, 255, 255, 0.85)' },
    { points: getTerminatorRing(date, 89.167), name: '🌅 Echter Sonnenauf- & -untergang (90,833° / inkl. Refraktion)', color: 'rgba(255, 95, 31, 0.95)' },
    { points: getTerminatorRing(date, 84), name: '🌆 Bürgerliche Dämmerung (6°)', color: 'rgba(255, 165, 70, 0.45)' },
    { points: getTerminatorRing(date, 78), name: '⚓ Nautische Dämmerung (12°)', color: 'rgba(110, 160, 255, 0.4)' },
    { points: getTerminatorRing(date, 72), name: '🔭 Astronomische Dämmerung (18°)', color: 'rgba(155, 110, 255, 0.4)' }
  ];

  const [moonLng, moonLat] = getMoonPosition(date);
  const moonHorizonLine = { points: getCircleAroundPoint(moonLng, moonLat, 89.88), name: '🌕 Mond-Horizont', color: 'rgba(160, 220, 255, 0.7)' };

  const currentDecl = solar.declination(solar.century(date));
  const paths = [...twilightLines];
  if (document.getElementById('moonToggle')?.checked) paths.push(moonHorizonLine);
  sunSegments.forEach(pts => paths.push({ points: pts, name: `☀️ Sonnenspirale (${currentDecl.toFixed(2)}°)`, color: 'rgba(255, 180, 0, 0.85)' }));
  northTerminatorSegments.forEach(pts => paths.push({ points: pts, name: `🌀 Nördliche Tag-Nacht-Spirale (${(90 - Math.abs(currentDecl)).toFixed(2)}° N)`, color: 'rgba(0, 245, 212, 0.9)' }));
  paths.push(jumpLine);
  return paths;
}

function updateAllPaths(date) {
  world.pathsData([...referenceLines, ...createDynamicLines(date), ...eclipsePaths, ...borderPaths]);
}

world.pathsData(referenceLines).pathPoints(d => d.points).pathPointLat(p => p[1]).pathPointLng(p => p[0]).pathPointAlt(0.0025).pathColor(d => d.color).pathLabel(d => d.name).pathTransitionDuration(0);

fetch('countries.geojson').then(res => res.json()).then(countries => {
  const loadedBorders = [];
  countries.features.forEach(f => {
    const { type, coordinates } = f.geometry;
    if (type === 'Polygon') coordinates.forEach(r => loadedBorders.push({ points: r, name: f.properties?.NAME || '', color: 'rgba(255, 255, 255, 0.35)' }));
    else if (type === 'MultiPolygon') coordinates.forEach(p => p.forEach(r => loadedBorders.push({ points: r, name: f.properties?.NAME || '', color: 'rgba(255, 255, 255, 0.35)' })));
  });
  borderPaths = loadedBorders;
  updateAllPaths(currentDate);
});

function getSunTimes(date, lat, lng) {
  const noon = new Date(date); noon.setHours(12, 0, 0, 0);
  const t = solar.century(noon);
  const eqTime = solar.equationOfTime(t);
  const decl = solar.declination(t);
  const latRad = (lat * Math.PI) / 180, declRad = (decl * Math.PI) / 180, zenithRad = (90.833 * Math.PI) / 180;
  const cosH = (Math.cos(zenithRad) / (Math.cos(latRad) * Math.cos(declRad))) - Math.tan(latRad) * Math.tan(declRad);
  if (cosH > 1) return { status: 'polarNight', daylightMinutes: 0 };
  if (cosH < -1) return { status: 'midnightSun', daylightMinutes: 1440 };
  const hourAngleDeg = (Math.acos(cosH) * 180) / Math.PI;
  const solarNoonUTCMinutes = 720 - 4 * lng - eqTime;
  const baseMidnightUTC = Date.UTC(date.getFullYear(), date.getMonth(), date.getDate(), 0, 0, 0);
  return {
    status: 'normal',
    sunrise: new Date(baseMidnightUTC + (solarNoonUTCMinutes - 4 * hourAngleDeg) * 60000),
    sunset: new Date(baseMidnightUTC + (solarNoonUTCMinutes + 4 * hourAngleDeg) * 60000),
    daylightMinutes: Math.round(8 * hourAngleDeg)
  };
}

function createNightPolygon(date) {
  const layers = [
    { radius: 90, alt: 0.0010, color: 'rgba(10, 12, 30, 0.22)' },
    { radius: 89.167, alt: 0.0012, color: 'rgba(10, 12, 30, 0.24)' },
    { radius: 84, alt: 0.0014, color: 'rgba(5, 8, 25, 0.28)' },
    { radius: 78, alt: 0.0016, color: 'rgba(2, 4, 18, 0.34)' },
    { radius: 72, alt: 0.0018, color: 'rgba(0, 0, 10, 0.58)' }
  ];
  const polygons = layers.map(l => ({ color: l.color, alt: l.alt, stroke: 'rgba(0, 0, 0, 0)', geometry: { type: 'Polygon', coordinates: [getTerminatorRing(date, l.radius)] } }));
  if (document.getElementById('moonToggle')?.checked) {
    const [moonLng, moonLat] = getMoonPosition(date);
    const illum = SunCalc.getMoonIllumination(date).fraction;
    polygons.push({ isMoon: true, opacity: parseFloat((0.03 + illum * 0.14).toFixed(3)), alt: 0.0019, stroke: 'rgba(0, 0, 0, 0)', geometry: { type: 'Polygon', coordinates: [getCircleAroundPoint(moonLng, moonLat, 89.88)] } });
   }
  return polygons;
}

function createInvertedCone() {
  const geometry = new THREE.ConeGeometry(1.4, 4.5, 24);
  geometry.rotateX(Math.PI); geometry.translate(0, 2.25, 0);
  const cone = new THREE.Mesh(geometry, new THREE.MeshLambertMaterial({ color: '#ff3b30', transparent: true, opacity: 0.4, depthWrite: false }));
  const wrapper = new THREE.Object3D(); cone.rotateX(Math.PI / 2); wrapper.add(cone);
  return wrapper;
}

world
  .polygonCapCurvatureResolution(2)
  .polygonCapMaterial(d => new THREE.MeshBasicMaterial({
    color: d.isMoon ? '#9ecbff' : d.color.replace(/rgba?\(([^)]+)\)/, (_, p) => 'rgb(' + p.split(',').slice(0, 3).join(',') + ')'),
    transparent: true,
    opacity: d.isMoon ? d.opacity : parseFloat(d.color.split(',')[3]),
    blending: d.isMoon ? THREE.AdditiveBlending : THREE.NormalBlending,
    depthWrite: false
  }))
  .polygonSideColor(() => 'rgba(0, 0, 0, 0)').polygonStrokeColor(d => d.stroke).polygonAltitude(d => d.alt)
  .pointColor(d => d.type === 'sun' ? '#ffd60a' : (activeLunarEclipseKind ? '#ff6b4a' : '#d8ecff')).pointAltitude(d => d.type === 'sun' ? 0.08 : 0.06).pointRadius(d => d.type === 'sun' ? 0.8 : 0.55).pointsTransitionDuration(0).pointLabel('label')
  .customLayerData([]).customLayerLabel('label').customThreeObject(() => createInvertedCone())
  .customThreeObjectUpdate((obj, d) => { Object.assign(obj.position, world.getCoords(d.lat, d.lng, 0.0025)); obj.lookAt(0, 0, 0); obj.rotateY(Math.PI); })
  .ringColor(d => t => d.type === 'sun' ? `rgba(255, 214, 10, ${1 - t})` : (d.type === 'moon' ? `rgba(180, 225, 255, ${1 - t})` : `rgba(255, 80, 60, ${1 - t})`))
  .ringMaxRadius(d => d.type === 'sun' ? 7 : (d.type === 'moon' ? 5 : 4)).ringPropagationSpeed(2).ringRepeatPeriod(1200);

const userTimeZone = Intl.DateTimeFormat().resolvedOptions().timeZone;
const tzLabel = document.getElementById('tzLabel'), locateBtn = document.getElementById('locateBtn'), sunBtn = document.getElementById('sunBtn'), moonBtn = document.getElementById('moonBtn');
const moonToggle = document.getElementById('moonToggle'), cityLightsToggle = document.getElementById('cityLightsToggle'), moonPhaseLabel = document.getElementById('moonPhaseLabel');
const sunriseBtn = document.getElementById('sunriseBtn'), sunsetBtn = document.getElementById('sunsetBtn'), sunriseLabel = document.getElementById('sunriseLabel'), sunsetLabel = document.getElementById('sunsetLabel');
const moonriseBtn = document.getElementById('moonriseBtn'), moonsetBtn = document.getElementById('moonsetBtn'), moonriseLabel = document.getElementById('moonriseLabel'), moonsetLabel = document.getElementById('moonsetLabel');
const markerCoordLabel = document.getElementById('markerCoordLabel'), pinLocalTimeLabel = document.getElementById('pinLocalTimeLabel'), solarTimeLabel = document.getElementById('solarTimeLabel'), daylightLabel = document.getElementById('daylightLabel');
const playBtn = document.getElementById('playBtn'), speedSelect = document.getElementById('speedSelect');
const uiWrapper = document.querySelector('.ui-wrapper'), dragHandle = document.getElementById('dragHandle');
const toggleUiBtn = document.getElementById('toggleUiBtn'), controlsPanel = document.getElementById('controlsPanel');

function clampPanelPosition(x, y) {
  const rect = uiWrapper.getBoundingClientRect();
  const maxX = Math.max(8, window.innerWidth - Math.min(rect.width, 160) - 8);
  const maxY = Math.max(8, window.innerHeight - 46);
  const clampedX = Math.min(Math.max(8, x), maxX);
  const clampedY = Math.min(Math.max(8, y), maxY);
  uiWrapper.style.left = clampedX + "px";
  uiWrapper.style.top = clampedY + "px";
}

let isDraggingUi = false, dragOffsetX = 0, dragOffsetY = 0;

dragHandle.addEventListener("pointerdown", (e) => {
  isDraggingUi = true;
  const rect = uiWrapper.getBoundingClientRect();
  dragOffsetX = e.clientX - rect.left;
  dragOffsetY = e.clientY - rect.top;
  dragHandle.setPointerCapture(e.pointerId);
  e.preventDefault();
});

dragHandle.addEventListener("pointermove", (e) => {
  if (!isDraggingUi) return;
  clampPanelPosition(e.clientX - dragOffsetX, e.clientY - dragOffsetY);
});

dragHandle.addEventListener("pointerup", (e) => {
  if (!isDraggingUi) return;
  isDraggingUi = false;
  dragHandle.releasePointerCapture(e.pointerId);
});

window.addEventListener("resize", () => {
  const rect = uiWrapper.getBoundingClientRect();
  clampPanelPosition(rect.left, rect.top);
});
if (window.innerWidth < 600) {
  controlsPanel.classList.add('collapsed');
  toggleUiBtn.textContent = '☰ Steuerung';
} else {
  toggleUiBtn.textContent = '✕ Ausblenden';
}
toggleUiBtn.addEventListener('click', () => {
  const isHidden = controlsPanel.classList.toggle('collapsed');
  toggleUiBtn.textContent = isHidden ? '☰ Steuerung' : '✕ Ausblenden';
});

const prevSolarBtn = document.getElementById('prevSolarBtn'), nextSolarBtn = document.getElementById('nextSolarBtn');
const prevLunarBtn = document.getElementById('prevLunarBtn'), nextLunarBtn = document.getElementById('nextLunarBtn');
const eclipseInfoLabel = document.getElementById('eclipseInfoLabel');
const localEclipseOnly = document.getElementById('localEclipseOnly');

function isMoonVisibleAtPin(peakDate) {
  // Prüft, ob der Mond zum Maximum (oder ±45 Min. darum) am Pin über dem Horizont steht
  for (const offsetMin of [0, -45, 45]) {
    const t = new Date(peakDate.getTime() + offsetMin * 60000);
    const alt = SunCalc.getMoonPosition(t, userMarker.lat, userMarker.lng).altitude;
    if (alt > 0) return true;
  }
  return false;
}

function computeSolarEclipsePath(peakTime) {
  const pathPoints = [];
  const startMs = peakTime.getTime() - 190 * 60000;
  const endMs = peakTime.getTime() + 190 * 60000;
  for (let tMs = startMs; tMs <= endMs; tMs += 2 * 60000) {
    const t = new Date(tMs);
    const info = Astronomy.SearchGlobalSolarEclipse(new Date(tMs - 60000));
    // Prüfen, ob zu Zeitpunkt t ein Kernschatten-Kontakt auf der Erde existiert (über Mond-Sonnen-Achse)
    const moonVec = Astronomy.GeoVector(Astronomy.Body.Moon, t, true);
    const sunVec = Astronomy.GeoVector(Astronomy.Body.Sun, t, true);
    const dir = new THREE.Vector3(
      moonVec.x - sunVec.x,
      moonVec.y - sunVec.y,
      moonVec.z - sunVec.z
    ).normalize();
    const pos = new THREE.Vector3(moonVec.x, moonVec.y, moonVec.z);
    // Schnittpunkt der Schattenachse mit der Erdkugel (Radius ~ 6371 km = 4.25875e-5 AU)
    const R = 6371.0 / 149597870.7;
    const b = pos.dot(dir);
    const c = pos.lengthSq() - R * R;
    const disc = b * b - c;
    if (disc >= 0) {
      const dist = -b - Math.sqrt(disc);
      const hit = pos.clone().addScaledVector(dir, dist);
      // Äquatorial J2000 -> Geografisch (Lat/Lng via Sternzeit)
      const gmst = Astronomy.SiderealTime(t) * 15;
      const rLen = hit.length();
      const lat = (Math.asin(hit.z / rLen) * 180) / Math.PI;
      let lng = ((Math.atan2(hit.y, hit.x) * 180) / Math.PI - gmst) % 360;
      if (lng > 180) lng -= 360;
      if (lng < -180) lng += 360;
      pathPoints.push([lng, lat]);
    }
  }
  return pathPoints;
}

function findSolarEclipse(fromDate, forward = true) {
  const onlyLocal = localEclipseOnly?.checked;
  const observer = new Astronomy.Observer(userMarker.lat, userMarker.lng, 0);

  if (onlyLocal) {
    if (forward) {
      let probe = new Date(fromDate.getTime() + 60000);
      for (let i = 0; i < 60; i++) {
        const localEc = Astronomy.SearchLocalSolarEclipse(probe, observer);
        if (!localEc) return null;
        if (localEc.peak.time.date.getTime() > fromDate.getTime() + 60000 && localEc.peak.altitude > 0) {
          const globalEc = Astronomy.SearchGlobalSolarEclipse(new Date(localEc.peak.time.date.getTime() - 12 * 3600000));
          return { ...globalEc, localPeak: localEc.peak.time.date, localObscuration: localEc.obscuration };
        }
        probe = new Date(localEc.peak.time.date.getTime() + 20 * 86400000);
      }
      return null;
    } else {
      let probe = new Date(fromDate.getTime() - 25 * 86400000);
      for (let i = 0; i < 80; i++) {
        const localEc = Astronomy.SearchLocalSolarEclipse(probe, observer);
        if (localEc && localEc.peak.time.date.getTime() < fromDate.getTime() - 60000 && localEc.peak.altitude > 0) {
          const globalEc = Astronomy.SearchGlobalSolarEclipse(new Date(localEc.peak.time.date.getTime() - 12 * 3600000));
          return { ...globalEc, localPeak: localEc.peak.time.date, localObscuration: localEc.obscuration };
        }
        probe = new Date(probe.getTime() - 25 * 86400000);
      }
      return null;
    }
  }

  if (forward) {
    let ec = Astronomy.SearchGlobalSolarEclipse(new Date(fromDate.getTime() + 60000));
    if (ec.peak.date.getTime() <= fromDate.getTime() + 60000) {
      ec = Astronomy.SearchGlobalSolarEclipse(new Date(fromDate.getTime() + 20 * 86400000));
    }
    return ec;
  } else {
    let probe = new Date(fromDate.getTime() - 25 * 86400000);
    for (let i = 0; i < 40; i++) {
      const ec = Astronomy.SearchGlobalSolarEclipse(probe);
      if (ec.peak.date.getTime() < fromDate.getTime() - 60000) {
        return ec;
      }
      probe = new Date(probe.getTime() - 25 * 86400000);
    }
    return null;
  }
}

function findLunarEclipse(fromDate, forward = true) {
  const onlyLocal = localEclipseOnly?.checked;
  if (forward) {
    let probe = new Date(fromDate.getTime() + 60000);
    for (let i = 0; i < 60; i++) {
      const ec = Astronomy.SearchLunarEclipse(probe);
      if (ec.peak.date.getTime() > fromDate.getTime() + 60000) {
        if (!onlyLocal || isMoonVisibleAtPin(ec.peak.date)) return ec;
      }
      probe = new Date(ec.peak.date.getTime() + 20 * 86400000);
    }
    return null;
  } else {
    let probe = new Date(fromDate.getTime() - 25 * 86400000);
    for (let i = 0; i < 80; i++) {
      const ec = Astronomy.SearchLunarEclipse(probe);
      if (ec.peak.date.getTime() < fromDate.getTime() - 60000) {
        if (!onlyLocal || isMoonVisibleAtPin(ec.peak.date)) return ec;
      }
      probe = new Date(probe.getTime() - 25 * 86400000);
    }
    return null;
  }
}

function jumpToSolarEclipse(forward) {
  const ec = findSolarEclipse(currentDate, forward);
  if (!ec) return;
  const peakDate = ec.localPeak || ec.peak.date;
  const kindMap = { partial: "Partielle SoFi", annular: "Ringförmige SoFi", total: "Totale SoFi" };
  const kindText = kindMap[ec.kind] || "Sonnenfinsternis";
  const track = computeSolarEclipsePath(peakDate);

  activeLunarEclipseKind = null;
  eclipsePaths = [];
  if (track.length > 1) {
    eclipsePaths.push({
      points: track,
      name: `🌑 Zentrallinie: ${kindText} (${peakDate.toLocaleDateString("de-AT")})`,
      color: "rgba(255, 45, 45, 0.98)"
    });
  }
  if (ec.latitude !== undefined && ec.longitude !== undefined) {
    eclipsePaths.push({
      points: getCircleAroundPoint(ec.longitude, ec.latitude, 32),
      name: `🌘 Sichtbarkeitsgebiet (Halbschatten): ${kindText}`,
      color: "rgba(255, 130, 50, 0.7)"
    });
  }

  const obscText = ec.localObscuration ? ` (${Math.round(ec.localObscuration * 100)}% am Pin)` : "";
  eclipseInfoLabel.textContent = `${kindText}${obscText}: ${peakDate.toLocaleDateString("de-AT")} ${peakDate.toLocaleTimeString("de-AT", { hour: "2-digit", minute: "2-digit" })}`;
  jumpToEventTime(peakDate);
  const targetLat = ec.latitude ?? getSunPosition(peakDate)[1];
  const targetLng = ec.longitude ?? getSunPosition(peakDate)[0];
  if (localEclipseOnly?.checked) {
    world.pointOfView({ lat: userMarker.lat, lng: userMarker.lng, altitude: 1.8 }, 1000);
  } else {
    world.pointOfView({ lat: targetLat, lng: targetLng, altitude: 1.9 }, 1000);
  }
}

function jumpToLunarEclipse(forward) {
  const ec = findLunarEclipse(currentDate, forward);
  if (!ec) return;
  const peakDate = ec.peak.date;
  const kindMap = { penumbral: "Halbschatten-MoFi", partial: "Partielle MoFi", total: "Totale MoFi (Blutmond)" };
  const kindText = kindMap[ec.kind] || "Mondfinsternis";

  eclipsePaths = [];
  activeLunarEclipseKind = ec.kind;
  moonToggle.checked = true;

  const [mLng, mLat] = getMoonPosition(peakDate);
  eclipsePaths.push({
    points: getCircleAroundPoint(mLng, mLat, 89.88),
    name: `🩸 Sichtbarkeitsgebiet ${kindText} (${peakDate.toLocaleDateString("de-AT")})`,
    color: "rgba(255, 90, 70, 0.9)"
  });

  eclipseInfoLabel.textContent = `${kindText}: ${peakDate.toLocaleDateString("de-AT")} ${peakDate.toLocaleTimeString("de-AT", { hour: "2-digit", minute: "2-digit" })}`;
  jumpToEventTime(peakDate);
  if (localEclipseOnly?.checked) {
    world.pointOfView({ lat: userMarker.lat, lng: userMarker.lng, altitude: 1.8 }, 1000);
  } else {
    world.pointOfView({ lat: mLat, lng: mLng, altitude: 2.0 }, 1000);
  }
}

prevSolarBtn.addEventListener("click", () => jumpToSolarEclipse(false));
nextSolarBtn.addEventListener("click", () => jumpToSolarEclipse(true));
prevLunarBtn.addEventListener("click", () => jumpToLunarEclipse(false));
nextLunarBtn.addEventListener("click", () => jumpToLunarEclipse(true));

const openDokuBtn = document.getElementById('openDokuBtn'), closeDokuBtn = document.getElementById('closeDokuBtn'), dokuModal = document.getElementById('dokuModal'), dokuContent = document.getElementById('dokuContent');
let dokuLoaded = false;

function renderSimpleMarkdown(md) {
  return md
    .split(String.fromCharCode(10))
    .map(line => {
      if (line.startsWith("# ")) return "<h1>" + line.slice(2) + "</h1>";
      if (line.startsWith("## ")) return "<h2>" + line.slice(3) + "</h2>";
      if (line.startsWith("* ")) return "<li>" + line.slice(2) + "</li>";
      return line ? "<p>" + line + "</p>" : "";
    })
    .join("")
    .replace(/\*\*(.+?)\*\*/g, "<strong>$1</strong>")
    .replace(/\*(.+?)\*/g, "<em>$1</em>");
}

openDokuBtn.addEventListener("click", async () => {
  dokuModal.classList.remove("hidden");
  if (!dokuLoaded) {
    try {
      const res = await fetch("DOKU.md");
      const text = await res.text();
      dokuContent.innerHTML = renderSimpleMarkdown(text);
      dokuLoaded = true;
    } catch {
      dokuContent.textContent = "Dokumentation konnte nicht geladen werden.";
    }
  }
});
closeDokuBtn.addEventListener("click", () => dokuModal.classList.add("hidden"));
dokuModal.addEventListener("click", (e) => { if (e.target === dokuModal) dokuModal.classList.add("hidden"); });

const liveCheckbox = document.getElementById('liveCheckbox'), timeInput = document.getElementById('timeInput'), timeSlider = document.getElementById('timeSlider'), timeLabel = document.getElementById('timeLabel');

let currentDate = new Date(), currentSunrise = null, currentSunset = null, currentMoonrise = null, currentMoonset = null, isPlaying = false, lastDayOfYear = -1;
let homeCoords = { lat: 46.6247, lng: 14.3053, labelPrefix: 'Standard-Standort' };
let userMarker = { type: 'user', lat: homeCoords.lat, lng: homeCoords.lng, label: 'Standard-Standort (46.62° N, 14.31° E)' };

const formatCoords = (lat, lng) => `${Math.abs(lat).toFixed(2)}° ${lat >= 0 ? 'N' : 'S'}, ${Math.abs(lng).toFixed(2)}° ${lng >= 0 ? 'E' : 'W'}`;
const getMoonPhaseEmoji = p => p < 0.06 || p >= 0.94 ? '🌑 Neumond' : p < 0.22 ? '🌒 Zun. Sichel' : p < 0.28 ? '🌓 Erstes Viertel' : p < 0.44 ? '🌔 Zun. Mond' : p < 0.56 ? '🌕 Vollmond' : p < 0.72 ? '🌖 Abn. Mond' : p < 0.78 ? '🌗 Letztes Viertel' : '🌘 Abn. Sichel';

function renderMarkers() {
  const [sunLng, sunLat] = getSunPosition(currentDate);
  const sunMarker = { type: 'sun', lat: sunLat, lng: sunLng, label: `☀️ Sonnenzenit (${formatCoords(sunLat, sunLng)})` };
  const illum = SunCalc.getMoonIllumination(currentDate);
  const pct = Math.round(illum.fraction * 100), phaseName = getMoonPhaseEmoji(illum.phase);
  moonPhaseLabel.textContent = `${phaseName} (${pct}%)`;
  const points = [sunMarker], rings = [userMarker, sunMarker];
  if (moonToggle.checked) {
    const [moonLng, moonLat] = getMoonPosition(currentDate);
    const moonMarker = { type: 'moon', lat: moonLat, lng: moonLng, label: `${phaseName} – ${pct}% (${formatCoords(moonLat, moonLng)})` };
    points.push(moonMarker); rings.push(moonMarker);
  }
  world.pointsData(points); world.customLayerData([userMarker]); world.ringsData(rings);
  markerCoordLabel.textContent = `📍 ${formatCoords(userMarker.lat, userMarker.lng)}`;
  const utcMs = currentDate.getTime() + currentDate.getTimezoneOffset() * 60000;
  const offsetHours = Math.round(userMarker.lng / 15);
  const pinDate = new Date(utcMs + offsetHours * 3600000);
  pinLocalTimeLabel.textContent = `${pinDate.toLocaleTimeString('de-AT', { hour: '2-digit', minute: '2-digit' })} (UTC${offsetHours >= 0 ? '+' : ''}${offsetHours})`;

  // Wahre Ortszeit (Sonnenuhr): UTC + (Längengrad * 4 Min.) + Zeitgleichung
  const eqTimeMin = solar.equationOfTime(solar.century(currentDate));
  const trueSolarMs = utcMs + (userMarker.lng * 4 + eqTimeMin) * 60000;
  const solarDate = new Date(trueSolarMs);
  solarTimeLabel.textContent = solarDate.toLocaleTimeString('de-AT', { hour: '2-digit', minute: '2-digit', second: '2-digit' });
}

function updateSunTimesUI(date) {
  const res = getSunTimes(date, userMarker.lat, userMarker.lng);
  daylightLabel.textContent = `${Math.floor(res.daylightMinutes / 60)} Std. ${String(res.daylightMinutes % 60).padStart(2, '0')} Min.`;
  if (res.status !== 'normal') {
    currentSunrise = currentSunset = null;
    sunriseLabel.textContent = sunsetLabel.textContent = res.status === 'polarNight' ? 'Polarnacht' : '24h Tag';
    sunriseBtn.disabled = sunsetBtn.disabled = true;
  } else {
    currentSunrise = res.sunrise; currentSunset = res.sunset;
    sunriseLabel.textContent = res.sunrise.toLocaleTimeString('de-AT', { hour: '2-digit', minute: '2-digit' }) + ' Uhr';
    sunsetLabel.textContent = res.sunset.toLocaleTimeString('de-AT', { hour: '2-digit', minute: '2-digit' }) + ' Uhr';
    sunriseBtn.disabled = sunsetBtn.disabled = false;
  }

  // Mondaufgang & Monduntergang für den gewählten Tag und Pin berechnen
  const dayStart = new Date(date.getFullYear(), date.getMonth(), date.getDate(), 12, 0, 0);
  const mTimes = SunCalc.getMoonTimes(dayStart, userMarker.lat, userMarker.lng);
  if (mTimes.alwaysUp) {
    currentMoonrise = currentMoonset = null;
    moonriseLabel.textContent = moonsetLabel.textContent = "24h sichtbar";
    moonriseBtn.disabled = moonsetBtn.disabled = true;
  } else if (mTimes.alwaysDown) {
    currentMoonrise = currentMoonset = null;
    moonriseLabel.textContent = moonsetLabel.textContent = "Unter Horizont";
  } else {
    currentMoonrise = mTimes.rise || null;
    currentMoonset = mTimes.set || null;
    moonriseLabel.textContent = mTimes.rise ? mTimes.rise.toLocaleTimeString("de-AT", { hour: "2-digit", minute: "2-digit" }) + " Uhr" : "Kein Aufgang";
    moonsetLabel.textContent = mTimes.set ? mTimes.set.toLocaleTimeString("de-AT", { hour: "2-digit", minute: "2-digit" }) + " Uhr" : "Kein Untergang";
    moonriseBtn.disabled = !mTimes.rise;
    moonsetBtn.disabled = !mTimes.set;
  }
}

function setPinLocation(lat, lng, labelPrefix = 'Gewählter Ort', flyTo = false) {
  userMarker = { type: 'user', lat, lng, label: `📍 ${labelPrefix} (${formatCoords(lat, lng)})` };
  renderMarkers(); updateSunTimesUI(currentDate);
  if (flyTo) world.pointOfView({ lat, lng, altitude: 1.8 }, 1000);
}

world.onGlobeClick(({ lat, lng }) => setPinLocation(lat, lng, 'Gewählter Ort', false)).onPolygonClick((_, __, { lat, lng }) => setPinLocation(lat, lng, 'Gewählter Ort', false));

function returnToGeolocated() {
  setPinLocation(homeCoords.lat, homeCoords.lng, homeCoords.labelPrefix, true);
  if (!('geolocation' in navigator)) return;
  navigator.geolocation.getCurrentPosition(pos => {
    homeCoords = { lat: pos.coords.latitude, lng: pos.coords.longitude, labelPrefix: 'Mein Standort' };
    setPinLocation(homeCoords.lat, homeCoords.lng, 'Mein Standort', true);
  }, () => {}, { enableHighAccuracy: false, timeout: 5000 });
}

function stopTimelapse() { if (isPlaying) { isPlaying = false; playBtn.textContent = '▶ Play'; playBtn.classList.remove('active'); } }

function updateGlobe(date) {
  currentDate = date;
  const [sLng, sLat] = getSunPosition(date);
  const sCoords = world.getCoords(sLat, sLng, 1);
  lightsUniforms.sunDir.value.set(sCoords.x, sCoords.y, sCoords.z).normalize();
  lightsUniforms.showLights.value = cityLightsToggle.checked ? 1.0 : 0.0;
  world.polygonsData(createNightPolygon(date));
  const dayKey = `${date.getFullYear()}-${date.getMonth()}-${date.getDate()}`;
  if (dayKey !== lastDayOfYear) { lastDayOfYear = dayKey; updateSunTimesUI(date); }
  updateAllPaths(date); renderMarkers();
  timeInput.value = new Date(date.getTime() - date.getTimezoneOffset() * 60000).toISOString().slice(0, 16);
  const shortTz = new Intl.DateTimeFormat('de-AT', { timeZoneName: 'short' }).formatToParts(date).find(p => p.type === 'timeZoneName')?.value || '';
  tzLabel.textContent = `${userTimeZone} (${shortTz})`;
  timeSlider.value = date.getHours() * 60 + date.getMinutes();
  timeLabel.textContent = date.toLocaleTimeString('de-AT', { hour: '2-digit', minute: '2-digit' }) + ' Uhr';
}

function jumpToEventTime(targetDate) {
  if (!targetDate) return;
  stopTimelapse(); liveCheckbox.checked = false; timeInput.disabled = timeSlider.disabled = false;
  updateGlobe(new Date(targetDate)); world.pointOfView({ lat: userMarker.lat, lng: userMarker.lng, altitude: 1.8 }, 800);
}

updateGlobe(new Date()); returnToGeolocated();
locateBtn.addEventListener('click', returnToGeolocated);
sunBtn.addEventListener('click', () => { const [lng, lat] = getSunPosition(currentDate); world.pointOfView({ lat, lng, altitude: 2.0 }, 1000); });
moonBtn.addEventListener('click', () => { const [lng, lat] = getMoonPosition(currentDate); world.pointOfView({ lat, lng, altitude: 2.0 }, 1000); });
moonToggle.addEventListener('change', () => updateGlobe(currentDate));
cityLightsToggle.addEventListener('change', () => updateGlobe(currentDate));
sunriseBtn.addEventListener('click', () => jumpToEventTime(currentSunrise));
sunsetBtn.addEventListener('click', () => jumpToEventTime(currentSunset));
moonriseBtn.addEventListener('click', () => jumpToEventTime(currentMoonrise));
moonsetBtn.addEventListener('click', () => jumpToEventTime(currentMoonset));
moonsetBtn.addEventListener('click', () => jumpToEventTime(currentMoonset));

playBtn.addEventListener('click', () => {
  isPlaying = !isPlaying;
  if (isPlaying) { liveCheckbox.checked = false; timeInput.disabled = timeSlider.disabled = false; playBtn.textContent = '⏸ Pause'; playBtn.classList.add('active'); }
  else stopTimelapse();
});

let lastLiveTick = 0;
setInterval(() => {
  if (isPlaying) updateGlobe(new Date(currentDate.getTime() + (speedSelect.value === 'year' ? 86400000 : 600000)));
  else if (liveCheckbox.checked && Date.now() - lastLiveTick >= 10000) { lastLiveTick = Date.now(); updateGlobe(new Date()); }
}, 50);

liveCheckbox.addEventListener('change', e => {
  if (e.target.checked) stopTimelapse();
  timeInput.disabled = timeSlider.disabled = e.target.checked;
  if (e.target.checked) updateGlobe(new Date());
});
timeInput.addEventListener('input', e => { if (e.target.value) { stopTimelapse(); updateGlobe(new Date(e.target.value)); } });
timeSlider.addEventListener('input', e => { stopTimelapse(); const d = new Date(currentDate); d.setHours(Math.floor(e.target.value / 60), e.target.value % 60, 0, 0); updateGlobe(d); });
if ("serviceWorker" in navigator) {
  window.addEventListener("load", () => {
    navigator.serviceWorker.register("sw.js").catch(() => {});
  });
}
JS_EOF

echo "6. Baue fertige Offline-Version (dist/)..."
npx vite build --base=./
cp -r dist/* .

echo "Fertig! Direkt aufrufbar oder starten mit: cd $PROJECT_NAME && npx vite preview --host"
