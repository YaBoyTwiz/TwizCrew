-- Pure pop-up rules: what is dropped (quiet period), what is combined, and the exact words. No frames here.
local _, ns = ...

local PopupLogic = {}
ns.PopupLogic = PopupLogic

local Logic = {}
Logic.__index = Logic

-- opts: combineWindow (seconds a layer batch waits for more names), quietUntil (pushes before this are dropped)
function PopupLogic.new(opts)
  opts = opts or {}
  return setmetatable({
    combineWindow = opts.combineWindow or 3,
    quietUntil = opts.quietUntil or 0,
    deaths = {},
    batches = {},   -- kind -> { names = {...}, first = time }
  }, Logic)
end

local OPPOSITE = { layer_diff = "layer_same", layer_same = "layer_diff" }

local function indexOf(list, name)
  for i, n in ipairs(list) do if n == name then return i end end
end

-- Shown right away, one per friend (never combined): deaths, level-ups and meet-ups.
local INSTANT = { death = true, levelup = true, meet = true, runaway = true }

-- kind: "layer_diff" | "layer_same" | "death" | "levelup" | "meet"; extra: { zone, subzone } (deaths; a meet-up's
-- place is its zone), { level, maxLevel } (level-ups). force: shown even in the quiet period (test tools' pop-ups
-- and meet-ups).
function Logic:push(kind, name, now, extra, force)
  if now < self.quietUntil and not force then return end
  if INSTANT[kind] then
    self.deaths[#self.deaths + 1] = { kind = kind, names = { name }, extra = extra or {} }
    return
  end
  local opposite = OPPOSITE[kind]
  if not opposite and kind ~= "online" then return end
  -- Going away and coming back inside one batch: nothing happened worth a pop-up.
  local other = opposite and self.batches[opposite]
  if other then
    local i = indexOf(other.names, name)
    if i then
      table.remove(other.names, i)
      if #other.names == 0 then self.batches[opposite] = nil end
      return
    end
  end
  local batch = self.batches[kind]
  if not batch then
    batch = { names = {}, first = now }
    self.batches[kind] = batch
  end
  if not indexOf(batch.names, name) then batch.names[#batch.names + 1] = name end
end

-- Takes a name out of a waiting batch (a friend who came online and left again before it showed).
function Logic:cancel(kind, name)
  local batch = self.batches[kind]
  if not batch then return end
  local i = indexOf(batch.names, name)
  if i then table.remove(batch.names, i) end
  if #batch.names == 0 then self.batches[kind] = nil end
end

local function popupFor(kind, names)
  local p = { kind = kind, names = names, extra = {} }
  if kind == "layer_diff" then
    p.invite = {}
    for i, n in ipairs(names) do p.invite[i] = n end
  end
  return p
end

function Logic:due(now)
  local out = {}
  for _, d in ipairs(self.deaths) do out[#out + 1] = d end
  self.deaths = {}
  for _, kind in ipairs({ "layer_diff", "layer_same", "online" }) do
    local batch = self.batches[kind]
    if batch and now >= batch.first + self.combineWindow then
      out[#out + 1] = popupFor(kind, batch.names)
      self.batches[kind] = nil
    end
  end
  return out
end

-- The one combined pop-up shown when the quiet period is over (nil when nobody is on a different layer).
function Logic:endQuiet(differentNames)
  if type(differentNames) ~= "table" or #differentNames == 0 then return nil end
  local names = {}
  for i, n in ipairs(differentNames) do names[i] = n end
  return popupFor("layer_diff", names)
end

local function identity(name) return name end

-- The short line under a ding, for the stream: how many levels are left.
local function levelsToGo(lv, maxLevel)
  if not lv or not maxLevel then return nil end
  local left = maxLevel - lv
  if left <= 0 then return "Max level. GG!" end
  if left == 1 then return "One more to go!" end
  return "Only " .. left .. " to go."
end

-- Returns text, subtext (subtext may be nil). colorName(name) wraps a name for display; default is identity.
function PopupLogic.text(kind, names, extra, colorName)
  colorName = colorName or identity
  local n = #names
  if kind == "layer_diff" or kind == "layer_same" then
    local tail = kind == "layer_diff" and "on a different layer" or "back on your layer"
    local text
    if n == 1 then
      text = string.format("%s is %s", colorName(names[1]), tail)
    elseif n == 2 then
      text = string.format("%s and %s are %s", colorName(names[1]), colorName(names[2]), tail)
    else
      text = string.format("%d friends are %s", n, tail)
    end
    return text, kind == "layer_diff" and "Click to invite them to your group" or nil
  end
  extra = extra or {}
  if kind == "online" then
    local detail = (type(extra.detail) == "string" and extra.detail ~= "") and extra.detail or nil
    if n == 1 then return string.format("%s is online", colorName(names[1])), detail end
    if n == 2 then
      return string.format("%s and %s are online", colorName(names[1]), colorName(names[2])), nil
    end
    return string.format("%d friends are online", n), detail
  end
  if kind == "runaway" then
    return string.format("%s is running off!", colorName(names[1])),
      ((type(extra.zone) == "string" and extra.zone ~= "") and (extra.zone .. " away: ") or "") .. "click for the big arrow"
  end
  if kind == "meet" then
    local place = (type(extra.zone) == "string" and extra.zone ~= "") and extra.zone or nil
    return string.format("%s wants to meet up", colorName(names[1])),
      (place and (place .. ": ") or "") .. "click to point the way"
  end
  if kind == "levelup" then
    local lv, maxLevel = tonumber(extra.level), tonumber(extra.maxLevel)
    if not lv then return string.format("%s leveled up!", colorName(names[1])) end
    return string.format("%s reached level %d!", colorName(names[1]), lv), levelsToGo(lv, maxLevel)
  end
  -- death
  local text = string.format("%s died", colorName(names[1]))
  local zone = (type(extra.zone) == "string" and extra.zone ~= "") and extra.zone or nil
  local sub = (type(extra.subzone) == "string" and extra.subzone ~= "") and extra.subzone or nil
  local subtext
  if zone and sub then subtext = zone .. ", " .. sub else subtext = zone or sub end
  return text, subtext
end

---------------------------------------------------------------------------------------------------- where the cards go
-- "Where alerts appear" (2026-12-03): "tab" (From the crew tab, the default) or "top" (Top of the screen, the old place).
function PopupLogic.mode(value) return value == "top" and "top" or "tab" end

-- In "From the crew tab" mode: what the stack of cards hangs from. ctx: { onScreen (the panel module is on and the
-- panel or its tab is on screen), keepOpen, holderOut (the tucked panel, or one news row, is slid out), side (the
-- tab's edge: "left" or "right"), panelRight (the kept-open panel's middle is on the right half of the screen), tabY
-- (the tab's middle above the screen's middle, negative below) }.
-- Returns { how, side, down }: how = "tab" (beside the tab), "holder" (beyond the slid-out panel's outer edge, so a card
-- never covers it), "panel" (beside the kept-open panel, on the side away from its screen edge) or "edge" (the panel
-- is not on screen: from the screen edge where the tab would be); side = the screen side the cards come from ("left":
-- they slide out to the right); down = the stack grows downward from the top of what it hangs from (else upward from
-- its bottom: a tab in the bottom half of the screen).
function PopupLogic.place(ctx)
  ctx = ctx or {}
  local side = ctx.side == "right" and "right" or "left"
  local down = (tonumber(ctx.tabY) or 0) >= 0
  if ctx.onScreen then
    if ctx.keepOpen then return { how = "panel", side = ctx.panelRight and "right" or "left", down = true } end
    if ctx.holderOut then return { how = "holder", side = side, down = true } end
    return { how = "tab", side = side, down = down }
  end
  return { how = "edge", side = side, down = down }
end

-- How far a card is out: 0 = in (behind the tab), 1 = all the way out. It slides out over `dur` seconds after
-- `shownAt` and back in over the last `dur` seconds before `expires`, eased like the panel's slide. Returns the
-- fraction and whether it is moving now.
function PopupLogic.cardOut(shownAt, expires, now, dur)
  shownAt, expires, now, dur = tonumber(shownAt) or 0, tonumber(expires) or 0, tonumber(now) or 0, tonumber(dur) or 0
  if dur <= 0 then return (now < expires) and 1 or 0, false end
  local k = math.max(0, math.min(1, (now - shownAt) / dur, (expires - now) / dur))
  local moving = now < expires and (now < shownAt + dur or now > expires - dur)
  return 1 - (1 - k) * (1 - k), moving
end
