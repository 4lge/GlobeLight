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
