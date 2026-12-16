<p align="center">
  <img src="docs/images/logo-crest.png" alt="Totemruf-Logo" width="128">
</p>

<h1 align="center">Totemruf</h1>

<p align="center">
  Totems stellen mit einer Geste – Kreismenü und Totemleiste für Schamanen auf <b>WoW Forever</b>.<br>
  Version 1.0.0-beta.5 (Beta) · getestet mit WoW Forever 1.60.1 (Build 71346, Interface 16001)
</p>

> **Hobbyprojekt.** Totemruf entsteht in meiner Freizeit. Es ist sorgfältig getestet, kann aber Fehler enthalten. Wenn dir etwas auffällt, sag mir bitte Bescheid – siehe [Fehler melden](#fehler-melden-und-feedback).

**Deutsch** · [English](README.md)

---

## Inhalt

- [Was ist Totemruf?](#was-ist-totemruf)
- [So sieht es aus](#so-sieht-es-aus)
- [Installation](#installation)
- [Schnellstart](#schnellstart)
- [Bedienung](#bedienung)
- [Totem-Sets](#totem-sets)
- [Tastenbelegungen](#tastenbelegungen)
- [Einstellungen](#einstellungen)
- [Profile und Teilen](#profile-und-teilen)
- [Chatbefehle](#chatbefehle)
- [Gut zu wissen](#gut-zu-wissen)
- [Fehler melden und Feedback](#fehler-melden-und-feedback)
- [Für Entwickler](#für-entwickler)
- [Autor, Rechte und Lizenz](#autor-rechte-und-lizenz)

---

## Was ist Totemruf?

Totemruf ersetzt das Suchen nach Totems in vollen Aktionsleisten durch eine schnelle Auswahl:

- **Runenkreis** – ein Kreismenü an fester Stelle. Taste halten, auf das Element zeigen, loslassen, dann das Totem wählen.
- **Leiste** – eine Totemleiste im Blizzard-Stil. Ein Klick auf ein Element oder Set öffnet darüber die passenden Totems; als Kacheln mit Reihen, als eine Reihe oder kompakt.
- **Nach Elementen oder mit eigenen Sets** – entweder Element → Totem, oder deine eigenen **Totem-Sets** (z. B. Solo, Dungeon, Schlachtzug, PvP) mit 1 bis 8 Totems.
- **Hilfszauber** – Totemic Call, Totemic Recall und Call of the Elements am Kreis und in der Leiste.
- **Laufzeiten** – die Restzeit gestellter Totems direkt im Kreis und in der Leiste.
- **Reichweite** – ein gestelltes Totem wird grau, solange du außer seiner Reichweite bist.
- **Ränge** – auf Wunsch alle erlernten Ränge eines Totems, nicht nur den höchsten.
- **Schockleiste** – Erd-, Flammen-, Frostschock und Sturmschlag als Klick-Knöpfe, rund oder eckig, mit Abklingzeit, Reichweite (rot) und Mana (blau); in einer Reihe oder im Bogen, frei, am Zauberbalken oder am Spielerfenster, wahlweise nur im Kampf.
- **Waffe des Mahlstroms** – die Aufladungen als Punkte, Ring, Balken, schlichter Balken wie der Zauberbalken oder Bogen neben deiner Figur; bei 5 leuchten sie golden oder in deiner Wunschfarbe. Frei, am Zauberbalken oder am Spielerfenster, wahlweise nur im Kampf.
- **Profile** – Einstellungen und Sets als Profile, auch für mehrere Charaktere, zum Teilen als Text.
- **Looks** – Bronze, Dunkel, Nacht, Spiel-Look (wie die dunkle Spieloberfläche) oder Rahmenlos, für Kreis, Leiste und Schocks einzeln wählbar oder alles auf einmal mit dem „Gesamtlook“.
- **Deutsch und Englisch** – alle Texte in beiden Sprachen.

Totemruf verändert **keine** Blizzard-Tastenbelegungen und nimmt dir keine Entscheidung ab: Jeder Tastendruck oder Klick stellt höchstens ein Totem, so wie es die Spielregeln verlangen.

---

## So sieht es aus

### Runenkreis

![Der Kreis in Rahmenlos, Spiel-Look, Nacht, Dunkel und Bronze sowie die Set-Auswahl](docs/images/ring-styles.png)

Die Totems eines Sets in allen fünf Stilen (Frameless = Rahmenlos, Native = Spiel-Look, Night = Nacht, Dark = Dunkel) und die Set-Auswahl mit dem Stern am aktiven Set. Die Buchstaben (R, T, F, G) zeigen die belegten Platz-Tasten 1–4 (bis 1–8). Neu installiert startet Totemruf mit „Rahmenlos“ (*Start → Gesamtlook*).

Nach Elementen, mit den Symbolen für Erde, Wasser, Luft und Feuer (Vorschaubild, aus dem Addon gerendert):

![Element-Auswahl in fünf Stilen](docs/images/preview-elements.png)

### Schockleiste und Waffe des Mahlstroms

![Kompakte Leiste als Bogen links, Schocks unter und Mahlstrom-Bogen rechts neben der Figur](docs/images/around-character.png)

Alle Formen der Mahlstrom-Anzeige bei 3 und 5 Aufladungen (Vorschaubild, aus dem Addon gerendert):

![Waffe des Mahlstroms: Punkte, Ring, Balken, schlichter Balken und Bogen](docs/images/preview-maelstrom.png)

### Leiste

![Die Totemleiste als eine Reihe und als Kacheln mit offener Reihe](docs/images/bar-styles.png)

Dieselbe Leiste im Stil Bronze:

|                                      Waagerecht mit Sets                                      |                             Waagerecht, nach Elementen                               |                                         Senkrecht                                          |
| :-------------------------------------------------------------------------------------------: | :----------------------------------------------------------------------------------: | :----------------------------------------------------------------------------------------: |
| ![Waagerechte Leiste mit Sets und geöffneter Totemreihe](docs/images/bar-horizontal-sets.png) | ![Waagerechte Leiste mit den vier Elementen](docs/images/bar-horizontal-classic.png) | ![Senkrechte Leiste mit seitlich geöffneter Totemreihe](docs/images/bar-vertical-sets.png) |
|                     Über dem gewählten Set öffnet sich seine Totemreihe.                      |                   Die kleinen Zahlen zeigen den Rang eines Totems.                   |                  Die Reihe öffnet seitlich, der Set-Name steht darunter.                   |

Links sitzt das Totemruf-Logo: Ein Klick klappt die Leiste ein und aus. Rechts nach dem Trennstrich folgen die Hilfszauber.

---

## Installation

1. Lade das ZIP von der Projektseite herunter.
2. Entpacke es nach `World of Warcraft/_forever_/Interface/AddOns/`. Danach muss es den Ordner `Interface/AddOns/Totemruf/` mit der Datei `Totemruf.toc` geben.
3. Starte WoW Forever und aktiviere **Totemruf** in der Addon-Liste der Charakterauswahl.

Ein Update installierst du genauso: den alten Ordner `Totemruf` ersetzen und das Spiel neu starten (`/reload` findet neue Dateien nicht). Deine Einstellungen bleiben erhalten.

---

## Schnellstart

Nach der Installation steht der Runenkreis im Look „Rahmenlos“ in der Bildschirmmitte und lässt sich sofort mit der Maus bedienen. Blizzards Totemleiste ist ausgeblendet; du holst sie unter *Allgemein → Spiel-Oberfläche* zurück.

1. Gib im Chat `/totemruf` ein oder klicke auf das Totemruf-Symbol an der Minimap. Das Einstellungsfenster öffnet sich.
2. Wähle unter **Start** die Ansicht: **Runenkreis** oder **Leiste**.
3. Wähle den Inhalt: **Nach Elementen** (Element → Totem) oder **Eigene Sets**. Ein Standard-Profil mit den Sets Solo, Dungeon, Schlachtzug und PvP ist schon angelegt.
4. Belege unter **Tasten** die Taste **„Kreis / Leiste öffnen“**, z. B. die mittlere Maustaste. Der Kasten **„Bereit?“** auf der Seite Start zeigt, ob sie belegt ist.
5. Schiebe Kreis oder Leiste an die gewünschte Stelle (Knopf *Verschieben*) und lege unter *Kreis* bzw. *Leiste* fest, ob sie nur mit Taste, bei Mausberührung oder immer erscheinen – fertig.

---

## Bedienung

### Runenkreis

| Du machst …                                                                       | … und es passiert                                            |
| --------------------------------------------------------------------------------- | ------------------------------------------------------------ |
| Taste **halten**, auf ein Element (oder Set) **zeigen**, **loslassen**            | Der Kreis mit dessen Totems öffnet sich.                     |
| Taste erneut halten, auf ein Totem zeigen, loslassen – oder einfach **anklicken** | Genau dieses Totem wird gestellt.                            |
| Taste nur kurz **antippen**                                                       | Der Kreis bleibt offen und lässt sich mit der Maus bedienen. |
| **Rechtsklick** auf den Kreis                                                     | Abbrechen – oder mit „Im Kreis bleiben“ eine Ebene zurück.   |
| In der Mitte oder außerhalb loslassen                                             | Abbruch, es wird nichts gestellt.                            |
| Hilfszauber außen am Rand anklicken                                               | Totemic Call, Totemic Recall oder Call of the Elements.      |
| Platztaste 1–8 drücken                                                            | Wählt Platz 1–8 des offenen Kreises – wie ein Klick.         |

Der Rechtsklick wirkt nur, solange die Maus über dem sichtbaren Kreis ist. Überall sonst bleibt er deine normale Kamera- und Bewegungstaste.

### Leiste

- Ein Klick auf ein Element oder Set öffnet darüber (senkrecht: daneben) die Totemreihe. Ein Klick auf ein Totem stellt es.
- **Geste wie im Kreis:** Halte die Taste „Kreis / Leiste öffnen“ – die Leiste erscheint. Zeige auf ein Element oder Set: Seine Reihe öffnet sich ohne Klick. Lass über einem Totem los: Es wird gestellt. Lässt du woanders los, bleibt die Leiste zum Klicken offen; der nächste Tastendruck blendet sie wieder aus.
- Eine Set-Taste mit „Totem auswählen“ öffnet direkt die Reihe ihres Sets; über einem Totem loslassen stellt es.
- Das Logo links klappt die Leiste ein und aus. Wechselst du das Set, klappt sie automatisch wieder auf.
- **Kompakt** (*Leiste → Aussehen → Form*): kleine Kacheln ohne Namen, jede mit dem Farbstreifen ihres Elements; eine Kachel zeigt das gestellte Totem und seine Restzeit. Maus auf eine Kachel – ihre Reihe klappt darüber auf.
- **Eine Reihe** (*Leiste → Aussehen → Form*): Die Leiste zeigt immer nur ein Element oder Set mit all seinen Totems (bis zu 8), immer gleich breit. Die Pfeile daneben (hoch: weiter, runter: zurück) oder Klick / Rechtsklick auf die erste Kachel blättern – bei Sets wechselt damit auch das aktive Set, genau wie mit den Tasten „Nächstes/Vorheriges Set“.
- Platztaste 1–8 stellt das Totem 1–8 der offenen Reihe.

---

## Totem-Sets

![Seite Sets: Liste der Sets links, Editor rechts](docs/images/settings-sets.png)

Ein Set ist eine Liste aus **1 bis 8 Totems** in fester Reihenfolge. Die Reihenfolge ist zugleich die Position im Kreis (oben beginnend, im Uhrzeigersinn).

- **Icon und Name** – Klick auf das Icon öffnet die Auswahl aus den Blizzard-Icons. „Auto“ verwendet das Icon des ersten Totems.
- **Totems** – Zeile anklicken, um das Totem zu ändern. Mit den Pfeilen sortieren, mit dem roten Symbol entfernen.
- **Was macht die Set-Taste?**

| Verhalten           | Wirkung                                                                                                       |
| ------------------- | ------------------------------------------------------------------------------------------------------------- |
| **Totem auswählen** | Öffnet einen Kreis mit den Totems des Sets.                                                                   |
| **Nacheinander**    | Jeder Tastendruck stellt das nächste Totem der Liste. Nach einer einstellbaren Pause beginnt es wieder vorne. |
| **Alle auf einmal** | Stellt die angehakten Totems (je Element eines) mit _Call of the Elements_.                                   |

- **Aktives Set** – der Stern markiert das Set, das die Taste „Aktives Set“ benutzt. Umschalten per Klick auf den Stern, Shift-Klick auf ein Set, mit den Tasten „Nächstes/Vorheriges Set“ oder mit `/totemruf set Name`.
- **Automatisch aktiv in** – mit „Automatisch wechseln“ wird ein Set beim Betreten von Welt, Dungeon, Schlachtzug oder PvP von selbst aktiv. Von Hand kannst du jederzeit wechseln.
- Beim Set-Wechsel zeigt der Kreis kurz das neue Set, die Leiste öffnet dessen Reihe.

---

## Tastenbelegungen

![Seite Tasten](docs/images/settings-keys.png)

Alle Tasten lassen sich auf der Seite **Tasten** (Feld anklicken, Taste drücken, ESC bricht ab) oder in Blizzards Tastenbelegung unter _AddOns → Totemruf_ festlegen.

| Aktion                        | Wirkung                                                                                      |
| ----------------------------- | -------------------------------------------------------------------------------------------- |
| **Kreis / Leiste öffnen**     | Öffnet den Kreis bzw. die Leiste (halten, zeigen, loslassen).                                |
| **Aktives Set**               | Führt das aktive Set aus – je nach dessen Verhalten.                                         |
| **Nächstes / Vorheriges Set / Element** | Eigene Sets: macht das nächste bzw. vorherige Set aktiv. Nach Elementen: öffnet das nächste bzw. vorherige Element. Auch im Kampf. |
| **Platz 1–8** (aufklappbar)   | Wählt einen Platz des offenen Kreises oder der offenen Reihe, sonst ein Totem des aktiven Sets. |
| **Set 1–6** (Erweitert)       | Eine eigene Taste pro Set.                                                                   |

Totemruf belegt nie von sich aus eine Taste – welche Tasten es nutzt, legst du selbst fest. Wählst du eine schon belegte Taste, übernimmt Totemruf sie wie Blizzards Tastenbelegung und zeigt an, welche Aktion sie verloren hat. Seine Tasten speichert es **nur für den jeweiligen Charakter** (charakterspezifische Tastenbelegung), deine anderen Charaktere behalten ihre Tasten.

---

## Einstellungen

Das Einstellungsfenster öffnest du mit `/totemruf` oder über das Minimap-Symbol. Die Seitenleiste links ordnet die Seiten in Gruppen und zeigt, welche Anzeigen an sind. Auf den Seiten steht nur, was gerade etwas bewirkt; zeig auf eine Auswahl, und die Zeile unten erklärt sie.

| Seite       | Inhalt                                                                                                                                                  |
| ----------- | ------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Start**   | Ansicht (Runenkreis / Leiste), Schockleiste und Waffe des Mahlstroms an / aus, Gesamtlook (Stil und Platz von allem auf einmal), Inhalt (nach Elementen / eigene Sets), „Bereit?“ (Taste belegt? aktives Set?). |
| **Kreis**   | Sichtbar (nur mit Taste / bei Mausberührung / immer), nach dem Stellen, Stil, Größe, Position, Hilfszauber am Kreis. |
| **Leiste**  | Sichtbar, nach dem Stellen (Reihe schließen / ausblenden / offen lassen), Stil, Form, Größe, Abstand, Platz und Richtung, Hilfszauber. |
| **Schocks** | Schockleiste: nur im Kampf, Stil, Form, Anordnung, Platz. |
| **Mahlstrom** | Waffe des Mahlstroms: nur im Kampf, Form, Farbe bei 5 Aufladungen, Platz. |
| **Sets**    | Sets anlegen und bearbeiten (siehe [Totem-Sets](#totem-sets)).                                                                                          |
| **Tasten**  | Alle Tasten an einem Ort.                                                                                                                               |
| **Profile** | Profile wählen, anlegen, teilen (siehe [Profile und Teilen](#profile-und-teilen)).                                                                      |
| **Allgemein** | Was Kreis und Leiste zeigen (Restzeit, grau wenn zu weit, Ränge, Tooltips, Ruf-Animation), Spiel-Oberfläche, Sprache, Schrift und Größe dieses Fensters, Hilfe. |

<details>
<summary><b>Screenshots der Einstellungen (englische Oberfläche)</b></summary>

| Start | Allgemein |
| :---: | :---: |
| ![Start](docs/images/settings-start.png) | ![Allgemein](docs/images/settings-general.png) |

| Kreis | Leiste |
| :---: | :---: |
| ![Kreis](docs/images/settings-ring.png) | ![Leiste](docs/images/settings-bar.png) |

| Schocks | Mahlstrom |
| :---: | :---: |
| ![Schocks](docs/images/settings-shocks.png) | ![Mahlstrom](docs/images/settings-maelstrom.png) |

</details>

**Position ändern:** Unten links im Einstellungsfenster „Verschieben“ klicken, Kreis oder Leiste, Schocks und Mahlstrom mit der Maus ziehen, dann „Fertig“. „Zurücksetzen“ auf der Seite einer Anzeige stellt sie zurück.

**Bei Mouseover:** Kreis bzw. Leiste sind unsichtbar, bis die Maus über ihrer Stelle ist. Die unsichtbare Fläche bleibt anklickbar.

---

## Profile und Teilen

- Ein **Profil** enthält Sets, Ansicht (Kreis / Leiste), Inhalt, Verhalten und Hilfszauber. Mehrere Charaktere können dasselbe Profil nutzen.
- **Nicht** im Profil: Stile und Formen, Schockleiste und Waffe des Mahlstroms, Größe, Position, Minimap-Symbol und Sprache (sie gelten für alle deine Charaktere) sowie Tastenbelegungen. Ein fremdes Profil verschiebt also nie deinen Kreis und ändert nie deine Tasten.
- **Standard** bringt empfohlene Sets für Solo, Dungeon, Schlachtzug und PvP mit. „Empfohlene Sets“ stellt sie jederzeit wieder her.
- **Exportieren** macht aus dem aktiven Profil einen Text zum Kopieren (Strg+C). **Importieren**: Text mit Strg+V einfügen, die Vorschau prüfen, übernehmen. Ein Import legt immer ein neues Profil an und wird nur als Daten gelesen, nie als Code ausgeführt.

---

## Chatbefehle

| Befehl                                          | Wirkung                                                         |
| ----------------------------------------------- | --------------------------------------------------------------- |
| `/totemruf`                                     | Einstellungen öffnen.                                           |
| `/totemruf set <Name oder Nummer>`              | Aktives Set wählen.                                             |
| `/totemruf theme runes \| bar`                  | Design wechseln.                                                |
| `/totemruf sprache de \| en \| auto`            | Sprache wählen (wirkt nach `/reload`).                          |
| `/totemruf preview [erde\|wasser\|luft\|feuer]` | Vorschau des Kreises.                                           |
| `/totemruf close`                               | Einen offenen Kreis schließen.                                  |
| `/totemruf scan`                                | Erkannte Totems und Hilfszauber im Chat auflisten.              |
| `/totemruf info`                                | Client- und Addon-Informationen – hilfreich für Fehlerberichte. |
| `/totemruf debug`                               | Zusätzliche Meldungen zur Fehlersuche ein/aus.                  |

---

## Gut zu wissen

- **Ein Druck, ein Totem.** WoW erlaubt Addons nicht, mehrere Zauber automatisch nacheinander zu wirken. Darum stellt „Nacheinander“ ein Totem pro Tastendruck, und „Alle auf einmal“ nutzt den Blizzard-Zauber _Call of the Elements_.
- **Im Kampf** lassen sich Kreis, Leiste, Tasten und Sets ganz normal benutzen. Einstellungen, die gesicherte Schaltflächen ändern (Design, Profile, Sets bearbeiten), übernimmt Totemruf nach dem Kampf.
- **Laufzeiten im Kampf:** Der Client gibt Totem-Laufzeiten im Kampf nicht an Addons heraus. Totemruf merkt sich darum die Dauer jedes Totems, sobald du es einmal außerhalb des Kampfes gestellt hast, und rechnet im Kampf damit weiter. Wird ein Totem im Kampf zerstört, bemerkt Totemruf das erst nach dem Kampf.
- **Nur für Schamanen:** Auf anderen Klassen bleibt Totemruf inaktiv – kein Kreis, keine Leiste, kein Minimap-Symbol.
- **Dunkler Stil:** Unter *Start → Gesamtlook* wechseln die Anzeigen von Bronze zu einem flachen Look in Schwarz und Grau (dünne Rahmen, schlichte Tastenkürzel, graues Logo), der gut zu schlichten Aktionsleisten-Addons passt. *Ohne Rand* blendet auch die grauen Ränder aus.
- **Nacht-Stil:** *Start → Gesamtlook → Nacht* kleidet sie in Nachtblau mit feinen Goldlinien und runden Ecken (das Einstellungsfenster trägt diesen Look immer).
- **Spiel-Look, Rahmenlos, Spielerfenster:** Diese Looks kommen ohne Platten, Logo und Namen aus; fahre über ein Symbol, um seinen Namen zu sehen. „Rahmenlos“ ordnet kompakte Leiste, Schocks und Mahlstrom um deine Figur an, „Spielerfenster“ setzt sie an dein Spielerfenster. Stil und Platz jeder Anzeige änderst du auf ihrer eigenen Seite.
- **Mahlstrom im Kampf:** Das Spiel verbirgt Buffs im Kampf vor Addons, deshalb füllt es die Anzeige selbst. Bleibt sie im Kampf leer, beende einen Kampf, solange du noch Aufladungen hast: Totemruf merkt sich dann den Buff deines Clients.
- **Nur erlernte Totems** sind stellbar. Noch nicht erlernte erscheinen blass mit Schloss und werden nach dem Erlernen automatisch nutzbar.
- **Blizzard-Totemleiste:** Sie ist nach einer Neuinstallation ausgeblendet („Allgemein → Spiel-Oberfläche“). _Call of the Elements_ funktioniert dabei weiter.

---

## Fehler melden und Feedback

Totemruf ist ein Hobbyprojekt. Ich freue mich über jede Rückmeldung – über Fehler genauso wie über Ideen.

**So meldest du einen Fehler** (über die Kommentare auf der Projektseite bei CurseForge):

1. Was hast du gemacht, was ist passiert, was hättest du erwartet?
2. Die Ausgabe von `/totemruf info`.
3. Falls WoW eine Lua-Fehlermeldung zeigt: deren Text (z. B. mit dem Addon _BugSack_ aufgefangen).
4. Wenn möglich ein Screenshot.

Bitte hab Verständnis, wenn eine Antwort etwas dauert – das Projekt läuft neben Beruf und Alltag.

---

## Für Entwickler

Der Code ist auf Englisch dokumentiert. Einstieg:

- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) – Aufbau, Module, Datenfluss, gesicherter und ungesicherter Code
- [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) – Einrichtung, Konventionen, Tests (`python tools/run_tests.py`), Texturen, Release
- [docs/CLIENT.md](docs/CLIENT.md) – Eigenheiten des Clients von WoW Forever
- [CHANGELOG.md](CHANGELOG.md) – Änderungen je Version

---

## Autor, Rechte und Lizenz

**Autor:** rustybyte-v

© 2026 rustybyte-v. **Alle Rechte vorbehalten.**

Die **Totemruf Custom License 1.0** regelt die Nutzung des Addons. Maßgeblich ist die englische Fassung in [LICENSE](LICENSE). Die Datei enthält auch eine deutsche Übersetzung.

- **Nutzen und anpassen** – Du darfst Totemruf über autorisierte Vertriebswege wie die CurseForge-Projektseite und die CurseForge-App kostenlos herunterladen, installieren und automatisch aktualisieren. Du darfst das Addon für deinen persönlichen, nicht kommerziellen Gebrauch nutzen und anpassen.
- **Zeigen und vorstellen** – Du darfst Totemruf in Screenshots, Videos, Livestreams, Anleitungen und Rezensionen zeigen, auch wenn du damit Geld verdienst. Dabei darfst du das Addon weder weitergeben noch als dein eigenes ausgeben oder fälschlich den Eindruck erwecken, der Autor empfehle deine Inhalte.
- **Weitergabe und Wiederverwendung** – Für die Weitergabe des Addons oder einzelner Bestandteile, das Hochladen auf andere Plattformen und die Veröffentlichung geänderter Fassungen oder Übersetzungen brauchst du vorab die schriftliche Erlaubnis des Autors. Das gilt auch für die Verwendung von Code, Grafiken, Logo oder Texten in anderen Projekten und für kommerzielle Nutzungen, die die Lizenz nicht ausdrücklich erlaubt.
- **Gewährleistung** – Der Autor übernimmt keine Garantie für die Funktion, die Kompatibilität oder künftige Updates. Gesetzliche Rechte bleiben unberührt.

### KI-Einsatz und Grafiken

Das Totemruf-Logo und seine Varianten wurden mit der Bildgenerierung von ChatGPT (OpenAI) erstellt und für das Addon aufbereitet.

Die übrigen projektspezifischen Grafiken erzeugt das Skript `tools/generate_media.py`, die Element-Symbole zeichnet `tools/element_icons.py`. Die Teile des „Mondlicht“-Looks (Rahmen, Ränder, Leuchten, Mahlstrom-Punkte, -Bögen und -Abschnitte) wurden als Bogen mit der Bildgenerierung von ChatGPT gezeichnet und von `tools/import_designer_atlas.py` in Texturen geschnitten. Die Rechte an Inhalten Dritter verbleiben bei den jeweiligen Rechteinhabern.

### Inhalte Dritter

World of Warcraft®, World of Warcraft®: Forever™, Warcraft® und Blizzard Entertainment® sind Marken oder eingetragene Marken von Blizzard Entertainment, Inc. in den USA und/oder anderen Ländern. Zauber-Icons und Zaubernamen werden zur Laufzeit dynamisch aus dem Spielclient geladen und nicht mit der Software ausgeliefert. Totemruf ist ein unabhängiges, inoffizielles Fanprojekt und steht in keiner Verbindung zu Blizzard Entertainment, Inc. Das Projekt wird von Blizzard Entertainment, Inc. weder offiziell unterstützt noch gesponsert.
