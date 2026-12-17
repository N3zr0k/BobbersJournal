# Changelog

## 1.1.26-latest.1 (untested in game)
- Skill bar, bobber display and tooltip: buffs (food, lure, event buffs) are now one green sum and equipment one blue sum. Before, the equipment part was estimated from the game's total and could disappear when a buff was active. It is now read from the fishing bonus lines of all worn items (cached 2 s, cleared when the equipment changes); the old estimate is only the fallback. One new text ("Buffs") in all 11 languages.

## 1.1.25-latest.1 (untested in game)
- General > Casting: the key binding of the cast button can be set right there, with the game's own key binding row (the same as on its Key Bindings page). The game saves it when the settings window closes.
- Luacheck: all 36 warnings fixed (0 warnings / 0 errors). Unused code removed (old helper functions and variables in DiaryList.lua and PriceChart.lua), shadowed names renamed, the doubled text "Last scan" in the 11 language files merged.
- Fix (Forever fish list): Shift + click on a fish never got the item link (only the first return value was kept), so the chat link did not work and the name always went to the auction house search. Now the link is used as intended.

## 1.1.24-latest.1 (untested in game)
- Options rebuilt with Blizzard's own settings system (Blizzard_Settings_Shared, the same on Retail and Forever): General, Bobber, Lures and Session window are now vertical setting lists like the game's own pages. The game draws and pools the rows itself (only visible rows exist), so switching pages and moving the window no longer lay out a large page of our own. Dependent options are greyed out and indented under their main option; the Defaults button of the settings window works for our pages.
- Explanations are tooltips now (like Blizzard's settings); the option "Descriptions below the options" is gone.
- Casting: the key binding and other fishing addons are shown in the tooltip of the cast option.
- Favourite lure: a dropdown, filled when it opens, with the lures in the bags (with count) and, greyed, the other known lures. Dragging a lure onto a field is gone.
- The page of the session window still shows the window while it is open.
- Fix: the price log a little after login called a missing function ("price log: attempt to call a nil value").
- Unused texts removed from all 11 language files; one new text in all 11 languages.

## 1.1.23-latest.1 (untested in game)
- Lure scan: items whose data the server never delivers no longer keep the scan alive. Once everything is requested and nothing arrived for 10 seconds, the rest is dropped and the scan is marked as done, so it runs only once and does not start again at every login.
- `/bob probe` shows the state of the lure and pole scan.

## 1.1.22-latest.1 (untested in game)
- The own journal window (book design) was removed. Left click on the minimap button and the addon list entry, the button on the overview options page and `/bob` now open the profession window on Fishing (Retail: fishing journal, Forever: fishing window); a second click closes it. If the client cannot open it, a message points to the profession book. Right click and `/bob options` still open the settings.
- Options: clicks no longer lay out the whole page again. The page height is measured only when the page opens or a widget changed the layout (before: after every click, which re-laid-out all chained widgets); sliders, the key note, the debug buttons and the favourite lure field only touch the client when their value changed. With debug mode on, the chat shows how long each click takes ("options: click on ... in N ms"). Not measured in the game.
- API, bookmarks and the data are unchanged. The categories in the fishing window stay.
- New texts in all 11 languages (Open the fishing window; message when it cannot be opened)

## 1.1.21-latest.1 (untested in game)
- Session window is only shown while a fishing pole is equipped; it appears when one is equipped and hides when it is taken off (checked on login and on every equipment change). The options preview still shows it

## 1.1.20-latest.1 (untested in game)
- Other fishing addons with their own cast shortcut (FishingBuddy, BetterFishing, AllForOne Fishing; patterns are easy to extend in Cast.lua) are detected once after login. If casting is on, a popup asks per addon whether the shortcut of Bobber's Journal stays active ("Keep active" / "Turn off")
- The answer is stored account-wide (castConflict) and is not asked again; "Ask again about other fishing addons" in the Casting options resets it. While unanswered, our shortcut stays off; "Turn off" disables double click and key cast, "Keep active" no longer locks the options
- New texts in all 11 languages

## 1.1.19-latest.1 (untested in game)
- Vendors and teachers are recorded once: the first complete visit saves the NPC and marks it as done. Later visits only add new fishing items and refresh prices; nothing is checked again, nothing is removed automatically
- The "Remove the entry?" popup is gone (including its texts in all 11 languages). Wrong entries are no longer deleted by the game's own guess
- Vendor items with limited stock are saved and marked "limited" for good (flag ltd in the offer, text "limited" plus "N left" or "sold out" in all 11 languages); they stay known when sold out later
- Safer recording: a merchant window is saved only when it is completely loaded (all item links present, up to 3 delayed retries); a saved teacher with lessons is not scanned again

## 1.1.18-latest.1
- Session window: transparency can go down to 0 %; new option "Hide the border"

## 1.1.17-latest.1
- Session window: while its options page is open the window is shown (even when off), so position, transparency and size can be set

## 1.1.16-latest.1
- New session window (untested in game, off by default): time fished and catches, vendor value of everything caught, auction value of the fish (only with Auctionator, TradeSkillMaster or Auctioneer), income per hour. Click the title to switch between the last fishing session and the whole day (local midnight); a new session starts after a pause (5/10/15/30 min). Drag by the title; position, transparency and size are saved. Options page "Session window". Data in DB `fishSession`.

## 1.1.15-latest.1
- The green message after the pole was put on names the way to cast set in the options (e.g. "Shift + Double right click", the bound key, or both) instead of always saying "Double right click"; new text "Fishing rod equipped." in all 11 languages (replaces the old fixed sentence)

## 1.1.14-latest.1
- Options (untested in game, not measured): pages refresh only while shown and only once per call, dropdowns are rebuilt only when their shown value changes, widgets re-anchor and restyle only when their state changes, the height measurement runs one timer at a time; with debug mode on, the chat shows how long each page needed to refresh
- German text of the option "Cast method" is now "Wurf-Methode" (was the misspelled "Wirf-Methode")

## 1.1.13-latest.1
- Fix (Forever, untested in game): the equipment manager button used the TITLES tab (PaperDollSidebarTab3, icon region 0.32-0.46) instead of the equipment manager tab (PaperDollSidebarTab2); icon is read from that tab (atlas or texture with coords), fallback texture 514608 with 0.015625, 0.53125, 0.46875, 0.60546875, and the macro clicks PaperDollSidebarTab2
- Button position -14/-26

## 1.1.12-latest.1
- The equipment manager button looks like the tabs of the character screen (42x42, border atlas, yellow selected frame while the fishing gear is worn instead of the green tint) and sits at -14/-26 top right

## 1.1.11-latest.1
- The equipment manager button uses the icon of the character screen tab (texture 514608 with its own texture coordinates) instead of reading it from the tab
- Fix (Forever, untested in game): error "attempt to compare a secret number value (execution tainted by 'BobbersJournal')" in the status bars when the character frame was closed after the button of the equipment manager had opened it. The button is a secure button now (macro "/click CharacterMicroButton" and "/click PaperDollSidebarTab3", set out of combat and when the character frame opens or closes); our code no longer calls ToggleCharacter or the tab

## 1.1.10-latest.1
- The message for too little bag space now names the missing slots: "... Additional 1 bag slot needed." / "... N bag slots needed." (singular and plural; new texts in all 11 languages)

## 1.1.9-latest.1
- Fix (Forever, untested in game): swap with the equipment manager sets: the bag space needed is checked first (message "Not enough bag space ..." instead of the game's red "Equipment swap failed. Inventory is full."), a double click makes one swap and one message, and "Fishing rod equipped" is only shown when the pole is really in hand 0.6 seconds later; a failed swap forgets the remembered set swap

## 1.1.8-latest.1
- Fix (Forever, untested in game): after a switch to another profession tab the fishing list and page came back after a while. Causes found: `Skill.IsFishingLine` called every profession without a profession field "Fishing" when the client has no Fishing value in the profession enum (nil == nil); and the check "is the open window Fishing" only looked at the page's own info. Now the enum is only compared when it exists, the window's info and the base profession must also say Fishing, and the choice of another profession closes and forgets everything of ours at once (debug log: "another profession chosen")

## 1.1.7-latest.1
- Equipment manager (Forever, untested in game): new module GearSets. At start the gear worn is saved as the set "Default" (not when a pole is worn); the first time a pole is worn the gear then worn is saved as "Fishing". The weapon swap of the casting module uses them when the set "Fishing" exists: before every swap the gear worn (no pole in hand) is saved as "Default" again, then the set "Fishing" goes on, and back is the set "Default"; without a "Fishing" set it swaps as before. Fishing window: a button top right with the icon of the character screen's manager tab (green while the "Fishing" set is worn): left click opens the equipment manager, right click a menu to save the default or the fishing gear; closing the window with a pole worn and the "Fishing" set not worn asks whether to save it. Rows of items in the list "Equipment" that are in the "Fishing" set show the manager icon (green while worn); mouse over the row says "Saved in the equipment manager as: Fishing". New texts in all 11 languages
- Fishing window (Forever, untested in game): the fish hook at the favourite lure shows a tooltip ("Favorite lure", "Left click: open the settings"); a left click opens the lure page of the options (new text in all 11 languages; `BJ:OpenOptions("lures")`)

## 1.1.6-latest.1
- Fishing window (Forever, untested in game): lure pages have a section "Fishing statistics" below the vendors: tiles casts, catches and catch rate, then times applied, time fished and the catch rate without a lure (from the existing lure statistics; not for equipment)
- Fishing window (Forever, untested in game): the favourite lure set in the options (Cast > favourite lure) is marked with a fish hook (the texture of the fishing cursor, no arrow in the corner) left of its name in the list "Lures"; redrawn with the list
- Fix (Forever, untested in game): the duration of lures is read from the live item tooltip every time a lure page opens (and kept in `lureInfo`), also when the tooltip writes the unit in full ("10 minutes") while the game's format is the short form; the tooltip text is surfaced first, like for the saved tooltips
- Fishing window (Forever, untested in game): the line "Equip: Fishing +N" on the pages of the category "Equipment" is green as a whole, like the equip lines of the game's tooltips; the same for "Increases fishing: +N" on the lure pages

## 1.1.5-latest.1
- Fishing window (Forever, untested in game): when the tooltip of a lure, enchantment or pole is loaded (once per window), bonus, required skill and duration are saved in BobbersJournal_DB (`lureInfo[itemID] = { b, r, d, g }`), compared with what is saved and updated when they changed (the debug log notes "new" / "changed"); the lure list takes a changed bonus over. The page and the list use the saved values when the live tooltip does not give them
- Fix (Forever, untested in game): pages of lures show exactly the same lines in every case: "Requires Fishing (N)", "Increases fishing: +N", "Duration: ..." and nothing else (no special use, no tooltip text). The duration is found with the game's own duration formats (INT_SPELL_DURATION_MIN and so on), so it works in every language; the bonus comes from the saved lure list. The debug log (Options > Debug) lists the tooltip lines of every lure page
- Fix (Forever, untested in game): poles whose tooltip was not loaded at the first look kept no bonus for the rest of the session (the empty result was remembered); only a found bonus is kept now. An item once sorted into "Equipment" stays there, and the vendor hint of the page follows (equipment text for equipment, lure text for lures)

## 1.1.4-latest.1
- Fishing window (Forever, untested in game): pages in the category "Equipment" without a known vendor say "No vendor known for this equipment yet." (lures keep their text); new text in all 11 languages
- Fishing window (Forever, untested in game): the names in the lists "Lures" and "Equipment" have the colour of the item quality (grey, white, green, blue ...); items whose data is not loaded yet keep the normal colour and are coloured when the list is built again after loading. Fish stay as they were
- Fishing window (Forever, untested in game): the pages of the category "Equipment" show only two lines under the icon, "Requires Fishing (N)" (red when the skill is too low) and "Equip: Fishing +N" (the game's own word for "Equip:"), not the whole tooltip again; lures keep their page
- Item 273495 (PTR item) is left out of the lists for now: exclusion list `Lures.NOT_LURES`, one line to remove later
- Fishing window (Forever, untested in game): the category "Enchantments and equipment" is now called "Equipment" (all 11 languages)
- Fix (Forever, untested in game): the lists "Lures" and "Enchantments and equipment" were sorted by name because the category sorts its own entries; they now follow the bonus order (strongest first, equal bonus by name, no bonus last)
- Fishing window (Forever, untested in game): the bonus in the list is green for the equipped fishing pole as well (grey otherwise). Enchantments on worn gear are not marked: the game gives no safe way back from an enchantment on a worn item to its item

## 1.1.3-latest.1
- Fishing window (Forever, untested in game): the bonus "+N" in the list is grey; it turns green while that lure is active on the pole (read from the lure on the pole, redrawn on the inventory event and when the window opens, no timer)
- Fishing window (Forever, untested in game): the info under the icon of every lure, enchantment and pole is the same and in this order: "Requires Fishing (N)", "Increases fishing: +N", "Duration: ..." (duration read from the tooltip line that gives the bonus); item texts and a special use come below, not instead. Replaces the line "Fishing skill: +N" of the same version
- Fishing window (Forever, untested in game): the page of every lure, enchantment and pole starts with the line "Requires Fishing (N)" (red when the skill is too low, else white), taken from the item tooltip wherever it stands; the bonus line, the item texts and the special use follow below it, so special use no longer replaces it
- Fishing window (Forever, untested in game): the pages of lures, enchantments and poles show the fishing skill bonus ("Fishing skill: +N") under the icon; the lists "Lures" and "Enchantments and equipment" are sorted by it, strongest first, equal bonus by name, entries without a known bonus last; the rows show the bonus as a small green "+N" at the right edge (the name is shortened early enough, the amount in square brackets stays behind the name)

## 1.1.2-latest.1
- Fix (Forever, untested in game): the category list sometimes vanished from the left side for a moment. When the game built its list anew, our categories were only inserted at once if the data of ALL items was cached; with the lures, enchantments and poles (some IDs never deliver data) that was never true, so every new game list waited up to 2 seconds for our categories. Now only the fish data counts for that; the data of lures, enchantments and poles loads in the background once per window and the categories are built again when it is there. A mistake in the lure part can no longer take the fish category down
- Fishing window (Forever, untested in game): enchantments that the lure scan found (e.g. "Handschuhe - Angeln", recognised by the item name "Slot - Effect" or by an enchanting word in the tooltip) and all fishing poles (new quick pole scan by item class, plus poles seen at vendors) go into their own category "Enchantments and equipment"; their pages work like the lure pages, with the vendors that sell them. The rows of lures, enchantments and poles show the amount in the bags in square brackets

## 1.1.1-latest.1
- Casting (Forever, untested in game): the off hand (dual wield) was not put back after fishing, because it was equipped right after the main hand while the two-handed pole still blocked the slot. The off hand is now retried until it sits in its slot

## 1.1.0-latest.1
- Fishing window (Forever, untested in game): new category "Lures" behind "Caught fish" with all known lures (item IDs of `lureCatalog` in BobbersJournal_DB, shipped ones plus the in-game scan). The page on the right looks like a fish page without the auction house parts: icon and item texts (bonus, duration, description) on top, instead of "Locations" a section "Vendors" with the vendors that sell the lure, nearest first (yards, worked out once when the page is drawn; other continents follow sorted by zone), coordinates (TomTom waypoint on click) and the price at that vendor. New texts in all 11 language files
- Translations (untested in game, machine translated, not yet checked by native speakers): new language files esES, esMX, itIT, ptBR, ruRU, koKR, zhCN and zhTW, so every WoW client language has its own file; missing keys still fall back to English. Notes in the TOC for the new languages
- Options > Casting (untested in game): new dropdown "Cast method" - double click and key (default), double click only, or key only. Modifier, mouse button and click speed are greyed out for "key only"

## 1.0.61-latest.1
- Fish list (Forever, untested in game): trend arrows for every fish with a price of today; the list notes the current price of each fish before it reads coin and arrow (before only fish looked at had a point of today), and reads them again when the auction house is closed while the list is open
- API: Listen also reports "PRICES" when the auction prices were noted anew

## 1.0.60-latest.1
- Profession window (Forever, untested in game): the fish page closes completely when another profession is chosen (it was laid over that profession's recipe again)
- After a catch the fish list (amount, coin, arrow, grey/white) and an open fish or zone page are drawn anew, one second later while the fishing list is shown

## 1.0.59-latest.1
- Price chart (untested in game): all scan points 6 px

## 1.0.58-latest.1
- Price chart (untested in game): a point for every scan again (the last one larger), not only at the last price
- Fish page (Forever): the price range drawn as a scale: labels "Ø" and "Current" above their marks, low / average / high with dates below, a sentence where the current price lies, the last scan with its source

## 1.0.57-latest.1
- Auction house statistics (untested in game) only with an auction house addon that scans (Auctionator, TradeSkillMaster, Auctioneer): price chart, tiles, stock table, trend arrows and coins in the fish list, auction value per hour, chart in the journal; without one the fish page shows the vendor price and a note

## 1.0.56-latest.1
- Fish page (Forever, untested in game): locations as a ranking (rank disc, zone, catches, coordinates as TomTom link, share in percent, bar relative to the best spot)
- Fishing statistics: tiles (this character, account, per hour), characters with bars in their class colour, zones with catches and a bar for the chance, per hour as a small table; recipes stay as text

## 1.0.55-latest.1
- Fishing window (Forever, untested in game): the mark of the selected fish row is taken off when a recipe is chosen; the list keeps its scroll position on a refresh of the game (the position is read before the new list and set again after our category was inserted)

## 1.0.54-latest.1
- Fishing window (Forever, untested in game): recipes can be selected again while a fish page is open; a click on a recipe is recognised by the game's own click event (the row hooks got lost when the game set the row up again)
- Trend arrows and coins of a reused row are hidden at once when the game fills the row with another entry; the list moves below the "no results" text when the game shows or hides it, not one frame later (arrows and rows jumped when a filter was set)

## 1.0.53-latest.1
- Fish and zone pages (untested in game): the scroll position stays when the same page is drawn again (list refresh of the game, a section opened or closed); another page starts at the top

## 1.0.52-latest.1
- Fishing window (Forever, untested in game): after a list refresh the recipe the game selects again (e.g. Fischglas) is no longer shown as marked while a fish page is open

## 1.0.51-latest.1
- Fishing window (Forever, untested in game): the fish page no longer jumps back to a recipe (e.g. Fischglas) after a list refresh; a row button reused from a recipe left the "recipe clicked" flag on after a click on a fish

## 1.0.50-latest.1
- Fish page (Forever, untested in game): price chart, tiles, range and stock table 290 wide (were 300 and reached past the section heading); text blocks of the sections likewise

## 1.0.49-latest.1
- Fishing window (Forever, untested in game): fixed the error "bad argument #2 ... GetRecipeSchematic" when clicking a fish right after the list was rebuilt (since 1.0.48); our rows get their own click as soon as the game has set up the row (OnInitializedFrame)

## 1.0.48-latest.1
- Fishing window (Forever, untested in game): when the game builds its recipe list anew (happens more often with many players around), the category "Caught fish" goes into the new list at once instead of one frame later, so the list no longer jumps; the first list of a window and an empty game list (filters on) keep the later insert

## 1.0.47-latest.1
- Fish page (Forever, untested in game): figures below the price chart as tiles: auction price with the change over the chosen range (green / red), vendor price, average with the number of scans; a range row (low - high) with a bar for the current price and the dates of low, high and the last scan; stock and value as a table (quantity, auction, vendor for bags, bank and total)
- Options (Forever): "Hide the item texts below the icon" on the fish page; the Developer section no longer overlaps the option above it

## 1.0.46-latest.1
- Price chart (untested in game): the fill below the line is a 24 px band that fades out downwards (it filled down to the 0 as one block); the fill no longer reaches past the right edge when there is little data

## 1.0.45-latest.1
- Market report (untested in game): the current price in a smaller font (GameFontHighlightLarge)

## 1.0.44-latest.1
- Market report (untested in game): without chart (name, price, change, last scan)
- Price chart (fish page and journal): drawn like a stock chart: faint value lines, filled area with gradient below a 2 px line, a point only at the last price, the line runs flat to today; colours as before (aqua line, gold vendor price); range selection, labels, legend and hover tooltips stay

## 1.0.43-latest.1
- Fish list (untested in game): grey arrow to the right when the price is the same as on the day before (Media/Arrow_Flat.tga)
- Market report like a stock chart when hovering the arrow: name, current price large, change in coins and percent over the last 30 days (green / red / grey), date of the last scan, line chart with filled area, value lines with prices on the left, dates below

## 1.0.42-latest.1
- Fish list (untested in game): the trend arrow compares today's scan with the newest scan of an earlier day (several scans on one day count as one, like in the chart), without such a scan with the last daily price before today; before, the last two scans were compared, which were mostly from the same day and had the same price

## 1.0.41-latest.1
- Fish list (untested in game): amount in the bags, gold coin and arrow are read once when the profession window is opened and kept until it is closed (no queries and no changes while it is open; the amounts no longer follow the bags live); failed tooltip queries for the vendor price are not repeated for a minute
- Debug log (option Debug): "diary: new list from the game, called from ..." names the caller whenever the game rebuilds the list (the cause of the flicker)

## 1.0.40-latest.1
- Fix (Forever, untested in game): the list sat too high over the search and filter when the game set its anchors again; the top of the list is now compared with the real anchor and set to a fixed value (35 px, 91 px below the "no results" text)
- Fish list: the name is measured without the cut ("...") like the game does, so it is only shortened when it really does not fit; the gold coin is a texture at the right edge of the row (takes room from the name like the game's right symbols)

## 1.0.39-latest.1
- Fix (Forever, untested in game): "C stack overflow" when opening the profession window and the flicker of the list; moving the list below the "no results" text changed the anchors inside the ScrollBox's own update, which started the update again and again; the state is noted first and the move happens one frame later

## 1.0.38-latest.1
- Fix (Forever): error "bad argument #1 to GetNumPoints" in every pass over the list (the list was not moved below the game's "no results" text); the move is 56 px now
- Fish list (untested in game): rebuilt after the game's own recipe list: the amount uses the game's "Count" field of the row (" [n] ") and the name is only cut when row, amount and margins no longer fit (formula of ProfessionsRecipeListRecipeMixin:Init); the arrow stands in the margin left of the name (own graphics Media/Arrow_Up.tga and Arrow_Down.tga), no empty space in front of the names; the gold coin only for fish in the bags
- Against flicker: every change on a row is only made when its value changes (selection, colour, arrow, amount, width), and a pass cannot start itself; earlier flicker measures removed

## 1.0.37-latest.1
- Fish list (untested in game): the gold coin only for fish that are in the bags; the trend arrows use the game's up arrow turned (green up-right, red down-right), larger (22 px), and stand in front of the gold coin; new Media/Spacer.tga keeps room for the arrow in front of the names (only with a price addon)

## 1.0.36-latest.1
- Fix attempt (Forever, untested in game): the list flickered; the wide hooks into the game's page methods (1.0.33) and the hiding of the "no results" text (1.0.35) are removed
- The game's text "no results" (filters on) stays visible, our category starts below it
- The two filters "Fish caught" / "Fish not caught" are searched under several names of the game's filter menu (FilterDropdown, FilterButton ...); the debug log says whether the menu was found

## 1.0.35-latest.1
- Fix (Forever, untested in game): with the game's filters on (e.g. "Material vorhanden") the text "no results" of the game lay over the category "Caught fish"; it stays hidden while our category is in the list

## 1.0.34-latest.1
- Fix (Forever, untested in game): the list flickered since 1.0.33; the fish page is only put back when it is really not on top any more
- Fish list (untested in game), like stocks: gold coin in front of the name when the auction price is more than twice the vendor price; arrow at the right (green up-right: price rose, red down-right: fell against the scan before), only when the last scan took place today; needs a price addon

## 1.0.33-latest.1
- Fix attempt (Forever, untested in game): the fish page jumped back to the Fischglas while hovering a fish icon; now every refresh of the game's page (SelectRecipe, Refresh, ValidateControls, UpdateRecipeDescription, OnShow) puts the open fish page back a frame later (coalesced, no loop); the debug log names the call

## 1.0.32-latest.1
- Fishing window (Forever, untested in game): two filters of Bobber's Journal at the end of the game's filter menu, set apart by a divider and a heading: "Fish caught" and "Fish not caught" (both on by default, saved globally)

## 1.0.31-latest.1
- Fish list (untested in game): the amount in the bags is white
- Shift + left click on a fish in the list or on the icon of the fish page works like the reagents of a recipe (chat link, auction house search); fallback: the name goes into the search of the auction house when it is open

## 1.0.30-latest.1
- Fish list (untested in game): the amount in the bags stands in grey square brackets behind the name ("Name [11]"), nothing when there is none; follows bag changes
- Price chart: the auction price is read again when a fish page opens, so the chart ends with the price the addon reports now

## 1.0.29-latest.1
- Forever (untested in game): when the game selects a recipe on its own while a fish page is open, the fish page is put on top again a frame later; with the debug option on, the debug log names the caller of every such selection ("diary: Init ...") to find the reason for the jump to the Fischglas

## 1.0.28-latest.1
- Fix (Forever, untested in game): an open fish page jumped back to the Fischglas after a while; a recipe the game selects on its own (list refresh) no longer replaces the fish page, only a click on a recipe does

## 1.0.27-latest.1
- Fix (untested in game): the price chart kept old lines from earlier drawings (stray strokes after switching 7d / 1m / 1y or fish); all lines are hidden before each drawing now

## 1.0.26-latest.1
- Price chart (untested in game): range selection 7d / 1m / 1y next to the title (saved globally); 7d and 1m show one point per day (max 7 / 31), 1y one point per month; the time axis is the chosen range up to today, the line starts at the first value and the part before it stays empty, no line without values

## 1.0.25-latest.1
- Price chart (untested in game): no stray lines with few scans (no segment between points lying on top of each other); with several scans on one day only the newest one is shown, the others are ignored

## 1.0.24-latest.1
- Price chart (untested in game): round, smaller points; the chart always spans the full width up to today; the value column adapts to the width of the values; average and vendor lines are centred
- Price chart: hovering a point shows the price and the date of the scan as a tooltip
- Vendor price is read from the item tooltip first (C_TooltipInfo or a hidden tooltip), item info is the fallback

## 1.0.23-latest.1
- Price chart (untested in game): the vendor price line sits on the level of its value next to the line, the scale above it adapts in proportion (0 at the bottom)
- Fix: the chart showed only the scan points as soon as there were some, the older daily values were dropped; now both are shown (scan points plus one point per older day without a scan point)

## 1.0.22-latest.1
- Fish page (Forever, untested in game): sections moved further to the right with every opened section (the indent of the contents added up); fixed
- Price chart: the scale starts at 0, the vendor price is a gold line with its value at the line, no empty space for the legend without data
- "Fishing statistics" shows all values: caught by this character, account total and every character, catch chance per zone, per hour (fish, vendor and auction value), recipes that use the fish

## 1.0.21-latest.1
- Fish page (Forever, untested in game): three collapsible sections with headings like the list categories: "Prices and auction house", "Locations" (three best places with TomTom) and "Fishing statistics"; the collapse state is saved
- Price chart: thinner line, scale only by the auction prices (the vendor price no longer pulls the minimum down to 0), the line starts right of the value column, legend below each other: vendor price once, auction house (addon name), lowest / highest price with date, average, today or last scan with date, number of scans

## 1.0.20-latest.1
- Price history chart (untested in game): one point per auction house scan, the points connected by a line (replaces the daily bars); with Auctionator every new scan time is a point, without a scan time a changed price is one. Old data shows one point per day. Applies to the fish page in Forever and to the sales page of the journal

## 1.0.19-latest.1
- Fish page (Forever, untested in game): the scroll bar sits inside the page's frame (the template put it outside the window)
- Fish page: price history chart (auction price per day, average, vendor price as a constant line) in a dark variant of the journal's chart; shown with a price addon or when history exists

## 1.0.18-latest.1
- Fish page (Forever, untested in game): the favourite star was cut off at the right edge (the page is only 360 wide); the scroll area now has the full width and whole pixel sizes
- Headings "In stock", "Value of the stock", "Caught:" and "Best places:" use the heading font of the game's recipe page (GameFontNormal, aqua) with the text below in the description font

## 1.0.17-latest.1
- Fish page (Forever, untested in game): favourite star like the recipe page (right of the 225 wide name), icon ring with the quality of the fish
- Favourites: a bookmarked fish is listed in the category "Favourites" of the list (the game's own category when it exists) as well as in "Caught fish"
- Fish page shows vendor price and auction price (price addon), how often caught, the three best places with coordinates (left click sets a TomTom waypoint), stock in bags and bank and the value of that quantity
- Name of the fish uses the font of the recipe page in the item colour, wraps at 225 pixels

## 1.0.16-latest.1
- Fish page (Forever, untested in game): the name on the right uses the font of the recipe page (GameFontHighlightMed2) in the item colour, wraps at 225 pixels like the original

## 1.0.15-latest.1
- Fix (Forever, untested in game): the fish page uses the border of the game's recipe page (the texture "common-insideframe" of the form, which stays visible; only frames and texts of the form are hidden); the own border of 1.0.14 was removed
- Fish page: icon like the recipe page of the game (position 28/-28, no scaling, icon texture 53), description width 305

## 1.0.14-latest.1
- Fix (Forever, untested in game): fish not caught yet were missing in the category "Caught fish" because the game's filter ("show unlearned") hid them; the filter menu is no longer applied to our list, only the search
- Fish page: border of the recipe page (game's inset frame layout) drawn around the page; all tooltip lines of the fish (info, description, use) are shown

## 1.0.13-latest.1
- Fix (Forever, untested in game): the original recipes (e.g. Fischglas) could not show their page again after a fish page was open: the game's recipe selection is cleared when a fish is selected, every click on a recipe brings the recipe page back
- Fish page uses the frame and background of the game's recipe page (only the content of the form is hidden); the favourite star sits at the top right
- Fish not caught yet are grey, caught fish white (the label colour of the game's list button is overridden, the game recoloured it on every update)

## 1.0.12-latest.1
- New (Forever, untested in game): the Fishing window gets a collapsible category "Caught fish" (aqua heading) built like "Set up camp". It lists all fish of the fish list; caught fish in white, not caught fish in grey. Selecting a fish shows its page on the right (round icon, name, favourite star at the top right, description). Option "Show caught fish in the Fishing window" (on by default). Retail is unchanged

## 1.0.11-latest.1
- Fix (untested in game): the equipment part (pole "Equip: Fishing +5") was missing in the skill bar next to a lure when the game's modifier equals the lure bonus; the pole's own bonus is now read from its "Equip:" line (client-localised prefix, no word list) and shown as equipment

## 1.0.10-latest.1
- Fix (untested in game): the lure bonus in the skill bar/tooltip could pick up the fishing pole's own "+N Fishing" line (e.g. +5 pole, +25 lure showed +20 / wrong split). The pole's "Equip:" line is skipped, a pole without any skill value is fine, the lure is identified language independent first (lure item ID -> known/catalogue bonus, then the tooltip line type "item enchantment"), and the text fallback finds the lure line by the lure word ("Angelköder", "Fishing Lure", "Appât de pêche", ...) or by the "+N (duration)" shape. The bonus of the known lure item is used first, otherwise the last matching line of the pole tooltip (the temporary enchant).

## 1.0.9-latest.1
- Zone map: explored areas are drawn uncovered over the covered base map (Retail)

## 1.0.8-latest.1
- Fix: Deviate Fish and Darkshore Grouper were shown as junk instead of fish (added to the fish catalogue)

## 1.0.7-latest.1
- Fix: the logo of the minimap/compartment tooltip showed up on every other tooltip

## 1.0.6-latest.1
- Catch tracking: also settles a cast on LOOT_READY (auto loot, loot addons) and waits up to 2 s for the loot after the fishing ends; debug output says why a loot was not counted

## 1.0.5-latest.1
- BetterFishing installed: the casting options (double click, key, one-key fishing, automatic lures) are disabled with a note
- BetterFishing WeaponSwap installed: its weapon swap is used and our weapon swap option is disabled with a note

## 1.0.4-latest.1
- Skill bar: no segment dividers any more
- Forever: optional one-key fishing (off by default): the cast key reels in the fish while the bobber is out (untested in game)

## 1.0.3-latest.1
- Skill bar: uses the size and segments of the game's own experience bar (Retail 571 x 17, Forever 1192 x 17), hangs below the lowest experience or reputation bar and follows its width (Edit Mode size), scale and visibility
- Fishing log with catches, misses, zone, coordinates, lure, skill, buffs and time spent fishing
- Journal in book design: fish, junk, lures, zones, vendors and teachers, with maps, sales page, search and bookmarks (TomTom route for vendors)
- Sales page: vendor and auction prices (Auctionator, TSM or Auctioneer), value of your stock, income per hour and a one-year price chart
- Vendors and teachers: goods, prices, requirements and services; learned recipes are marked
- Fishing journal pages (Retail): your catches and fish in Blizzard's fishing journal
- Cast by double click or key (off by default), optional lure and weapon swap on Forever
- Fishing tooltip, bobber display, skill bar, minimap button and addon compartment entry
- Fix: error message "ADDON_ACTION_BLOCKED" when pressing the double click key in combat
