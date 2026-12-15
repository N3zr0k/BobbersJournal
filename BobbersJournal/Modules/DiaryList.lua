local _, ns = ...
local BJ, Flavor, Skill = ns.BJ, ns.Flavor, ns.Skill
local L = BJ.L
-- Forever: adds one collapsible category "Caught fish" (aqua heading) with the caught fish to the recipe list of the Fishing
-- window (same Blizzard window as Retail: Professions frame, game type camelot), built like the category "Set up camp".
-- Retail: the pages of the game's fishing journal (profession window) that Blizzard leaves empty (all but Midnight). When one is opened,
-- two categories (common / uncommon fish) with the fish of that expansion (our catalogue) are inserted into the list's data provider, built like
-- Blizzard's own nodes (see Professions.GenerateCraftingDataProvider). Hooks only (hooksecurefunc / callbacks).
-- Our entries are no real recipes: their click does nothing, so the Blizzard recipe page is never asked about them.
-- Inserted one frame after the list was set, because Blizzard selects the first recipe at once. Not tested in the game.
local M = BJ:RegisterModule("DiaryList")

local GROUP_FAVORITE, GROUP_LEARNED = 1, 2 -- Blizzard: Group = Favorite 1, Learned 2, UnlearnedDivider 3, Unlearned 4
local hooked
local FOREVER = Flavor.current == Flavor.FOREVER
local CAUGHT_ID = -9100 -- category ID of "Caught fish" (Forever)
local LURES_ID = -9101 -- category ID of "Lures" (Forever)
local GEAR_ID = -9102 -- category ID of "Equipment" (Forever): enchantments and fishing poles
local GAME_FAVORITES_ID = -1 -- category ID of "Favourites" in the game's list (favoritesCategoryID in Blizzard_Professions.lua)

local function frame() return ProfessionsFrame and ProfessionsFrame.CraftingPage end

--- Expansion level (0 Classic, 1 Burning Crusade ...) of the fishing skill line that is open, nil for any other page.
local function openLevel()
  local page = frame()
  local info = page and page.professionInfo
  if type(info) ~= "table" then return nil end
  for index, id in ipairs(Skill.LINE_IDS) do
    if id == info.professionID then return index - 1 end
  end
end

-- fallback for the quality: the colour of the first tooltip line (the item name) is the quality colour
local function firstLineQuality(id)
  local lines = BJ.DB:ItemTooltip(id)
  local c = lines and lines[1]
  if not c then return nil end
  for q = 0, 8 do
    local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if qc and math.abs(qc.r - c.r) < 0.02 and math.abs(qc.g - c.g) < 0.02 and math.abs(qc.b - c.b) < 0.02 then return q end
  end
end

local function searchText()
  local page = frame()
  if page and page.RecipeList and page.RecipeList.SearchBox then return (page.RecipeList.SearchBox:GetText() or ""):lower() end
  return ""
end

--- Is the open window the Fishing page? (Forever: the skill line of the page is Fishing, skillLine 356.)
local function isFishingInfo(info)
  return type(info) == "table" and (info.professionID == Skill.LINE or Skill.IsFishingLine(info) == true)
end

--- Every source that names the open profession must say Fishing: the page's own info, the window's info and the base profession of
--- the trade skill UI. One of them naming another profession is enough for "no" (after a tab switch some of them are updated later
--- than others; the list of the other profession must never get our categories).
local function isFishingPage()
  local page = frame()
  local info = page and page.professionInfo
  if not isFishingInfo(info) then return false end
  local window = ProfessionsFrame and ProfessionsFrame.professionInfo
  if type(window) == "table" and not isFishingInfo(window) then return false end
  local base = C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetBaseProfessionInfo()
  if type(base) == "table" and base.professionID ~= nil and not isFishingInfo(base) then return false end
  return true
end

--- Forever: item IDs of all fish of the list: the shipped catalogue plus everything we recorded, without junk.
local function caughtIDs()
  local seen, ids = {}, {}
  local function add(id)
    if not seen[id] and not BJ.API.IsJunk(id) then seen[id] = true ids[#ids + 1] = id end
  end
  for id, mask in pairs(ns.Catalog.fish) do
    if Flavor.Matches(mask, Flavor.current) then add(id) end
  end
  for _, f in ipairs(BJ.API.GetFishList(Flavor.current)) do add(f.itemID) end
  return ids
end

--- Forever: entries of the category "Caught fish" = all fish of the list; caught ones white, the others grey (the item data is loaded at this point, see onProvider).
local function caughtFish()
  local list, search = {}, searchText()
  for _, id in ipairs(caughtIDs()) do
    local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or BJ.DB:ItemName(id)
    local caught = BJ.API.GetCaught(id, true) > 0
    -- our two filters in the filter menu of the game (both on by default)
    local hidden = (caught and BJ.settings.filterCaught == false) or (not caught and BJ.settings.filterMissing == false)
    if name and not hidden and (search == "" or name:lower():find(search, 1, true)) then
      list[#list + 1] = {kind = "fish", id = id, name = name, caught = caught}
    end
  end
  table.sort(list, function(a, b) return strcmputf8i(a.name, b.name) < 0 end)
  return list
end

--- Forever: item IDs of all known lures (the list in the saved data: ns.Catalog.Lures, shipped ones plus the in-game scan).
local function lureIDs()
  local ids, seen = {}, {}
  for id in pairs(ns.Catalog.Lures()) do ids[#ids + 1] = id seen[id] = true end
  for id in pairs(ns.Catalog.Poles()) do if not seen[id] then ids[#ids + 1] = id end end -- (poles are listed with the enchantments)
  return ids
end

local bonusCache = {}
local gearSet = {} -- item IDs that were sorted into the category "Equipment"
--- Fishing skill bonus of a lure, enchantment or pole (catalogue first, then the item tooltip); nil when none is known.
local function bonusOf(id)
  local b = ns.Catalog.Lures()[id]
  if b then return b end
  local saved = BJ.DB.raw and BJ.DB.raw.lureInfo and BJ.DB.raw.lureInfo[id]
  if saved and saved.b then return saved.b end
  if bonusCache[id] == nil then
    local ok, v = pcall(ns.Lures.BonusByID, id)
    if ok and v then bonusCache[id] = v end -- only a found bonus is kept: without it the tooltip may just not be loaded yet
    return ok and v or nil
  end
  return bonusCache[id]
end

--- Forever: entries of the categories "Lures" and "Equipment" (enchantments that came with the lures, and the
--- fishing poles); the item data is loaded at this point (see onProviderForever).
local function lureEntries()
  local lures, gear, search = {}, {}, searchText()
  local poles = ns.Catalog.Poles()
  for _, id in ipairs(lureIDs()) do
    local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or BJ.DB:ItemName(id)
    if name and (search == "" or name:lower():find(search, 1, true)) then
      -- name in the colour of the item quality (grey, white, green, blue ...); nil while the quality is not known: normal colour
      local r, g, b = BJ.DB:ItemColor(id)
      local entry = {kind = "lure", id = id, name = name, caught = true, bonus = bonusOf(id), color = r and {r, g, b} or nil}
      local toGear = poles[id] or gearSet[id] or ns.Lures.IsEnchant(id)
      if toGear then gearSet[id] = true end -- once equipment, always equipment (the tooltip test needs loaded data)
      table.insert(toGear and gear or lures, entry)
    end
  end
  -- strongest fishing bonus first, equal bonus by name, entries without a known bonus last
  local function byBonus(a, b)
    local x, y = a.bonus or -1, b.bonus or -1
    if x ~= y then return x > y end
    return strcmputf8i(a.name, b.name) < 0
  end
  table.sort(lures, byBonus)
  table.sort(gear, byBonus)
  -- the category sorts its entries itself (order, then name): the rank puts them in this order (see entryData)
  for i, e in ipairs(lures) do e.rank = i end
  for i, e in ipairs(gear) do e.rank = i end
  return lures, gear
end

--- Item IDs whose data must be loaded before our categories are built (fish and lures).
local function allIDs()
  local ids = caughtIDs()
  for _, id in ipairs(lureIDs()) do ids[#ids + 1] = id end
  return ids
end

local function fishIDs(level)
  local ids = {}
  for id, mask in pairs(ns.Catalog.fish) do
    if ns.Catalog.fishExp[id] == level and Flavor.Matches(mask, Flavor.current) and not BJ.API.IsJunk(id) then ids[#ids + 1] = id end
  end
  return ids
end

local function fish(level)
  local list, search = {}, ""
  local page = frame()
  if page and page.RecipeList and page.RecipeList.SearchBox then search = (page.RecipeList.SearchBox:GetText() or ""):lower() end
  -- only the fish of the open expansion (catalogue level); the item data is loaded at this point (see prepare)
  for _, id in ipairs(fishIDs(level)) do
    local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or BJ.DB:ItemName(id)
    if name and (search == "" or name:lower():find(search, 1, true)) then
      list[#list + 1] = {kind = "fish", id = id, name = name, uncommon = BJ.DB:ItemQuality(id) == 2 or firstLineQuality(id) == 2,
        caught = BJ.API.GetCaught(id, true) > 0}
    end
  end
  table.sort(list, function(a, b) return strcmputf8i(a.name, b.name) < 0 end)
  return list
end

--- The zones of the open expansion where we have catches: list of { kind = "zone", id, name }.
local function zones(level)
  local list, search = {}, ""
  local page = frame()
  if page and page.RecipeList and page.RecipeList.SearchBox then search = (page.RecipeList.SearchBox:GetText() or ""):lower() end
  local levelOf = BJ.modules.Tooltip and BJ.modules.Tooltip.ZoneLevel
  if not levelOf then return list end
  for _, z in ipairs(BJ.API.GetZoneList(Flavor.current)) do
    if levelOf(z.zone) == level and (search == "" or z.name:lower():find(search, 1, true)) then
      list[#list + 1] = {kind = "zone", id = z.zone, name = z.name}
    end
  end
  table.sort(list, function(a, b) return strcmputf8i(a.name, b.name) < 0 end)
  return list
end

local ZONE_ICON = "Interface\\Icons\\INV_Misc_Map_01"

local function sortRoot(l, r)
  local a, b = l:GetData(), r:GetData()
  if a.group ~= b.group then return a.group < b.group end
  return (a.categoryInfo and a.categoryInfo.uiOrder or 0) < (b.categoryInfo and b.categoryInfo.uiOrder or 0)
end

local function sortCategory(l, r)
  local a, b = l:GetData(), r:GetData()
  if a.order ~= b.order then return a.order < b.order end
  local x, y = a.recipeInfo, b.recipeInfo
  if x and y then return strcmputf8i(x.name, y.name) < 0 end
  return false
end

--- Data of one list entry: a "learned" dummy recipe (see addCategory).
local function entryData(f)
  local isFish = f.kind == "fish"
  local isItem = isFish or f.kind == "lure"
  local icon = isItem and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(f.id) or ZONE_ICON
  local recipeID = isFish and -f.id or f.kind == "lure" and -(20000000 + f.id) or -(10000000 + f.id)
  return {order = f.rank and f.rank * 0.0005 or 0, bjKey = f.kind .. ":" .. f.id, bjMissing = isFish and not f.caught, bjBonus = f.bonus, bjColor = f.color, recipeInfo = {recipeID = recipeID,
    name = f.name, icon = icon, learned = true, disabled = false, canSkillUp = false, numSkillUps = 0, favorite = false,
    isDummyRecipe = true}}
end

local function addCategory(root, id, order, name, entries, group, collapsed, aqua)
  if #entries == 0 then return nil end
  group = group or GROUP_LEARNED
  local info = {name = name, categoryID = id, uiOrder = order, group = group, unlearned = false, hasProgressBar = false, bjAqua = aqua}
  local node = root:Insert({categoryInfo = info, group = group})
  node:SetSortComparator(sortCategory, false, false)
  node:Insert({topPadding = true, order = -1})
  for _, f in ipairs(entries) do
    -- all entries are "learned" dummy recipes (an unlearned one makes the game load the recipe page, which fails for our
    -- entries); a fish never caught is greyed by prepareButtons
    node:Insert(entryData(f))
  end
  node:Insert({bottomPadding = true, order = 1})
  if collapsed then node:SetCollapsed(true) end
  return node
end

--- The filter menu of the list ("Show learned", "Show unlearned", "Have materials") as the game keeps it. For our fish "learned"
--- means caught at least once and "materials" means in the bags or the bank. Missing functions count as "everything shown".
local function filters()
  local T = C_TradeSkillUI
  local function get(name, default)
    local f = T and T[name]
    if type(f) ~= "function" then return default end
    local ok, v = pcall(f)
    if ok and v ~= nil then return v end
    return default
  end
  return {learned = get("GetShowLearned", true), unlearned = get("GetShowUnlearned", true), materials = get("GetOnlyShowMakeableRecipes", false)}
end

local function passes(f, flt)
  if f.caught and not flt.learned then return false end
  if not f.caught and not flt.unlearned then return false end
  if flt.materials then
    local stock = ns.Stock and ns.Stock.Counts(f.id)
    if not (stock and stock.bags + stock.bank + stock.warband > 0) then return false end
  end
  return true
end

-- the list we filled (provider and expansion level), so that the star can rebuild it
local current

--- Forever: builds (or rebuilds) the one category "Caught fish" in the list of the game. The game's own sort comparator
--- (group, uiOrder) puts it behind the game's categories. The collapse state is kept across lists.
--- Forever: with the game's filters on (e.g. "Material vorhanden") its list is empty and it writes "no results" at the top of the
--- list. The text stays; our category is pushed down below it (the list frame starts lower while the text is shown).
local NO_RESULTS_SHIFT = 56 -- the text sits 60 px below the top of the list frame (2 lines), the list itself starts at 35
local LIST_TOP = -35 -- y of the top left anchor of the list in the game (Blizzard_ProfessionsRecipeList.xml)

--- The wanted y of the top left anchor of the list: the game's value, lower while its "no results" text is shown above our category.
local function wantedListTop(text)
  local shifted = current and current.nodes and #current.nodes > 0 and text:IsShown() == true
  return LIST_TOP - (shifted and NO_RESULTS_SHIFT or 0)
end

--- Sets the top anchor of the list to the wanted y at once (only outside of the ScrollBox's own update).
local function setListTop(box, text)
  local points, changed = {}, false
  for i = 1, box:GetNumPoints() do
    points[i] = {box:GetPoint(i)}
    if points[i][1] == "TOPLEFT" and math.abs((points[i][5] or 0) - wantedListTop(text)) >= 0.5 then changed = true end
  end
  if not changed then return end
  box:ClearAllPoints()
  for _, pt in ipairs(points) do
    local point, rel, relPoint, x, py = unpack(pt)
    if point == "TOPLEFT" then py = wantedListTop(text) end
    box:SetPoint(point, rel, relPoint, x or 0, py or 0)
  end
end

local function placeBelowNoResults()
  if not (FOREVER and isFishingPage()) then return end
  local page = frame()
  local list = page and page.RecipeList
  local box = list and list.ScrollBox
  local text = list and list.NoResultsText
  if not (box and text and box.GetPoint and box.GetNumPoints) then return end
  -- compared with the real anchor (not with a remembered state): when the game sets its anchors again, ours follows
  local function currentTop()
    for i = 1, box:GetNumPoints() do
      local point, _, _, _, y = box:GetPoint(i)
      if point == "TOPLEFT" then return y end
    end
  end
  local y = currentTop()
  if not y or math.abs(y - wantedListTop(text)) < 0.5 or box.bjShifting then return end -- nothing changes: nothing is touched
  -- Changing the anchors makes the ScrollBox update itself again (size change), which calls this function again: the change is
  -- made one frame later, outside of the ScrollBox's own update, so that cannot become a loop
  box.bjShifting = true
  C_Timer.After(0, function()
    box.bjShifting = nil
    local want = wantedListTop(text)
    local now = currentTop()
    if not now or math.abs(now - want) < 0.5 then return end
    local points = {}
    for i = 1, box:GetNumPoints() do points[i] = {box:GetPoint(i)} end
    box:ClearAllPoints()
    for _, pt in ipairs(points) do
      local point, rel, relPoint, x, py = unpack(pt)
      if point == "TOPLEFT" then py = want end
      box:SetPoint(point, rel, relPoint, x or 0, py or 0)
    end
  end)
end

local function buildForever()
  local provider = current and current.provider
  if not provider then return end
  local root = provider:GetRootNode()
  local collapsed = current.collapsed
  for _, entry in ipairs(current.nodes) do
    if entry.id then collapsed[entry.id] = entry.node:IsCollapsed() end
    ;(entry.parent or root):Remove(entry.node)
  end
  current.nodes = {}
  if root.HasSortComparator and not root:HasSortComparator() then root:SetSortComparator(sortRoot, false, false) end
  -- all fish of the list are shown (caught white, not caught grey): the filter menu of the game ("learned" / "unlearned")
  -- is not applied, it hid every fish not caught yet; only the search box counts
  local entries = caughtFish()
  C_Timer.After(0, placeBelowNoResults)
  local node = addCategory(root, CAUGHT_ID, 1000, L["Caught fish"], entries, GROUP_LEARNED, collapsed[CAUGHT_ID], true)
  if node then current.nodes[#current.nodes + 1] = {id = CAUGHT_ID, node = node} end
  -- the category "Lures" behind it (aqua heading, like ours)
  -- (a mistake in the lure part must never take the fish category or the whole list down: protected on its own)
  local okLures, lures, gear = pcall(lureEntries)
  if not okLures then BJ.lastError = "lure list: " .. tostring(lures) lures, gear = {}, {} end
  local lureNode = addCategory(root, LURES_ID, 1001, L["Lures"], lures, GROUP_LEARNED, collapsed[LURES_ID], true)
  if lureNode then current.nodes[#current.nodes + 1] = {id = LURES_ID, node = lureNode} end
  local gearNode = addCategory(root, GEAR_ID, 1002, L["Equipment"], gear, GROUP_LEARNED, collapsed[GEAR_ID], true)
  if gearNode then current.nodes[#current.nodes + 1] = {id = GEAR_ID, node = gearNode} end
  -- favourites: like the game's recipes, a bookmarked fish is listed in the category "Favourites" as well (besides its own
  -- category). If the game has that category (a favourite recipe exists), our fish go into it, else we create it.
  local favorites = {}
  for _, f in ipairs(entries) do
    if BJ.API.IsBookmarked("fish", f.id) then favorites[#favorites + 1] = f end
  end
  if #favorites == 0 then return end
  local gameNode
  for _, child in ipairs(root.GetNodes and root:GetNodes() or {}) do
    local d = child:GetData()
    if d and d.categoryInfo and d.categoryInfo.categoryID == GAME_FAVORITES_ID then gameNode = child break end
  end
  if gameNode then
    for _, f in ipairs(favorites) do
      current.nodes[#current.nodes + 1] = {id = false, parent = gameNode, node = gameNode:Insert(entryData(f))}
    end
  else
    local fav = addCategory(root, GAME_FAVORITES_ID, 0, PROFESSIONS_CATEGORY_FAVORITE or FAVORITES, favorites, GROUP_FAVORITE, collapsed[GAME_FAVORITES_ID])
    if fav then current.nodes[#current.nodes + 1] = {id = GAME_FAVORITES_ID, node = fav} end
  end
end

--- Builds (or rebuilds) our categories: favourites (bookmarked fish), common, uncommon. Collapse states are kept.
local function build()
  if FOREVER then return buildForever() end
  local provider, level = current and current.provider, current and current.level
  if not provider then return end
  local root = provider:GetRootNode()
  local collapsed = current.collapsed
  for _, entry in ipairs(current.nodes) do
    collapsed[entry.id] = entry.node:IsCollapsed()
    root:Remove(entry.node)
  end
  current.nodes = {}
  root:SetSortComparator(sortRoot, false, false)
  local favorites, common, uncommon, missing = {}, {}, {}, {}
  local flt = filters()
  for _, f in ipairs(fish(level)) do
    if passes(f, flt) then
      if BJ.API.IsBookmarked("fish", f.id) then table.insert(favorites, f) end
      if f.caught then table.insert(f.uncommon and uncommon or common, f) else table.insert(missing, f) end -- not caught: own heading
    end
  end
  local zoneEntries = zones(level)
  for _, z in ipairs(zoneEntries) do
    if BJ.API.IsBookmarked("zone", z.id) then table.insert(favorites, z) end
  end
  table.sort(favorites, function(a, b) return strcmputf8i(a.name, b.name) < 0 end)
  local function add(id, order, name, entries, group)
    local node = addCategory(root, id, order, name, entries, group, collapsed[id])
    if node then current.nodes[#current.nodes + 1] = {id = id, node = node} end
  end
  add(-9000, 0, PROFESSIONS_CATEGORY_FAVORITE or FAVORITES, favorites, GROUP_FAVORITE)
  add(-9003, 1, L["Zones"], zoneEntries) -- order like in the game: favourites, zones, fish
  add(-9001, 2, L["Common fish"], common)
  add(-9002, 3, L["Uncommon fish"], uncommon)
  add(-9004, 4, L["Not caught yet"], missing) -- its own heading, sorted last
  -- Blizzard showed "no results" because the list was empty at that moment
  local page = frame()
  local noResults = page and page.RecipeList and page.RecipeList.NoResultsText
  if noResults and #current.nodes > 0 then noResults:Hide() end
end

--- True when the client has the item data (name, quality, icon) of every id.
local function allCached(ids)
  local cached = C_Item and C_Item.IsItemDataCachedByID
  if not cached then return false end
  for _, id in ipairs(ids) do
    if not cached(id) then return false end
  end
  return true
end

--- Calls done() once the item data of all ids is loaded (at the latest after 2 seconds).
local function loadItems(ids, done)
  local pending, finished = #ids, false
  local function finish()
    if finished then return end
    finished = true
    for _, id in ipairs(ids) do BJ.DB:ItemTooltip(id) end -- saved once per item ID; later clicks read the database
    done()
  end
  if pending == 0 or not (Item and Item.CreateFromItemID) then finish() return end
  for _, id in ipairs(ids) do
    Item:CreateFromItemID(id):ContinueOnItemLoad(function()
      pending = pending - 1
      if pending <= 0 then finish() end
    end)
  end
  C_Timer.After(2, finish)
end

--- With the auction house open: puts the name into its search box (Retail search bar, Classic browse tab). True when done.
local function searchAuction(itemID)
  local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)) or BJ.DB:ItemName(itemID)
  if not name or name == "" then return false end
  local ah = _G.AuctionHouseFrame
  if ah and ah:IsShown() and ah.SearchBar and ah.SearchBar.SearchBox then
    ah.SearchBar.SearchBox:SetText(name)
    if ah.SearchBar.StartSearch then pcall(ah.SearchBar.StartSearch, ah.SearchBar) end
    return true
  end
  local classic = _G.AuctionFrame
  if classic and classic:IsShown() and _G.BrowseName then
    if _G.AuctionFrameTab1 and _G.AuctionFrameTab_OnClick then pcall(_G.AuctionFrameTab_OnClick, _G.AuctionFrameTab1) end
    _G.BrowseName:SetText(name)
    if _G.AuctionFrameBrowse_Search then pcall(_G.AuctionFrameBrowse_Search) end
    return true
  end
  return false
end

--- Shift + left click on a fish (row or icon): like the reagents of a recipe, the game's own handling of a Shift click on an item
--- (chat link, auction house search); without effect there, the name goes into the auction house search. True when handled.
local function shiftClickFish(fishID)
  local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local _, link = getInfo and getInfo(fishID)
  if link and HandleModifiedItemClick then
    local ok, done = pcall(HandleModifiedItemClick, link)
    if ok and done then return true end
  end
  local ok, done = pcall(searchAuction, fishID)
  return ok and done == true
end

local pane, selected, selectedLevel -- selected = "fish:123" or "zone:2393"
local hidePane -- (defined below with the page; the list code closes the page on a profession change)

local refreshGearButton -- (defined below: the equipment manager button of the window)
local lureLoadAsked -- item data of the lure categories was requested in this window
local keptCollapsed = {} -- Forever: collapse state of our category, kept when the game builds a new list

local function onProviderForever(box, provider, retain)
  if type(provider) == "table" and not provider.bjDone then BJ.Protected("gear button", refreshGearButton) end -- (another profession: button away)
  if type(provider) == "table" and not provider.bjDone and not isFishingPage() then
    -- another profession: our fish page closes completely, and the next fishing list counts as a first one
    current = nil
    if selected then selected = nil hidePane() end
  end -- another profession: the next fishing list counts as a first one
  if not BJ.settings.caughtCategory or type(provider) ~= "table" or provider.bjDone or not isFishingPage() then return end
  provider.bjDone = true
  local saved = retain and box.bjSavedOffset or nil -- (a new search or another profession starts at the top: nothing is set again)
  BJ:Debug("diary: new list from the game, called from " .. ((debugstack and debugstack(3, 2, 0) or ""):gsub("\n", " < "):gsub("Interface\\AddOns\\", "")))
  -- inserted one frame later (the game selects its first recipe at once) and when the item data is there
  local function insert()
    BJ.Protected("diarylist insert", function()
      if box.GetDataProvider and box:GetDataProvider() ~= provider then return end -- a newer list replaced this one
      if current then
        for _, entry in ipairs(current.nodes) do if entry.id then keptCollapsed[entry.id] = entry.node:IsCollapsed() end end
      end
      current = {provider = provider, nodes = {}, collapsed = keptCollapsed}
      build()
      -- the item data of lures, enchantments and poles is loaded in the background, once per window: the list never waits for it
      -- (some IDs never deliver data); when it is there our categories are built again
      if not lureLoadAsked then
        lureLoadAsked = true
        local wasCached = allCached(lureIDs())
        loadItems(lureIDs(), function()
          BJ.Protected("diarylist lure data", function()
            -- save / compare the values of the loaded tooltips (DB.lureInfo); the list is built again when data came in or a value changed
            local changed = false
            for _, itemID in ipairs(lureIDs()) do
              local ok, c = pcall(ns.Lures.Refresh, itemID)
              if ok and c then changed = true end
            end
            local page = frame()
            local box = page and page.RecipeList and page.RecipeList.ScrollBox
            if (changed or not wasCached) and current and current.provider and box and box.GetDataProvider and box:GetDataProvider() == current.provider then build() end
          end)
        end)
      end
      -- the game keeps the scroll position of its new list, but measured on the list without our category (shorter): it was cut
      -- down and the list jumped up. The position read before the new list (OnDataProviderReassigned) is set again.
      if saved and box.ScrollToOffset then
        box:ScrollToOffset(saved, ScrollBoxConstants and ScrollBoxConstants.NoScrollInterpolation or true)
      end
    end)
  end
  -- The game builds its list anew now and then (more often with many players around; every profession does it, but there the
  -- new list looks the same). Our category came one frame later, so the list jumped. When our list existed already, the game's
  -- new list has recipes and all item data is there, our category goes in at once, before anything is drawn: no jump.
  -- The first list of a window keeps the later insert (the game selects its first recipe right after setting the list, our
  -- entries are no real recipes), as does an empty game list (filters on: the game would select one of ours).
  if current and current.provider and provider.IsEmpty and not provider:IsEmpty() and allCached(caughtIDs()) then
    insert()
    return
  end
  C_Timer.After(0, function() loadItems(caughtIDs(), insert) end)
end

local function onProvider(box, provider, retain)
  if FOREVER then return onProviderForever(box, provider, retain) end
  if not BJ.settings.diaryList or type(provider) ~= "table" or provider.bjDone then return end
  if not (provider.IsEmpty and provider:IsEmpty()) then return end
  local level = openLevel()
  if not level then return end
  if level ~= selectedLevel then selected = nil end -- another expansion page: the old fish page is gone
  provider.bjDone = true
  -- Blizzard selects the first recipe of the list right after it was set; our entries must not exist yet at that moment
  -- (they are no real recipes), so they are inserted later: one frame at the earliest, and once the item data (name,
  -- quality, tooltip) of the fish is loaded, because the quality decides the category.
  local function insert()
    BJ.Protected("diarylist insert", function()
      current = {provider = provider, level = level, nodes = {}, collapsed = {}}
      build()
    end)
  end
  C_Timer.After(0, function() loadItems(fishIDs(level), insert) end)
end

-- Right side: the tooltip of the fish in the style of a recipe page (own frame over the schematic form)

-- Forever: the form still shows the recipe that was selected before (e.g. Fischglas), so its content is made invisible while our page is shown
local function setFormVisible(visible)
  if not FOREVER then return end
  local page = frame()
  local form = page and page.SchematicForm
  if not (form and form.GetChildren) then return end
  -- the frame (NineSlice border) and the background art of the form stay: our page uses the same frame as a recipe page.
  -- Only the content of the form (output icon, texts, reagents, buttons ...) is made invisible.
  -- (In Forever the border is the texture "common-insideframe" of the form: textures are never hidden, only frames and texts.)
  local keep = {[form.NineSlice or false] = true, [form.Background or false] = true, [form.MinimalBackground or false] = true}
  local alpha = visible and 1 or 0
  for _, child in ipairs({form:GetChildren()}) do
    if not keep[child] then child:SetAlpha(alpha) end
  end
  for _, region in ipairs({form:GetRegions()}) do
    if not keep[region] and region.GetObjectType and region:GetObjectType() == "FontString" then region:SetAlpha(alpha) end
  end
end

function hidePane()
  setFormVisible(true)
  if pane and pane:IsShown() then pane:Hide() end
  -- our rows keep their own selection mark (the game's selection does not know them): taken off when our page closes
  local page = frame()
  local box = page and page.RecipeList and page.RecipeList.ScrollBox
  if box and box.ForEachFrame then
    box:ForEachFrame(function(button, node)
      local data = node and node.GetData and node:GetData()
      if data and data.bjKey and button.bjSel and button.SetSelected then button.bjSel = false button:SetSelected(false) end
    end)
  end
end

local function layoutPane()
  if not (pane and pane.scroll) then return end
  local width = pane.scroll:GetWidth()
  if width and width > 1 then pane.content:SetWidth(FOREVER and math.floor(width) or width) end -- whole pixels, fractions blur the text
  pane.content:SetHeight(28 + 47 + 12 + (pane.body:GetStringHeight() or 0) + (pane.extraHeight or 0) + 24)
  pane.scroll:UpdateScrollChildRect()
end

--- Forever: collapsible sections below the body. A section has a heading like the category headings of the list (aqua,
--- plus / minus) and blocks inside: { head (optional, GameFontNormal, aqua), text (GameFontHighlightSmall2) }. A section can end with the
--- price chart. The collapse state is saved in the settings. The height is saved for layoutPane.
--- Drawn blocks of the Forever fish page (mockup variant A of locations and statistics): a holder frame per section with
--- pooled font strings and textures, placed by x/y from its top left. Filled anew on every draw. Not tested in the game.
local WIDGET_W = 290 -- like the price chart: ends inside the section heading

local function widgetReset(holder)
  holder.nFs, holder.nTex = 0, 0
  for _, f in ipairs(holder.fs or {}) do f:Hide() end
  for _, t in ipairs(holder.tex or {}) do t:Hide() end
end

local function wText(holder, font, text, x, y, justify, r, g, b)
  holder.fs = holder.fs or {}
  holder.nFs = holder.nFs + 1
  local f = holder.fs[holder.nFs]
  if not f then
    f = holder:CreateFontString(nil, "ARTWORK")
    f:SetWordWrap(false)
    f:SetShadowOffset(0, 0)
    holder.fs[holder.nFs] = f
  end
  f:SetFontObject(font)
  f:ClearAllPoints()
  if justify == "RIGHT" then f:SetPoint("TOPRIGHT", holder, "TOPLEFT", x, -y) else f:SetPoint("TOPLEFT", holder, "TOPLEFT", x, -y) end
  f:SetJustifyH(justify or "LEFT")
  f:SetText(text)
  if r then f:SetTextColor(r, g, b) else f:SetTextColor(1, 1, 1) end
  f:Show()
  return f
end

local function wRect(holder, x, y, w, h, r, g, b, a, circle)
  holder.tex = holder.tex or {}
  holder.nTex = holder.nTex + 1
  local t = holder.tex[holder.nTex]
  if not t then
    t = holder:CreateTexture(nil, "ARTWORK")
    holder.tex[holder.nTex] = t
  end
  if circle then
    t:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask") -- a white disc
    t:SetVertexColor(r, g, b, a or 1)
  else
    t:SetColorTexture(r, g, b, a or 1)
  end
  t:ClearAllPoints()
  t:SetPoint("TOPLEFT", holder, "TOPLEFT", x, -y)
  t:SetSize(math.max(w, 0.5), math.max(h, 0.5))
  t:Show()
  return t
end

--- A bar: grey track and a filled part (fraction 0..1) in the given colour.
local function wBar(holder, x, y, w, h, fraction, r, g, b)
  wRect(holder, x, y, w, h, 1, 1, 1, 0.08)
  local fill = math.floor(w * math.max(0, math.min(1, fraction or 0)) + 0.5)
  if fill > 0 then wRect(holder, x, y, fill, h, r, g, b, 1) end
end

--- A tile like the price tiles: frame, small grey label, value, grey line below.
local function wTile(holder, x, y, w, h, label, value, sub, vr, vg, vb)
  wRect(holder, x, y, w, h, 1, 1, 1, 0.04)
  wRect(holder, x, y, w, 1, 1, 1, 1, 0.12)
  wRect(holder, x, y + h - 1, w, 1, 1, 1, 1, 0.12)
  wRect(holder, x, y, 1, h, 1, 1, 1, 0.12)
  wRect(holder, x + w - 1, y, 1, h, 1, 1, 1, 0.12)
  wText(holder, "GameFontDisableSmall", label, x + 6, y + 6, "LEFT", 0.62, 0.62, 0.62):SetWidth(w - 10)
  wText(holder, "GameFontHighlight", value, x + 6, y + 19, "LEFT", vr, vg, vb):SetWidth(w - 10)
  if sub then wText(holder, "GameFontDisableSmall", sub, x + 6, y + 34, "LEFT", 0.62, 0.62, 0.62):SetWidth(w - 10) end
end

local function clearExtras(p)
  p.extraHeight = 0
  if p.chart then p.chart:Hide() end
  for _, list in ipairs({p.heads or {}, p.texts or {}, p.hdrs or {}}) do
    for _, f in ipairs(list) do f:Hide() end
  end
  for _, w in pairs(p.widgets or {}) do w:Hide() end
end

local function sectionCollapsed(key)
  local t = BJ.settings.sectionsCollapsed
  return t and t[key] == true
end

local function toggleSection(key)
  BJ.settings.sectionsCollapsed = BJ.settings.sectionsCollapsed or {}
  BJ.settings.sectionsCollapsed[key] = not sectionCollapsed(key) or nil
end

--- Heading button of a section: the game's category heading template when it can be created, else a plain button with +/-.
local function sectionHeader(p, i)
  local hdr = p.hdrs[i]
  if hdr then return hdr end
  local ok, b = pcall(CreateFrame, "Button", nil, p.content, "ProfessionsRecipeListCategoryTemplate")
  if ok and b and b.SetHeaderText and b.UpdateCollapsedState then
    if b.RankBar then b.RankBar:Hide() end
    b.bjTemplate = true
  else
    b = CreateFrame("Button", nil, p.content)
    b.text = b:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    b.text:SetPoint("LEFT", 8, 0)
    b.mark = b:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    b.mark:SetPoint("RIGHT", -8, 0)
  end
  b:SetSize(300, 25)
  p.hdrs[i] = b
  return b
end

--- Is the price chart shown for the item? (a price addon is loaded, or a history was saved)
local function chartAvailable(itemID)
  return BJ.modules.PriceChart and ns.Prices and ns.PriceHistory
    and ns.Prices.HasAuctionAddon() or false -- only with an auction house addon (Sven); without one the page has no auction house statistics
end

local function layoutExtras(p, sections, chartItem)
  clearExtras(p)
  p.heads, p.texts, p.hdrs = p.heads or {}, p.texts or {}, p.hdrs or {}
  local aqua = ns.Colors.aqua
  local prev, height, nHead, nText = p.body, 0, 0, 0
  -- x position of the previous element on the page (the body and the headings sit at 0, the contents of a section at 8):
  -- every element is anchored below the previous one with the difference, so nothing accumulates to the right
  local prevX = 0
  local function below(frame, x, y)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", x - prevX, y)
    prevX = x
  end
  -- price history (auction price over time, vendor price as a constant line) with its legend; only with a price addon or saved history
  local function placeChart()
    local chartModule = BJ.modules.PriceChart
    if not (chartItem and chartAvailable(chartItem)) then return end
    BJ.Protected("price chart", function()
      if not p.chart then
        p.chart = chartModule.Create(p.content, true)
        p.chart.onRange = function() if p.refresh then p.refresh() end end -- the range changes the height: lay out again
      end
      below(p.chart, 8, -12)
      local source
      if ns.Prices then local _; _, source = ns.Prices.Auction(chartItem) end
      if ns.PriceHistory then ns.PriceHistory.Record(chartItem) end -- the chart ends with the price the addon reports right now
      chartModule.Draw(p.chart, chartItem, ns.Prices.Vendor(chartItem), source)
      p.chart:Show()
      height = height + 12 + p.chart:GetHeight()
      prev = p.chart
    end)
  end
  for si, sec in ipairs(sections) do
    local collapsed = sectionCollapsed(sec.key)
    local hdr = sectionHeader(p, si)
    below(hdr, 0, -14)
    if hdr.bjTemplate then
      hdr:SetHeaderText(sec.title)
      hdr:SetTitleColor(false, CreateColor(aqua[1], aqua[2], aqua[3]))
      hdr:UpdateCollapsedState(collapsed)
    else
      hdr.text:SetText(sec.title)
      hdr.text:SetTextColor(aqua[1], aqua[2], aqua[3])
      hdr.mark:SetText(collapsed and "+" or "-")
    end
    hdr:SetScript("OnClick", function()
      toggleSection(sec.key)
      if p.refresh then BJ.Protected("diarylist section", p.refresh) end
    end)
    hdr:Show()
    height = height + 14 + 25
    prev = hdr
    if not collapsed then
      if sec.chart == "first" then placeChart() end
      for _, b in ipairs(sec.blocks or {}) do
        if b.widget then
          -- a drawn block (rows with bars, tiles): its own holder frame per section, filled by the block's function
          p.widgets = p.widgets or {}
          local holder = p.widgets[sec.key]
          if not holder then
            holder = CreateFrame("Frame", nil, p.content)
            holder:SetSize(WIDGET_W, 10)
            holder:SetHyperlinksEnabled(true) -- coordinates as links (TomTom), handled like the links of the page
            for _, script in ipairs({"OnHyperlinkClick", "OnHyperlinkEnter", "OnHyperlinkLeave"}) do
              holder:SetScript(script, function(_, ...)
                local f = p.content:GetScript(script)
                if f then f(p.content, ...) end
              end)
            end
            p.widgets[sec.key] = holder
          end
          widgetReset(holder)
          below(holder, 8, -10)
          local h = b.widget(holder) or 0
          holder:SetHeight(math.max(h, 1))
          holder:Show()
          height = height + 10 + h
          prev = holder
        else
        local anchor, gap = prev, -8
        if b.head then
          nHead = nHead + 1
          local h = p.heads[nHead]
          if not h then
            h = p.content:CreateFontString(nil, "ARTWORK", "GameFontNormal")
            h:SetJustifyH("LEFT")
            p.heads[nHead] = h
          end
          h:SetTextColor(aqua[1], aqua[2], aqua[3])
          below(h, 8, -12)
          h:SetText(b.head)
          h:Show()
          height = height + 12 + (h:GetStringHeight() or 0)
          anchor, gap = h, -4
        end
        nText = nText + 1
        local t = p.texts[nText]
        if not t then
          t = p.content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall2")
          t:SetJustifyH("LEFT")
          t:SetJustifyV("TOP")
          t:SetSpacing(3)
          t:SetWidth(290)
          p.texts[nText] = t
        end
        if anchor == prev then
          below(t, 8, gap)
        else
          t:ClearAllPoints()
          t:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, gap) -- right below its heading (prev is that heading here)
        end
        t:SetText(b.text)
        t:Show()
        height = height + -gap + (t:GetStringHeight() or 0)
        prev = t
        end
      end
      if sec.chart == "last" then placeChart() end
    end
  end
  p.extraHeight = height
end

--- TomTom routes of the zone pages (only when TomTom is loaded)
local function tomtom() return _G.TomTom and _G.TomTom.AddWaypoint and _G.TomTom end

local function fishSpots(zone, itemID)
  local list = BJ.API.GetZoneSpots(zone, itemID, Flavor.current)
  table.sort(list, function(a, b) return a.count > b.count end)
  return list
end

local function addWaypoint(zone, spot, title)
  tomtom():AddWaypoint(zone, spot.x, spot.y, {title = title, persistent = false, minimap = true, world = true})
end

--- Waypoints for the spots in nearest-neighbour order, starting at the player when on this map, else at the richest spot.
local function route(zone, list, title)
  local tt = tomtom()
  if not tt or #list == 0 then return end
  if tt.ClearAllWaypoints then tt:ClearAllWaypoints() end
  local px, py
  if C_Map and C_Map.GetPlayerMapPosition then
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, zone, "player")
    if ok and pos and pos.GetXY then px, py = pos:GetXY() end
  end
  local rest = {unpack(list)}
  local cx, cy = px, py
  while #rest > 0 do
    local best, bi = nil, 1
    for i, sp in ipairs(rest) do
      local d = cx and ((sp.x - cx) ^ 2 + (sp.y - cy) ^ 2) or -sp.count
      if not best or d < best then best, bi = d, i end
    end
    local sp = table.remove(rest, bi)
    addWaypoint(zone, sp, title)
    cx, cy = sp.x, sp.y
  end
  if tt.SetClosestWaypoint then pcall(tt.SetClosestWaypoint, tt) end
end

--- Tooltip over a fish name or its coordinates on the zone pages: what the clicks do.
function M.RouteTip(owner, zone, itemID)
  GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
  GameTooltip:AddLine(ns.Colors.Paint("aqua", BJ.DB:ItemName(itemID) or "Bobber's Journal"))
  local spot = fishSpots(zone, itemID)[1]
  if spot then GameTooltip:AddLine(format("%.1f / %.1f", spot.x * 100, spot.y * 100), 1, 0.82, 0) end
  GameTooltip:AddLine(L["Left click: set waypoint"], 1, 1, 1)
  GameTooltip:AddLine(L["Right click: menu"], 0.26, 0.69, 1)
  GameTooltip:Show()
end

function M.RouteClick(owner, zone, itemID, button)
  if not tomtom() then return end
  local title = BJ.DB:ItemName(itemID) or "Bobber's Journal"
  local list = fishSpots(zone, itemID)
  if #list == 0 then return end
  if button ~= "RightButton" then addWaypoint(zone, list[1], title) return end
  local entries = {
    {L["Set waypoint (TomTom)"], function() addWaypoint(zone, list[1], title) end},
    {L["Route to all spots of this fish"], function() route(zone, list, title) end},
    {L["Route to the best 5 spots"], function()
      local top = {}
      for i = 1, math.min(5, #list) do top[i] = list[i] end
      route(zone, top, title)
    end},
  }
  if MenuUtil and MenuUtil.CreateContextMenu then
    MenuUtil.CreateContextMenu(owner, function(_, menu)
      for _, e in ipairs(entries) do menu:CreateButton(e[1], e[2]) end
    end)
  end
end

M.npcNames = {} -- npcID -> name of the vendors shown on a lure page (for the tooltip and the TomTom title of their coordinates)

local function ensurePane()
  if pane then return pane end
  local page = frame()
  pane = CreateFrame("Frame", nil, page)
  pane:SetAllPoints(page.SchematicForm)
  pane:SetFrameLevel(page.SchematicForm:GetFrameLevel() + 100) -- above buttons other addons put on the recipe page
  pane:EnableMouse(true) -- the mouse stops at our page: no tooltips of the hidden form or of other addons' buttons below it
  pane:Hide()
  -- long texts scroll with Blizzard's own scroll frame template (scroll bar included)
  pane.scroll = CreateFrame("ScrollFrame", nil, pane, "ScrollFrameTemplate")
  pane.scroll:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
  -- Forever: the form is only 360 wide; the scroll area keeps the full width, otherwise the star behind the 225 wide name is cut off
  -- (the scroll bar is only shown when the text is longer than the page)
  pane.scroll:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", FOREVER and 0 or -24, 4)
  if pane.scroll.ScrollBar and pane.scroll.ScrollBar.SetHideIfUnscrollable then pane.scroll.ScrollBar:SetHideIfUnscrollable(true) end
  if FOREVER and pane.scroll.ScrollBar then
    -- the template puts the scroll bar outside, right of the scroll area (out of the window): it sits inside the page's frame instead
    local bar = pane.scroll.ScrollBar
    bar:ClearAllPoints()
    bar:SetPoint("TOPRIGHT", pane, "TOPRIGHT", -8, -10)
    bar:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -8, 10)
  end
  pane.content = CreateFrame("Frame", nil, pane.scroll)
  pane.content:SetSize(10, 10)
  pane.scroll:SetScrollChild(pane.content)
  pane.scroll:HookScript("OnSizeChanged", layoutPane)
  -- like the output icon of a recipe: round item button; title in gold, star = bookmark of the fish
  local ok, icon = pcall(CreateFrame, "Button", nil, pane.content, "ProfessionsOutputButtonTemplate")
  if not ok then icon = CreateFrame("Button", nil, pane.content) icon:SetSize(54, 54) icon.Icon = icon:CreateTexture(nil, "ARTWORK") icon.Icon:SetAllPoints() end
  pane.icon = icon
  icon.noProfessionQualityOverlay = true -- key value of OutputIcon in the recipe form
  icon:SetScript("OnEnter", function(self)
    if not pane.entryID then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if pane.kind == "fish" or pane.kind == "lure" then
      GameTooltip:SetItemByID(pane.entryID)
    else
      GameTooltip:AddLine(pane.title:GetText() or "", 1, 0.82, 0)
      for _, text in ipairs(pane.tipLines or {}) do GameTooltip:AddLine(text, 1, 1, 1) end
    end
    GameTooltip:Show()
  end)
  icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
  icon:SetScript("OnMouseUp", function(_, button)
    if button == "LeftButton" and IsShiftKeyDown() and pane and (pane.kind == "fish" or pane.kind == "lure") and pane.entryID then shiftClickFish(pane.entryID) end
  end)
  if FOREVER then
    -- exactly like the output icon of the recipe form in Forever: size 47, icon texture 53 (Camelot OverrideArt), position 28 / -28
    icon:SetPoint("TOPLEFT", 28, -28)
    if icon.Icon and icon.Icon.SetSize then icon.Icon:SetSize(53, 53) end
  else
    icon:SetScale(44 / 47) -- 3 px smaller than the original size
    icon:SetPoint("TOPLEFT", 28 / (44 / 47), -28 / (44 / 47)) -- position of the output icon in Blizzard's recipe form (not minimized)
  end
  pane.title = pane.content:CreateFontString(nil, "ARTWORK", FOREVER and "GameFontHighlightMed2" or "GameFontNormalLarge") -- Forever: font of OutputText of the recipe form
  pane.title:SetPoint("LEFT", icon, "RIGHT", 14, 17) -- like OutputText of the form
  pane.title:SetJustifyH("LEFT")
  pane.star = CreateFrame("CheckButton", nil, pane.content)
  pane.star:SetSize(20, 18)
  pane.star:SetPoint("LEFT", pane.title, "RIGHT", 4, 1) -- like FavoriteButton of the form (Forever: the name is 225 wide, so the star sits behind that)
  pane.star.tex = pane.star:CreateTexture(nil, "ARTWORK")
  pane.star.tex:SetAllPoints()
  pane.star.high = pane.star:CreateTexture(nil, "HIGHLIGHT")
  pane.star.high:SetAllPoints()
  pane.star.high:SetBlendMode("ADD")
  pane.star.high:SetAlpha(0.4)
  pane.star:SetScript("OnClick", function(self)
    if not pane.entryID then return end
    BJ.API.SetBookmark(pane.kind, pane.entryID, not BJ.API.IsBookmarked(pane.kind, pane.entryID))
    pane.refreshStar()
    BJ.Protected("diarylist favourites", build)
  end)
  pane.refreshStar = function()
    pane.star:SetShown(pane.kind ~= "lure") -- lures have no bookmark
    local on = pane.entryID and BJ.API.IsBookmarked(pane.kind, pane.entryID)
    local atlas = on and "auctionhouse-icon-favorite" or "auctionhouse-icon-favorite-off"
    pane.star.tex:SetAtlas(atlas)
    pane.star.high:SetAtlas(atlas)
  end
  -- fish name and coordinates of the zone pages (TomTom loaded): left click = waypoint at the best spot, right click = menu
  pane.content:SetHyperlinksEnabled(true)
  pane.content:SetScript("OnHyperlinkEnter", function(self, link)
    local map, id = link:match("^bjroute:(%d+):(%d+)")
    if map then BJ.Protected("diarylist route tip", M.RouteTip, self, tonumber(map), tonumber(id)) end
    local nmap, nid, nx, ny = link:match("^bjnpc:(%d+):(%d+):(%d+):(%d+)")
    if nmap then
      GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
      GameTooltip:AddLine(M.npcNames[tonumber(nid)] or ("#" .. nid), 1, 0.82, 0)
      GameTooltip:AddLine(format("%s  %.1f / %.1f", BJ.API.GetZoneName(tonumber(nmap)), tonumber(nx) / 100, tonumber(ny) / 100), 1, 1, 1)
      if tomtom() then GameTooltip:AddLine(L["Left click: set waypoint"], 0.26, 0.69, 1) end
      GameTooltip:Show()
    end
    local smap, sid, xk, yk = link:match("^bjspot:(%d+):(%d+):(%d+):(%d+)")
    if smap then
      GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
      GameTooltip:AddLine(BJ.API.GetZoneName(tonumber(smap)), 1, 0.82, 0)
      GameTooltip:AddLine(format("%.1f / %.1f", tonumber(xk) / 100, tonumber(yk) / 100), 1, 1, 1)
      GameTooltip:AddLine(L["Left click: set waypoint"], 0.26, 0.69, 1)
      GameTooltip:Show()
    end
  end)
  pane.content:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
  pane.content:SetScript("OnHyperlinkClick", function(self, link, _, button)
    local nmap, nid, nx, ny = link:match("^bjnpc:(%d+):(%d+):(%d+):(%d+)")
    if nmap and tomtom() then
      addWaypoint(tonumber(nmap), {x = tonumber(nx) / 10000, y = tonumber(ny) / 10000}, M.npcNames[tonumber(nid)] or "Bobber's Journal")
      return
    end
    local smap, sid, xk, yk = link:match("^bjspot:(%d+):(%d+):(%d+):(%d+)")
    if smap and tomtom() then
      addWaypoint(tonumber(smap), {x = tonumber(xk) / 10000, y = tonumber(yk) / 10000}, BJ.DB:ItemName(tonumber(sid)) or "Bobber's Journal")
      return
    end
    local map, id = link:match("^bjroute:(%d+):(%d+)")
    if not map then return end
    BJ.Protected("diarylist route", M.RouteClick, self, tonumber(map), tonumber(id), button)
  end)
  pane.body = pane.content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall2")
  pane.body:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", -1, -12) -- like the description of the form (width 460)
  pane.body:SetWidth(FOREVER and 305 or 460) -- description width of the form: 305 in Forever
  pane.body:SetJustifyH("LEFT")
  pane.body:SetJustifyV("TOP")
  pane.body:SetSpacing(3)
  -- right column (coordinates): same font, width and line spacing, so its lines sit level with the lines of the body
  pane.right = pane.content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall2")
  pane.right:SetPoint("TOPLEFT", pane.body, "TOPLEFT")
  pane.right:SetWidth(460)
  pane.right:SetJustifyH("RIGHT")
  pane.right:SetJustifyV("TOP")
  pane.right:SetSpacing(3)
  return pane
end

local HEADING = "|cff33bb66" -- green of the headings on the game's fish pages (information from the game)
local AQUA = ns.Colors.aquaHex -- headings of our own data

--- Text of one tooltip line (with its colour), or nil. A "Use:" line becomes the heading "Special use:" with the text in
--- white below it, like on the game's fish pages.
local function lineText(line)
  local left = line.text
  local prefix = ITEM_SPELL_TRIGGER_ONUSE
  if type(prefix) == "string" and prefix ~= "" and left:sub(1, #prefix) == prefix then
    local rest = left:sub(#prefix + 1):gsub("^%s+", "")
    return HEADING .. L["Special use:"] .. "|r\n" .. rest
  end
  left = ns.Colors.Wrap(line.r, line.g, line.b, left)
  if line.right then left = left .. "    " .. line.right end
  return left
end

local function isGold(line)
  return math.abs(line.r - 1) < 0.05 and math.abs(line.g - 0.82) < 0.05 and line.b < 0.1
end

--- Fills the common part of the page: ring icon, title, star. ring: Blizzard's own output icon set-up.
local function setHead(p, kind, id, title, texture, itemID)
  clearExtras(p)
  local quality = Enum and Enum.ItemQuality and Enum.ItemQuality.Poor or 0
  if FOREVER then
    -- like the recipe form (Professions.SetupOutputIcon): the ring has the quality of the output item
    quality = BJ.DB:ItemQuality(itemID or id) or (Enum and Enum.ItemQuality and Enum.ItemQuality.Common) or 1
  end
  -- the pages of the journal have no output item, so Blizzard passes quality 0: the grey ring for every entry
  local done = Professions and Professions.SetupOutputIconCommon
    and pcall(Professions.SetupOutputIconCommon, p.icon, 1, 1, texture, itemID or id, quality)
  if not done and p.icon.Icon then p.icon.Icon:SetTexture(texture) end
  p.kind, p.entryID = kind, id
  p.refreshStar()
  if FOREVER then
    -- like the recipe form: OutputText (GameFontHighlightMed2), maximum width 225, wraps; text in the item colour (white for common)
    local r, g, b = BJ.DB:ItemColor(itemID or id)
    title = ns.Colors.Wrap(r, g, b, title)
  end
  p.title:SetText(title)
  -- width of the name itself, so the star sits right behind it (long names wrap at 300)
  p.title:SetWidth(0)
  local maxWidth = FOREVER and 225 or 300
  if FOREVER then p.title:SetWidth(maxWidth) -- SetTextToFit of the form: always the full width (multiline)
  elseif p.title:GetStringWidth() > maxWidth then p.title:SetWidth(maxWidth) end
  if not FOREVER then p.title:SetTextColor(1, 0.82, 0) end -- gold like the recipe titles (Retail)
end

local function showPane(p)
  -- the schematic form stays (its frame border "NineSlice" and the background art belong to it); on these pages it is empty
  setFormVisible(false)
  -- the same page drawn again (list refresh of the game, a section opened or closed): the scroll position stays; another page starts at the top
  local keep = p:IsShown() and p.bjShownKey == selected and p.scroll:GetVerticalScroll() or nil
  p.bjShownKey = selected
  p:Show()
  layoutPane()
  local range = p.scroll.GetVerticalScrollRange and p.scroll:GetVerticalScrollRange() or 0
  p.scroll:SetVerticalScroll(keep and math.max(0, math.min(keep, range)) or 0)
end

--- Forever: the sections of the page (prices and auction house, locations, fishing statistics) for layoutExtras.
local function foreverExtras(id)
  local API, P = BJ.API, ns.Prices
  -- prices and auction house: vendor price, auction price, stock, value of the stock, price chart
  local lines = {}
  local vendor = P and P.Vendor(id)
  lines[#lines + 1] = format("%s%s:|r %s", AQUA, L["Vendor price"], vendor and P.Money(vendor) or "-")
  local price, source
  if P and P.HasAuctionAddon() then price, source = P.Auction(id) end
  if price then
    lines[#lines + 1] = format("%s%s:|r %s", AQUA, format(L["Auction price (%s)"], source), P.Money(price))
  end
  -- with the chart its legend lists the prices (the vendor price once, the auction house figures below)
  local withChart = chartAvailable(id)
  -- without an auction house addon only the vendor price and a note (Sven)
  if not withChart then
    lines = {lines[1], "", "|cff9a9a9a" .. L["The auction house statistics (price history, stock and value) need an auction house addon such as Auctionator, TradeSkillMaster or Auctioneer."] .. "|r"}
  end
  local prices = {blocks = withChart and {} or {{text = table.concat(lines, "\n")}}, key = "prices",
    title = withChart and L["Prices and auction house"] or L["Prices"],
    chart = withChart and "first" or nil}
  -- locations: the three spots where it was caught most often (all maps)
  local spots = {}
  for _, z in ipairs(API.GetFishZones(id, Flavor.current)) do
    for _, sp in ipairs(API.GetZoneSpots(z.zone, id, Flavor.current)) do
      spots[#spots + 1] = {zone = z.zone, x = sp.x, y = sp.y, count = sp.count}
    end
  end
  table.sort(spots, function(a, b) return a.count > b.count end)
  local hasTomTom = tomtom()
  local aq = ns.Colors.aqua
  local locations = {key = "places", title = L["Locations"]}
  if #spots == 0 then
    locations.blocks = {{text = L["Not caught yet."]}}
  else
    -- ranking of the three best spots (mockup variant A): rank in a disc, zone, catches right, coordinates (TomTom link) and
    -- share of the three below, a bar relative to the best spot
    locations.blocks = {{widget = function(h)
      local W, n = WIDGET_W, math.min(3, #spots)
      local total = 0
      for k = 1, n do total = total + spots[k].count end
      local y = 0
      for k = 1, n do
        local sp = spots[k]
        wRect(h, 0, y, 18, 18, aq[1], aq[2], aq[3], 0.18, true)
        local num = wText(h, "GameFontNormalSmall", tostring(k), 0, y, "CENTER", aq[1], aq[2], aq[3])
        num:ClearAllPoints()
        num:SetPoint("CENTER", h, "TOPLEFT", 9, -(y + 9))
        wText(h, "GameFontHighlight", API.GetZoneName(sp.zone), 24, y + 2, "LEFT"):SetWidth(W - 24 - 50)
        wText(h, "GameFontHighlight", format("%dx", sp.count), W, y + 2, "RIGHT")
        local coords = format("|cffffd100%.1f, %.1f|r", sp.x * 100, sp.y * 100)
        if hasTomTom then
          coords = format("|Hbjspot:%d:%d:%d:%d|h", sp.zone, id, math.floor(sp.x * 10000 + 0.5), math.floor(sp.y * 10000 + 0.5)) .. coords .. "|h"
            .. "|cff9a9a9a  \194\183  " .. L["Click sets a TomTom waypoint"] .. "|r"
        end
        wText(h, "GameFontHighlightSmall", coords, 24, y + 17, "LEFT"):SetWidth(W - 24 - 40)
        wText(h, "GameFontDisableSmall", format("%d %%", math.floor(sp.count / total * 100 + 0.5)), W, y + 18, "RIGHT")
        wBar(h, 24, y + 32, W - 24 - 40, 3, sp.count / spots[1].count, aq[1], aq[2], aq[3])
        y = y + 44
      end
      return y - 6
    end}}
  end
  -- fishing statistics (mockup variant A): tiles (this character, account, per hour), characters with bars in their class
  -- colour, zones with catches and a bar for the chance, per hour as a small table; recipes below as text
  local mine, all = API.GetCaught(id, false), API.GetCaught(id, true)
  local chars = API.GetCharCatches(id)
  local zones = API.GetFishZones(id, Flavor.current)
  local T = BJ.modules.Tooltip
  local rate = T and T.TotalRate and T.TotalRate(id)
  local stats = {key = "stats", title = L["Fishing statistics"], blocks = {{widget = function(h)
    local W = WIDGET_W
    local tw = math.floor((W - 12) / 3)
    wTile(h, 0, 0, tw, 48, L["This character"], tostring(mine), L["caught"], aq[1], aq[2], aq[3])
    wTile(h, tw + 6, 0, tw, 48, L["Account"], tostring(all), format(L["%d characters"], #chars))
    wTile(h, 2 * (tw + 6), 0, tw, 48, L["Per hour"], rate and format("%.1f", rate) or "-", L["Avg. catches"])
    local y = 48 + 14
    local function heading(text)
      wText(h, "GameFontNormal", text, 0, y, "LEFT", aq[1], aq[2], aq[3])
      y = y + 20
    end
    if #chars > 0 and all ~= mine then
      heading(L["Characters"])
      local best = chars[1].caught
      for k = 1, math.min(#chars, 10) do
        local c = chars[k]
        local col = c.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
        local r, g, b = 1, 1, 1
        if col then r, g, b = col.r, col.g, col.b end
        wText(h, "GameFontHighlightSmall", c.name, 0, y, "LEFT", r, g, b):SetWidth(76)
        wBar(h, 80, y + 4, W - 80 - 36, 3, c.caught / best, r, g, b)
        wText(h, "GameFontHighlightSmall", tostring(c.caught), W, y, "RIGHT")
        y = y + 16
      end
      y = y + 8
    end
    if #zones > 0 then
      heading(L["Zones"])
      wText(h, "GameFontDisableSmall", L["Catches"], W - 96, y, "RIGHT")
      wText(h, "GameFontDisableSmall", L["Chance"], W, y, "RIGHT")
      y = y + 14
      for k = 1, math.min(#zones, 8) do
        local z = zones[k]
        wText(h, "GameFontHighlightSmall", API.GetZoneName(z.zone), 0, y, "LEFT"):SetWidth(W - 130)
        wText(h, "GameFontHighlightSmall", tostring(z.drops or 0), W - 96, y, "RIGHT")
        if z.chance then
          wBar(h, W - 88, y + 4, 40, 3, z.chance, aq[1], aq[2], aq[3])
          wText(h, "GameFontHighlightSmall", format("%d %%", ns.Format.Round(z.chance)), W, y, "RIGHT")
        end
        y = y + 16
      end
      y = y + 8
    end
    if rate then
      heading(L["Per hour, this character"])
      local P = ns.Prices
      wText(h, "GameFontHighlightSmall", L["Catches"], 0, y, "LEFT")
      wText(h, "GameFontHighlightSmall", format("%.1f", rate), W, y, "RIGHT")
      y = y + 16
      local vendor = P and P.Vendor(id)
      if vendor then
        local gold = ns.Colors and ns.Colors.gold or {1, 0.82, 0}
        wText(h, "GameFontHighlightSmall", L["Vendor value"], 0, y, "LEFT")
        wText(h, "GameFontHighlightSmall", P.Money(rate * vendor), W, y, "RIGHT", 1, 0.82, 0)
        y = y + 16
      end
      local price, source
      if P and P.HasAuctionAddon() then price, source = P.Auction(id) end
      if price then
        wText(h, "GameFontHighlightSmall", L["Auction value"] .. (source and ("|cff9a9a9a  " .. source .. "|r") or ""), 0, y, "LEFT")
        wText(h, "GameFontHighlightSmall", P.Money(rate * price), W, y, "RIGHT", aq[1], aq[2], aq[3])
        y = y + 16
      end
    end
    return y
  end}}}
  local recipes = API.GetFishRecipes(id)
  if #recipes > 0 then
    local rl = {}
    for i = 1, math.min(#recipes, 8) do rl[#rl + 1] = recipes[i].name end
    stats.blocks[#stats.blocks + 1] = {head = L["Used in recipes:"], text = table.concat(rl, "\n")}
  end
  return {prices, locations, stats}
end

M.ForeverExtras = foreverExtras -- (for the tests: the sections of a fish page without the window)
M.WidgetReset = widgetReset

-- sequence like the game's fish pages: general lines, description, special use, zones, (fish schools,) rates
local showFish
function showFish(id)
  local page = frame()
  if not page then return end
  local p = ensurePane()
  local lines = BJ.DB:ItemTooltip(id)
  local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or BJ.DB:ItemName(id) or "?"
  local raw = BJ.DB.raw
  local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (raw and raw.items[id] and raw.items[id].i)
  setHead(p, "fish", id, name, icon)
  if not lines and Item and Item.CreateFromItemID then
    -- not delivered yet (and not saved): ask the client and draw the page again when it arrives, if it is still the open one
    Item:CreateFromItemID(id):ContinueOnItemLoad(function()
      if selected == "fish:" .. id and pane and pane:IsShown() and BJ.DB:ItemTooltip(id) then BJ.Protected("diarylist fish", showFish, id) end
    end)
  end
  local info, description, use = {}, {}, {}
  for i, line in ipairs(lines or {}) do
    if i > 1 then
      local text = lineText(line)
      if text then
        if text:find("^" .. HEADING) then use[#use + 1] = text
        elseif isGold(line) then description[#description + 1] = line.text:gsub('^"', ""):gsub('"$', "")
        else info[#info + 1] = text end
      end
    end
  end
  local parts = {}
  if FOREVER then
    -- first version for Forever: like the recipe page of the game, only icon, name, star and the description below
    p.tipLines = nil
    p.right:SetText("")
    local all = {}
    if #info > 0 then all[#all + 1] = table.concat(info, "\n") end
    if #description > 0 then all[#all + 1] = table.concat(description, "\n") end
    if #use > 0 then all[#all + 1] = table.concat(use, "\n") end
    p.body:SetText(BJ.settings.hideFishTexts and "" or table.concat(all, "\n\n")) -- option: no item texts below the icon
    p.refresh = function() showFish(id) end -- a section was opened or closed
    layoutExtras(p, foreverExtras(id), id)
    showPane(p)
    return
  end
  if #info > 0 then parts[#parts + 1] = table.concat(info, "\n") end
  if #description > 0 then parts[#parts + 1] = HEADING .. L["Description:"] .. "|r\n" .. table.concat(description, "\n") end
  if #use > 0 then parts[#parts + 1] = table.concat(use, "\n") end
  local Diary = BJ.modules.Diary
  local zonesPart = Diary and Diary.Zones and Diary.Zones(id)
  local ratesPart = Diary and Diary.Rates and Diary.Rates(id)
  local recipesPart = Diary and Diary.Recipes and Diary.Recipes(id)
  local morePart = Diary and Diary.Sections and Diary.Sections(id) -- stock and value per hour, as in the journal
  -- our own data below the information of the game, under our heading (like on the pages of the game)
  if zonesPart or recipesPart or ratesPart or morePart then parts[#parts + 1] = Diary.Label() end
  if zonesPart then parts[#parts + 1] = zonesPart end
  if recipesPart then parts[#parts + 1] = recipesPart end
  if morePart then parts[#parts + 1] = morePart end
  if ratesPart then parts[#parts + 1] = ratesPart end
  p.tipLines = nil
  p.right:SetText("")
  p.body:SetText(table.concat(parts, "\n\n"))
  showPane(p)
end

--- Position of the player: map, x, y (nil when unknown; secret values are never used).
local function playerPosition()
  local map = C_Map and C_Map.GetBestMapForUnit and BJ.Clean(C_Map.GetBestMapForUnit("player"))
  if type(map) ~= "number" then return nil end
  local ok, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
  if not (ok and pos and pos.GetXY) then return nil end
  local x, y = pos:GetXY()
  x, y = BJ.Clean(x), BJ.Clean(y)
  if type(x) ~= "number" or type(y) ~= "number" then return nil end
  return map, x, y
end

--- World position (continent, x, y in yards) of a point on a map, nil when the game cannot tell.
local function worldPosition(map, x, y)
  if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
  local ok, continent, pos = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
  if not (ok and continent and pos and pos.GetXY) then return nil end
  local wx, wy = pos:GetXY()
  return continent, wx, wy
end

--- The vendors that sell the lure (or pole): { npc, map, x, y, price (copper), amount (stack), distance (yards or nil), near (sort key) },
--- nearest first. Distance only where it can be worked out (same continent): across continents the vendors follow behind,
--- sorted by zone and name. Calculated once when the page is drawn (no timers, no updates while it is open).
local function lureVendors(id)
  local list = {}
  local pm, px, py = playerPosition()
  local pc, pwx, pwy
  if pm then pc, pwx, pwy = worldPosition(pm, px, py) end
  for _, v in ipairs(BJ.API.GetNPCs(Flavor.current)) do
    if v.items and (v.items[id] == "lure" or v.items[id] == "pole") then
      local offer = v.offers and v.offers[id]
      local e = {npc = v.id, name = v.name or ("#" .. v.id), map = v.map, x = v.x, y = v.y,
        price = offer and offer.p, amount = offer and offer.q}
      if v.map and v.x and v.y and pm then
        local vc, vwx, vwy = worldPosition(v.map, v.x, v.y)
        if pc and vc and pc == vc then
          e.distance = math.sqrt((pwx - vwx) ^ 2 + (pwy - vwy) ^ 2)
          e.near = e.distance
        elseif not pc and v.map == pm then
          e.near = math.sqrt((px - v.x) ^ 2 + (py - v.y) ^ 2) * 1000 -- no yard figure: only the order on the same map
        end
      end
      list[#list + 1] = e
    end
  end
  table.sort(list, function(a, b)
    if (a.near ~= nil) ~= (b.near ~= nil) then return a.near ~= nil end
    if a.near and b.near and a.near ~= b.near then return a.near < b.near end
    local za, zb = a.map and BJ.API.GetZoneName(a.map) or "", b.map and BJ.API.GetZoneName(b.map) or ""
    if za ~= zb then return strcmputf8i(za, zb) < 0 end
    return strcmputf8i(a.name, b.name) < 0
  end)
  return list
end

--- Statistics of a lure (casts, catches, rate, times applied, time fished, rate without a lure), like the fish pages: section
--- "Fishing statistics" with tiles. The numbers come from the lure statistics (per enchantment, matched to the item by lureItems).
local function lureStatsSection(id)
  local A = BJ.API
  local v
  for _, st in pairs(A.GetLureStats()) do
    if st.itemID == id then v = st break end
  end
  v = v or {cast = 0, catch = 0, time = 0, applied = 0}
  local t = A.GetTotals()
  local lured = 0
  for _, st in pairs(A.GetLureStats()) do lured = lured + st.catch end
  local plainCast, plainCatch = math.max(t.cast - v.cast, 0), math.max(t.catch - lured, 0)
  local aq = ns.Colors.aqua
  return {key = "lurestats", title = L["Fishing statistics"], blocks = {{widget = function(h)
    local W = WIDGET_W
    local tw = math.floor((W - 12) / 3)
    wTile(h, 0, 0, tw, 48, L["Casts"], tostring(v.cast), nil, aq[1], aq[2], aq[3])
    wTile(h, tw + 6, 0, tw, 48, L["Catches"], tostring(v.catch))
    wTile(h, 2 * (tw + 6), 0, tw, 48, L["Catch rate"], v.cast > 0 and ns.Format.Percent(v.catch / v.cast, true) or "-")
    local y = 48 + 14
    local function row(label, value)
      wText(h, "GameFontHighlightSmall", label, 0, y, "LEFT")
      wText(h, "GameFontHighlightSmall", value, W, y, "RIGHT")
      y = y + 16
    end
    row(L["Applied"], tostring(v.applied))
    row(L["Time fished"], v.time >= 3600 and format("%dh %dm", v.time / 3600, v.time % 3600 / 60) or format("%dm %ds", v.time / 60, v.time % 60))
    if plainCast > 0 then row(L["Without lure"], format("%s  (%d)", ns.Format.Percent(plainCatch / plainCast, true), plainCast)) end
    return y
  end}}}
end

--- Sections of a lure page: the vendors (instead of the locations of a fish), no auction house parts.
local function lureExtras(id)
  local P = ns.Prices
  local hasTomTom = tomtom()
  local vendors = lureVendors(id)
  local section = {key = "lurevendors", title = L["Vendors"]}
  local gear = ns.Catalog.Poles()[id] or gearSet[id] or ns.Lures.IsEnchant(id)
  if #vendors == 0 then
    section.blocks = {{text = gear and L["No vendor known for this equipment yet."] or L["No vendor known for this lure yet."]}}
    return {section, not gear and lureStatsSection(id) or nil}
  end
  section.blocks = {{widget = function(h)
    local W, y = WIDGET_W, 0
    for k = 1, math.min(#vendors, 15) do
      local v = vendors[k]
      M.npcNames[v.npc] = v.name
      wText(h, "GameFontHighlight", v.name, 0, y + 2, "LEFT"):SetWidth(W - 100)
      local price = v.price and P and P.Money(v.price) or "-"
      if v.price and v.amount and v.amount > 1 then price = format(L["%s for %d"], price, v.amount) end
      wText(h, "GameFontHighlight", price, W, y + 2, "RIGHT")
      local place = v.map and BJ.API.GetZoneName(v.map) or ""
      if v.map and v.x and v.y then
        local coords = format("|cffffd100%.1f, %.1f|r", v.x * 100, v.y * 100)
        if hasTomTom then
          coords = format("|Hbjnpc:%d:%d:%d:%d|h", v.map, v.npc, math.floor(v.x * 10000 + 0.5), math.floor(v.y * 10000 + 0.5)) .. coords .. "|h"
        end
        place = place .. "  " .. coords
      end
      wText(h, "GameFontHighlightSmall", place, 0, y + 19, "LEFT"):SetWidth(W - 70)
      if v.distance then
        wText(h, "GameFontDisableSmall", format(L["%d yd"], math.floor(v.distance + 0.5)), W, y + 20, "RIGHT")
      end
      y = y + 38
    end
    if hasTomTom then
      wText(h, "GameFontDisableSmall", L["Click sets a TomTom waypoint"], 0, y, "LEFT")
      y = y + 16
    end
    return y
  end}}
  return {section, not gear and lureStatsSection(id) or nil}
end

--- Page of a lure, enchantment or pole (Forever): always the same few lines under the icon, nothing else of the tooltip:
--- lures "Requires Fishing (N)", "Increases fishing: +N", "Duration: ..."; equipment "Requires Fishing (N)", "Equip: Fishing +N".
--- Below it the vendors with coordinates and price.
function M.showLure(id)
  local page = frame()
  if not page then return end
  local p = ensurePane()
  local lines = BJ.DB:ItemTooltip(id)
  local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or BJ.DB:ItemName(id) or "?"
  local raw = BJ.DB.raw
  local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (raw and raw.items[id] and raw.items[id].i)
  setHead(p, "lure", id, name, icon)
  if not lines and Item and Item.CreateFromItemID then
    Item:CreateFromItemID(id):ContinueOnItemLoad(function()
      if selected == "lure:" .. id and pane and pane:IsShown() and BJ.DB:ItemTooltip(id) then BJ.Protected("diarylist lure", M.showLure, id) end
    end)
  end
  pcall(ns.Lures.Refresh, id) -- read the live tooltip now (when its data is loaded) and keep / compare the values in DB.lureInfo
  local need, needText, duration
  local texts = {}
  for i, line in ipairs(lines or {}) do
    if i > 1 then
      texts[#texts + 1] = line.text
      local n = ns.Lures.RequirementOf(line.text)
      if n then need, needText = n, line.text
      elseif not duration then duration = ns.Lures.DurationOf(line.text) end
    end
  end
  BJ:Debug("lure page " .. id .. ": need " .. tostring(need) .. ", duration " .. tostring(duration) .. ", lines: " .. table.concat(texts, " | "))
  -- what is saved (DB.lureInfo, compared with the live tooltip whenever the data is loaded) fills what the tooltip does not give now
  local saved = raw and raw.lureInfo and raw.lureInfo[id]
  if saved then
    if not need and saved.r then
      need = saved.r
      needText = type(_G.ITEM_MIN_SKILL) == "string" and format(_G.ITEM_MIN_SKILL, ns.Skill.Name() or "", saved.r) or tostring(saved.r)
    end
    duration = duration or saved.d
    if saved.g then gearSet[id] = true end
  end
  local bonus = bonusOf(id)
  local out = {}
  if need then out[#out + 1] = (ns.Lures.Reaches(need) and "|cffffffff" or "|cffff2020") .. needText .. "|r" end
  if ns.Catalog.Poles()[id] or gearSet[id] or ns.Lures.IsEnchant(id) then
    if bonus then
      out[#out + 1] = format("|cff00ff00%s %s +%d|r", _G.ITEM_SPELL_TRIGGER_ONEQUIP or "Equip:", ns.Skill.Name() or "", bonus) -- the whole line green, like the equip lines of the game's tooltips
    end
  else
    if bonus then out[#out + 1] = format("|cff00ff00%s +%d|r", L["Increases fishing:"], bonus) end
    if duration then out[#out + 1] = format("%s%s|r %s", AQUA, L["Duration:"], duration) end
  end
  p.tipLines = nil
  p.right:SetText("")
  p.body:SetText(table.concat(out, "\n"))
  p.refresh = function() M.showLure(id) end
  layoutExtras(p, lureExtras(id), nil)
  showPane(p)
end

--- Page of a zone: the fish caught there and the statistics.
local function showZone(zone)
  local page = frame()
  if not page then return end
  local p = ensurePane()
  local API = BJ.API
  setHead(p, "zone", zone, API.GetZoneName(zone), ZONE_ICON)
  -- the zone and its sub maps added up
  local data = BJ.modules.Diary.ZoneData(zone)
  local hasTomTom = _G.TomTom and _G.TomTom.AddWaypoint
  local fishLines, tip, coordLines = {}, {}, {"", "", ""} -- coordLines: one entry per body line (heading, blank line, heading)
  for _, f in ipairs(data.fish) do
    local name = BJ.DB:ItemName(f.itemID) or ("#" .. f.itemID)
    local r, g, b = BJ.DB:ItemColor(f.itemID)
    local colored = ns.Colors.Wrap(r, g, b, name)
    local coordText = ""
    local spot = f.spot
    if spot then
      coordText = format("|cffffd100[%.1f, %.1f]|r", spot.x * 100, spot.y * 100)
      if hasTomTom then
        local link = format("|Hbjroute:%d:%d|h", spot.key, f.itemID)
        coordText = link .. coordText .. "|h"
        colored = link .. colored .. "|h"
      end
    end
    fishLines[#fishLines + 1] = format("- %s: %s", colored, ns.Format.Value(f.drops, f.chance))
    coordLines[#coordLines + 1] = coordText
    tip[#tip + 1] = name
  end
  local totals = data
  local parts = {BJ.modules.Diary.Label()}
  if #fishLines > 0 then parts[#parts + 1] = AQUA .. L["Fish in this zone:"] .. "|r\n" .. table.concat(fishLines, "\n") end
  parts[#parts + 1] = AQUA .. L["Rates:"] .. "|r\n" .. format(L["Casts: %d"], totals.cast) .. "\n" .. format(L["Catches: %d"], totals.catch)
  p.tipLines = tip
  p.body:SetText(table.concat(parts, "\n\n"))
  p.right:SetText(#fishLines > 0 and table.concat(coordLines, "\n") or "")
  showPane(p)
end

local function showEntry(key)
  local kind, id = key:match("^(%a+):(%d+)$")
  id = tonumber(id)
  if kind == "fish" then showFish(id) elseif kind == "zone" then showZone(id) elseif kind == "lure" then M.showLure(id) end
end

local function selectEntry(button, key)
  selected, selectedLevel = key, openLevel()
  if FOREVER then
    -- the game keeps its recipe (e.g. Fischglas) selected; a click on it would then change nothing and our page would stay.
    -- So the selection is cleared: the next click on a recipe is a real selection again (Init -> our page is hidden).
    local list = frame().RecipeList
    if list and list.ClearSelectedRecipe then list:ClearSelectedRecipe() end
  end
  showEntry(key)
  local box = frame().RecipeList.ScrollBox
  box:ForEachFrame(function(b, node)
    local data = node and node.GetData and node:GetData()
    if data and data.bjKey and b.SetSelected then b:SetSelected(data.bjKey == key) end
  end)
end

local GREY = {0.55, 0.55, 0.55}

--- Colour of the label of a recipe button: the game sets it through SetLabelFontColors(GetLabelColor()) on every initialisation and
--- on mouse leave (SetVertexColor), which overwrote a plain SetTextColor. So GetLabelColor itself is replaced on the button:
--- fish not caught yet grey, caught fish white (Forever), everything else as the game has it.
local function hookLabelColor(button)
  if button.bjColorHooked or not button.GetLabelColor then return end
  button.bjColorHooked = true
  local original = button.GetLabelColor
  button.GetLabelColor = function(self)
    if self.bjMissing then return CreateColor(GREY[1], GREY[2], GREY[3]) end
    if self.bjQuality then return CreateColor(self.bjQuality[1], self.bjQuality[2], self.bjQuality[3]) end
    if FOREVER and self.bjFish then return CreateColor(1, 1, 1) end
    return original(self)
  end
end

local function greyOut(button)
  hookLabelColor(button)
  if button.SetLabelFontColors and button.GetLabelColor and not button:IsMouseMotionFocus() then
    local color = button:GetLabelColor()
    local sig = color and format("%.2f%.2f%.2f", color.r or 0, color.g or 0, color.b or 0)
    if button.bjColorSig ~= sig then button.bjColorSig = sig button:SetLabelFontColors(color) end
  end
  -- fallback for a button without these functions
  if not button.SetLabelFontColors and button.Label and button.Label.SetTextColor then
    if button.bjMissing then button.Label:SetTextColor(GREY[1], GREY[2], GREY[3])
    elseif button.bjQuality then button.Label:SetTextColor(button.bjQuality[1], button.bjQuality[2], button.bjQuality[3])
    elseif FOREVER and button.bjFish then button.Label:SetTextColor(1, 1, 1) end
  end
end

-- Set after Blizzard's own initializer, every time the list is updated: our entries are no recipes, a click shows the fish.
--- Everything the rows show besides the names (amount in the bags, gold coin, arrow) is read once when the window is opened and
--- then kept until it is closed: no queries on every pass over the list, no changes while it is open.
local snapshot = {}
local function getSnapshot(fishID)
  local snap = snapshot[fishID]
  if snap then return snap end
  snap = {worth = false}
  local stock = ns.Stock and ns.Stock.Counts(fishID)
  snap.amount = stock and stock.bags > 0 and stock.bags or nil
  if ns.Prices and ns.Prices.HasAuctionAddon() then -- coin and arrows only with an auction house addon
    -- the price is noted first: the scan points were only taken at login, after the auction house was closed and on the
    -- fish page, so after a scan only the fish already looked at had a point of today (and an arrow)
    if ns.PriceHistory then BJ.Protected("diarylist price", ns.PriceHistory.Record, fishID) end
    local auction, vendor = ns.Prices.Auction(fishID), ns.Prices.Vendor(fishID)
    -- the coin: auction price more than twice the vendor price (over 100 % more) and some in the bags
    snap.worth = auction ~= nil and vendor ~= nil and auction > vendor * 2 and snap.amount ~= nil
    snap.trend = ns.PriceHistory and ns.PriceHistory.Trend(fishID) -- nil: no arrow
  end
  snapshot[fishID] = snap
  return snap
end

--- Rows of lures, enchantments and poles: only the amount in the bags (read once, like the fish).
local function getLureSnapshot(itemID)
  local key = "lure" .. itemID
  local snap = snapshot[key]
  if snap then return snap end
  local stock = ns.Stock and ns.Stock.Counts(itemID)
  snap = {worth = false, amount = stock and stock.bags > 0 and stock.bags or nil}
  snapshot[key] = snap
  return snap
end

--- What is in use right now, as { [itemID] = true } and a signature text: the lure on the pole (Lures module: weapon enchant +
--- remembered lure item) and the fishing pole that is equipped. Enchantments on worn gear cannot be read back to their item, so
--- they are not part of it.
local lastActive
local function activeItems()
  local set, parts = {}, {}
  local lures = BJ.modules.Lures
  if lures and lures.Current then
    local ok, itemID = pcall(lures.Current)
    if ok and type(itemID) == "number" then set[itemID] = true parts[#parts + 1] = itemID end
  end
  local slot = ns.Gear and ns.Gear.PoleSlot and ns.Gear.PoleSlot()
  if slot and GetInventoryItemID then
    local ok, id = pcall(GetInventoryItemID, "player", slot)
    id = ok and BJ.Clean(id)
    if type(id) == "number" then set[id] = true parts[#parts + 1] = id end
  end
  return set, table.concat(parts, ",")
end

-- Equipment manager: the icon of the character screen's manager tab (button top right, rows of saved poles)
-- PaperDollSidebarTab2 is the equipment manager tab (PAPERDOLL_SIDEBARS[2]; tab 3 is the TITLES tab). Fallback = its definition in
-- PaperDollFrameConstants.lua: PaperDollSidebarTabs (514608), coords 0.015625, 0.53125, 0.46875, 0.60546875.
local MANAGER_TEXTURE, MANAGER_COORDS = 514608, {0.015625, 0.53125, 0.46875, 0.60546875}
local function setManagerIcon(texture)
  local source = _G.PaperDollSidebarTab2 and _G.PaperDollSidebarTab2.Icon
  local atlas = source and source.GetAtlas and source:GetAtlas()
  local file = source and source.GetTexture and source:GetTexture()
  if atlas and atlas ~= "" then
    texture:SetAtlas(atlas)
  elseif file then
    texture:SetTexture(file)
    if source.GetTexCoord then texture:SetTexCoord(source:GetTexCoord()) end
  else
    texture:SetTexture(MANAGER_TEXTURE)
    texture:SetTexCoord(unpack(MANAGER_COORDS))
  end
end

--- The equipment manager is opened by a SECURE button (macro "/click ..."): when our own insecure code called ToggleCharacter and the tab,
--- everything the game wrote during that call counted as tainted by us, and closing the character frame later failed in the status
--- bars ("attempt to compare a secret number value (execution tainted by 'BobbersJournal')"). The macro is set out of combat and
--- again whenever the character frame is shown or hidden (open it first when it is closed, else only choose the manager tab).
local gearButton
local function setManagerMacro()
  if not gearButton or InCombatLockdown() then return end
  local open = CharacterFrame and CharacterFrame:IsShown()
  gearButton:SetAttribute("macrotext1", (open and "" or "/click CharacterMicroButton\n") .. "/click PaperDollSidebarTab2")
end

function refreshGearButton()
  local GS = BJ.modules.GearSets
  local page = frame()
  local show = FOREVER and GS and GS.Available() and page and page:IsShown() and isFishingPage()
  if not show then
    if gearButton then gearButton:Hide() end
    return
  end
  if not gearButton then
    gearButton = CreateFrame("Button", nil, page, "SecureActionButtonTemplate")
    -- built like PaperDollSidebarTabTemplate of the Forever character frame: 42x42, icon in BACKGROUND, border atlas in BORDER,
    -- selected atlas (checked texture) while the fishing gear is worn
    gearButton:SetSize(42, 42)
    gearButton:SetPoint("TOPRIGHT", page, "TOPRIGHT", -14, -26)
    gearButton:SetFrameLevel((page:GetFrameLevel() or 1) + 120)
    gearButton.icon = gearButton:CreateTexture(nil, "BACKGROUND")
    gearButton.icon:SetSize(42, 42)
    gearButton.icon:SetPoint("CENTER")
    setManagerIcon(gearButton.icon)
    gearButton.border = gearButton:CreateTexture(nil, "BORDER")
    gearButton.border:SetAtlas("UI-Character-Info-StatTab", true)
    gearButton.border:SetPoint("CENTER")
    gearButton.selected = gearButton:CreateTexture(nil, "OVERLAY")
    gearButton.selected:SetAtlas("UI-Character-Info-StatTab-Selected", true)
    gearButton.selected:SetPoint("CENTER")
    gearButton.selected:Hide()
    gearButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    gearButton:SetAttribute("useOnKeyDown", false)
    gearButton:SetAttribute("type1", "macro") -- left click: secure macro (see setManagerMacro); right click: only our menu below
    if CharacterFrame and not gearButton.bjCharHooked then
      gearButton.bjCharHooked = true
      CharacterFrame:HookScript("OnShow", function() setManagerMacro() end)
      CharacterFrame:HookScript("OnHide", function() setManagerMacro() end)
    end
    gearButton:HookScript("PostClick", function(self, mouse)
      if mouse == "RightButton" then
        if MenuUtil and MenuUtil.CreateContextMenu then
          MenuUtil.CreateContextMenu(self, function(_, root)
            root:CreateButton(L["Save default gear"], function() BJ.Protected("gear default", GS.Save, GS.DefaultName()) end)
            root:CreateButton(L["Save fishing gear"], function() BJ.Protected("gear fishing", GS.Save, GS.FishingName()) end)
          end)
        end
      end
    end)
    gearButton:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
      GameTooltip:AddLine(L["Equipment manager"], 1, 0.82, 0)
      GameTooltip:AddLine(L["Left click: open the equipment manager"], 1, 1, 1)
      GameTooltip:AddLine(L["Right click: save gear"], 0.26, 0.69, 1)
      GameTooltip:Show()
    end)
    gearButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  setManagerMacro()
  -- yellow frame (selected look of the character tabs) while the fishing gear is worn
  gearButton.selected:SetShown(GS.IsEquipped(GS.FishingName()) and true or false)
  gearButton:Show()
end

local preparing
--- Our rows are no real recipes: their click must never reach the game's selection (it would load a recipe with our made-up
--- ID). Set right when the game has initialised the row (OnInitializedFrame) and again in every pass of prepareButtons.
local function setFishClick(button, key)
  if button.bjClickKey == key and button.bjClickSet and button:GetScript("OnClick") == button.bjClickSet then return end
  button.bjClickKey = key
  button.bjClickSet = function(self, mouse)
    M.recipeClicking = nil -- a click on our row is no click on a recipe
    if mouse == "LeftButton" then
      local fishID = IsShiftKeyDown() and tonumber(tostring(key):match("^fish:(%d+)$") or tostring(key):match("^lure:(%d+)$"))
      -- Shift + left click with the auction house open: the name goes into its search, the fish page stays as it is
      if fishID and shiftClickFish(fishID) then return end
      BJ.Protected("diarylist select", selectEntry, self, key)
    end
  end
  button:SetScript("OnClick", button.bjClickSet)
end

local function prepareButtons(scrollBox)
  if preparing then return end -- what we change here must not start another pass (a loop would flicker the list)
  preparing = true
  local GS = BJ.modules.GearSets
  local setItems = (FOREVER and GS and GS.Available()) and GS.ItemSet(GS.FishingName()) or {}
  local setName = GS and GS.FishingName()
  local active, signature = activeItems()
  lastActive = signature
  placeBelowNoResults()
  scrollBox:ForEachFrame(function(button, node)
    local data = node and node.GetData and node:GetData()
    if data and data.categoryInfo and data.categoryInfo.bjAqua and button.SetTitleColor then
      -- heading of our category in aqua (the game's headings are gold); set again after every initialisation of the button
      button:SetTitleColor(false, CreateColor(unpack(ns.Colors.aqua)))
    end
    if data and data.bjKey then
      local key = data.bjKey
      setFishClick(button, key)
      if button.SetSelected then
        local sel = (selected == key and pane and pane:IsShown()) and true or false
        if button.bjSel ~= sel or button.bjSelKey ~= key then button.bjSel, button.bjSelKey = sel, key button:SetSelected(sel) end
      end
      -- a fish never caught is grey (the game's own colours apply to the others); the game recolours the label on mouse over
      -- and when the mouse leaves, so the grey is set again after both
      button.bjMissing = data.bjMissing == true
      button.bjQuality = data.bjColor -- lures, enchantments, poles: colour of the item quality (nil for fish)
      button.bjFish = true
      -- amount in the bags in white square brackets right behind the name, like the recipes of the game ("Name [11]"); nothing when none
      local label = button.Label
      local fishID = tonumber(tostring(key):match("^fish:(%d+)$"))
      -- like stocks: gold coin in front of the name when the auction price is more than twice the vendor price (over 100 % more) and there is some in the bags,
      -- arrow at the right side: green up-right when the price rose since the scan before, red down-right when it fell
      local lureID = tonumber(tostring(key):match("^lure:(%d+)$"))
      local snap = fishID and getSnapshot(fishID) or lureID and getLureSnapshot(lureID)
      local worth, trend = snap and snap.worth or false, snap and snap.trend
      if button.Label and button.Label.GetText then
        local text = button.Label:GetText()
        if text then
          local plain = text
          while true do -- strip our own inline textures in front of the name
            local rest = plain:gsub("^|T[^|]*|t ?", "", 1)
            if rest == plain then break end
            plain = rest
          end
          -- the arrow is an own texture in the margin left of the name
          local want = plain -- (the gold coin stands at the right edge of the row, see below)
          if want ~= text then button.Label:SetText(want) end
        end
      end
      if not button.bjCoin then
        button.bjCoin = button:CreateTexture(nil, "OVERLAY")
        button.bjCoin:SetSize(14, 14)
        button.bjCoin:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
        button.bjCoin:SetPoint("RIGHT", button, "RIGHT", -6, 0)
        -- hover over the coin: what the fish in the bags bring now, at the vendor and in the auction house (current prices)
        button.bjCoinHit = CreateFrame("Frame", nil, button)
        button.bjCoinHit:SetAllPoints(button.bjCoin)
        button.bjCoinHit:EnableMouse(true)
        button.bjCoinHit:SetScript("OnEnter", function(self)
          local id = self.fishID
          if not id then return end
          BJ.Protected("coin tip", function()
            local P = ns.Prices
            local stock = ns.Stock and ns.Stock.Counts(id)
            local n = stock and stock.bags or 0
            local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or BJ.DB:ItemName(id) or "?"
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(name, 1, 1, 1)
            GameTooltip:AddDoubleLine(L["In bags"], tostring(n), 1, 0.82, 0, 1, 1, 1)
            local vendor = P.Vendor(id)
            if vendor then
              GameTooltip:AddDoubleLine(format("%s (%d x %s)", L["Vendor value"], n, P.Money(vendor)), P.Money(n * vendor), 1, 0.82, 0, 1, 1, 1)
            end
            local auction, source = P.Auction(id)
            if auction then
              GameTooltip:AddDoubleLine(format("%s (%d x %s)", format(L["Auction value (%s)"], source), n, P.Money(auction)), P.Money(n * auction), 0.13, 0.70, 0.65, 1, 1, 1)
            end
            GameTooltip:Show()
          end)
        end)
        button.bjCoinHit:SetScript("OnLeave", function() GameTooltip:Hide() end)
        button.bjCoinHit:SetScript("OnMouseUp", function(_, mouse) -- a click on the coin is a click on the row
          if mouse == "LeftButton" and button:GetScript("OnClick") then button:GetScript("OnClick")(button, mouse) end
        end)
      end
      button.bjCoinHit.fishID = fishID
      if worth then
        if not button.bjCoin:IsShown() then button.bjCoin:Show() button.bjCoinHit:Show() end
      elseif button.bjCoin:IsShown() then
        button.bjCoin:Hide()
        button.bjCoinHit:Hide()
      end
      if not button.bjTrend then
        button.bjTrend = button:CreateTexture(nil, "OVERLAY")
        button.bjTrend:SetSize(14, 14)
        -- hover over the arrow: market report like a stock chart (PriceChart.ShowMarketTip)
        button.bjTrendHit = CreateFrame("Frame", nil, button)
        button.bjTrendHit:SetAllPoints(button.bjTrend)
        button.bjTrendHit:EnableMouse(true)
        button.bjTrendHit:SetScript("OnEnter", function(self)
          local chart = BJ.modules.PriceChart
          if chart and self.fishID then BJ.Protected("market tip", chart.ShowMarketTip, self, self.fishID) end
        end)
        button.bjTrendHit:SetScript("OnLeave", function()
          local chart = BJ.modules.PriceChart
          if chart then chart.HideMarketTip() end
        end)
        button.bjTrendHit:SetScript("OnMouseUp", function(_, mouse) -- a click on the arrow is a click on the row
          if mouse == "LeftButton" and button:GetScript("OnClick") then button:GetScript("OnClick")(button, mouse) end
        end)
      end
      button.bjTrendHit.fishID = fishID
      if trend ~= nil and button.Label then
        -- own arrow graphics (Media): green pointing up-right = price rose, red pointing down-right = price fell
        if button.bjTrendState ~= trend then
          button.bjTrendState = trend
          local arrow = trend > 0 and "Arrow_Up" or trend < 0 and "Arrow_Down" or "Arrow_Flat" -- grey to the right: same price
          button.bjTrend:SetTexture("Interface\\AddOns\\BobbersJournal\\Media\\" .. arrow)
          button.bjTrend:ClearAllPoints()
          button.bjTrend:SetPoint("RIGHT", button.Label, "LEFT", -1, 0) -- in the margin of the row, the names stay where the game puts them
        end
        if not button.bjTrend:IsShown() then button.bjTrend:Show() end
        if not button.bjTrendHit:IsShown() then button.bjTrendHit:Show() end
      else
        button.bjTrendState = nil
        if button.bjTrend:IsShown() then button.bjTrend:Hide() end
        if button.bjTrendHit:IsShown() then button.bjTrendHit:Hide() end
      end
      -- amount in the bags: the game's own "Count" of the recipe button (anchored right behind the name, coloured like it), written
      -- the same way as the craftable count of a recipe (" [%d] "); the width of the name is calculated like in the game
      -- (ProfessionsRecipeListRecipeMixin:Init): the name is only cut when row, amount and margins no longer fit
      local amount = snap and snap.amount
      button.bjAmount = amount
      if not button.bjCountHooked and button.SetCraftableCount then
        button.bjCountHooked = true
        -- the game writes its own count again on show and on events: ours is put back then
        hooksecurefunc(button, "SetCraftableCount", function(self)
          if self.bjFish and self.Count then
            if self.bjAmount then
              local text = format(" [%d] ", self.bjAmount)
              if self.Count:GetText() ~= text then self.Count:SetText(text) end
              if not self.Count:IsShown() then self.Count:Show() end
            elseif self.Count:IsShown() then
              self.Count:Hide()
            end
          end
        end)
      end
      if button.Count and label then
        if amount then
          local text = format(" [%d] ", amount)
          if button.Count:GetText() ~= text then button.Count:SetText(text) end
          if not button.Count:IsShown() then button.Count:Show() end
        elseif button.Count:IsShown() then
          button.Count:Hide()
        end
        -- fishing skill bonus of lures, enchantments and poles: small green "+N" at the right edge of the row (fish rows have none)
        if not button.bjBonus then
          button.bjBonus = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
          button.bjBonus:SetPoint("RIGHT", button, "RIGHT", -6, 0)
        end
        -- the configured (favourite) lure: fish hook in the margin left of the name, like the arrows of the fish rows
        if not button.bjHook then
          button.bjHook = button:CreateTexture(nil, "OVERLAY")
          button.bjHook:SetSize(14, 14)
          button.bjHook:SetTexture("Interface\\Cursor\\Fishing") -- the hook of the fishing cursor (the atlas Crosshair_Fishing has an arrow in the corner)
          button.bjHook:SetPoint("RIGHT", label, "LEFT", -1, 0)
        end
        if not button.bjHookHit then
          -- mouse over the hook: what it is; left click opens the settings of the favourite lure (any other click is a click on the row)
          button.bjHookHit = CreateFrame("Frame", nil, button)
          button.bjHookHit:SetAllPoints(button.bjHook)
          button.bjHookHit:EnableMouse(true)
          button.bjHookHit:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(L["Favorite lure"], 1, 0.82, 0)
            GameTooltip:AddLine(L["Left click: open the settings"], 0.26, 0.69, 1)
            GameTooltip:Show()
          end)
          button.bjHookHit:SetScript("OnLeave", function() GameTooltip:Hide() end)
          button.bjHookHit:SetScript("OnMouseUp", function(_, mouse)
            if mouse == "LeftButton" then
              BJ.Protected("favourite lure settings", function() BJ:OpenOptions("lures") end)
            elseif button:GetScript("OnClick") then
              button:GetScript("OnClick")(button, mouse)
            end
          end)
        end
        -- saved in the equipment manager (set "Fishing"): its icon left of the name, green while the item is worn; mouse over the row says where
        if not button.bjSet then
          button.bjSet = button:CreateTexture(nil, "OVERLAY")
          button.bjSet:SetSize(14, 14)
          setManagerIcon(button.bjSet)
          button.bjSet:SetPoint("RIGHT", label, "LEFT", -1, 0)
          button:HookScript("OnEnter", function(self)
            if not self.bjSetName then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.Label and self.Label:GetText() or "", 1, 1, 1)
            GameTooltip:AddLine(format(L["Saved in the equipment manager as: %s"], self.bjSetName), 0.26, 0.69, 1)
            GameTooltip:Show()
          end)
          button:HookScript("OnLeave", function(self) if self.bjSetName then GameTooltip:Hide() end end)
        end
        local inSet = lureID ~= nil and setItems[lureID] == true
        button.bjSetName = inSet and setName or nil
        button.bjSet:SetShown(inSet)
        if inSet then
          if IsEquippedItem and IsEquippedItem(lureID) then button.bjSet:SetVertexColor(0.3, 1, 0.3) else button.bjSet:SetVertexColor(1, 1, 1) end
        end
        local favorite = BJ.settings.cast and BJ.settings.cast.favoriteLure
        local isFavorite = lureID ~= nil and lureID == favorite
        button.bjHook:SetShown(isFavorite)
        button.bjHookHit:SetShown(isFavorite)
        local bonus = data.bjBonus
        if bonus then
          local text = "+" .. bonus
          if button.bjBonus:GetText() ~= text then button.bjBonus:SetText(text) end
          -- grey; green while this lure is on the pole or this pole is equipped
          if active[tonumber(tostring(key):match("^lure:(%d+)$")) or 0] then button.bjBonus:SetTextColor(0.2, 1, 0.2)
          else button.bjBonus:SetTextColor(0.62, 0.62, 0.62) end
          button.bjBonus:Show()
        else
          button.bjBonus:Hide()
        end
        local bonusWidth = bonus and (button.bjBonus:GetStringWidth() + 8) or 0
        local countWidth = amount and button.Count:GetStringWidth() or 0
        local skill = button.SkillUps and button.SkillUps:GetWidth() or 0
        local room = (button:GetWidth() or 0) - (countWidth + 10 + skill + (worth and 18 or 0) + bonusWidth) -- (the coin at the right edge takes room like the right frames of the game)
        -- the text width without the cut ("..."): the game sets the label as wide as the row first, then measures (Init)
        local natural = label.GetUnboundedStringWidth and label:GetUnboundedStringWidth()
        if not natural then
          if label:IsTruncated() then label:SetWidth(button:GetWidth() or 0) end
          natural = label:GetStringWidth() or 0
        end
        local want = math.min(room, natural)
        if want > 0 and math.abs((label:GetWidth() or 0) - want) > 0.5 then label:SetWidth(want) end
      end
      greyOut(button)
      if not button.bjGreyHooked then
        button.bjGreyHooked = true
        button:HookScript("OnEnter", greyOut)
        button:HookScript("OnLeave", greyOut)
      end
    elseif data and data.recipeInfo and FOREVER and not button.bjRecipeHooked then
      -- fallback: any click on a recipe of the game brings its page back (also when the game does not report a new selection)
      button.bjRecipeHooked = true
      -- a selection caused by the person, not by the game; only for a row of the game: the button is reused for our fish later, whose
      -- own OnClick replaces the hook below that resets the flag (a flag left on made every later list refresh close our page)
      button:HookScript("PreClick", function(self)
        local d = self.GetElementData and self:GetElementData()
        d = d and d.GetData and d:GetData() or d
        M.recipeClicking = not (d and d.bjKey) or nil
      end)
      button:HookScript("OnClick", function(self, mouse)
        M.recipeClicking = nil
        local d = self.GetElementData and self:GetElementData()
        d = d and d.GetData and d:GetData() or d
        if mouse == "LeftButton" and d and not d.bjKey and selected then
          selected = nil
          hidePane()
        end
      end)
    end
    if not (data and data.bjKey) and button.bjTrend then button.bjTrend:Hide() button.bjTrendHit:Hide() end
    if not (data and data.bjKey) and button.bjBonus then button.bjBonus:Hide() end
    if not (data and data.bjKey) and button.bjHook then button.bjHook:Hide() button.bjHookHit:Hide() end
    if not (data and data.bjKey) and button.bjSet then button.bjSet:Hide() button.bjSetName = nil end
    if not (data and data.bjKey) and button.bjCoin then button.bjCoin:Hide() button.bjCoinHit:Hide() end
    if not (data and data.bjKey) and button.bjAmount then button.bjAmount = nil end -- the button is reused for a row of the game
    if not (data and data.bjKey) and (button.bjMissing or button.bjFish) then
      button.bjMissing = false -- the button is reused for a row of the game
      button.bjQuality = nil
      button.bjFish = false
      greyOut(button) -- back to the colour of the game
    end
  end)
  preparing = nil
end

--- Forever: two filters of ours at the end of the filter menu of the game, set apart by a divider and a heading in our colour.
local function hookFilterMenu(page)
  local list = page.RecipeList
  local fb = list and (list.FilterDropdown or list.FilterButton or list.FilterMenu)
  if not fb and list and list.GetChildren then -- the name differs between versions: the child with a menu and the word "Filter"
    for _, child in ipairs({list:GetChildren()}) do
      if child.SetupMenu and child.menuGenerator then fb = child break end
    end
  end
  if not (fb and fb.SetupMenu and FOREVER) then
    BJ:Debug("diary: filter menu not found")
    return
  end
  BJ:Debug("diary: filter menu hooked, generator " .. tostring(fb.menuGenerator ~= nil))
  local ours, wrapping
  local function extra(_, root)
    if not (root and root.CreateCheckbox and isFishingPage()) then return end
    if root.CreateDivider then root:CreateDivider() end
    if root.CreateTitle then root:CreateTitle(format("|cff%02x%02x%02x%s|r", ns.Colors.aqua[1] * 255, ns.Colors.aqua[2] * 255, ns.Colors.aqua[3] * 255, L["ADDON_NAME"])) end
    local function option(label, key)
      root:CreateCheckbox(label, function() return BJ.settings[key] ~= false end, function()
        BJ.settings[key] = BJ.settings[key] == false
        BJ.Protected("diarylist filter", buildForever)
      end)
    end
    option(L["Fish caught"], "filterCaught")
    option(L["Fish not caught"], "filterMissing")
  end
  local function wrap()
    local gen = fb.menuGenerator
    if not gen or gen == ours then return end
    ours = function(dropdown, root)
      gen(dropdown, root)
      BJ.Protected("diarylist filter menu", extra, dropdown, root)
    end
    wrapping = true
    fb:SetupMenu(ours)
    wrapping = false
  end
  hooksecurefunc(fb, "SetupMenu", function() if not wrapping then wrap() end end) -- the game sets its menu up again
  wrap()
end

local function hook()
  if hooked then return end
  local page = frame()
  local box = page and page.RecipeList and page.RecipeList.ScrollBox
  if not (box and box.SetDataProvider and box.RegisterCallback and ScrollBoxListMixin) then return end
  hooked = true
  BJ.Protected("diarylist filter hook", hookFilterMenu, page)
  if page.SchematicForm and page.SchematicForm.Init then
    -- A real recipe replaces our page. Init(nil) only means "the list was rebuilt" (item data arrived, filter changed):
    -- then the page of the selected fish is shown again.
    hooksecurefunc(page.SchematicForm, "Init", function(_, recipeInfo)
      if FOREVER and selected and not isFishingPage() then
        -- the window shows another profession now (tab clicked): our page is closed, never shown again over its recipes
        selected = nil
        BJ.Protected("diarylist profession change", hidePane)
        return
      end
      if selected then -- debug log (Options > Debug): who calls Init while a fish page is open
        local caller = (debugstack and debugstack(3, 3, 0) or ""):gsub("\n", " < "):gsub("Interface\\AddOns\\", "")
        BJ:Debug(format("diary: Init(%s) while %s is open, clicking=%s, from %s", recipeInfo and "recipe" or "nil", selected, tostring(M.recipeClicking), caller))
      end
      if recipeInfo and FOREVER and selected and not M.recipeClicking then
        -- the game selected a recipe on its own (list refresh, bag change): it jumped back to e.g. Fischglas while a fish was
        -- open. Only a click on a recipe may replace our page, so the fish page is shown again.
        BJ.Protected("diarylist reshow", showEntry, selected)
        -- the game goes on filling its form after Init (visibility, size): put our page on top once more a frame later
        C_Timer.After(0, function()
          if selected and not M.recipeClicking then
            -- the game marked its recipe in the list again (refresh): the mark is taken off, like after a click on a fish
            -- (selectEntry); outside of the game's own selection change, one frame later
            local list = page.RecipeList
            if list and list.ClearSelectedRecipe then pcall(list.ClearSelectedRecipe, list) end
            BJ.Protected("diarylist reshow", showEntry, selected)
          end
        end)
      elseif recipeInfo then
        selected = nil
        hidePane()
      elseif selected then
        BJ.Protected("diarylist reshow", showEntry, selected)
      end
    end)
  end
  -- A click on a recipe of the game: the game reports it itself, at the start of its own OnClick of the row, before it selects the
  -- recipe (only rows of the game send it, ours have their own OnClick). Leaving our page then is certain; the flag lets the
  -- Init hook know that this recipe was chosen by the person and not by a list refresh.
  if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("ProfessionsDebug.CraftingRecipeListRecipeClicked", function(_, _, mouse)
      if mouse ~= "LeftButton" or (IsModifiedClick and IsModifiedClick()) then return end
      M.recipeClicking = true
      if selected then selected = nil BJ.Protected("diarylist recipe click", hidePane) end
      C_Timer.After(0, function() M.recipeClicking = nil end)
    end, M)
  end
  page:HookScript("OnHide", function() selected = nil current = nil lureLoadAsked = nil hidePane() end)
  -- another profession was chosen (tab): everything of ours is closed and forgotten at once, so nothing of the fishing list can
  -- come back into the list or the page of the other profession
  if ProfessionsFrame and ProfessionsFrame.SetProfessionInfo then
    hooksecurefunc(ProfessionsFrame, "SetProfessionInfo", function(_, info)
      BJ.Protected("diarylist profession info", function()
        if isFishingInfo(info) then return end
        BJ:Debug("diary: another profession chosen, fishing page and list closed")
        current = nil
        if selected then selected = nil hidePane() end
        refreshGearButton()
      end)
    end)
  end -- closed: the next list counts as a first one
  page:HookScript("OnShow", function() wipe(snapshot) BJ.Protected("gear button", refreshGearButton) end)
  -- closing the window with a pole worn that the equipment manager does not hold as "Fishing": ask whether to save it
  page:HookScript("OnHide", function()
    BJ.Protected("gear popup", function()
      if gearButton then gearButton:Hide() end
      local GS = BJ.modules.GearSets
      if not (FOREVER and GS and GS.Available() and isFishingPage() and ns.Gear.IsPoleEquipped()) then return end
      if InCombatLockdown() or GS.IsEquipped(GS.FishingName()) or not StaticPopup_Show then return end
      StaticPopupDialogs["BOBBERSJOURNAL_SAVEGEAR"] = StaticPopupDialogs["BOBBERSJOURNAL_SAVEGEAR"] or {
        text = "%s", button1 = YES, button2 = NO, timeout = 0, whileDead = false, hideOnEscape = true, preferredIndex = 3,
        OnAccept = function() BJ.Protected("gear fishing", function() local g = BJ.modules.GearSets g.Save(g.FishingName()) end) end,
      }
      StaticPopup_Show("BOBBERSJOURNAL_SAVEGEAR", L["The fishing gear is not saved in the equipment manager yet. Save it now?"])
    end)
  end) -- opened again: read everything anew
  hooksecurefunc(box, "SetDataProvider", function(...) BJ.Protected("diarylist", onProvider, ...) end)
  -- Forever: the game shows or hides its "no results" text right after it set a new list (filter changed), outside of the
  -- ScrollBox's update: the list is moved below the text at that moment, before anything is drawn (later it jumped)
  local noResults = FOREVER and page.RecipeList.NoResultsText
  if noResults and box.GetNumPoints then
    local function place()
      if isFishingPage() and not box.bjShifting then BJ.Protected("diarylist no results", setListTop, box, noResults) end
    end
    hooksecurefunc(noResults, "SetShown", place)
    hooksecurefunc(noResults, "Show", place)
    hooksecurefunc(noResults, "Hide", place)
  end
  box:RegisterCallback(ScrollBoxListMixin.Event.OnUpdate, function() BJ.Protected("diarylist click", prepareButtons, box) end, M)
  if FOREVER and ScrollBoxListMixin.Event.OnDataProviderReassigned and box.GetDerivedScrollOffset then
    -- the scroll position of the old list, read before the game's new list is measured (see onProviderForever)
    box:RegisterCallback(ScrollBoxListMixin.Event.OnDataProviderReassigned, function()
      local ok, offset = pcall(box.GetDerivedScrollOffset, box)
      box.bjSavedOffset = ok and offset or nil
    end, M)
  end
  if ScrollBoxListMixin.Event.OnInitializedFrame then
    box:RegisterCallback(ScrollBoxListMixin.Event.OnInitializedFrame, function(_, button, node)
      local data = node and node.GetData and node:GetData()
      if data and data.bjKey then BJ.Protected("diarylist click", setFishClick, button, data.bjKey) end
      -- a reused row still carries the arrow, coin and amount of its former fish: hidden at once, the pass below sets the right ones
      if button.bjTrend and not (data and data.bjKey and button.bjTrendHit.fishID == tonumber(tostring(data.bjKey):match("^fish:(%d+)$"))) then
        button.bjTrendState = nil
        button.bjTrend:Hide() button.bjTrendHit:Hide()
        if button.bjCoin then button.bjCoin:Hide() button.bjCoinHit:Hide() end
      end
    end, M)
  end
end

--- A fish was caught: its row (white instead of grey, amount in the bags, coin, arrow) and an open fish or zone page are
--- drawn anew. One second later, so the bags already hold the new fish. Only while the window shows the fishing list.
local function onCatch(event, _, items)
  if event == "GEARSETS" then
    -- the equipment manager changed or other gear was put on: button and marks of the rows are drawn again
    refreshGearButton()
    local page = frame()
    local box = page and page:IsShown() and isFishingPage() and page.RecipeList and page.RecipeList.ScrollBox
    if box then BJ.Protected("diarylist gear sets", prepareButtons, box) end
    return
  end
  if event == "PRICES" then
    -- the prices were noted anew (auction house closed): coin and arrows of the open list are read again
    wipe(snapshot)
    local page = frame()
    local box = page and page:IsShown() and isFishingPage() and page.RecipeList and page.RecipeList.ScrollBox
    if box then BJ.Protected("diarylist prices", prepareButtons, box) end
    return
  end
  if event ~= "CATCH" or type(items) ~= "table" then return end
  C_Timer.After(1, function()
    for id in pairs(items) do snapshot[id] = nil end -- read again: amount, coin, arrow
    local page = frame()
    if not (page and page:IsShown() and isFishingPage()) then return end
    if FOREVER and current and current.provider then
      local box = page.RecipeList and page.RecipeList.ScrollBox
      if box and box.GetDataProvider and box:GetDataProvider() == current.provider then
        BJ.Protected("diarylist catch", build) -- the category anew: a fish caught for the first time turns white
      end
    end
    if selected and pane and pane:IsShown() then BJ.Protected("diarylist catch page", showEntry, selected) end
  end)
end

function M:OnEnable()
  hook()
  -- the lure on the pole changed (put on, ran out): the colour of the bonus in the list is set again (event, no timer)
  BJ:RegisterEvent("UNIT_INVENTORY_CHANGED", "diarylist lure", function(_, unit)
    if unit ~= "player" then return end
    local _, signature = activeItems()
    if signature == lastActive then return end
    local page = frame()
    local box = page and page:IsShown() and isFishingPage() and page.RecipeList and page.RecipeList.ScrollBox
    if box then BJ.Protected("diarylist active lure", prepareButtons, box) end
  end)
  BJ:Listen(onCatch)
  BJ:RegisterEvent("ADDON_LOADED", "diarylist", function(_, addon)
    if addon == "Blizzard_Professions" then hook() end
  end)
end
