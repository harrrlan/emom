# EMOM

Flutter-Trainings-Timer für Android und iOS.

- Jedes neue Training beginnt mit 10 Sekunden Vorbereitung. Die letzten drei
  Sekunden piepen; jede Runde beginnt mit einem kurzen aufsteigenden Klang.
  Auch jedes Intervall piept bei 3, 2 und 1 Sekunden Restzeit. Am Trainingsende
  erklingt eine eigene Abschlussmelodie. Alle Sounds sind synthetisch, ohne Stimme.
- Trainingstöne und „Display anlassen“ sind standardmäßig aktiv und werden lokal
  gespeichert. Beide Schalter lassen sich auch während des Trainings ändern.
- Bei deaktiviertem „Display anlassen“ kann das Gerät gesperrt werden. Die native
  Audio-Zeitleiste läuft im Hintergrund weiter: Android nutzt einen Vordergrunddienst
  mit Trainingsbenachrichtigung, iOS den Audio-Hintergrundmodus.
- Pause stoppt die Wiedergabe und gibt das Display frei. Fortsetzen setzt am
  bisherigen Zeitpunkt fort, einschließlich eines unterbrochenen Countdowns.
  Vorbereitung wird nicht als Training gespeichert.
- Während des Trainings können Rundenziel und Wiederholungen geändert werden;
  „+10 Runden“ verlängert das Ziel direkt. Wiederholungen gelten für die laufende
  und folgende Runden. Die Intervallzeit ändert sich erst ab der nächsten Runde.
  Beendete Runden werden als unveränderliche Einzelrunden gespeichert. History,
  Statistik und Ziele verwenden diese tatsächlichen Rundenwerte statt der letzten
  Einstellung des gesamten Trainings. Ein vorzeitig beendetes Intervall zeichnet
  seine echte Dauer auf, ohne die Zielwiederholungen als absolviert zu zählen.
- Die neue History zeigt Zeit, Wiederholungen und Rundenblöcke, z. B. Runden 1–10
  mit 10 Klimmzügen und Runden 11–20 mit 8. „Starteinstellungen übernehmen“ lädt
  die erste Konfiguration; nachträgliche Anpassungen werden nicht automatisch abgespielt.
- Alte JSON-Einträge (sowohl `movements` als auch `movementItems`) bleiben unverändert
  gespeichert und mit der ursprünglichen Berechnung lesbar. Nur neue Einträge
  erhalten `schemaVersion: 2` und `roundDetails`. Bei alten Einträgen ist die
  Rundenansicht aus den damaligen Einstellungen rekonstruiert und so gekennzeichnet.

`flutter test` prüft Timer, Pause/Fortsetzen, Abschluss, Persistenz und Oberfläche.
`flutter build apk --debug` prüft die Android-Integration. Für iOS werden macOS
und Xcode benötigt. Native Wiedergabe und Unterbrechungen durch Anrufe zusätzlich
auf echten Geräten mit gesperrtem Display prüfen.

`tools/test_android_workout.ps1 -AdbPath <Pfad-zu-adb.exe>` führt auf einem
englischsprachigen Emulator mit installiertem Debug-Build und geöffnetem, ruhendem
Timer einen nativen Test aus. Er ändert Rundenziel, Wiederholungen und Folge-Intervalle
während des Trainings, sperrt das Display und prüft anschließend den Verlauf
(30/15/15 Sekunden) sowie die unveränderten bisherigen History-Einträge. Er ergänzt
einen Test-Workout-Eintrag und verändert die Testkonfiguration.

Die WAV-Dateien liegen in `assets/audio`. `tools/generate_workout_audio.ps1`
erzeugt sie reproduzierbar. Die native Wiedergabe verlängert den Rundenton mit
Stille zur eingestellten Intervalllänge, ohne ein ganzes Training im RAM abzulegen.
Nach Trainingsende werden Player, Display-Sperre und Android-Dienst freigegeben.
