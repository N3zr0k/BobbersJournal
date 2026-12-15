local _, ns = ...
local BJ = ns.BJ
local L = BJ.L
local C = ns.Colors
-- Settings in the Blizzard options window, built the way Blizzard builds its own settings (Blizzard_Settings_Shared,
-- the same code on Retail and Forever): main category "Bobber's Journal" (a small static overview page) and the pages
-- General, Bobber, Lures and Session window as vertical lists. The game draws the controls itself: only the rows that
-- are visible exist (pooled scroll list), values are proxy settings on BobbersJournal_Settings, dependent options are
-- greyed out through parent initializers and predicates, and explanations are tooltips. No own refresh loops.

local SETTINGS_OK = Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterProxySetting
  and Settings.CreateCheckbox and CreateSettingsListSectionHeaderInitializer and true or false

local function section(key) return function() return BJ.settings and BJ.settings[key] or {} end end
local cast, tip, bobber, skillBar, sessionWindow =
  section("cast"), section("tooltip"), section("bobber"), section("skillBar"), section("sessionWindow")

StaticPopupDialogs["BOBBERSJOURNAL_RESET"] = {
  text = L["Delete all recorded fishing data, bookmarks and the debug log? This cannot be undone."],
  button1 = L["Delete all"],
  button2 = CANCEL,
  OnAccept = function()
    BJ.DB:Reset()
    BJ:Print(L["All recorded data was deleted."])
  end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  preferredIndex = 3,
}

----------------------------------------------------------------------
-- Building blocks (thin wrappers around the Settings API)
----------------------------------------------------------------------

-- Every setting gets a unique variable name; the value lives in BobbersJournal_Settings (proxy getter / setter).
local function var(key) return "BOBBERSJOURNAL_" .. key:upper() end

local function header(layout, text)
  layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text))
end

--- Checkbox. get/set work on our settings table; `default` is used by the Defaults button.
local function checkbox(category, key, label, tooltip, default, get, set)
  local setting = Settings.RegisterProxySetting(category, var(key), Settings.VarType.Boolean, label, default,
    function() return get() == true end, function(v) set(v == true) end)
  return Settings.CreateCheckbox(category, setting, tooltip), setting
end

--- Dropdown. values = list (or a function that builds it); display(v) gives the text. Built when the dropdown opens.
local function dropdown(category, key, label, tooltip, varType, default, values, display, get, set)
  local setting = Settings.RegisterProxySetting(category, var(key), varType, label, default, get, set)
  local function options()
    local container = Settings.CreateControlTextContainer()
    for _, v in ipairs(type(values) == "function" and values() or values) do container:Add(v, display(v)) end
    return container:GetData()
  end
  return Settings.CreateDropdown(category, setting, options, tooltip), setting
end

--- Slider with the value as text on the right.
local function slider(category, key, label, tooltip, default, minV, maxV, step, formatter, get, set)
  local setting = Settings.RegisterProxySetting(category, var(key), Settings.VarType.Number, label, default, get, set)
  local options = Settings.CreateSliderOptions(minV, maxV, step)
  options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, formatter)
  return Settings.CreateSlider(category, setting, options, tooltip), setting
end

local function button(layout, label, text, onClick, tooltip)
  local init = CreateSettingsButtonInitializer(label, text, onClick, tooltip, true)
  layout:AddInitializer(init)
  return init
end

--- Greys out `init` unless `predicate()` is true; with a parent the row is drawn as its child (indented).
local function dependsOn(init, parent, predicate)
  if parent then init:SetParentInitializer(parent, predicate) elseif predicate then init:AddModifyPredicate(predicate) end
  return init
end

local function percent(v) return format("%d %%", math.floor(v + 0.5)) end

----------------------------------------------------------------------
-- Main page: overview (static canvas: logo, version, author, notes)
----------------------------------------------------------------------

local function buildOverview()
  local p = CreateFrame("Frame")
  p:Hide()
  local PADDING = 16
  local logo = p:CreateTexture(nil, "ARTWORK")
  logo:SetSize(128, 128)
  logo:SetPoint("TOPLEFT", PADDING, -PADDING)
  logo:SetTexture(ns.Icons.logoStacked)
  local info = p:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  info:SetPoint("LEFT", logo, "RIGHT", PADDING, 0)
  info:SetJustifyH("LEFT")
  local muted = "|cffada09a"
  info:SetText(format("%s%s|r %s\n%s%s|r %s", muted, L["Version"] .. ":", BJ:GetMeta("Version") or "?",
    muted, L["Author"] .. ":", BJ:GetMeta("Author") or "?"))
  local intro = p:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  intro:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 0, -PADDING)
  intro:SetPoint("RIGHT", -PADDING, 0)
  intro:SetJustifyH("LEFT")
  intro:SetSpacing(3)
  intro:SetText(BJ:GetMeta("Notes") or "")
  local hint = p:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  hint:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -12)
  hint:SetText(L["All settings are on the General page."])
  local b = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
  b:SetSize(200, 24)
  b:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -12)
  b:SetText(L["Open the fishing window"])
  b:SetScript("OnClick", function() BJ:OpenFishingWindow() end)
  return p
end

----------------------------------------------------------------------
-- General
----------------------------------------------------------------------

local MODIFIERS = {"SHIFT", "CTRL", "ALT", "NONE"}
local BUTTONS = {"RightButton", "LeftButton", "MiddleButton", "Button4", "Button5"}
local METHODS = {"both", "click", "key"}
local function methodName(v)
  return ({both = L["Click and key"], click = L["Double click only"], key = L["Key only"]})[v] or v
end
local function modifierName(v)
  return ({SHIFT = SHIFT_KEY_TEXT, CTRL = CTRL_KEY_TEXT, ALT = ALT_KEY_TEXT, NONE = NONE})[v] or v
end
local function buttonName(v)
  return ({RightButton = L["Right button"], LeftButton = L["Left button"], MiddleButton = L["Middle button"],
    Button4 = L["Button 4"], Button5 = L["Button 5"]})[v] or v
end

local function castMod() return BJ.modules.Cast end
local function castBlocked() return castMod() and castMod().BlockedBy() end
local function swapBlocked() return castMod() and castMod().SwapBlockedBy() end
local function castOn() return cast().enabled == true and not castBlocked() end

-- Tooltip of the cast option: key binding and other fishing addons, read when the tooltip opens.
local function castTooltip()
  local key = castMod() and castMod().BoundKey()
  local shown = key and ("|cff4da6ff" .. key .. "|r") or "|cffff6060" .. L["not set"] .. "|r"
  local lines = {L["Casts the fishing rod when you press the key or click twice. Off by default because it takes over a mouse button."], " ",
    format(L["Key binding: %s"], shown), L["Set a key under Options > Key Bindings > AddOns."]}
  local blocked, swap = castBlocked(), swapBlocked()
  if blocked then lines[#lines + 1] = "|cffff6060" .. format(L["Disabled: %s is installed and handles casting."], blocked) .. "|r" end
  if swap then lines[#lines + 1] = "|cffff6060" .. format(L["Weapon swap disabled: %s is installed and handles it."], swap) .. "|r" end
  return table.concat(lines, "\n")
end

-- Index of a key binding action in the game's binding list (Bindings.xml of the addon), nil when it is not there.
local CAST_BINDING = "CLICK BobbersJournalCastButton:LeftButton"
local function bindingIndexOf(action)
  if not (GetNumBindings and GetBinding) then return nil end
  for i = 1, GetNumBindings() do
    if GetBinding(i) == action then return i end
  end
end

local function buildGeneral(parent)
  local category, layout = Settings.RegisterVerticalLayoutSubcategory(parent, L["General"])
  local isForever = ns.Flavor.current == ns.Flavor.FOREVER

  -- Casting
  header(layout, L["Casting"])
  local castInit = checkbox(category, "cast_enabled", L["Cast the fishing rod by double click or key"], castTooltip, false,
    function() return cast().enabled end,
    function(v) cast().enabled = v if v and castMod() then castMod().AskConflicts() end end)
  castInit:AddModifyPredicate(function() return not castBlocked() end)
  -- the key binding of the cast button right here, with the game's own key binding row (as on its Key Bindings page);
  -- the game saves the bindings when the settings window closes
  local bindingIndex = CreateKeybindingEntryInitializer and bindingIndexOf(CAST_BINDING)
  if bindingIndex then layout:AddInitializer(CreateKeybindingEntryInitializer(bindingIndex, true)) end
  dependsOn(dropdown(category, "cast_method", L["Cast method"], nil, Settings.VarType.String, "both", METHODS, methodName,
    function() return cast().method or "both" end, function(v) cast().method = v end), castInit, castOn)
  local clickOn = function() return castOn() and (cast().method or "both") ~= "key" end
  dependsOn(dropdown(category, "cast_modifier", L["Modifier key"], nil, Settings.VarType.String, "SHIFT", MODIFIERS, modifierName,
    function() return cast().modifier or "SHIFT" end, function(v) cast().modifier = v end), castInit, clickOn)
  dependsOn(dropdown(category, "cast_button", L["Mouse button"], nil, Settings.VarType.String, "RightButton", BUTTONS, buttonName,
    function() return cast().button or "RightButton" end, function(v) cast().button = v end), castInit, clickOn)
  dependsOn(slider(category, "cast_interval", L["Double click speed"], nil, 0.4, 0.15, 0.8, 0.05,
    function(v) return format("%.2f s", v) end,
    function() return cast().interval or 0.4 end, function(v) cast().interval = v end), castInit, clickOn)
  if isForever then
    dependsOn(checkbox(category, "cast_weaponswap", L["Put away weapons and equip the pole"],
      L["Remembers your weapons, equips the pole and puts the weapons back after 5 minutes or when you are attacked."], true,
      function() return cast().weaponSwap ~= false end, function(v) cast().weaponSwap = v end),
      castInit, function() return castOn() and not swapBlocked() end)
    dependsOn(checkbox(category, "cast_reelkey", L["One-key fishing: reel in with the same key"],
      L["While the bobber is out, the cast key reels in the fish. Needs a key binding and the soft target interact setting of the client. The key casts again afterwards."], false,
      function() return cast().reelKey == true end, function(v) cast().reelKey = v end), castInit, castOn)
  end
  button(layout, L["Ask again about other fishing addons"], RESET or L["Ask again about other fishing addons"],
    function() if castMod() then castMod().ResetConflicts() end end)

  -- Tooltips
  header(layout, L["Tooltips"])
  local tipOn = function() return tip().enabled ~= false end
  local tipInit = checkbox(category, "tip_enabled", L["Extend the Fishing tooltip"],
    L["Adds your fishing skill, buffs and zone figures to the tooltip of the Fishing spell."], true,
    tipOn, function(v) tip().enabled = v end)
  dependsOn(checkbox(category, "tip_catches", L["Show the catches of the zone"], L["Lists what you caught in the current zone."], true,
    function() return tip().catches ~= false end, function(v) tip().catches = v end), tipInit, tipOn)
  dependsOn(checkbox(category, "tip_counters", L["Show the counters of the zone"], L["Shows casts, catches and the catch rate of the current zone."], true,
    function() return tip().counters ~= false end, function(v) tip().counters = v end), tipInit, tipOn)
  dependsOn(dropdown(category, "tip_bardetails", L["Skill bar details"], nil, Settings.VarType.String, "key", {"key", "always"},
    function(v) return v == "always" and L["Always"] or L["Only with key"] end,
    function() return tip().barDetails or "key" end, function(v) tip().barDetails = v end), tipInit, tipOn)
  dependsOn(dropdown(category, "tip_barkey", L["Key for details"], nil, Settings.VarType.String, "SHIFT", {"SHIFT", "CTRL", "ALT"}, modifierName,
    function() return tip().barKey or "SHIFT" end, function(v) tip().barKey = v end), tipInit,
    function() return tipOn() and (tip().barDetails or "key") == "key" end)
  dependsOn(checkbox(category, "tip_junk", L["Show junk catches"],
    L["Lists everything that is neither a crafting material, food nor openable (boots, cans) under Clean the waters. Junk is always recorded."], false,
    function() return tip().junk == true end, function(v) tip().junk = v end), tipInit, tipOn)
  checkbox(category, "tip_items", L["Show fishing data on items"],
    L["Adds where and how often you caught an item, with coordinates and average quantity, to its tooltip."], true,
    function() return tip().items ~= false end, function(v) tip().items = v end)
  checkbox(category, "tip_income", L["Show income per hour on fish"],
    L["Adds the fish caught per hour and what they are worth per hour to a fish tooltip: sold to a vendor and, with Auctionator or TradeSkillMaster, at the auction house."], true,
    function() return tip().income ~= false end, function(v) tip().income = v end)

  -- Minimap and maps
  header(layout, L["Minimap"])
  checkbox(category, "minimap_show", L["Show the minimap icon"], L["Shows the button on the minimap. The addon list entry stays."], true,
    function() return not (BJ.settings.minimap and BJ.settings.minimap.hide) end, function(v) BJ.modules.Broker.SetShown(v) end)
  checkbox(category, "findfish", L["Switch on fish tracking automatically"],
    L["Checks whether Find Fish is active in the minimap tracking and switches it on if not. Off: your own choice stays."], true,
    function() return BJ.settings.findFish == true end, function(v)
      BJ.settings.findFish = v
      if v and BJ.modules.FindFish then BJ.modules.FindFish.Check() end
    end)
  checkbox(category, "npcpins", L["Show vendors and teachers on the maps"],
    L["Shows the saved fishing teachers and vendors on the world map and the minimap. Teacher and vendor with an aqua ring."], true,
    function() return BJ.settings.npcPins == true end, function(v)
      BJ.settings.npcPins = v
      if BJ.modules.Pins then BJ.modules.Pins.Refresh() end
    end)
  if isForever then
    local caughtOn = function() return BJ.settings.caughtCategory == true end
    local caughtInit = checkbox(category, "caughtcategory", L["Show caught fish in the Fishing window"],
      L["Adds the category \"Caught fish\" (aqua) with your caught fish to the list of the Fishing window, like the category \"Set up camp\". Takes effect when the window is opened again."], true,
      caughtOn, function(v) BJ.settings.caughtCategory = v end)
    dependsOn(checkbox(category, "hidefishtexts", L["Hide the item texts below the icon"],
      L["The fish page then shows icon and name without the item texts of the game below them (description, use, sell price). Takes effect when a fish is selected again."], false,
      function() return BJ.settings.hideFishTexts == true end, function(v) BJ.settings.hideFishTexts = v end), caughtInit, caughtOn)
  elseif ns.Flavor.current == ns.Flavor.RETAIL then
    checkbox(category, "diarylist", L["Show my fish list on the Classic page"],
      L["Fills the empty Classic Fishing page of the game's fishing journal with your fish list (common and uncommon fish). Takes effect when the journal is opened again."], true,
      function() return BJ.settings.diaryList == true end, function(v) BJ.settings.diaryList = v end)
    checkbox(category, "diary", L["Add my data to the fishing journal"],
      L["Adds your catches and the zones with catch chance below the description of a fish in the game's fishing journal."], true,
      function() return BJ.settings.diary == true end, function(v)
        BJ.settings.diary = v
        if BJ.modules.Diary then BJ.modules.Diary.Refresh() end
      end)
  end

  -- Developer
  header(layout, L["Developer"])
  checkbox(category, "debug", L["Debug mode"],
    L["Shows the developer tools below. Debug lines are kept in a short list; /bob probe prints the state."], false,
    function() return BJ.settings.debug == true end, function(v) BJ.settings.debug = v end)
  local resetInit = button(layout, L["Delete all data"], L["Delete all"], function() StaticPopup_Show("BOBBERSJOURNAL_RESET") end,
    L["Deletes all recorded fishing data, bookmarks and the debug log. Settings stay."])
  resetInit:AddShownPredicate(function() return BJ.settings.debug == true end)
  return category
end

----------------------------------------------------------------------
-- Bobber
----------------------------------------------------------------------

local function buildBobber(parent)
  local category, layout = Settings.RegisterVerticalLayoutSubcategory(parent, L["Bobber"])

  header(layout, L["Bobber display"])
  local hudOn = function() return bobber().enabled == true end
  local hudInit = checkbox(category, "bobber_enabled", L["Show the bobber display while fishing"],
    L["Shows a transparent display with the zone figures while you fish. It disappears when you move or enter combat."], false,
    hudOn, function(v) bobber().enabled = v if BJ.modules.Bobber then BJ.modules.Bobber.Refresh() end end)
  dependsOn(checkbox(category, "bobber_hidecatches", L["Hide catches and junk in the display"],
    L["The bobber display then shows the skill bar only, without the lists of caught fish and junk. The tooltip of the Fishing spell keeps them."], false,
    function() return bobber().hideCatches == true end, function(v) bobber().hideCatches = v end), hudInit, hudOn)
  dependsOn(button(layout, L["Bobber display"], L["Edit position"], function() BJ.modules.Bobber.StartEdit() end,
    L["Closes this window and opens Edit Mode, where you drag the display to its place."]), hudInit, hudOn)

  header(layout, L["Skill bar"])
  local barOn = function() return skillBar().enabled == true end
  local barInit = checkbox(category, "skillbar_enabled", L["Show the fishing skill as a bar"],
    L["Shows the fishing skill like the experience and reputation bar, in the colour of the addon. By default it sits above the experience bars."], false,
    barOn, function(v) skillBar().enabled = v if BJ.modules.SkillBar then BJ.modules.SkillBar.Refresh() end end)
  dependsOn(checkbox(category, "skillbar_hideatmax", L["Hide the bar at the maximum skill"],
    L["Hides the skill bar once the skill of the current area is at its maximum. The tooltip still shows it."], false,
    function() return skillBar().hideAtMax == true end,
    function(v) skillBar().hideAtMax = v if BJ.modules.SkillBar then BJ.modules.SkillBar.Refresh() end end), barInit, barOn)
  dependsOn(button(layout, L["Skill bar"], L["Edit position"], function() BJ.modules.SkillBar.StartEdit() end,
    L["Closes this window and opens Edit Mode, where you drag the display to its place."]), barInit, barOn)

  header(layout, L["Oversized bobber"])
  checkbox(category, "bobbertoy", L["Always use the oversized bobber toy"],
    L["If you own the toy Reusable Oversized Bobber, or have the item in your bags, the click that casts uses it first when its effect is not active. Needs Casting to be on."], false,
    function() return cast().bobberToy == true end, function(v) cast().bobberToy = v end)
  return category
end

----------------------------------------------------------------------
-- Lures
----------------------------------------------------------------------

local function itemName(id)
  local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
  if not name and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
  return name or ("[" .. id .. "]")
end

-- Choices of the favourite lure, read only when the dropdown opens: none, the lures in the bags (with count),
-- then the other known lures (catalogue of the lure scan, greyed), each block sorted by name.
local lureCounts = {}
local function lureValues()
  lureCounts = ns.Lures and ns.Lures.BagCounts() or {}
  local bags, known, seen = {}, {}, {}
  for id in pairs(lureCounts) do bags[#bags + 1] = id seen[id] = true end
  for id in pairs(BJ.DB.raw and BJ.DB.raw.lureCatalog or {}) do
    if not seen[id] then known[#known + 1] = id seen[id] = true end
  end
  local fav = cast().favoriteLure
  if fav and not seen[fav] then known[#known + 1] = fav end
  local names = {}
  for _, id in ipairs(bags) do names[id] = itemName(id) end
  for _, id in ipairs(known) do names[id] = itemName(id) end
  local byName = function(a, b) return names[a] < names[b] end
  table.sort(bags, byName)
  table.sort(known, byName)
  local out = {0}
  for _, id in ipairs(bags) do out[#out + 1] = id end
  for _, id in ipairs(known) do out[#out + 1] = id end
  return out
end
local function lureText(id)
  if id == 0 then return L["No favorite lure set"] end
  local e = lureCounts[id]
  return e and format("%s  x%d", itemName(id), e.count) or ("|cff9d9d9d" .. itemName(id) .. "|r")
end

local function buildLures(parent)
  local category, layout = Settings.RegisterVerticalLayoutSubcategory(parent, L["Lures"])

  header(layout, L["Favorite lure"])
  dropdown(category, "favoritelure", L["Favorite lure"],
    L["The lure that is used first. The list shows the lures in your bags with their count and, in grey, the other lures you know."],
    Settings.VarType.Number, 0, lureValues, lureText,
    function() return cast().favoriteLure or 0 end,
    function(v) cast().favoriteLure = (v and v > 0) and v or nil end)

  header(layout, L["Automatic lures"])
  local autoOn = function() return castOn() and cast().autoLure == true end
  local autoInit = checkbox(category, "autolure", L["Apply lures automatically"],
    L["If the pole has no lure, the next click applies a lure from your bags (the favorite first); the click after that casts. Needs Casting to be on."], false,
    function() return cast().autoLure == true end, function(v) cast().autoLure = v end)
  autoInit:AddModifyPredicate(castOn)
  dependsOn(checkbox(category, "autobest", L["Best lure as fallback"],
    L["Without a favorite, or when it is not in your bags, the lure with the highest fishing bonus in your bags is used. Off: only the favorite is used."], true,
    function() return cast().autoBest ~= false end, function(v) cast().autoBest = v end), autoInit, autoOn)
  return category
end

----------------------------------------------------------------------
-- Session window
----------------------------------------------------------------------

local function buildSession(parent)
  local category, layout = Settings.RegisterVerticalLayoutSubcategory(parent, L["Session window"])
  local w = sessionWindow
  local function apply() if BJ.modules.SessionWindow then BJ.modules.SessionWindow.Refresh() end end
  local on = function() return w().enabled == true end

  header(layout, L["Session window"])
  local mainInit = checkbox(category, "session_enabled", L["Enable the session window"],
    L["A small window with the time fished, the catches, the vendor value, the auction value of the fish and the income per hour. Drag it by its title to move it."], false,
    on, function(v) w().enabled = v apply() end)
  dependsOn(checkbox(category, "session_autoshow", L["Show it after the first cast"],
    L["Off: the window is always visible. On: it appears with the first cast of the session."], true,
    function() return w().autoShow ~= false end, function(v) w().autoShow = v apply() end), mainInit, on)
  dependsOn(checkbox(category, "session_locked", L["Lock the position"], nil, false,
    function() return w().locked == true end, function(v) w().locked = v apply() end), mainInit, on)
  dependsOn(slider(category, "session_alpha", L["Transparency"], nil, 80, 0, 100, 5, percent,
    function() return math.floor((w().alpha or 0.8) * 100 + 0.5) end, function(v) w().alpha = v / 100 apply() end), mainInit, on)
  dependsOn(checkbox(category, "session_hideborder", L["Hide the border"], nil, false,
    function() return w().hideBorder == true end, function(v) w().hideBorder = v apply() end), mainInit, on)
  dependsOn(slider(category, "session_scale", L["Size"], nil, 100, 60, 200, 10, percent,
    function() return math.floor((w().scale or 1) * 100 + 0.5) end, function(v) w().scale = v / 100 apply() end), mainInit, on)
  dependsOn(dropdown(category, "session_view", L["View"],
    L["The day counts from midnight, local time. The auction value needs a price addon that scans the auction house (Auctionator, TradeSkillMaster, Auctioneer)."],
    Settings.VarType.String, "last", {"last", "day"}, function(v) return v == "day" and L["Whole day"] or L["Last session"] end,
    function() return w().view or "last" end, function(v) w().view = v apply() end), mainInit, on)
  dependsOn(dropdown(category, "session_pause", L["New session after a pause of"], nil, Settings.VarType.Number, 10, {5, 10, 15, 30},
    function(v) return format(L["%d min"], v) end,
    function() return w().pause or 10 end, function(v) w().pause = v end), mainInit, on)
  dependsOn(button(layout, L["Session window"], L["Reset position"], function() BJ.modules.SessionWindow.ResetPosition() end),
    mainInit, on)
  return category
end

----------------------------------------------------------------------
-- Registration
----------------------------------------------------------------------

local function register()
  if not SETTINGS_OK then return end
  local main = Settings.RegisterCanvasLayoutCategory(buildOverview(),
    "|T" .. ns.Icons.Path(ns.Icons.bobber, 64) .. ":0|t " .. C.Paint("aqua", L["ADDON_NAME"]))
  BJ.settingsCategory = main
  BJ.settingsSubcategory = buildGeneral(main)
  buildBobber(main)
  BJ.settingsLuresCategory = buildLures(main)
  local sessionCat = buildSession(main)
  Settings.RegisterAddOnCategory(main)

  -- While the page of the session window is open the window is shown, so position, transparency and size can be set.
  if EventRegistry and EventRegistry.RegisterCallback then
    local previewing = false
    local function preview(on)
      if previewing == on then return end
      previewing = on
      if BJ.modules.SessionWindow then BJ.modules.SessionWindow.Preview(on) end
    end
    EventRegistry:RegisterCallback("Settings.CategoryChanged", function(_, category) preview(category == sessionCat) end, BJ)
    EventRegistry:RegisterCallback("SettingsPanel.OnHide", function() preview(false) end, BJ)
  end
end

function BJ:OpenOptions(page)
  if InCombatLockdown() then BJ:Print(L["Not possible in combat."]) return end
  local target = page == "lures" and BJ.settingsLuresCategory or BJ.settingsSubcategory or BJ.settingsCategory
  if target and Settings and Settings.OpenToCategory then Settings.OpenToCategory(target:GetID()) end
end

--- Left click on the minimap button / compartment, /bob and the button of the overview: the fishing window of the game.
function BJ:OpenFishingWindow()
  if InCombatLockdown() then BJ:Print(L["Not possible in combat."]) return end
  if not ns.Skill.OpenWindow() then BJ:Print(L["The fishing window could not be opened. Open it from the profession book."]) end
end

local m = BJ:RegisterModule("Options")
function m:OnEnable() BJ.Protected("options", register) end
