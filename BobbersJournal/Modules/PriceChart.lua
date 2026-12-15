local _, ns = ...
local BJ = ns.BJ
local L = BJ.L
-- Price chart of the journal (fish sales page): one point per auction house scan, connected by a line, the average as a
-- hairline, the vendor price as a constant line; figures below. Data: ns.PriceHistory. Painted with textures and
-- lines, no OnUpdate. Not tested in the game.
local M = BJ:RegisterModule("PriceChart")

local W, H, STATS_H = 400, 120, 44
-- colours: LIGHT on the parchment pages of the journal; DARK on the dark page of the game's fishing window (Forever)
local LIGHT = {ink = {0.22, 0.14, 0.06}, line = {0.05, 0.40, 0.40}, bar = {0.55, 0.36, 0.14}, bg = {0.35, 0.22, 0.08, 0.10}, vendor = {0.55, 0.36, 0.14},
  width = 400, height = 120, labelW = 0, titleFont = "GameFontNormal", statsFont = "GameFontHighlightSmall"}
local DARK = {ink = {0.95, 0.90, 0.82}, line = {0.13, 0.70, 0.65}, bar = {0.13, 0.70, 0.65}, bg = {1, 1, 1, 0.05}, vendor = {1, 0.82, 0},
  width = 290, height = 100, labelW = 62, legend = true, zeroBased = true, titleFont = "GameFontNormal", statsFont = "GameFontHighlightSmall2"}

--- Creates the chart frame on `parent` (anchor it yourself). Size W x (H + STATS_H).
local RANGES = {
  {key = "7d", label = "7d", days = 7, title = "Price history (7 days)"},
  {key = "1m", label = "1m", days = 31, title = "Price history (1 month)"},
  {key = "1y", label = "1y", days = 365, title = "Price history (1 year)"},
}

local function currentRange()
  local key = ns.BJ and ns.BJ.settings and ns.BJ.settings.chartRange
  for _, r in ipairs(RANGES) do if r.key == key then return r end end
  return RANGES[3]
end

--- Saves the chosen range (7d, 1m, 1y) in the global settings.
function M.SetRange(key)
  if ns.BJ and ns.BJ.settings then ns.BJ.settings.chartRange = key end
end

function M.Create(parent, dark)
  local th = dark and DARK or LIGHT
  local INK, LINE, BAR, W, H = th.ink, th.line, th.bar, th.width, th.height
  local c = CreateFrame("Frame", nil, parent)
  c.theme = th
  c:SetSize(W, H + 18 + (th.legend and 8 * 14 + 8 or STATS_H))
  c.title = c:CreateFontString(nil, "ARTWORK", th.titleFont)
  c.title:SetPoint("TOPLEFT")
  if dark then c.title:SetTextColor(LINE[1], LINE[2], LINE[3]) else c.title:SetTextColor(INK[1], INK[2], INK[3]) end
  c.title:SetShadowOffset(0, 0)
  c.title:SetText(L["Price history (1 year)"])
  -- range selection 7d / 1m / 1y at the right of the title
  c.rangeButtons = {}
  local prevBtn
  for i = #RANGES, 1, -1 do
    local r = RANGES[i]
    local b = CreateFrame("Button", nil, c)
    b:SetSize(26, 16)
    b.text = b:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    b.text:SetAllPoints()
    b.text:SetText(r.label)
    if prevBtn then b:SetPoint("RIGHT", prevBtn, "LEFT", -2, 0) else b:SetPoint("TOPRIGHT", c, "TOPRIGHT", -4, 0) end
    b:SetScript("OnClick", function()
      M.SetRange(r.key)
      if c.onRange then c.onRange() elseif c.args then M.Draw(c, unpack(c.args)) end
    end)
    b.key = r.key
    c.rangeButtons[#c.rangeButtons + 1] = b
    prevBtn = b
  end
  c.plot = CreateFrame("Frame", nil, c)
  c.plot:EnableMouse(true) -- between the points the mouse stays on the chart (no tooltips of frames below it)
  c.plot:SetPoint("TOPLEFT", 0, -18)
  c.plot:SetSize(W, H)
  c.bg = c.plot:CreateTexture(nil, "BACKGROUND")
  c.bg:SetAllPoints()
  c.bg:SetColorTexture(th.bg[1], th.bg[2], th.bg[3], th.bg[4])
  local function label(point, rel, relPoint, x, y)
    local f = c.plot:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f:SetPoint(point, rel, relPoint, x, y)
    f:SetShadowOffset(0, 0)
    f:SetTextColor(INK[1], INK[2], INK[3], 0.8)
    return f
  end
  c.hiText = label("TOPLEFT", c.plot, "TOPLEFT", 3, -2)
  c.hiText:SetTextColor(LINE[1], LINE[2], LINE[3], 1) -- the highest price in the colour of the price line
  c.loText = label("BOTTOMLEFT", c.plot, "BOTTOMLEFT", 3, 2)
  c.vendText = label("LEFT", c.plot, "BOTTOMLEFT", 3, 0)
  c.vendText:SetTextColor(th.vendor[1], th.vendor[2], th.vendor[3], 1)
  c.avgText = label("LEFT", c.plot, "BOTTOMLEFT", 3, 0) -- value of the average next to its dashed line (only in the chart)
  c.avgText:SetTextColor(INK[1], INK[2], INK[3], 1)
  c.fromText = label("TOPLEFT", c.plot, "BOTTOMLEFT", 0, -2)
  c.toText = label("TOPRIGHT", c.plot, "BOTTOMRIGHT", 0, -2)
  c.empty = c.plot:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  c.empty:SetPoint("CENTER")
  c.empty:SetWidth(W - 40)
  c.empty:SetShadowOffset(0, 0)
  c.empty:SetTextColor(INK[1], INK[2], INK[3], 0.8)
  c.empty:SetText(L["No price history yet. Prices are noted at login and after a visit to the auction house."])
  c.stats = c:CreateFontString(nil, "ARTWORK", th.statsFont)
  if th.legend then
    -- figures below the chart (mockup variant B): three tiles (auction, vendor, average), the range with a bar, the stock table
    M.CreateFigures(c, th)
    c.legend = c.figures
    c.stats:SetPoint("TOPLEFT", c.figures, "BOTTOMLEFT", 0, -8)
  else
    c.stats:SetPoint("TOPLEFT", c.plot, "BOTTOMLEFT", 0, -16)
  end
  c.stats:SetWidth(W)
  c.stats:SetJustifyH("LEFT")
  c.stats:SetSpacing(3)
  c.stats:SetShadowOffset(0, 0)
  if not dark then c.stats:SetTextColor(INK[1], INK[2], INK[3]) end
  c.bars, c.lines = {}, {}
  c.vend = c.plot:CreateTexture(nil, "ARTWORK")
  c.vend:SetColorTexture(th.vendor[1], th.vendor[2], th.vendor[3], 0.7)
  c.vend:SetHeight(1)
  c.avg = c.plot:CreateTexture(nil, "ARTWORK")
  c.avg:SetColorTexture(INK[1], INK[2], INK[3], 0.45)
  c.avg:SetHeight(1)
  c:Hide()
  return c
end

local function bar(c, i)
  local t = c.bars[i]
  if not t then
    t = c.plot:CreateTexture(nil, "ARTWORK")
    local B = c.theme.bar
    t:SetColorTexture(B[1], B[2], B[3], 0.55)
    c.bars[i] = t
  end
  return t
end

local function segment(c, i)
  local l = c.lines[i]
  if not l and c.plot.CreateLine then
    l = c.plot:CreateLine(nil, "OVERLAY")
    l:SetThickness(1)
    local N = c.theme.line
    l:SetColorTexture(N[1], N[2], N[3], 1)
    c.lines[i] = l
  end
  return l
end

local function pct(f) return format("%+.0f %%", f * 100) end

local ROUND = "Interface\\AddOns\\BobbersJournal\\Media\\Mask_Round_128"

--- Round point: a coloured square cut by the addon's round mask texture.
local function dot(c, i)
  local t = c.dots[i]
  if not t then
    t = c.plot:CreateTexture(nil, "OVERLAY")
    t:SetSize(4, 4)
    local N = c.theme.line
    t:SetColorTexture(N[1], N[2], N[3], 1)
    if c.plot.CreateMaskTexture and t.AddMaskTexture then
      local m = c.plot:CreateMaskTexture()
      m:SetTexture(ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
      m:SetAllPoints(t)
      t:AddMaskTexture(m)
      t.mask = m
    end
    c.dots[i] = t
  end
  return t
end

--- Dashed horizontal line at height y (dashes kept in `list`, reused): used for the average and the vendor price.
local function dashed(c, list, y, r, g, b, a)
  local DASH, GAP = 4, 3
  local k = 0
  for x = c.theme.labelX or 0, c.dashRight or 0, DASH + GAP do
    k = k + 1
    local d = list[k]
    if not d then
      d = c.plot:CreateTexture(nil, "ARTWORK")
      d:SetSize(DASH, 1)
      list[k] = d
    end
    d:SetColorTexture(r, g, b, a)
    d:ClearAllPoints()
    d:SetPoint("LEFT", c.plot, "BOTTOMLEFT", x, y)
    d:Show()
  end
end

--- Paints the chart for an item: one point per auction house scan, the points connected by a line, the average as a
--- hairline, the vendor price (optional) as a constant line. Returns true when there was data.
-- ---- figures below the dark chart (mockup variant B) --------------------------------------------------------------------
-- Three tiles (auction price with change over the range, vendor price, average of the range with number of scans), the
-- range low - high with a bar and the position of the current price, and the stock as a small table (quantity, auction
-- value, vendor value for bags, bank and total). Built once per chart, filled per Draw. Not tested in the game.
local TILE_H, TILE_GAP = 48, 6
local GOOD, BAD, FLAT = {0.20, 0.80, 0.30}, {0.90, 0.25, 0.25}, {0.62, 0.62, 0.62}

local function figText(parent, font, r, g, b, a)
  local f = parent:CreateFontString(nil, "ARTWORK", font)
  f:SetShadowOffset(0, 0)
  f:SetJustifyH("LEFT")
  f:SetWordWrap(false)
  if r then f:SetTextColor(r, g, b, a or 1) end
  return f
end

local function makeTile(parent, th, w)
  local t = CreateFrame("Frame", nil, parent)
  t:SetSize(w, TILE_H)
  local bg = t:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(1, 1, 1, 0.04)
  -- thin frame (four 1 px textures)
  for _, side in ipairs({{"TOPLEFT", "TOPRIGHT", true}, {"BOTTOMLEFT", "BOTTOMRIGHT", true}, {"TOPLEFT", "BOTTOMLEFT"}, {"TOPRIGHT", "BOTTOMRIGHT"}}) do
    local e = t:CreateTexture(nil, "BORDER")
    e:SetColorTexture(th.ink[1], th.ink[2], th.ink[3], 0.15)
    e:SetPoint(side[1])
    e:SetPoint(side[2])
    if side[3] then e:SetHeight(1) else e:SetWidth(1) end
  end
  t.label = figText(t, "GameFontDisableSmall")
  t.label:SetPoint("TOPLEFT", 6, -6)
  t.value = figText(t, "GameFontHighlight")
  t.value:SetPoint("TOPLEFT", t.label, "BOTTOMLEFT", 0, -3)
  t.value:SetWidth(w - 8)
  t.sub = figText(t, "GameFontDisableSmall")
  t.sub:SetPoint("TOPLEFT", t.value, "BOTTOMLEFT", 0, -3)
  return t
end

function M.CreateFigures(c, th)
  local W = th.width
  local f = CreateFrame("Frame", nil, c)
  f:SetPoint("TOPLEFT", c.plot, "BOTTOMLEFT", 0, -16)
  f:SetSize(W, 100)
  c.figures = f
  local tw = math.floor((W - 2 * TILE_GAP) / 3)
  f.tiles = {}
  for i = 1, 3 do
    local t = makeTile(f, th, tw)
    t:SetPoint("TOPLEFT", (i - 1) * (tw + TILE_GAP), 0)
    f.tiles[i] = t
  end
  f.tiles[1].value:SetTextColor(th.line[1], th.line[2], th.line[3])
  f.tiles[2].value:SetTextColor(th.vendor[1], th.vendor[2], th.vendor[3])
  -- range: "Range" left, "low - high" right, a bar below with the current price as a mark, a grey line with the dates
  f.rangeLabel = figText(f, "GameFontNormalSmall", th.ink[1], th.ink[2], th.ink[3], 0.8)
  f.rangeLabel:SetPoint("TOPLEFT", f.tiles[1], "BOTTOMLEFT", 0, -10)
  f.rangeValue = figText(f, "GameFontHighlightSmall")
  f.rangeValue:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -(TILE_H + 10))
  f.rangeValue:SetJustifyH("RIGHT")
  -- range drawn as a scale (mockup "Spanne" variant A): labels "Ø" and "Current" above their marks, the track in faint aqua,
  -- below it low / average / high with their dates, then one sentence where the current price lies, then the last scan
  f.lblAvg = figText(f, "GameFontDisableSmall", th.ink[1], th.ink[2], th.ink[3], 0.9)
  f.lblCur = figText(f, "GameFontDisableSmall", th.line[1], th.line[2], th.line[3])
  f.barBg = f:CreateTexture(nil, "ARTWORK")
  f.barBg:SetColorTexture(th.line[1], th.line[2], th.line[3], 0.28)
  f.barBg:SetPoint("TOPLEFT", f.rangeLabel, "BOTTOMLEFT", 0, -19)
  f.barBg:SetSize(W, 6)
  f.mkAvg = f:CreateTexture(nil, "ARTWORK", nil, 2)
  f.mkAvg:SetColorTexture(th.ink[1], th.ink[2], th.ink[3], 1)
  f.mkAvg:SetSize(2, 14)
  f.mkCur = f:CreateTexture(nil, "ARTWORK", nil, 3)
  f.mkCur:SetColorTexture(th.line[1], th.line[2], th.line[3], 1)
  f.mkCur:SetSize(3, 14)
  local function endText(point, x, y, font, r, g, b)
    local t = figText(f, font, r, g, b)
    t:SetPoint(point, f.barBg, "BOTTOM" .. (point:match("LEFT") and "LEFT" or point:match("RIGHT") and "RIGHT" or ""), x, y)
    if point:match("RIGHT") then t:SetJustifyH("RIGHT") elseif not point:match("LEFT") then t:SetJustifyH("CENTER") end
    return t
  end
  f.endLo = endText("TOPLEFT", 0, -6, "GameFontHighlightSmall")
  f.endLoD = endText("TOPLEFT", 0, -19, "GameFontDisableSmall")
  f.endAvg = endText("TOP", 0, -6, "GameFontHighlightSmall")
  f.endAvgD = endText("TOP", 0, -19, "GameFontDisableSmall")
  f.endHi = endText("TOPRIGHT", 0, -6, "GameFontHighlightSmall", th.line[1], th.line[2], th.line[3])
  f.endHiD = endText("TOPRIGHT", 0, -19, "GameFontDisableSmall")
  f.rangeSub = figText(f, "GameFontHighlightSmall")
  f.rangeSub:SetPoint("TOPLEFT", f.barBg, "BOTTOMLEFT", 0, -36)
  f.rangeSub:SetWidth(W)
  f.rangeSub:SetWordWrap(true)
  f.scanSub = figText(f, "GameFontDisableSmall")
  f.scanSub:SetPoint("TOPLEFT", f.rangeSub, "BOTTOMLEFT", 0, -4)
  f.scanSub:SetWidth(W)
  -- stock and value: heading, then a table with the columns quantity / auction / vendor
  f.stockHead = figText(f, "GameFontNormal", th.line[1], th.line[2], th.line[3])
  f.stockHead:SetPoint("TOPLEFT", f.scanSub, "BOTTOMLEFT", 0, -14)
  f.cells = {}
  local cols = {{x = 0, just = "LEFT"}, {x = 140, just = "RIGHT"}, {x = 222, just = "RIGHT"}, {x = W, just = "RIGHT"}}
  for row = 1, 4 do
    f.cells[row] = {}
    for col = 1, 4 do
      local font = (row == 1) and "GameFontDisableSmall" or "GameFontHighlightSmall"
      local cell = figText(f, font)
      local y = -(row - 1) * 16 - 4
      if cols[col].just == "LEFT" then
        cell:SetPoint("TOPLEFT", f.stockHead, "BOTTOMLEFT", cols[col].x, y)
      else
        cell:SetPoint("TOPRIGHT", f.stockHead, "BOTTOMLEFT", cols[col].x, y)
        cell:SetJustifyH("RIGHT")
      end
      f.cells[row][col] = cell
    end
  end
  f.rule = f:CreateTexture(nil, "ARTWORK")
  f.rule:SetColorTexture(th.ink[1], th.ink[2], th.ink[3], 0.15)
  f.rule:SetHeight(1)
  f.rule:SetPoint("TOPLEFT", f.cells[4][1], "TOPLEFT", 0, 3)
  f.rule:SetWidth(W)
end

function M.DrawFigures(c, itemID, vendor, source, pts, lo, hi, avg, loAt, hiAt, range)
  local f, th, P = c.figures, c.theme, ns.Prices
  local W = th.width
  local last = pts[#pts]
  local function day(t) return date("%d.%m.", t) end
  -- tile 1: auction price (the newest scan) and its change against the first scan of the range
  local t1, t2, t3 = f.tiles[1], f.tiles[2], f.tiles[3]
  t1.label:SetText(L["Auction"])
  t1.value:SetText(P.Money(last[2]))
  if #pts > 1 and pts[1][2] > 0 then
    local ch = (last[2] - pts[1][2]) / pts[1][2]
    local col = (ch > 0.005 and GOOD) or (ch < -0.005 and BAD) or FLAT
    t1.sub:SetText(format("%+.0f %% (%s)", ch * 100, range.label))
    t1.sub:SetTextColor(col[1], col[2], col[3])
  else
    t1.sub:SetText(source or "")
    t1.sub:SetTextColor(FLAT[1], FLAT[2], FLAT[3])
  end
  -- tile 2: vendor price, nothing below it
  t2.label:SetText(L["Vendor"])
  t2.value:SetText(vendor and P.Money(vendor) or "-")
  t2.sub:SetText("")
  -- tile 3: average of the range and the number of scans in it
  t3.label:SetText(format("\195\152 %s", range.label))
  t3.value:SetText(P.Money(avg))
  t3.sub:SetText(format(L["%d scans"], #pts))
  -- range as a scale: marks for the average and the current price, their labels above, low / average / high below
  f.rangeLabel:SetText(format("%s |cff9a9a9a%s|r", L["Range"], range.label))
  f.rangeValue:SetText("")
  local function at(v) return (hi > lo) and math.max(0, math.min(1, (v - lo) / (hi - lo))) or 1 end
  local function place(mark, label, v)
    local x = math.floor(at(v) * W + 0.5)
    x = math.max(1, math.min(x, W - 1))
    mark:ClearAllPoints()
    mark:SetPoint("CENTER", f.barBg, "LEFT", x, 0)
    label:ClearAllPoints()
    -- the label above its mark, kept inside the width (at the ends it is aligned to the edge)
    local lw = label:GetStringWidth() or 0
    if x - lw / 2 < 0 then label:SetPoint("BOTTOMLEFT", f.barBg, "TOPLEFT", 0, 5)
    elseif x + lw / 2 > W then label:SetPoint("BOTTOMRIGHT", f.barBg, "TOPRIGHT", 0, 5)
    else label:SetPoint("BOTTOM", f.barBg, "TOPLEFT", x, 5) end
    return x
  end
  f.lblAvg:SetText("\195\152")
  f.lblCur:SetText(L["Current"])
  local xa = place(f.mkAvg, f.lblAvg, avg)
  local xc = place(f.mkCur, f.lblCur, last[2])
  if math.abs(xa - xc) < 30 then f.lblAvg:Hide() else f.lblAvg:Show() end -- labels on top of each other: only "Current"
  f.endLo:SetText(format("%s %s", L["Low"], P.Money(lo)))
  f.endLoD:SetText(day(loAt))
  f.endAvg:SetText(P.Money(avg))
  f.endAvgD:SetText("\195\152")
  f.endHi:SetText(format("%s %s", L["High"], P.Money(hi)))
  f.endHiD:SetText(day(hiAt))
  local pos, sentence = at(last[2]), nil
  local aqua = format("|cff%02x%02x%02x", math.floor(th.line[1] * 255 + 0.5), math.floor(th.line[2] * 255 + 0.5), math.floor(th.line[3] * 255 + 0.5))
  if hi <= lo or pos >= 0.995 then sentence = format(L["The current price is at the %s of the %s."], aqua .. L["highest value"] .. "|r", range.label)
  elseif pos <= 0.005 then sentence = format(L["The current price is at the %s of the %s."], aqua .. L["lowest value"] .. "|r", range.label)
  elseif avg > 0 and last[2] >= avg then sentence = format(L["The current price is %s above the average."], aqua .. format("%d %%", math.floor((last[2] - avg) / avg * 100 + 0.5)) .. "|r")
  elseif avg > 0 then sentence = format(L["The current price is %s below the average."], aqua .. format("%d %%", math.floor((avg - last[2]) / avg * 100 + 0.5)) .. "|r") end
  f.rangeSub:SetText(sentence or "")
  local sub = format("%s %s", L["Last scan"], date("%d.%m. %H:%M", last[1]))
  if source then sub = sub .. format(" (%s)", source) end
  f.scanSub:SetText(sub)
  -- stock and value
  local stock = ns.Stock and ns.Stock.Counts(itemID)
  local height = TILE_H + 10 + 14 + 19 + 6 + 36 + (f.rangeSub:GetStringHeight() or 12) + 4 + 12
  if stock then
    local price = last[2]
    local auction = P.Auction(itemID)
    if auction then price = auction end
    local bank = stock.bankRead and (stock.bank + stock.warband) or nil
    local rows = {
      {L["Inventory"], stock.bags},
      {L["Bank"], bank},
      {L["Total"], stock.bags + (bank or 0)},
    }
    f.stockHead:SetText(L["Stock & value"])
    local hdr = {"", L["Quantity"], L["Auction"], L["Vendor"]}
    for col = 1, 4 do f.cells[1][col]:SetText(hdr[col]) end
    for r, row in ipairs(rows) do
      local cells, n = f.cells[r + 1], row[2]
      cells[1]:SetText(row[1])
      cells[2]:SetText(n and tostring(n) or "?")
      cells[3]:SetText(n and n > 0 and P.Money(n * price) or "-")
      cells[4]:SetText(n and n > 0 and vendor and P.Money(n * vendor) or "-")
      for col = 1, 4 do cells[col]:SetTextColor(1, 1, 1) end
    end
    f.cells[4][3]:SetTextColor(th.line[1], th.line[2], th.line[3]) -- total auction value in aqua
    f.cells[4][4]:SetTextColor(th.vendor[1], th.vendor[2], th.vendor[3])
    f.stockHead:Show()
    for _, row in ipairs(f.cells) do for _, cell in ipairs(row) do cell:Show() end end
    f.rule:Show()
    height = height + 14 + 16 + 4 + 4 * 16
  else
    f.stockHead:Hide()
    for _, row in ipairs(f.cells) do for _, cell in ipairs(row) do cell:Hide() end end
    f.rule:Hide()
  end
  f:SetHeight(height)
  f:Show()
end

function M.Draw(c, itemID, vendor, source)
  local PH, P = ns.PriceHistory, ns.Prices
  local W, H, LW = c.theme.width, c.theme.height, c.theme.labelW
  c.args = {itemID, vendor, source}
  local range = currentRange()
  c.title:SetText(L[range.title])
  for _, b in ipairs(c.rangeButtons) do
    local N = c.theme.line
    if b.key == range.key then b.text:SetTextColor(N[1], N[2], N[3]) else b.text:SetTextColor(0.6, 0.6, 0.6) end
  end
  c.dots = c.dots or {}
  c.vend:Hide()
  c.vendText:Hide()
  c.avgText:Hide()
  for _, t in ipairs(c.bars) do t:Hide() end
  for _, h in ipairs(c.hits or {}) do h:Hide() end
  for _, t in ipairs(c.dots) do t:Hide() if t.mask then t.mask:Hide() end end
  for _, l in pairs(c.lines) do l:Hide() end -- pairs: the list has holes (first point has no segment, close points are skipped)
  c.avg:Hide()
  for _, d in ipairs(c.avgDash or {}) do d:Hide() end
  for _, d in ipairs(c.vendDash or {}) do d:Hide() end
  for _, t in ipairs(c.cols or {}) do t:Hide() end
  for _, g in ipairs(c.grid or {}) do g:Hide() end
  local now = (GetServerTime and GetServerTime()) or time()
  local pts = {}
  for _, p in ipairs(PH.Points(itemID, range.days)) do
    if p[1] >= now - range.days * 86400 then pts[#pts + 1] = p end
  end
  if range.key == "1y" then
    -- one point per month: the newest point of the month
    local byMonth, keys = {}, {}
    for _, p in ipairs(pts) do
      local k = date("%Y%m", p[1])
      if not byMonth[k] then keys[#keys + 1] = k end
      byMonth[k] = p -- points are sorted oldest first, the last one of the month stays
    end
    pts = {}
    for _, k in ipairs(keys) do pts[#pts + 1] = byMonth[k] end
  end
  if #pts == 0 then
    c.empty:Show()
    c.hiText:SetText("") c.loText:SetText("") c.fromText:SetText("") c.toText:SetText("")
    c.stats:SetText("")
    if c.figures then c.figures:Hide() c:SetHeight(H + 18) end -- no figures: no space for them
    return false
  end
  c.empty:Hide()
  local lo, hi, sum = math.huge, 0, 0
  for _, p in ipairs(pts) do lo, hi, sum = math.min(lo, p[2]), math.max(hi, p[2]), sum + p[2] end
  local avg, last = sum / #pts, pts[#pts]
  local loAt, hiAt
  for _, p in ipairs(pts) do
    if p[2] == lo and not loAt then loAt = p[1] end
    if p[2] == hi and not hiAt then hiAt = p[1] end
  end
  -- the time axis is the chosen range up to today: the line starts at the first value, the part before it stays empty
  local first = now - range.days * 86400
  local span = range.days * 86400
  -- the scale follows the auction prices only (the vendor price, often far below, would pull the minimum down to 0)
  local ymin, ymax = lo, hi
  if c.theme.zeroBased then
    -- the scale starts at 0; the top is the highest of the auction prices and the vendor price (a constant line)
    ymin, ymax = 0, math.max(hi, vendor or 0) * 1.08
  else
    local pad = math.max((ymax - ymin) * 0.08, ymax * 0.02, 1)
    ymin, ymax = math.max(ymin - pad, 0), ymax + pad
  end
  local yr = ymax - ymin
  -- value labels first: their width decides where the plot starts (dark chart)
  if c.theme.zeroBased then
    c.hiText:SetText(P.Money(math.max(hi, vendor or 0)))
    c.loText:SetText("0")
    c.vendText:SetText(vendor and P.Money(vendor) or "")
    c.avgText:SetText(P.Money(avg))
    LW = math.max(c.hiText:GetStringWidth() or 0, c.loText:GetStringWidth() or 0, c.vendText:GetStringWidth() or 0, c.avgText:GetStringWidth() or 0) + 10
  else
    c.hiText:SetText(P.Money(hi))
    c.loText:SetText(P.Money(lo))
  end
  local function px(t) return (t - first) / span * (W - 10 - LW) + 5 + LW end -- the line starts right of the value labels
  local function py(v) return (v - ymin) / yr * (H - 10) + 5 end
  local VENDOR_Y = 18 -- height of the vendor line when it is lower than that: its value stands next to it, above the 0
  if c.theme.zeroBased and vendor and vendor > 0 and vendor < hi and py(vendor) < VENDOR_Y then
    -- piecewise scale: 0 .. vendor price fills the bottom part up to the line, above it the scale goes on in proportion
    py = function(v)
      if v <= vendor then return v / vendor * VENDOR_Y end
      return VENDOR_Y + (v - vendor) / (ymax - vendor) * (H - 5 - VENDOR_Y)
    end
  end
  -- drawn like a stock chart: faint value lines, a filled area below the price line (light at the bottom, stronger at the
  -- line), the line 2 px in the colour of the theme, a point at the
  -- last price; after the last scan the line runs flat to today. Every scan keeps an invisible hover area with its price.
  local lc = c.theme.line -- the colours stay as before (aqua line), only the way of drawing follows a stock chart
  c.grid = c.grid or {}
  for i = 1, 3 do
    local g = c.grid[i]
    if not g then
      g = c.plot:CreateTexture(nil, "BACKGROUND", nil, 1)
      g:SetColorTexture(c.theme.ink[1], c.theme.ink[2], c.theme.ink[3], 0.10)
      g:SetHeight(1)
      c.grid[i] = g
    end
    g:ClearAllPoints()
    g:SetPoint("LEFT", c.plot, "BOTTOMLEFT", LW + 3, (H - 10) * i / 4 + 5)
    g:SetWidth(W - 6 - LW)
    g:Show()
  end
  local sp = {}
  for _, p in ipairs(pts) do sp[#sp + 1] = {px(p[1]), py(p[2])} end
  local right = W - 5
  if sp[#sp][1] < right then sp[#sp + 1] = {right, sp[#sp][2]} end -- flat to today
  -- filled area: thin columns from the first point to the right edge, a band below the line that fades out downwards
  c.cols = c.cols or {}
  local x0 = sp[1][1]
  local COLS = math.max(1, math.min(120, math.floor((right - x0) / 1.5))) -- columns never reach past the right edge
  local colW = (right - x0) / COLS
  local FILL = 24 -- height of the fill below the line: it fades out downwards instead of filling down to the 0
  local j = 2
  for i = 1, COLS do
    local x = x0 + (i - 0.5) * colW
    while sp[j + 1] and sp[j][1] < x do j = j + 1 end
    local a, b = sp[j - 1] or sp[1], sp[j] or sp[#sp]
    local y = a[2] + (b[2] - a[2]) * ((x - a[1]) / math.max(b[1] - a[1], 0.001))
    if b[1] <= a[1] then y = b[2] end
    local col = c.cols[i]
    if not col then
      col = c.plot:CreateTexture(nil, "BORDER")
      col:SetColorTexture(1, 1, 1, 1)
      c.cols[i] = col
    end
    col:ClearAllPoints()
    local hgt = math.min(y, FILL)
    col:SetPoint("BOTTOMLEFT", c.plot, "BOTTOMLEFT", x0 + (i - 1) * colW, y - hgt)
    col:SetSize(colW, math.max(hgt, 0.5))
    local ok = col.SetGradient and CreateColor and pcall(col.SetGradient, col, "VERTICAL", CreateColor(lc[1], lc[2], lc[3], 0), CreateColor(lc[1], lc[2], lc[3], 0.25))
    if not ok then col:SetVertexColor(lc[1], lc[2], lc[3], 0.15) end
    col:Show()
  end
  local n = 0
  for i = 2, #sp do
    local a, b = sp[i - 1], sp[i]
    -- no segment between points that lie (almost) on top of each other: a Line without length is drawn as a stray stroke
    if math.abs(b[1] - a[1]) >= 1.5 or math.abs(b[2] - a[2]) >= 1.5 then
      n = n + 1
      local l = segment(c, n)
      if l then
        l:SetThickness(1)
        l:SetColorTexture(lc[1], lc[2], lc[3], 1)
        l:SetStartPoint("BOTTOMLEFT", c.plot, a[1], a[2])
        l:SetEndPoint("BOTTOMLEFT", c.plot, b[1], b[2])
        l:Show()
      end
    end
  end
  for i, p in ipairs(pts) do
    local x, y = px(p[1]), py(p[2])
    do -- a point for every scan, all 6 px (Sven, 05.12.)
      local d = dot(c, i)
      d:SetSize(6, 6)
      d:SetColorTexture(lc[1], lc[2], lc[3], 1)
      d:ClearAllPoints()
      d:SetPoint("CENTER", c.plot, "BOTTOMLEFT", x, y)
      d:Show()
      if d.mask then d.mask:Show() end
    end
    local h = c.hits and c.hits[i]
    if not h then
      c.hits = c.hits or {}
      h = CreateFrame("Frame", nil, c.plot)
      h:SetSize(10, 10)
      h:EnableMouse(true)
      h:SetScript("OnEnter", function(self)
        if not self.pt then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(ns.Prices.Money(self.pt[2]), 1, 1, 1)
        GameTooltip:AddLine(date("%d.%m.%Y %H:%M", self.pt[1]), 0.7, 0.7, 0.7)
        GameTooltip:Show()
      end)
      h:SetScript("OnLeave", function() GameTooltip:Hide() end)
      c.hits[i] = h
    end
    h.pt = p
    h:ClearAllPoints()
    h:SetPoint("CENTER", c.plot, "BOTTOMLEFT", x, y)
    h:Show()
  end
  -- the average as a dashed line (like "- -" in the legend), clearly brighter than the faint value lines
  c.avgDash = c.avgDash or {}
  c.theme.labelX, c.dashRight = LW + 3, W - 3 - 4
  dashed(c, c.avgDash, py(avg), c.theme.ink[1], c.theme.ink[2], c.theme.ink[3], 0.85)
  -- its value on the left at the height of the line, unless it would sit on the top value or the vendor price label
  if c.theme.zeroBased then
    local ay = py(avg)
    local clash = ay > H - 16 or ay < 10 or (vendor and math.abs(ay - py(vendor)) < 11)
    if not clash then
      c.avgText:ClearAllPoints()
      c.avgText:SetPoint("LEFT", c.plot, "BOTTOMLEFT", 3, ay)
      c.avgText:Show()
    end
  end
  if vendor and vendor >= ymin and vendor <= ymax then -- a vendor price outside the scale has no line, the legend names it
    -- the vendor price dashed as well, in its gold
    c.vendDash = c.vendDash or {}
    dashed(c, c.vendDash, py(vendor), c.theme.vendor[1], c.theme.vendor[2], c.theme.vendor[3], 0.9)
    -- value of the vendor price at its line (not lower than just above the 0), unless it would sit on the label at the top
    if c.theme.zeroBased and py(vendor) < H - 16 then
      c.vendText:ClearAllPoints()
      c.vendText:SetPoint("LEFT", c.plot, "BOTTOMLEFT", 3, py(vendor)) -- on the level of the line
      c.vendText:Show()
    end
  end
  c.fromText:SetText(date("%d.%m.%Y", first))
  c.toText:SetText(date("%d.%m.%Y", math.max(last[1], now)))
  local lines = {format("%s %s   %s %s   %s %s   %s %s", L["Min"], P.Money(lo), L["Max"], P.Money(hi), "\195\152", P.Money(avg), L["Now"], P.Money(last[2]))}
  local second = {}
  -- change against the last point at least 30 days older
  for i = #pts, 1, -1 do
    if pts[i][1] <= last[1] - 30 * 86400 then second[#second + 1] = format("%s %s", L["30 days"], pct((last[2] - pts[i][2]) / pts[i][2])) break end
  end
  local s = PH.Stats(itemID)
  if s and s.bestWday then
    local names = _G.CALENDAR_WEEKDAY_NAMES
    local best = names and names[s.bestWday] or tostring(s.bestWday)
    second[#second + 1] = format("%s: %s", L["Best day to sell"], best)
  end
  second[#second + 1] = format(L["%d scans"], #pts)
  if vendor and not c.legend then second[#second + 1] = format("%s %s", L["Vendor price"], P.Money(vendor)) end
  if c.figures then
    M.DrawFigures(c, itemID, vendor, source, pts, lo, hi, avg, loAt, hiAt, range)
    c.stats:SetText("")
    c:SetHeight(H + 18 + 16 + c.figures:GetHeight() + 4) -- title, plot, dates, figures
    return true
  end
  lines[2] = table.concat(second, "   ")
  c.stats:SetText(table.concat(lines, "\n"))
  return true
end

M.WIDTH, M.HEIGHT = W, H + STATS_H + 18

-- ---- market report tooltip (hover over the trend arrow of the fish list) -------------------------------------------------
-- Built like the price box of a stock chart: name, current price large, change in coins and percent with arrow and period,
-- date of the last scan, below a line chart with a light filled area, value lines with labels on the left and dates below.
-- One point per day (the newest scan of the day), the last 30 days. Painted once per hover, no OnUpdate. Not tested in the game.

local TIP_W, TIP_CH, TIP_LW, TIP_DAYS, TIP_COLS = 300, 110, 0, 30, 140
local UP, DOWN, SAME = {0.20, 0.80, 0.30}, {0.90, 0.25, 0.25}, {0.62, 0.62, 0.62}

local tip
local function createTip()
  local f = CreateFrame("Frame", "BobbersJournalMarketTip", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetFrameStrata("TOOLTIP")
  f:SetClampedToScreen(true)
  if f.SetBackdrop then
    f:SetBackdrop({bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 16, insets = {left = 4, right = 4, top = 4, bottom = 4}})
    f:SetBackdropColor(0.06, 0.06, 0.06, 0.95)
    f:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
  end
  local function fs(font, ...)
    local s = f:CreateFontString(nil, "ARTWORK", font)
    s:SetJustifyH("LEFT")
    if ... then s:SetPoint(...) end
    return s
  end
  f.crumb = fs("GameFontDisableSmall", "TOPLEFT", 12, -10)
  f.name = fs("GameFontNormal", "TOPLEFT", f.crumb, "BOTTOMLEFT", 0, -4)
  f.price = fs("GameFontHighlightLarge", "TOPLEFT", f.name, "BOTTOMLEFT", 0, -6)
  f.change = fs("GameFontHighlight", "TOPLEFT", f.price, "BOTTOMLEFT", 0, -6)
  f.stamp = fs("GameFontDisableSmall", "TOPLEFT", f.change, "BOTTOMLEFT", 0, -4)
  f.plot = CreateFrame("Frame", nil, f)
  f.plot:Hide()
  f.plot:SetSize(TIP_W - 24 - 40, TIP_CH)
  f.plot:SetPoint("TOPLEFT", f.stamp, "BOTTOMLEFT", 40, -14) -- value labels on the left like the example
  f.grid, f.gridText, f.cols, f.lines = {}, {}, {}, {}
  for i = 1, 3 do
    local g = f.plot:CreateTexture(nil, "BACKGROUND")
    g:SetColorTexture(1, 1, 1, 0.08)
    g:SetHeight(1)
    f.grid[i] = g
    f.gridText[i] = fs("GameFontDisableSmall")
    f.gridText[i]:SetJustifyH("RIGHT")
  end
  f.base = f.plot:CreateTexture(nil, "BORDER")
  f.base:SetColorTexture(1, 1, 1, 0.25)
  f.base:SetHeight(1)
  f.base:SetPoint("BOTTOMLEFT")
  f.base:SetPoint("BOTTOMRIGHT")
  f.fromText = fs("GameFontDisableSmall", "TOPLEFT", f.plot, "BOTTOMLEFT", 0, -4)
  f.toText = fs("GameFontDisableSmall", "TOPRIGHT", f.plot, "BOTTOMRIGHT", 0, -4)
  f.toText:SetJustifyH("RIGHT")
  f.empty = fs("GameFontDisableSmall", "CENTER", f.plot, "CENTER")
  f.dot = f.plot:CreateTexture(nil, "OVERLAY")
  f.dot:SetSize(6, 6)
  local m = f.plot.CreateMaskTexture and f.plot:CreateMaskTexture()
  if m and f.dot.AddMaskTexture then
    m:SetTexture(ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m:SetAllPoints(f.dot)
    f.dot:AddMaskTexture(m)
  end
  f:SetWidth(TIP_W)
  f:Hide()
  return f
end

local function hex(c) return format("|cff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5)) end

--- Shows the market report of a fish next to `owner`; M.HideMarketTip hides it.
function M.ShowMarketTip(owner, itemID)
  local PH, P = ns.PriceHistory, ns.Prices
  if not (PH and P and owner and itemID) then return end
  tip = tip or createTip()
  local f = tip
  local now = (GetServerTime and GetServerTime()) or time()
  local from = now - TIP_DAYS * 86400
  local pts = {}
  for _, p in ipairs(PH.Points(itemID, TIP_DAYS)) do if p[1] >= from then pts[#pts + 1] = p end end
  local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)) or BJ.DB:ItemName(itemID) or "?"
  f.crumb:SetText(L["Market report"] .. " > " .. name)
  local quality = C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(itemID)
  local qc = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
  f.name:SetText((qc and qc.hex or "|cffffffff") .. name .. "|r")
  local last = pts[#pts]
  local first = pts[1]
  -- change: today against the day before (like the arrow); period: first point of the chart against today
  local trend = PH.Trend(itemID)
  local color = trend == 1 and UP or trend == -1 and DOWN or SAME
  f.price:SetText(last and P.Money(last[2]) or "-")
  local lines = {}
  if last and first and first ~= last then
    local diff = last[2] - first[2]
    local col = diff > 0 and UP or diff < 0 and DOWN or SAME
    local sign = diff > 0 and "+" or diff < 0 and "-" or "±"
    local pc = first[2] > 0 and format(" (%s%.2f %%)", diff >= 0 and "+" or "-", math.abs(diff) / first[2] * 100):gsub("%.", ",") or ""
    lines[#lines + 1] = format("%s%s%s%s|r %s", hex(col), sign, P.Money(math.abs(diff)), pc, format(L["in the last %d days"], math.floor((now - first[1]) / 86400 + 0.5)))
  end
  f.change:SetText(table.concat(lines, "\n"))
  f.change:SetShown(#lines > 0)
  f.stamp:SetText(last and format(L["Last scan: %s"], date("%d.%m.%Y %H:%M", last[1])) or "")
  -- height: texts plus chart plus dates
  local top = 10 + f.crumb:GetStringHeight() + 4 + f.name:GetStringHeight() + 6 + f.price:GetStringHeight() + 6
    + (f.change:IsShown() and f.change:GetStringHeight() + 4 or 0) + f.stamp:GetStringHeight() + 14
  f:SetHeight(top - 14 + 10) -- (no chart in the report: the chart of the fish page shows the history)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", owner, "TOPRIGHT", 8, 0)
  f:Show()
end

function M.HideMarketTip()
  if tip then tip:Hide() end
end
