# EMOM – Store-Bilder

Fünf Sprachen: Deutsch (de-DE), Englisch (en-US), Spanisch (es-ES), Französisch (fr-FR), Portugiesisch/Brasilien (pt-BR).

## Upload-Dateien

Die Bilder sind innerhalb jeder Sprache in der gewünschten Reihenfolge nummeriert: Timer, eigenes Workout, Verlauf, Statistiken, Ziele und Trainingstöne.

| Ordner / Datei | Abmessungen | Inhalt |
| --- | --- | --- |
| google-play/SPRACHE/phone | 1080 × 1920 | 6 gestaltete Smartphone-Motive |
| google-play/SPRACHE/feature-graphic-1024x500.png | 1024 × 500 | Lokalisierte Feature Graphic |
| google-play/SPRACHE/tablet-7 | 1080 × 1920 | 6 Tablet-Ansichten ohne zusätzliche Werbetexte |
| google-play/SPRACHE/tablet-10 | 2160 × 3840 | 6 Tablet-Ansichten ohne zusätzliche Werbetexte |
| app-store/SPRACHE/iphone-6.9 | 1320 × 2868 | 6 gestaltete iPhone-Motive |
| app-store/SPRACHE/iphone-6.5 | 1242 × 2688 | 6 zusätzliche iPhone-Motive, optionaler Fallback |
| app-store/SPRACHE/ipad-13 | 2064 × 2752 | 6 gestaltete iPad-Motive |
| common/google-play-icon-512.png | 512 × 512 | Vorhandenes App-Icon, PNG mit Alpha-Kanal |
| common/app-store-icon-1024.png | 1024 × 1024 | Vorhandenes iOS-App-Icon, ohne Alpha-Kanal |

Insgesamt: 187 Store-Dateien. App-Icons werden in allen Sprachen gemeinsam verwendet. Das Apple-Icon wird über den App-Build ausgeliefert; die Datei liegt hier zusätzlich als Referenz vor.

Google Play: Die Feature Graphic und die Smartphone-Motive zusammen hochladen. Tablet-Dateien gehören in die jeweiligen Tablet-Felder. Apple: Mit dem 6,9-Zoll-Set beginnen; das 6,5-Zoll-Set ist zusätzlich vorhanden. Da die App iPad unterstützt, auch die iPad-Bilder verwenden. Kein weiteres App-Store-Feature-Banner ist für den normalen Eintrag erforderlich. Store-Videos sind optional und nicht Teil dieses Bilderpakets.

## Vorschau und Bearbeitung

VORSCHAU.html lokal im Browser öffnen. Dort lassen sich alle fünf Sprachen ansehen und die einzelnen Bilder in voller Auflösung öffnen. Unter previews liegen zusätzlich Kontaktbögen mit den sechs Motiven pro Sprache.

Die Headlines und Bildbeschreibungen stehen in campaign-copy.json. manifest.json enthält für jede Upload-Datei Abmessungen, Dateigröße, Quelle und einen lokalisierten Alt-Text für Google Play.

## Verwendete App-Ansichten

Die deutschen Google-Play-Motive 01, 03 und 05 verwenden die drei gelieferten Screenshots aus branding/screenshots. Nur die persönlichen Android-Systemanzeigen oben und die Gestenleiste unten werden abgeschnitten; die App-Inhalte werden nicht verändert. Die übrigen Motive verwenden echte Flutter-Widgets der App mit isolierten, plausiblen Beispieldaten für Workouts und Ziele. Die unterschiedlichen Zahlen in den Original-Screenshots und den Demo-Aufnahmen gehören zu unterschiedlichen Beispielsitzungen.

Die Hintergrundgrafiken wurden mit dem eingebauten image_gen-Werkzeug erzeugt. Schriften, Headlines und Screenshot-Platzierung werden beim Export exakt gesetzt. Die App-Oberfläche wird nicht von einer Bild-KI nachgebaut. Die Prompts liegen unter source/art/image-prompts.json.

Die iPhone- und iPad-Ansichten wurden unter Windows aus dem App-Code mit iOS-Plattformeinstellungen gerendert. Dabei wird Roboto als Ersatz für die hier nicht verfügbaren iOS-Systemschriften verwendet. Native iOS-Schriftmetriken und die Darstellung auf einem echten iPhone/iPad sind damit noch nicht gegengeprüft. Für native iOS-Aufnahmen die jeweiligen Dateien unter source/captures/ios-phone beziehungsweise ios-ipad ersetzen und die Gestaltung erneut exportieren. Die iPad-Aufnahmen werden im tatsächlichen logischen 13-Zoll-Format gerendert, nicht durch Strecken einer Telefonaufnahme.

Für vollständig übersetzte Aufnahmen wurden fehlende Texte für neuere Funktionen in Spanisch, Französisch und Portugiesisch in der App ergänzt. Eine Zielzahl übernimmt jetzt die App-Schrift. Diese Änderungen sind Teil der hier verwendeten App-Version und müssen beim nächsten Build enthalten sein, damit Store-Abbildungen und App zusammenpassen.

## Prüfung

Alle 20 Kombinationen aus Plattform-/Geräteprofil und Sprache wurden ohne Darstellungsfehler aufgenommen. Die Exporte werden auf Abmessungen, Alpha-Kanal, Dateigröße und Alt-Text-Länge geprüft. Sämtliche Screenshots und Feature Graphics sind RGB-PNG ohne Transparenz. Die originalen Quelldateien bleiben erhalten.

Zusätzlich wurden die bestehenden App-Tests ausgeführt: 20 bestanden, ein Oberflächentest scheitert, weil er einen „+10 rounds“-Button erwartet, den die aktuelle Oberfläche nicht enthält. Dieser Test wurde auch einzeln geprüft. Die Store-Motive bewerben keine solche Schaltfläche; für die Store-Vorbereitung wurden weder Timer-Verhalten noch Rundeneinstellungen geändert.

Die Dateien unter source und previews sowie diese Anleitung sind keine Store-Screenshots. Nur die Dateien in den oben genannten Upload-Ordnern hochladen.

## Aktuelle Formatvorgaben

Geprüft am 5. Oktober 2026:

- [Google Play: Bilder, Feature Graphic und Icon](https://support.google.com/googleplay/android-developer/answer/9866151?hl=en)
- [Apple: akzeptierte iPhone- und iPad-Größen](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/)
- [Apple: Upload und Skalierung von Screenshots](https://developer.apple.com/help/app-store-connect/manage-app-information/upload-app-previews-and-screenshots/)

## Erneuter Export

Die Werkzeuge tools/store_capture_test.dart und tools/generate_store_assets.cjs erzeugen die Aufnahmen und fertigen PNGs erneut. Der Capture-Lauf verwendet ausschließlich Test-Speicher und verändert keine Trainingsdaten auf einem echten Gerät. Beim Capture auf macOS die Roboto-Aliase für CupertinoSystemText und CupertinoSystemDisplay entfernen und native iOS-Geräte-/Simulatoraufnahmen bevorzugen.
