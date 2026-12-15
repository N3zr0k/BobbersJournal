# Developer

- Module: `BobbersJournal:RegisterModule(name)` mit optionalen `OnInitialize` / `OnEnable`.
- Ereignisse: `BobbersJournal:RegisterEvent(event, key, fn)`; `fn(event, ...)`, Fehler werden abgefangen (`BobbersJournal.lastError`).
- Daten: `Core/DB.lua` (Schema im Kopfkommentar), Schreiben nur durch das Tracker-Modul.
- Öffentliche Schnittstelle für andere Addons: siehe `API.md`.
- Ladereihenfolge: `BobbersJournal.xml`.
- Mitgelieferte Listen: `Modules/Data/Retail/` und `Modules/Data/Forever/` mit `Fishs.lua` (`Catalog.AddFish(level, mask, {itemIDs})`), `Vendors.lua` (`Catalog.AddVendor(npcID, {n, map, x, y, trainer, items})`) und `Recipes.lua` (`Catalog.AddRecipe(recipeID, name, {fishItemIDs})`). Jede Datei tut nur auf ihrem Client etwas. Händler und Rezepte werden mit den im Spiel gesammelten Daten der Datenbank zusammengeführt (die Datenbank gewinnt).

## Localization

One file per WoW client language in `Locales/` (`enUS`, `deDE`, `frFR`, `esES`, `esMX`, `itIT`, `ptBR`, `ruRU`, `koKR`, `zhCN`, `zhTW`), all listed in `BobbersJournal.xml`. `Core/Core.lua` loads `enUS` first and then the client language over it, so missing keys fall back to English. The English text is the key. A new text needs an entry in every file; keep the placeholders (`%s`, `%d`, `%%`) of the English text. Positional placeholders (`%1$s`, `%2$s`) are allowed when a language needs another word order. Apart from `enUS`, `deDE` and `frFR` the files are machine translations that no native speaker has checked yet. The addon sets no fonts of its own, so the game's default fonts show the Cyrillic, Korean and Chinese characters.

## Libraries
Eingebettet in `BobbersJournal/Libs/` (nicht bearbeiten), geladen über `Libs/Libs.xml`: LibStub, CallbackHandler-1.0, LibDataBroker-1.1, LibDBIcon-1.0. Der Code nutzt sie nur über `LibStub(name, true)`. Fehlen sie, gibt es kein Minimap-Icon (kein Rückfall).

## Number display

All value and percent texts come from `ns.Format` (`Core/Helper/Format.lua`): `Value(count, fraction, plain)` gives "24 (15 %)" (count white, percent Bobber beige), `Percent(fraction, plain)` and `Count(n, plain)`. `plain = true` is for pages on parchment. Change colours and the percent notation in that file only.
- Optionen (`Core/Options.lua`): Blizzards Settings-System wie bei den Spielseiten (`Settings.RegisterVerticalLayoutSubcategory`, `Settings.RegisterProxySetting`, `Settings.CreateCheckbox/CreateDropdown/CreateSlider`, `CreateSettingsButtonInitializer`, Abhängigkeiten über `SetParentInitializer`). Übersicht als kleine Canvas-Seite. Erklärungen als Tooltip. Der Rauchtest (`tests/mock.lua`) liest und schreibt jede Einstellung einmal.
