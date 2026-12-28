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
