# CurseForge description (Bobber's Journal)

Text for the project description on CurseForge (Markdown). The header image is the dark variant; CurseForge needs a public URL, which works once the repository is on GitHub (branch `main`).

```
![Bobber's Journal](https://raw.githubusercontent.com/N3zr0k/BobbersJournal/main/documentation/assets/BobbersJournal_Header_dunkel.png)

# Bobber's Journal

Your fishing journal for World of Warcraft. Bobber's Journal records every cast and catch, adds prices, places and statistics to the game's own fishing window and makes fishing more comfortable. Works in **Retail** and **WoW Forever**.

## Fishing window
A left click on the minimap button, the addon list entry or `/bob` opens the game's profession window on Fishing. No extra window: everything sits where you already look.
- **Forever:** new categories in the fishing window: **Caught fish** (all fish, caught ones in white, missing ones in grey), **Lures** and **Equipment** (poles and fishing enchants, sorted by bonus).
- Each fish page shows vendor and auction prices, a **price history** (7 days, 1 month, 1 year) with trend arrows, your stock in bags, bank and warband with its value, the **best places** to catch it (TomTom waypoint on click) and your fishing statistics.
- Lure pages show the required skill, the bonus, the duration and the vendors near you.
- **Retail:** your catches and zones are added to Blizzard's fish pages, and your fish fill the empty Classic page of the fishing journal.

## Catch tracking
Every cast, catch and miss is saved with zone, sub zone, coordinates, lure, fishing skill, time spent fishing and your fishing buffs. By-catch and junk are recorded too.

## Comfort
- **Cast by double click or key** (off by default). Set the key right in the options. Forever: optional weapon swap with the equipment manager (sets "Default" and "Fishing").
- **Lures:** set a favourite lure, apply lures automatically, fall back to the best lure in your bags, use the Oversized Bobber toy first.
- **Find Fish** tracking is switched on automatically if you want.
- Other fishing addons with their own cast shortcut are detected; you decide which one stays active.

## On screen
- **Session window:** time fished, catches, vendor value, auction value and income per hour, for the last session or the whole day.
- **Bobber display:** your zone figures while you fish, movable in Edit Mode.
- **Skill bar:** your fishing skill like the experience bar.
- **Tooltips:** skill split into base, lure, equipment and buffs; catches and counters of the zone; income per hour and catch places on fish.
- **Maps:** saved fishing vendors and teachers on the world map and minimap, with what they sell and teach.

## Prices
Vendor prices always. Auction prices and the price history need a scanning price addon: **Auctionator**, **TradeSkillMaster** or **Auctioneer**. Bobber's Journal does not scan the auction house itself.

## Options
Built with Blizzard's own settings system: fast, with tooltips, and the Defaults button works. Right click on the minimap button or `/bob options`.

## For addon authors
A public API (`BobbersJournalAPI`) gives other addons access to fish, zones, catches, bookmarks and more.

## Languages
English, German, French, Spanish (EU and Latin America), Italian, Portuguese (Brazil), Russian, Korean, Simplified and Traditional Chinese.

## Status
Beta. Please report bugs and ideas on GitHub.

Source and issues: https://github.com/N3zr0k/BobbersJournal
```
