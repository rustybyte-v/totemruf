<p align="center">
  <img src="docs/images/logo-crest.png" alt="Totemruf-Logo" width="128">
</p>

<h1 align="center">Totemruf</h1>

<p align="center">
  Totems stellen mit einer Geste – Kreismenü und Totemleiste für Schamanen auf <b>WoW Forever</b>.<br>
  Version 1.0.0-beta.4 (Beta) · getestet mit WoW Forever 1.60.1 (Build 71346, Interface 16001)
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
- **Leiste** – eine Totemleiste im Blizzard-Stil. Ein Klick auf ein Element oder Set öffnet darüber die passenden Totems.
- **Klassisch oder Sets** – entweder Element → Totem, oder deine eigenen **Totem-Sets** (z. B. Solo, Dungeon, Schlachtzug, PvP) mit 1 bis 8 Totems.
- **Hilfszauber** – Totemic Call, Totemic Recall und Call of the Elements am Kreis und in der Leiste.
- **Laufzeiten** – die Restzeit gestellter Totems direkt im Kreis und in der Leiste.
- **Ränge** – auf Wunsch alle erlernten Ränge eines Totems, nicht nur den höchsten.
- **Profile** – Einstellungen und Sets als Profile, auch für mehrere Charaktere, zum Teilen als Text.
- **Deutsch und Englisch** – alle Texte in beiden Sprachen.

Totemruf verändert **keine** Blizzard-Tastenbelegungen und nimmt dir keine Entscheidung ab: Jeder Tastendruck oder Klick stellt höchstens ein Totem, so wie es die Spielregeln verlangen.

---

## So sieht es aus

### Runenkreis

|                                 Set-Auswahl                                  |                                 Totems eines Sets                                 |                             Klassisch: Elemente                             |
| :--------------------------------------------------------------------------: | :-------------------------------------------------------------------------------: | :-------------------------------------------------------------------------: |
| ![Runenkreis mit der Auswahl der vier Sets](docs/images/ring-set-choice.png) |    ![Runenkreis mit den Totems des Sets Solo](docs/images/ring-set-totems.png)    | ![Runenkreis mit den vier Elementen](docs/images/ring-classic-elements.png) |
|        Jedes Set mit eigenem Icon; der Stern markiert das aktive Set.        | In der Mitte das Set-Icon, außen die Totems. Gesperrte Totems tragen ein Schloss. |        Erde, Wasser, Luft und Feuer. Außen am Rand die Hilfszauber.         |

Die kleinen Tasten-Schilder (R, T, F, G) zeigen die belegten Feldtasten 1-4 (möglich: 1–8).

### Leiste

|                                      Waagerecht mit Sets                                      |                                Waagerecht, klassisch                                 |                                         Senkrecht                                          |
| :-------------------------------------------------------------------------------------------: | :----------------------------------------------------------------------------------: | :----------------------------------------------------------------------------------------: |
| ![Waagerechte Leiste mit Sets und geöffneter Totemreihe](docs/images/bar-horizontal-sets.png) | ![Waagerechte Leiste mit den vier Elementen](docs/images/bar-horizontal-classic.png) | ![Senkrechte Leiste mit seitlich geöffneter Totemreihe](docs/images/bar-vertical-sets.png) |
|                     Über dem gewählten Set öffnet sich seine Totemreihe.                      |                   Die kleinen Zahlen zeigen den Rang eines Totems.                   |                  Die Reihe öffnet seitlich, der Set-Name steht darunter.                   |

Links sitzt das Totemruf-Logo: Ein Klick klappt die Leiste ein und aus. Rechts nach dem Trennstrich folgen die Hilfszauber.

---

## Installation

1. Lade das ZIP von der Projektseite herunter.
2. Entpacke es nach `World of Warcraft/_forever_/Interface/AddOns/`. Danach muss es den Ordner `Interface/AddOns/Totemruf/` mit der Datei `Totemruf.toc` geben.
3. Starte WoW Forever und aktiviere **Totemruf** in der Addon-Liste der Charakterauswahl.

Ein Update installierst du genauso: den alten Ordner `Totemruf` ersetzen. Deine Einstellungen bleiben erhalten.

---

## Schnellstart

Nach der Installation steht der Runenkreis in der Bildschirmmitte und lässt sich sofort mit der Maus bedienen.

1. Gib im Chat `/totemruf` ein oder klicke auf das Totemruf-Symbol an der Minimap. Das Einstellungsfenster öffnet sich.
2. Wähle unter **Allgemein** das Design: **Runenkreis** oder **Leiste**.
3. Wähle die Darstellung: **Klassisch** (Element → Totem) oder **Sets**. Ein Standard-Profil mit den Sets Solo, Dungeon, Schlachtzug und PvP ist schon angelegt.
4. Belege unter **Tastenbelegung** die Taste **„Kreis / Leiste öffnen“**, z. B. die mittlere Maustaste.
5. Schiebe Kreis oder Leiste an die gewünschte Stelle (*Allgemein → Größe & Position*) und lege unter *Kreis* bzw. *Leiste* fest, ob sie nur per Taste, bei Mouseover oder immer erscheinen – fertig.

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
| Feldtaste 1–8 drücken                                                             | Wählt Feld 1–8 des offenen Kreises – wie ein Klick.          |

Der Rechtsklick wirkt nur, solange die Maus über dem sichtbaren Kreis ist. Überall sonst bleibt er deine normale Kamera- und Bewegungstaste.

### Leiste

- Ein Klick auf ein Element oder Set öffnet darüber (senkrecht: daneben) die Totemreihe. Ein Klick auf ein Totem stellt es.
- **Geste wie im Kreis:** Halte die Taste „Kreis / Leiste öffnen“ – die Leiste erscheint. Zeige auf ein Element oder Set: Seine Reihe öffnet sich ohne Klick. Lass über einem Totem los: Es wird gestellt. Lässt du woanders los, bleibt die Leiste zum Klicken offen; der nächste Tastendruck blendet sie wieder aus.
- Eine Set-Taste mit „Auswahlkreis“ öffnet direkt die Reihe ihres Sets; über einem Totem loslassen stellt es.
- Das Logo links klappt die Leiste ein und aus. Wechselst du das Set, klappt sie automatisch wieder auf.
- **Eine Reihe zum Blättern** (*Leiste → Aufbau*): Die Leiste zeigt immer nur ein Element oder Set mit all seinen Totems (bis zu 8), immer gleich breit. Die Pfeile daneben (hoch: weiter, runter: zurück) oder Klick / Rechtsklick auf die erste Kachel blättern – bei Sets wechselt damit auch das aktive Set, genau wie mit den Tasten „Nächstes/Vorheriges Set“.
- Feldtaste 1–8 stellt das Totem 1–8 der offenen Reihe.

---

## Totem-Sets

![Reiter Sets: Liste der Sets links, Editor rechts](docs/images/settings-4-sets.png)

Ein Set ist eine Liste aus **1 bis 8 Totems** in fester Reihenfolge. Die Reihenfolge ist zugleich die Position im Kreis (oben beginnend, im Uhrzeigersinn).

- **Icon und Name** – Klick auf das Icon öffnet die Auswahl aus den Blizzard-Icons. „Auto“ verwendet das Icon des ersten Totems.
- **Totems** – Zeile anklicken, um das Totem zu ändern. Mit den Pfeilen sortieren, mit dem roten Symbol entfernen.
- **Verhalten** – was die Set-Taste tut:

| Verhalten           | Wirkung                                                                                                       |
| ------------------- | ------------------------------------------------------------------------------------------------------------- |
| **Auswahlkreis**    | Öffnet einen Kreis mit den Totems des Sets.                                                                   |
| **Nacheinander**    | Jeder Tastendruck stellt das nächste Totem der Liste. Nach einer einstellbaren Pause beginnt es wieder vorne. |
| **Alle auf einmal** | Stellt die angehakten Totems (je Element eines) mit _Call of the Elements_.                                   |

- **Aktives Set** – der Stern markiert das Set, das die Taste „Aktives Set“ benutzt. Umschalten per Klick auf den Stern, Shift-Klick auf ein Set, mit den Tasten „Nächstes/Vorheriges Set“ oder mit `/totemruf set Name`.
- **Aktiv in** – mit „Automatisch wechseln“ wird ein Set beim Betreten von Welt, Dungeon, Schlachtzug oder PvP von selbst aktiv. Von Hand kannst du jederzeit wechseln.
- Beim Set-Wechsel zeigt der Kreis kurz das neue Set, die Leiste öffnet dessen Reihe.

---

## Tastenbelegungen

![Reiter Tastenbelegung](docs/images/settings-5-keybindings.png)

Alle Tasten lassen sich im Reiter **Tastenbelegung** (Feld anklicken, Taste drücken, ESC bricht ab) oder in Blizzards Tastenbelegung unter _AddOns → Totemruf_ festlegen.

| Aktion                        | Wirkung                                                                                      |
| ----------------------------- | -------------------------------------------------------------------------------------------- |
| **Kreis / Leiste öffnen**     | Öffnet den Kreis bzw. die Leiste (halten, zeigen, loslassen).                                |
| **Aktives Set**               | Führt das aktive Set aus – je nach dessen Verhalten.                                         |
| **Nächstes / Vorheriges Set / Element** | Sets: macht das nächste bzw. vorherige Set aktiv. Klassisch: öffnet das nächste bzw. vorherige Element. Auch im Kampf. |
| **Feld 1–8** (aufklappbar)    | Wählt ein Feld des offenen Kreises oder der offenen Reihe, sonst ein Totem des aktiven Sets. |
| **Set 1–6** (Erweitert)       | Eine eigene Taste pro Set.                                                                   |

Totemruf belegt nie von sich aus eine Taste – welche Tasten es nutzt, legst du selbst fest. Wählst du eine schon belegte Taste, übernimmt Totemruf sie wie Blizzards Tastenbelegung und zeigt an, welche Aktion sie verloren hat. Seine Tasten speichert es **nur für den jeweiligen Charakter** (charakterspezifische Tastenbelegung), deine anderen Charaktere behalten ihre Tasten.

---

## Einstellungen

Das Einstellungsfenster öffnest du mit `/totemruf` oder über das Minimap-Symbol. Jeder Reiter steht für einen Anwendungsfall. Ein Info-Symbol (ⓘ) an jedem Abschnitt erklärt ihn genauer.

| Reiter             | Inhalt                                                                                                                                                                                                   |
| ------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Allgemein**      | Design, Größe und Position, Darstellung (Klassisch/Sets), Anzeige (Laufzeiten, Ränge, Tooltips, Ruf-Animation), Oberfläche (Minimap-Symbol, Blizzard-Totemleiste), Einstellungsfenster (Größe, Schrift). |
| **Kreis**          | Anzeigen (nur per Taste / bei Mouseover / immer), Verhalten nach dem Stellen, Hilfszauber am Kreis mit Position.                                                                                         |
| **Leiste**         | Anzeigen, Totemreihe nach dem Stellen (schließen / verblassen / offen lassen), Größe, Abstand, Ausrichtung, Set-Namen, Logo, Hilfszauber in der Leiste.                                                  |
| **Sets**           | Sets anlegen und bearbeiten (siehe [Totem-Sets](#totem-sets)).                                                                                                                                           |
| **Tastenbelegung** | Alle Tasten an einem Ort.                                                                                                                                                                                |
| **Profile**        | Profile wählen, anlegen, teilen (siehe [Profile und Teilen](#profile-und-teilen)).                                                                                                                       |

<details>
<summary><b>Screenshots aller Reiter</b></summary>

|                        Allgemein                        |                             Allgemein (unten)                             |
| :-----------------------------------------------------: | :-----------------------------------------------------------------------: |
| ![Reiter Allgemein](docs/images/settings-1-general.png) | ![Reiter Allgemein, gescrollt](docs/images/settings-1-general-window.png) |

|                      Kreis                       |                      Leiste                      |
| :----------------------------------------------: | :----------------------------------------------: |
| ![Reiter Kreis](docs/images/settings-2-ring.png) | ![Reiter Leiste](docs/images/settings-3-bar.png) |

|                           Leiste (Aussehen)                           |                        Profile                         |
| :-------------------------------------------------------------------: | :----------------------------------------------------: |
| ![Reiter Leiste, Aussehen](docs/images/settings-3-bar-appearance.png) | ![Reiter Profile](docs/images/settings-6-profiles.png) |

</details>

**Position ändern:** Unter _Allgemein → Größe & Position_ „Position bearbeiten“ anhaken, Kreis oder Leiste mit der Maus ziehen, „Position fixieren“ klicken.

**Bei Mouseover:** Kreis bzw. Leiste sind unsichtbar, bis die Maus über ihrer Stelle ist. Die unsichtbare Fläche bleibt anklickbar.

---

## Profile und Teilen

- Ein **Profil** enthält Sets, Design, Darstellung, Verhalten und Hilfszauber. Mehrere Charaktere können dasselbe Profil nutzen.
- **Nicht** im Profil: Größe, Position, Minimap-Symbol, Sprache und Tastenbelegungen. Ein fremdes Profil verschiebt also nie deinen Kreis und ändert nie deine Tasten.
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
- **Dunkler Stil:** Unter *Allgemein → Darstellung → Stil* wechseln Kreis und Leiste von Bronze zu einem flachen Look in Schwarz und Grau (dünne Rahmen, schlichte Tastenkürzel, graues Logo), der gut zu schlichten Aktionsleisten-Addons passt. *Ohne Rand* blendet auch die grauen Ränder aus.
- **Nur erlernte Totems** sind stellbar. Noch nicht erlernte erscheinen blass mit Schloss und werden nach dem Erlernen automatisch nutzbar.
- **Blizzard-Totemleiste:** Sie lässt sich ausblenden („Allgemein → Oberfläche“). _Call of the Elements_ funktioniert dabei weiter.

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

Die übrigen projektspezifischen Grafiken erzeugt das Skript `tools/generate_media.py`. Die Rechte an Inhalten Dritter verbleiben bei den jeweiligen Rechteinhabern.

### Inhalte Dritter

World of Warcraft®, World of Warcraft®: Forever™, Warcraft® und Blizzard Entertainment® sind Marken oder eingetragene Marken von Blizzard Entertainment, Inc. in den USA und/oder anderen Ländern. Zauber-Icons und Zaubernamen werden zur Laufzeit dynamisch aus dem Spielclient geladen und nicht mit der Software ausgeliefert. Totemruf ist ein unabhängiges, inoffizielles Fanprojekt und steht in keiner Verbindung zu Blizzard Entertainment, Inc. Das Projekt wird von Blizzard Entertainment, Inc. weder offiziell unterstützt noch gesponsert.
