local ADDON, ns = ...
local BJ = ns.BJ
local L = BJ.L
-- Minimap button (Icon_Bobber) and addon compartment entry (logo) via LibDataBroker + LibDBIcon (embedded in Libs/).
-- LibDBIcon reads hide / minimapPos / showInCompartment from BobbersJournal_Settings.minimap.
local M = BJ:RegisterModule("Broker")

local C = ns.Colors
local ldbIcon

-- Two-colour hint lines: key bright, description normal
-- Indented so the blue info icon (first hint line) has room; it stays at the bottom of the tooltip.
local function hint(tip, key, text) tip:AddDoubleLine("     " .. "|cff42b1fe" .. key .. "|r", text, 1, 1, 1, 0.85, 0.85, 0.85) end

--- Tooltip with the logo outside on the left (like ATT). Used by the minimap button and the compartment.
function M.ShowTooltip(owner)
  GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
  GameTooltip:AddLine(C.Paint("aqua", L["ADDON_NAME"]))
  GameTooltip:AddLine(" ")
  local tooltip = BJ.modules.Tooltip
  if tooltip and tooltip.SummaryLines then
    BJ.Protected("broker summary", function()
      tooltip.Render(GameTooltip, tooltip.SummaryLines())
      GameTooltip:AddLine(" ")
    end)
  end
  hint(GameTooltip, L["Left click"], L["Open the fishing window"])
  hint(GameTooltip, L["Right click"], L["Open the options"])
  -- The cast hint (double right click etc.) comes last, with the blue info icon.
  local cast = BJ.modules.Cast
  if cast and cast.Enabled() then
    GameTooltip:AddLine("     |cff42b1fe" .. cast.ShortcutText() .. "|r")
    if tooltip and tooltip.InfoIcon then tooltip.InfoIcon(GameTooltip) end
  end
  GameTooltip:Show()
  if not M.logo then
    M.logo = CreateFrame("Frame", nil, GameTooltip)
    M.logo:SetSize(64, 64)
    M.logo.tex = M.logo:CreateTexture(nil, "ARTWORK")
    M.logo.tex:SetAllPoints()
    M.logo.tex:SetTexture(ns.Icons.logo(64))
    -- A child of GameTooltip keeps its own shown state: without this it comes back on every other tooltip
    local function hideLogo() M.logo:Hide() end
    GameTooltip:HookScript("OnHide", hideLogo)
    if GameTooltip:HasScript("OnTooltipCleared") then GameTooltip:HookScript("OnTooltipCleared", hideLogo) end
  end
  M.logo:ClearAllPoints()
  M.logo:SetPoint("TOPRIGHT", GameTooltip, "TOPLEFT", -4, 0)
  M.logo:Show()
end

function M.HideTooltip()
  if M.logo then M.logo:Hide() end
  GameTooltip:Hide()
  if M.logo then M.logo:Hide() end
end

local function onClick(_, mouseButton)
  if mouseButton == "RightButton" then BJ:OpenOptions() else BJ:OpenFishingWindow() end
end

--- Show or hide the minimap button (option "minimap.hide")
function M.SetShown(show)
  BJ.settings.minimap.hide = not show
  if ldbIcon then
    if show then ldbIcon:Show(ADDON) else ldbIcon:Hide(ADDON) end
  end
end

function M:OnEnable()
  ldbIcon = LibStub and LibStub("LibDBIcon-1.0", true)
  local ldb = LibStub and LibStub("LibDataBroker-1.1", true)
  if not (ldbIcon and ldb) then BJ:Debug("Broker: LibDBIcon/LibDataBroker missing, no minimap button") return end
  local obj = ldb:NewDataObject(ADDON, {type = "launcher", text = L["ADDON_NAME"], icon = ns.Icons.Path(ns.Icons.bobber, 64),
    OnClick = onClick, OnEnter = M.ShowTooltip, OnLeave = M.HideTooltip})
  -- The compartment entry comes from the TOC (coloured title and icon, like Binds); LibDBIcon must not add a second one.
  BJ.settings.minimap.showInCompartment = false
  ldbIcon:Register(ADDON, obj, BJ.settings.minimap)
  -- icon a little larger and 4 px higher than LibDBIcon's default; the library resets it on some refreshes, so again after those
  M.StyleButton()
  if hooksecurefunc and ldbIcon.ResetButtonIcon then
    hooksecurefunc(ldbIcon, "ResetButtonIcon", function(_, name) if name == ADDON then M.StyleButton() end end)
  end
end

--- Size and position of the icon inside the minimap button.
function M.StyleButton()
  local button = ldbIcon and ldbIcon.GetMinimapButton and ldbIcon:GetMinimapButton(ADDON)
  if not (button and button.icon) then return end
  button.icon:ClearAllPoints()
  if ldbIcon.IsButtonCompartmentAvailable and ldbIcon:IsButtonCompartmentAvailable() then
    button.icon:SetSize(21, 21)
    button.icon:SetPoint("CENTER", 0, 4)
  else
    button.icon:SetSize(20, 20) -- default 17 px at TOPLEFT 7/-6: same centre, larger, 4 px higher
    button.icon:SetPoint("TOPLEFT", 5.5, -0.5)
  end
end

-- Addon compartment (Retail; the TOC entries are ignored where it does not exist)
function BobbersJournal_OnAddonCompartmentClick(_, button) onClick(nil, button) end
function BobbersJournal_OnAddonCompartmentEnter(_, frame) M.ShowTooltip(frame) end
function BobbersJournal_OnAddonCompartmentLeave() M.HideTooltip() end
