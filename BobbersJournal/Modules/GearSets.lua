local _, ns = ...
local BJ, Flavor, Gear = ns.BJ, ns.Flavor, ns.Gear
local L = BJ.L
-- Equipment manager sets for fishing (Forever): "Default" holds the gear worn at login (when no pole is worn), "Fishing" holds the
-- gear worn the first time a pole was put on. Both can be saved again by hand (button in the fishing window, right click). The
-- weapon swap of the casting module uses the two sets when both exist: pole on = set "Fishing", back = set "Default".
-- Events only, no timers that run all the time. Not tested in the game.
local M = BJ:RegisterModule("GearSets")

local function api() return C_EquipmentSet end

--- Names of the two sets (client language).
function M.DefaultName() return L["Default"] end
function M.FishingName() return L["Fishing"] end

--- Is the equipment manager there? (Forever only; needs C_EquipmentSet)
function M.Available()
  local E = api()
  return Flavor.current == Flavor.FOREVER and E ~= nil and E.GetEquipmentSetID ~= nil and E.CreateEquipmentSet ~= nil
    and E.SaveEquipmentSet ~= nil and E.UseEquipmentSet ~= nil
end

--- Set ID by name, nil when there is no such set.
function M.ID(name)
  if not M.Available() then return nil end
  local ok, id = pcall(api().GetEquipmentSetID, name)
  return ok and type(id) == "number" and id or nil
end

--- Is the set worn right now (every item of it)?
function M.IsEquipped(name)
  local id = M.ID(name)
  if not (id and api().GetEquipmentSetInfo) then return false end
  local ok, _, _, _, equipped = pcall(api().GetEquipmentSetInfo, id)
  return ok and equipped == true
end

--- { [itemID] = true } of the items in the set.
function M.ItemSet(name)
  local id = M.ID(name)
  local out = {}
  if not (id and api().GetItemIDs) then return out end
  local ok, items = pcall(api().GetItemIDs, id)
  if ok and type(items) == "table" then
    for _, itemID in pairs(items) do
      if type(itemID) == "number" and itemID > 1 then out[itemID] = true end
    end
  end
  return out
end

--- Saves what is worn now into the set (creates it when there is none). Not in combat. Returns true when saved.
function M.Save(name, quiet)
  if not M.Available() or (InCombatLockdown and InCombatLockdown()) then return false end
  local id = M.ID(name)
  local ok
  if id then
    ok = pcall(api().SaveEquipmentSet, id)
  else
    local icon = (GetInventoryItemTexture and GetInventoryItemTexture("player", Gear.MAIN_HAND)) or "Interface\\Icons\\INV_Misc_QuestionMark"
    ok = pcall(api().CreateEquipmentSet, name, icon)
  end
  if ok then
    BJ:Debug("gear set saved: " .. name)
    if not quiet then BJ:Print(format(L["Gear set \"%s\" saved in the equipment manager."], name)) end
    BJ:Fire("GEARSETS")
  end
  return ok == true
end

--- Puts the set on. Not in combat. Returns true when asked for.
function M.Use(name)
  local id = M.ID(name)
  if not id or (InCombatLockdown and InCombatLockdown()) then return false end
  return pcall(api().UseEquipmentSet, id) == true
end

--- How many bag slots the swap to the set needs: every slot of the set whose worn item differs and is not empty puts that item into the bags.
function M.SlotsNeeded(name)
  local id = M.ID(name)
  if not (id and api().GetItemIDs and GetInventoryItemID) then return 0 end
  local ok, items = pcall(api().GetItemIDs, id)
  if not (ok and type(items) == "table") then return 0 end
  local n = 0
  for slot, itemID in pairs(items) do
    if type(itemID) == "number" and itemID > 1 then
      local worn = GetInventoryItemID("player", slot)
      if worn and worn ~= itemID then n = n + 1 end
    end
  end
  return n
end

--- Both sets exist: the casting module can swap with them.
function M.CanSwap()
  return M.Available() and M.ID(M.DefaultName()) ~= nil and M.ID(M.FishingName()) ~= nil
end

function M:OnEnable()
  if Flavor.current ~= Flavor.FOREVER then return end
  -- at start: what is worn becomes "Default" (not when a pole is worn: that is no default gear)
  BJ:RegisterEvent("PLAYER_ENTERING_WORLD", "gearsets", function()
    if not C_Timer then return end
    C_Timer.After(5, function()
      BJ.Protected("gearsets default", function()
        if M.Available() and not Gear.IsPoleEquipped() then M.Save(M.DefaultName(), true) end
      end)
    end)
  end)
  -- the first time a pole is worn: the gear worn then becomes "Fishing" (once; later by hand)
  BJ:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", "gearsets", function()
    BJ:Fire("GEARSETS")
    if not (C_Timer and M.Available()) or M.ID(M.FishingName()) then return end
    C_Timer.After(1, function()
      BJ.Protected("gearsets fishing", function()
        if Gear.IsPoleEquipped() and not M.ID(M.FishingName()) then M.Save(M.FishingName(), true) end
      end)
    end)
  end)
  BJ:RegisterEvent("EQUIPMENT_SETS_CHANGED", "gearsets", function() BJ:Fire("GEARSETS") end)
end
