![Bobber's Journal](documentation/assets/BobbersJournal_Header_hell.png)

# Bobber's Journal

Angel-Tagebuch und Verbesserungen für den Beruf Angeln in World of Warcraft (WoW Forever und Retail).

> **Status 1.0.9-latest.1:** In Retail getestet. **WoW Forever ist noch nicht getestet** (bisher nur per Mock-Test geprüft), dort kann es Fehler geben.

## Funktionen
- **Fangdaten:** Würfe, Fänge, Fehlwürfe, Gebiet und Subzone, Koordinaten, Köder, Angelfertigkeit, Serverstunde, Angelzeit und Angelbuffs mit Quelle. Beifang wird mit Item-Klasse gespeichert.
- **Angelfenster statt eigenem Journal:** Linksklick auf das Minimap-Symbol, den Addon-Eintrag und `/bob` öffnen direkt das Berufefenster mit dem Angeln-Tab (Retail: Anglertagebuch, Forever: Angelfenster mit den Kategorien Geangelte Fische, Köder und Ausrüstung). Fische, Köder, Zonen, Preise und Statistik stehen dort.
- **Auswerfen per Doppelklick oder Taste** (standardmäßig aus). Auf Forever optional mit Waffenwechsel: Waffen merken, Angel anlegen, nach 5 m oder nach dem Kampf zurück.
- **Tooltip** am Zauber „Fischen“: Fertigkeit, Zähler und Fangliste der Zone. Retail zeigt zusätzlich die Fertigkeit je Erweiterung.
- **Schwimmer-Anzeige:** transparent mit Logo, frei verschiebbar (Optionen → Position bearbeiten).
- **Minimap-Icon** und Eintrag im Addon-Compartment.
- **API für andere Addons:** `BobbersJournalAPI`, siehe `documentation/API.md`.

## Bedienung
- `/bob` öffnet das Angelfenster, `/bob options` die Einstellungen, `/bob probe` zeigt Fertigkeitsdaten für Fehlerberichte, `/bob export` listet Item-Daten zum Kopieren (Entwicklerwerkzeug).
- Taste fürs Auswerfen: Optionen → Tastaturbelegung → AddOns.

## Installation
Ordner `BobbersJournal` nach `Interface/AddOns` kopieren.

## Daten
Gespeichert in `BobbersJournal_DB` (Fangdaten, Lesezeichen) und `BobbersJournal_Settings` (Einstellungen), beide kontoweit.

## Entwickler
`documentation/DEVELOPER.md`, `documentation/API.md`, `documentation/PORTPLAN.md`. Basis ist der Angel-Code aus Glimpse: Professions.

## Lizenz
Alle Rechte vorbehalten (siehe `LICENSE`).
