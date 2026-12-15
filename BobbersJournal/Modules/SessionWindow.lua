local _, ns = ...
local BJ, Prices = ns.BJ, ns.Prices
local L = BJ.L
-- Small fishing session window (mockup variant B): time and catches, vendor value, auction value of the fish, income per hour.
-- Two views: the last fishing session, or the whole day (local time, 00:00). A new session starts with the first cast after a
-- pause (option). Event driven (CAST / CATCH of the tracker), no OnUpdate. Auction values only with a scanning price addon.
-- The window is only shown while a fishing pole is equipped (ns.Gear, checked on PLAYER_EQUIPMENT_CHANGED / login).
-- Data: DB.raw.fishSession = { last = {t0, t1, cast, catch, time, fish = {[itemID] = qty}}, dayKey, day = {sessions, cast, catch, time, fish} }
-- Settings: BJ.settings.sessionWindow (options page "Session window"). Not tested in the game.
local M = BJ:RegisterModule("SessionWindow")

local frame
local preview -- true while the options page of the window is open: the window is shown so it can be set up
local seenTime = 0 -- DB.session.time at the last event: the difference is the fishing time of the cast

local function opt() return BJ.settings and BJ.settings.sessionWindow or {} end

local function data()
  local raw = BJ.DB.raw
  if not raw then return nil end
  raw.fishSession = raw.fishSession or {}
  local d = raw.fishSession
  local key = date("%Y%m%d")
  if d.dayKey ~= key or not d.day then
    d.dayKey = key
    d.day = {sessions = 0, cast = 0, catch = 0, time = 0, fish = {}}
  end
  return d
end

local function newSession(now)
  return {t0 = now, t1 = now, cast = 0, catch = 0, time = 0, fish = {}}
end

----------------------------------------------------------------------
-- Recording
----------------------------------------------------------------------

local function onCast(zone, outcome)
  local d = data()
  local total = BJ.DB.session and BJ.DB.session.time or 0
  local delta = math.max(0, total - seenTime)
  seenTime = total
  if not d or outcome == "abort" then return end
  local now = time()
  local pause = (tonumber(opt().pause) or 10) * 60
  if not d.last or now - (d.last.t1 or 0) > pause then
    d.last = newSession(now)
    d.day.sessions = d.day.sessions + 1
  end
  for _, s in ipairs({d.last, d.day}) do
    s.cast = s.cast + 1
    s.time = s.time + delta
  end
  d.last.t1 = now
end

local function onCatch(zone, items)
  local d = data()
  if not (d and d.last) then return end
  d.last.catch, d.day.catch = d.last.catch + 1, d.day.catch + 1
  for id, qty in pairs(items or {}) do
    d.last.fish[id] = (d.last.fish[id] or 0) + qty
    d.day.fish[id] = (d.day.fish[id] or 0) + qty
  end
end

----------------------------------------------------------------------
-- Values
----------------------------------------------------------------------

local function isFish(id)
  if ns.Catalog and ns.Catalog.fish and ns.Catalog.fish[id] then return true end
  local meta = BJ.DB:ItemMeta(id)
  return type(meta) == "table" and meta.c == 7 -- trade goods: fish and fish parts
end

--- Totals of a session table in copper: vendor of everything, auction of the fish (nil without a price addon), best way.
local function values(s)
  local vendor, auction, best = 0, 0, 0
  local hasAH = Prices.HasAuctionAddon()
  for id, qty in pairs(s.fish) do
    local v = (Prices.Vendor(id) or 0) * qty
    local a = hasAH and isFish(id) and (Prices.Auction(id) or 0) * qty or 0
    vendor, auction, best = vendor + v, auction + a, best + math.max(v, a)
  end
  return vendor, hasAH and auction or nil, best
end

local function duration(seconds)
  local minutes = math.floor((seconds or 0) / 60 + 0.5)
  if minutes >= 60 then return format(L["%d h %d min"], math.floor(minutes / 60), minutes % 60) end
  return format(L["%d min"], minutes)
end

----------------------------------------------------------------------
-- Window
----------------------------------------------------------------------

local function savePosition()
  local point, _, relPoint, x, y = frame:GetPoint()
  local o = opt()
  o.point, o.relPoint, o.x, o.y = point, relPoint, x, y
end

local function applyLook()
  if not frame then return end
  local o = opt()
  frame:SetScale(tonumber(o.scale) or 1)
  local a = tonumber(o.alpha) or 0.8
  local ocean, leather = ns.Colors.ocean, ns.Colors.leather
  frame:SetBackdropColor(ocean[1] * 0.4, ocean[2] * 0.4, ocean[3] * 0.4, a)
  frame:SetBackdropBorderColor(leather[1], leather[2], leather[3], o.hideBorder and 0 or math.min(1, a + 0.2))
  frame:SetMovable(not o.locked)
end

local function applyPosition()
  local o = opt()
  frame:ClearAllPoints()
  frame:SetPoint(o.point or "CENTER", UIParent, o.relPoint or o.point or "CENTER", o.x or 0, o.y or 0)
end

local function row(label)
  local left = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
  left:SetTextColor(ns.Colors.parchment[1], ns.Colors.parchment[2], ns.Colors.parchment[3])
  left:SetText(label)
  local right = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  right:SetJustifyH("RIGHT")
  return left, right
end

local function create()
  frame = CreateFrame("Frame", "BobbersJournalSessionWindow", UIParent, "BackdropTemplate")
  frame:SetSize(210, 108)
  frame:SetFrameStrata("MEDIUM")
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1,
    insets = {left = 1, right = 1, top = 1, bottom = 1}})
  frame:SetScript("OnDragStart", function(self) if not opt().locked then self:StartMoving() end end)
  frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() savePosition() end)

  local logo = frame:CreateTexture(nil, "ARTWORK")
  logo:SetSize(18, 18)
  logo:SetPoint("TOPLEFT", 8, -7)
  logo:SetTexture(ns.Icons.logo(64))
  local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  title:SetPoint("LEFT", logo, "RIGHT", 5, 0)
  title:SetText(ns.Colors.Paint("aqua", L["Session"]))

  -- the view switch: a click toggles between the last session and the whole day
  frame.view = CreateFrame("Button", nil, frame)
  frame.view:SetPoint("TOPRIGHT", -8, -7)
  frame.view:SetSize(110, 18)
  frame.view.text = frame.view:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
  frame.view.text:SetPoint("RIGHT")
  frame.view:SetScript("OnClick", function()
    local o = opt()
    o.view = o.view == "day" and "last" or "day"
    M.Refresh()
  end)
  frame.view:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText(L["Click to switch the view."])
    GameTooltip:Show()
  end)
  frame.view:SetScript("OnLeave", function() GameTooltip:Hide() end)

  local names = {L["Time"], L["Vendor"], L["Auction"], L["Per hour"]}
  frame.l, frame.r = {}, {}
  for i, name in ipairs(names) do
    frame.l[i], frame.r[i] = row(name)
    frame.l[i]:SetPoint("TOPLEFT", 10, -10 - 18 * i - (i == 4 and 3 or 0))
    frame.r[i]:SetPoint("TOPRIGHT", -10, -10 - 18 * i - (i == 4 and 3 or 0))
  end
  frame.l[4]:SetFontObject("GameFontNormal")
  frame.l[4]:SetTextColor(1, 0.82, 0)
  frame.r[4]:SetFontObject("GameFontNormal")
  frame:Hide()
  applyPosition()
  applyLook()
end

function M.Refresh()
  local o = opt()
  if not frame then
    if not (o.enabled or preview) then return end
    create()
  end
  local d = data()
  local s = d and (o.view == "day" and d.day or d.last)
  local show = preview or (o.enabled and ns.Gear.IsPoleEquipped() and (not o.autoShow or (d and d.last) ~= nil or o.view == "day"))
  frame:SetShown(show and true or false)
  applyLook()
  if not show then return end
  s = s or newSession(0)
  frame.view.text:SetText((o.view == "day" and L["Whole day"] or L["Last session"]) .. " |TInterface\\Buttons\\Arrow-Down-Up:12:12:0:0|t")
  local vendor, auction, best = values(s)
  local hours = (s.time or 0) / 3600
  frame.r[1]:SetText(format(L["%s · %d catches"], duration(s.time), s.catch or 0))
  frame.r[2]:SetText(Prices.Money(vendor))
  frame.l[3]:SetShown(auction ~= nil)
  frame.r[3]:SetShown(auction ~= nil)
  if auction ~= nil then frame.r[3]:SetText(ns.Colors.Paint("aqua", Prices.Money(auction))) end
  frame.r[4]:SetText(hours > 0 and Prices.Money(best / hours) or "-")
  frame:SetHeight(auction ~= nil and 108 or 90)
  -- without a price addon the income row moves up into the free place
  frame.l[4]:ClearAllPoints() frame.r[4]:ClearAllPoints()
  local y = auction ~= nil and -10 - 18 * 4 - 3 or -10 - 18 * 3 - 3
  frame.l[4]:SetPoint("TOPLEFT", 10, y)
  frame.r[4]:SetPoint("TOPRIGHT", -10, y)
end

--- Shows the window while its options page is open (even when it is off), hides it again afterwards by the normal rules.
function M.Preview(on)
  preview = on and true or false
  M.Refresh()
end

function M.ResetPosition()
  local o = opt()
  o.point, o.relPoint, o.x, o.y = nil, nil, nil, nil
  if frame then applyPosition() end
end

function M:OnEnable()
  if BJ.DB.session then seenTime = BJ.DB.session.time or 0 end
  BJ:Listen(function(kind, a, b)
    if kind == "CAST" then onCast(a, b) elseif kind == "CATCH" then onCatch(a, b) else return end
    M.Refresh()
  end)
  BJ:RegisterEvent("PLAYER_ENTERING_WORLD", "sessionwindow", function() seenTime = BJ.DB.session and BJ.DB.session.time or 0 M.Refresh() end)
  -- the window is only shown with a fishing pole equipped: check on every equipment change
  BJ:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", "sessionwindow", function() M.Refresh() end)
  BJ:RegisterEvent("AUCTION_HOUSE_CLOSED", "sessionwindow", function() M.Refresh() end)
end
