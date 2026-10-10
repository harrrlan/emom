# EMOM – Store-Bilder im neuen Design

Heller, warmer Hintergrund, schwarze Typografie, dezenter Geräterahmen und orange Akzente aus der App. Diese Version überträgt den freigegebenen englischen iPhone-Entwurf auf alle sechs Motive und fünf Sprachen: Deutsch (de-DE), Englisch (en-US), Spanisch (es-ES), Französisch (fr-FR) und Portugiesisch/Brasilien (pt-BR).

## Upload-Dateien

| Ordner / Datei | Abmessungen | Inhalt |
| --- | --- | --- |
| google-play/SPRACHE/phone | 1080 × 1920 | 6 gestaltete Smartphone-Motive |
| google-play/SPRACHE/feature-graphic-1024x500.png | 1024 × 500 | Feature Graphic im neuen Design |
| google-play/SPRACHE/tablet-7 | 1080 × 1920 | 6 echte Tablet-Ansichten |
| google-play/SPRACHE/tablet-10 | 2160 × 3840 | 6 echte Tablet-Ansichten |
| app-store/SPRACHE/iphone-6.5 | 1242 × 2688 | 6 gestaltete iPhone-Motive |
| app-store/SPRACHE/iphone-6.9 | 1320 × 2868 | 6 gestaltete iPhone-Motive |
| app-store/SPRACHE/ipad-13 | 2064 × 2752 | 6 gestaltete iPad-Motive |
| common/google-play-icon-512.png | 512 × 512 | Vorhandenes App-Icon mit Alpha-Kanal |
| common/app-store-icon-1024.png | 1024 × 1024 | Vorhandenes iOS-App-Icon ohne Alpha-Kanal |

187 Upload-Dateien: 37 pro Sprache und zwei gemeinsame Icons. Die Motive sind in der Reihenfolge Timer, Workout-Einstellungen, Verlauf, Statistiken, Ziele und Trainingstöne nummeriert. Nur Dateien aus diesen Upload-Ordnern in die Store-Formulare einsetzen.

Für Apple das 6,9-Zoll-Set verwenden; das 6,5-Zoll-Set ist zusätzlich enthalten. Für die unterstützte iPad-Version stehen eigene 13-Zoll-Motive bereit. Das Apple-App-Icon wird über den App-Build bereitgestellt, die Datei liegt zusätzlich als Referenz bei. Play-Store-Tablets behalten die echten UI-Aufnahmen ohne Werbe-Überlagerungen entsprechend der Google-Empfehlung. Die App-Icons verwenden die bestehende App-Marke.

## Vorschau

[VORSCHAU.html](VORSCHAU.html) lokal im Browser öffnen. Sprache und Geräteformat lassen sich auswählen. Jedes Bild kann in voller Auflösung geöffnet werden. Unter previews liegen sechs Motive pro Sprache als Kontaktbogen sowie ein Vergleich der fünf Timer-Motive. campaign-copy.json enthält sämtliche Bildtexte; manifest.json enthält Maße, Dateigröße, Quelle und lokalisierte Alt-Texte.

Das ZIP enthält die Upload-Ordner, Vorschau, Kontaktbögen, diese Anleitung, die Bildtexte, das Manifest und den ursprünglichen Gestaltungsprompt. Alte Store-Motive und der erste Einzelentwurf bleiben separat im Projekt erhalten.

## Gestaltung und Quellen

Die Gestaltung beruht auf dem freigegebenen hellen Entwurf, der mit dem eingebauten image_gen-Werkzeug erzeugt wurde. Der ursprüngliche Prompt liegt unter [source/design-prompt.txt](source/design-prompt.txt). Für die Serienproduktion werden Headlines exakt gesetzt und die echte App-Oberfläche in den Geräterahmen eingesetzt. Der schwarze Rahmen ist ein Gestaltungselement. Es werden keine erfundenen App-Funktionen oder generierten UI-Inhalte gezeigt.

Die deutschen Play-Store-Motive 01, 03 und 05 verwenden die vom Nutzer gelieferten Android-Screenshots aus branding/screenshots. Nur die persönlichen Systemanzeigen werden abgeschnitten. Die anderen Motive verwenden die bereits aufgenommenen Flutter-Widgets mit isolierten Beispieldaten. Die Screenshot-Inhalte werden proportional skaliert und weder gestreckt noch inhaltlich verändert. Die Rahmen runden lediglich die äußeren Bildecken ab.

Die iPhone- und iPad-Ansichten wurden unter Windows aus dem App-Code mit iOS-Plattformeinstellungen und Roboto als Ersatz für die nicht verfügbaren iOS-Systemschriften gerendert. Die Darstellung auf einem echten iPhone/iPad steht noch zur Gegenprüfung aus. Die iPad-Motive verwenden echte Tablet-Layouts, keine vergrößerten Telefonansichten.

Die zuvor ergänzten Übersetzungen und die korrigierte Schriftvererbung in der Zielanzeige müssen beim nächsten App-Build enthalten sein, damit App und Store-Aufnahmen übereinstimmen. Für diese Gestaltungsrunde wurden keine weiteren App-Funktionen geändert.

## Prüfung und erneuter Export

Alle Exportdateien werden auf Abmessungen, Alpha-Kanal, Dateigröße und die Länge ihrer Alt-Texte geprüft. Sämtliche Store-Screenshots und Feature Graphics sind RGB-PNG ohne Transparenz. Headlines und Unterzeilen werden anhand ihrer tatsächlichen Textbreite in den verfügbaren Raum gesetzt. source/typography-checks.json protokolliert die Textmaße für die gestalteten Motive.

Die vorhandenen App-Aufnahmen wurden bereits in 20 Plattform-/Geräte-/Sprachkombinationen geprüft. Der bisher bekannte App-Test, der einen nicht vorhandenen „+10 rounds“-Button erwartet, bleibt unverändert; er betrifft diese neue Bildgestaltung nicht. Es wurden für diese Runde keine App-Tests erneut gestartet, weil nur die Gestaltung und Exporte geändert wurden.

tools/generate_store_assets_v2.cjs erzeugt die neue Serie aus campaign-copy.json, dem freigegebenen Design und den bestehenden Aufnahmen unter branding/store-assets/source/captures. Die erste Serie bleibt unter branding/store-assets erhalten.

Die Formate entsprechen den am 5. Oktober 2026 geprüften Vorgaben:

- [Google Play: Screenshot-, Feature-Graphic- und Icon-Anforderungen](https://support.google.com/googleplay/android-developer/answer/9866151?hl=en)
- [Apple: Screenshot-Größen](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/)
- [Apple: Screenshot-Upload](https://developer.apple.com/help/app-store-connect/manage-app-information/upload-app-previews-and-screenshots/)
