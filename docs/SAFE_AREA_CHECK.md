# Safe-Area-Prüfung

Stand: 6. Oktober 2026.

Die untere Tab-Leiste berücksichtigte die Android-Systemnavigation bereits über Flutter. Gefundene Lücken wurden behoben: seitliche Sicherheitsabstände im Hauptinhalt und in der Tab-Leiste, obere Sicherheitsabstände bei hohen Bottom Sheets, die feste Höhe der Sprachauswahl und die Abschlussansicht auf kurzen Bildschirmen. Schmale Titel und Hinweis-Chips passen sich jetzt ihrer verfügbaren Breite an.

Der Übungseditor lässt bei geringer Höhe die gesamte Ansicht scrollen. Eingabefelder und Speichern bleiben damit auch bei geöffneter Tastatur erreichbar. Bei normalen Bildschirmhöhen bleibt die bisherige Platzierung erhalten. Info- und Spendenansichten können scrollen; die Sprachauswahl wird durch den verfügbaren Platz begrenzt. Der Ziel-Editor erhält den oberen und seitlichen Schutz auf Routenebene und behält seine bestehende Tastatur- und Scroll-Behandlung.

## Geprüfte Konfigurationen

Die folgenden Werte sind simulierte logische Flutter-Pixel, keine Messungen an physischen Geräten:

| Profil | Größe | Systemabstände |
| --- | --- | --- |
| Android mit virtuellen Navigationstasten | 390 × 844 | oben 24, unten 48 |
| Android mit Gestennavigation | 390 × 844 | oben 32, unten 24 |
| Android im Querformat mit seitlichen Tasten | 844 × 390 | links 44, rechts 48 |
| Kleines Android-Handy | 360 × 640 | oben 24, unten 48 |
| iPhone mit Kameraaussparung | 390 × 844 | oben 59, unten 34 |
| iPhone im Querformat | 844 × 390 | links/rechts 44, unten 21 |
| iPad mit Home-Indikator | 1032 × 1376 | oben/unten 24 |

Alle drei Haupttabs und die Navigation wurden in jedem Profil geprüft. Zusätzlich wurden Sprachauswahl, Spendenansicht, Datenschutz und Impressum auf 360 × 640 und 844 × 390 mit seitlichen, oberen und unteren Abständen geöffnet. Die Übungs- und Ziel-Editoren wurden mit Tastaturhöhen von 280 beziehungsweise 210 Pixeln geprüft; ihre Speicheraktionen wurden tatsächlich angetippt. Auch die separate Verlaufsseite und die Workout-Abschlussansicht wurden im Querformat geprüft.

## Ergebnis

- Alle 15 neuen Widget-Tests in test/safe_area_test.dart bestehen ohne Layoutfehler und ohne verfehlte Button-Treffer.
- Die bestehende Gesamtsuite hat 35 bestandene Tests und einen bereits zuvor bekannten Fehler in test/widget_test.dart:91. Dieser Test erwartet einen „+10 rounds“-Button, den die aktuelle Oberfläche nicht enthält. Der Fehler betrifft die Safe-Area-Korrekturen nicht.
- Die Code-Prüfung der geänderten Dateien meldet keine Fehler oder Warnungen; bestehende Info-Hinweise zu veralteten Flutter-APIs bleiben erhalten.
- Bei der Prüfung war kein Android-Gerät oder Emulator angeschlossen. Die Tests ersetzen daher keine Gegenprüfung auf einem echten Gerät mit dessen Systemkonfiguration.

Die Korrekturen sind im App-Code enthalten und werden mit dem nächsten App-Build wirksam. Die Store-Grafiken wurden für diese Prüfung nicht verändert.
