-- Small pop-up cards for layer changes, deaths, friends' level-ups and friends coming online (module "popups").
-- Rules about what shows and when live in PopupLogic; this file only owns the frames.
-- Where they show: the panel's setting "Where alerts appear" (`alerts`). "From the crew tab" (the default since
-- 2026-12-03): each card slides out sideways from the crew tab, stays its time, then slides back in; up to TAB_MAX stack
-- beside the tab (beyond the panel when it is slid out, beside the kept-open panel, or from the screen edge where the
-- tab would be when the panel is hidden: PopupLogic.place, Panel.alertPlace). The cards hang in a clip frame
-- (TwizCrewAlertHolder) whose inner edge touches the tab, so a card is never seen on the screen-edge side of it; each
-- card's offset inside it is eased by its OnUpdate (PopupLogic.cardOut). Without SetClipsChildren they show at once.
-- The mouse on a card keeps it out. "Top of the screen": the old place, near the top centre, fading out.
-- When more are due than fit: at the top (POPUP_MAX) the oldest visible one is replaced, as before. Beside the tab
-- (TAB_MAX) the oldest one that has been out MIN_OUT seconds is replaced, never a quest share or ask (they need a
-- click) and never the card under the mouse; when none may go, the new card waits its turn (at most PENDING_MAX wait).
-- Roasts (Popups.showRoast, called by the roasts module) use the same frames and work even while this module is off.
local _, ns = ...

local FEATURE = "popups"
local T = ns.Theme
local C = T.COLOR
local Widgets = ns.Widgets
local TICK, FADE = 0.5, 0.5
local FADE_STEP = 0.05 -- how often a pop-up checks its fade (seconds)
local WIDTH, HEIGHT, GAP, TOP = 270, 50, 4, -120
local ROAST_WIDTH = 360 -- roast lines are longer; the title wraps onto a second line when needed
local TAB_MAX = 3          -- cards beside the crew tab at once
local SLIDE = 0.18         -- a card slides out (and back in) this long, like the panel
local SLIDE_STEP = 0.01    -- how often a sliding card moves (seconds)
local HOLD_GRACE = 0.6     -- a card the mouse was on stays this long after the mouse leaves
local MIN_OUT = 1.5        -- beside the tab a card is out at least this long before a newer one may replace it
local PENDING_MAX = 6      -- cards waiting for a place beside the tab, at most (the oldest waiting one goes)
local ACTION = { qshare = true, qmulti = true } -- cards that need a click: never replaced beside the tab
local CLIP_W, CLIP_H = ROAST_WIDTH, TAB_MAX * HEIGHT + (TAB_MAX - 1) * GAP
local EDGE = { layer_diff = "b3261e", layer_same = "3fd34a", death = "888888", roast = "c46a00", levelup = "ffd100",
  meet = "3fa9f5", online = "33cc66", qshare = "f0c040", runaway = "ff3030", notice = "8a6cff", news = "ffd100" }
-- the cards that close themselves (they show while this module is off too, so its ticker may not run)
local OWN = { roast = true, qshare = true, qmulti = true, notice = true, news = true }
local QSHARE_SECONDS = 20 -- a quest share request stays this long (it needs a click)
local RELOG = 120 -- seconds: back online sooner than this (a /reload, a quick relog) is not news
local SECONDS = 5 -- how long a pop-up stays before it fades
local KIND_ICON = {
  layer_diff = "Interface\\Icons\\Spell_Arcane_Blink", layer_same = "Interface\\Icons\\Spell_Arcane_Blink",
  death = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01", roast = "Interface\\Icons\\Spell_Fire_Fire",
  levelup = "Interface\\Icons\\Spell_Holy_PowerInfusion", meet = "Interface\\Icons\\INV_Misc_Map_01",
  online = "Interface\\Icons\\Ability_Warrior_BattleShout", qshare = "Interface\\Icons\\Spell_ChargePositive",
  runaway = "Interface\\Icons\\Ability_Rogue_Sprint",
}
-- A pop-up's picture: TwizCrew's own icon for its kind (UI/Icons.lua), else the game texture as before (trimmed).
local function setIcon(f, name, path)
  if name and ns.Icons.set(f.icon, name, path) == "atlas" then return end
  T.setTexture(f.icon, path)
  T.setCoords(f.icon, 0.08, 0.92, 0.08, 0.92)
  f.icon:Show()
end
local LEVEL_UP_SOUND = 888 -- the game's own level-up sound (LEVELUPSOUND), when SOUNDKIT has no name for it

local logic          -- PopupLogic instance (nil while the module is off)
local ticker
local pool = {}      -- frames, created on first use, then reused
local seq = 0        -- shows counted, so "oldest" is well defined even within one tick
local quietUntil     -- set once, the first time the module is enabled in this session
local quietDone = false
-- Per friend, so the same news is not shown twice: the last layer pop-up shown ("different" / "same"), and
-- whether they were seen on our layer since the last "different" one. Forgotten when they go offline.
local announced, sameSince = {}, {}
local offlineAt = {} -- name -> when they went offline this session (a quick /reload gets no "online" pop-up)
local history = {}   -- texts of the last pop-ups shown (test hook)
local shownAt = {}   -- kind -> name -> when its pop-up was last shown (the crew tab's after-fight news leaves those out)
local clip           -- TwizCrewAlertHolder: the cards hang in it beside the tab ("From the crew tab")
local clips = false  -- it clips its children (SetClipsChildren exists): the cards slide; else they show at once
local anchorFrame    -- what the stack hangs from now (the tab, the holder, the kept-open panel; nil: the screen edge)
local placeKey       -- that placement as text, to notice a change (the panel slid out, the tab was dragged...)
local pending = {}   -- cards waiting for a place beside the tab (packed arguments of present), oldest first

local Popups = {}
ns.Popups = Popups

local function setting(key) return ns.Modules.setting(FEATURE, key) end

-- "From the crew tab" (true) or "Top of the screen" (the panel's setting; read even while the panel is off).
local function onTab() return ns.PopupLogic.mode(ns.Modules.setting("panel", "alerts")) == "tab" end
local function slideTime() return clips and SLIDE or 0 end

local function over(frame)
  if not frame or not frame.IsMouseOver then return false end
  local ok, yes = pcall(frame.IsMouseOver, frame)
  return ok and yes == true
end

local function colorName(name)
  local safe = ns.Util.safeText(tostring(name))
  local m = ns.roster and ns.roster:get(name)
  if m and type(m.class) == "string" then
    local r, g, b = T.classColor(m.class)
    return string.format("|cff%02x%02x%02x%s|r", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5),
      math.floor(b * 255 + 0.5), safe)
  end
  return safe
end

local function visibleFrames()
  local list = {}
  for _, f in ipairs(pool) do if f.tcShown then list[#list + 1] = f end end
  table.sort(list, function(a, b) return a.tcSeq < b.tcSeq end)
  return list
end

local function getClip()
  if clip then return clip end
  clip = CreateFrame("Frame", "TwizCrewAlertHolder", UIParent)
  clip:SetFrameStrata("FULLSCREEN_DIALOG")
  clip:SetSize(CLIP_W, CLIP_H)
  if clip.SetClampedToScreen then clip:SetClampedToScreen(true) end
  if clip.SetClipsChildren then clip:SetClipsChildren(true); clips = true end
  return clip
end

-- Where the stack goes now (Panel.alertPlace; without the panel's file: the left screen edge).
local function placeNow()
  local p = ns.Panel and ns.Panel.alertPlace and ns.Panel.alertPlace() or nil
  if type(p) ~= "table" then p = { how = "edge", side = "left", down = true, top = 143, bottom = 57 } end
  return p
end

local function keyOf(p)
  return table.concat({ tostring(p.how), tostring(p.side), tostring(p.down), tostring(p.frame),
    tostring(p.top), tostring(p.bottom) }, ":")
end

-- "From the crew tab": the clip hangs from the tab (or the holder, the kept-open panel, the screen edge) on the side
-- away from the screen edge; each card sits in it at its place in the stack, as far out as its slide says.
local function layoutTab(list, now)
  if #list == 0 then anchorFrame = nil; return end
  local c = getClip()
  local p = placeNow()
  local right = p.side == "right"
  local h, opp = right and "RIGHT" or "LEFT", right and "LEFT" or "RIGHT"
  local v = p.down and "TOP" or "BOTTOM"
  local key = keyOf(p)
  if key ~= placeKey then
    placeKey = key
    c:ClearAllPoints()
    if p.frame then
      c:SetPoint(v .. h, p.frame, v .. opp, 0, 0)
    else
      c:SetPoint(v .. h, UIParent, h, 0, (p.down and tonumber(p.top) or tonumber(p.bottom)) or 0)
    end
  end
  anchorFrame = p.frame
  c:Show()
  for i, f in ipairs(list) do
    if f:GetParent() ~= c then f:SetParent(c); f:SetFrameStrata("FULLSCREEN_DIALOG") end
    local out = ns.PopupLogic.cardOut(f.tcShownAt, f.tcExpires, now, slideTime())
    local x = (1 - out) * (tonumber(f:GetWidth()) or WIDTH)
    local y = (i - 1) * (HEIGHT + GAP)
    f:SetAlpha(1) -- (cards are never see-through)
    -- (no mouse while it slides: a card under the tab or a row's button must not take their clicks)
    f.tcMouse = out >= 1
    f:EnableMouse(f.tcMouse)
    f:ClearAllPoints()
    f:SetPoint(v .. h, c, v .. h, right and x or -x, p.down and -y or y)
  end
end

local function layout(now)
  now = now or ns.now()
  local list = visibleFrames()
  if onTab() then
    -- (more than fit beside the tab, after a switch from the top: the oldest go)
    while #list > TAB_MAX do
      local f = table.remove(list, 1)
      f.tcShown, f.tcPopup = false, nil
      f:Hide()
    end
    return layoutTab(list, now)
  end
  placeKey = nil
  for i, f in ipairs(list) do
    if f:GetParent() ~= UIParent then f:SetParent(UIParent); f:SetFrameStrata("FULLSCREEN_DIALOG") end
    if f.tcMouse == false then f.tcMouse = true; f:EnableMouse(true) end
    f:ClearAllPoints()
    f:SetPoint("TOP", UIParent, "TOP", 0, TOP - (i - 1) * (HEIGHT + GAP))
  end
end

local drain -- (below: a waiting card takes the freed place)
local function close(f)
  f.tcShown = false
  f.tcPopup = nil
  f:Hide()
  layout()
  drain()
end

-- The mouse is on this card (all the way out; the tab or the panel behind a sliding card does not count).
local function hovered(f)
  return rawget(f, "tcMouse") ~= false and over(f) and not over(anchorFrame)
end

local function invite(name)
  if C_PartyInfo and C_PartyInfo.InviteUnit then
    C_PartyInfo.InviteUnit(name)
  elseif type(InviteUnit) == "function" then
    InviteUnit(name)
  else
    ns.Log.add("warn", "invite: no way to invite %s in this game version", tostring(name))
  end
end

local function inGroup(name)
  return (ns.Util.plain(UnitInParty, name) or ns.Util.plain(UnitInRaid, name)) and true or false
end

-- What a click on a level-up pop-up (congratulate) or a single "online" pop-up (whisper them) does. The news line
-- slid out of the crew tab calls the same (Popups.act). A fake (test tools) is never congratulated or whispered.
local function act(kind, name)
  if type(name) ~= "string" or ns.isTestName(name) then return false end
  if kind == "levelup" then
    if ns.Roasts and ns.Roasts.canCheer then ns.Roasts.cheer(name) return true end
  elseif kind == "online" then
    return ns.Util.whisper(name)
  end
  return false
end

-- Runs on a real click only (an invite needs a hardware event); never called from a timer.
local function click(f)
  local p = f.tcPopup
  if not p then return end
  if p.kind == "layer_diff" and p.invite then
    for _, name in ipairs(p.invite) do
      if not inGroup(name) and not ns.isTestName(name) then invite(name) end -- a fake (test tools) is never invited
    end
  elseif p.kind == "notice" and type(p.onClick) == "function" then
    ns.Log.safe("popups", p.onClick)
  elseif p.kind == "runaway" and ns.BigArrow and not ns.isTestName(p.names[1]) then
    ns.BigArrow.point({ kind = "member", name = p.names[1] })
  elseif p.kind == "meet" and ns.Find and ns.Find.pointToMeet then
    ns.Find.pointToMeet()
  elseif p.kind == "qshare" and ns.Quest and ns.Quest.shareFor then
    ns.Quest.shareFor(p.names[1], p.title)
  elseif p.kind == "qmulti" and type(p.onClick) == "function" then
    ns.Log.safe("quest", p.onClick)
  elseif p.kind == "news" then -- (what the news line on the tab did)
    if (p.news == "calnote" or p.news == "calreply") and ns.Calendar then ns.Calendar.open()
    elseif p.news == "levelup" or p.news == "online" then act(p.news, p.who)
    elseif p.news == "runaway" and ns.BigArrow and type(p.who) == "string" and not ns.isTestName(p.who) then
      ns.BigArrow.point({ kind = "member", name = p.who })
    elseif ns.Recent then ns.Recent.open() end
  elseif p.kind == "levelup" or (p.kind == "online" and #p.names == 1) then
    act(p.kind, p.names[1])
  end
  close(f)
end

local function newFrame()
  local f = T.frame("Button", nil, UIParent)
  f:SetSize(WIDTH, HEIGHT)
  f:SetFrameStrata("FULLSCREEN_DIALOG")
  T.skin(f, "popup", { alpha = 0.92 }) -- the look's pop-up (UI/Skin.lua); the coloured edge stays
  f.edge = f:CreateTexture(nil, "ARTWORK")
  f.edge:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
  f.edge:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
  f.edge:SetWidth(4)
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(T.icon(28), T.icon(28))
  f.icon:SetPoint("LEFT", f, "LEFT", 10, 0)
  f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  f.title = T.ink(T.text(f, T.FONT.normal, C.text), "popTitle")
  f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 16 + T.icon(28), -8)
  f.title:SetPoint("RIGHT", f, "RIGHT", -6, 0)
  f.title:SetJustifyH("LEFT")
  f.sub = T.ink(T.text(f, T.FONT.small, C.muted), "popSub")
  f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3)
  f.sub:SetPoint("RIGHT", f, "RIGHT", -6, 0)
  f.sub:SetJustifyH("LEFT")
  Widgets.script(f, "OnClick", function(self) click(self) end, FEATURE)
  -- a click that does something the words don't say (congratulate, whisper): a tip says so (words: ns.Help)
  Widgets.addTip(f, function(self)
    local p = self.tcPopup
    if not p or type(p.names) ~= "table" or type(p.names[1]) ~= "string" or ns.isTestName(p.names[1]) then return nil end
    if p.kind == "levelup" then return (ns.Help.tip("popupLevelup")) end
    if p.kind == "online" and #p.names == 1 then return (ns.Help.tip("popupOnline")) end
  end, function(self)
    local p = self.tcPopup
    return select(2, ns.Help.tip(p and p.kind == "levelup" and "popupLevelup" or "popupOnline"))
  end, FEATURE)
  -- Only the fade (at the top) or the slide (from the tab) is smooth; showing and hiding is decided by the ticker. A
  -- roast, a share, a notice or a news card closes itself here once its time is over, so it also goes away while this
  -- module (and its ticker) is off; beside the tab every card does (no card left behind the tab to catch a click).
  -- (the raw handler only adds up the time; the safe wrapper runs once per step)
  local waited = 0
  f:SetScript("OnUpdate", function(self, elapsed)
    waited = waited + (tonumber(elapsed) or 0)
    if waited < (rawget(self, "tcMoving") and SLIDE_STEP or FADE_STEP) then return end
    waited = 0
    ns.Log.safe(FEATURE, Popups.step, self, ns.now())
  end)
  pool[#pool + 1] = f
  return f
end

-- A free frame, else a new one while under POPUP_MAX, else the oldest visible one (replaced). Beside the tab at most
-- TAB_MAX show: the oldest visible one is replaced past that.
local function freeFrame()
  for _, f in ipairs(pool) do if not f.tcShown then return f end end
  if #pool < ns.Config.POPUP_MAX then return newFrame() end
  return nil
end

local function cap() return onTab() and TAB_MAX or ns.Config.POPUP_MAX end

-- nil beside the tab when every card out must stay (a share or an ask, under the mouse, or out less than MIN_OUT).
local function takeFrame()
  local shown = visibleFrames()
  if #shown < cap() then return freeFrame() or shown[1] end
  if not onTab() then return shown[1] end
  local now = ns.now()
  for _, f in ipairs(shown) do
    local kind = f.tcPopup and f.tcPopup.kind
    if not ACTION[kind] and not hovered(f) and now - (tonumber(f.tcShownAt) or 0) >= MIN_OUT then return f end
  end
  return nil
end

-- Kept without colour codes; an escaped "||" (a "|" in a name) stays as it is.
local function remember(text)
  history[#history + 1] = (text:gsub("||", "\1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\1", "||"))
  if #history > 20 then table.remove(history, 1) end
end

-- Fills a frame and shows it: the next in the stack, sliding out from the tab (or at the top). p: what a click does.
local function present(f, p, text, sub, seconds, width, edge, iconName, iconPath)
  seq = seq + 1
  remember(text)
  local now = ns.now()
  if onTab() then getClip() end -- (it finds out whether the cards can slide)
  f.tcSeq, f.tcShown, f.tcPopup = seq, true, p
  f.tcText, f.tcSub = text, sub or false
  f.tcShownAt = now
  f.tcExpires = now + seconds + FADE
  f:SetWidth(width)
  T.color(f.edge, edge, 1)
  setIcon(f, iconName, iconPath)
  f.title:SetText(text)
  f.sub:SetText(sub or "")
  f:SetAlpha(1)
  f.tcMoving = onTab() and clips
  f:Show()
  layout(now)
  -- the tab is solid while a card is out beside it (UI/PanelTab.lua)
  if onTab() and ns.Panel and ns.Panel.wakeTab then ns.Panel.wakeTab() end
end

-- Shows a card now, or (beside the tab, with no place it may take) keeps it waiting, in order, behind the others
-- waiting. Same arguments as present without the frame.
local function offer(...)
  pending[#pending + 1] = { n = select("#", ...), ... }
  while #pending > PENDING_MAX do table.remove(pending, 1) end
  drain()
end

-- Waiting cards take the places that are free or may be taken now (after a close, and at every card's step: a card
-- may be replaced once it has been out MIN_OUT seconds).
drain = function()
  while #pending > 0 do
    local f = takeFrame()
    if not f then return end
    local a = table.remove(pending, 1)
    present(f, unpack(a, 1, a.n))
  end
end

-- Under "Frostie is online": "Level 12 Mage in Elwynn Forest"; for several friends, their names.
local function className(token)
  if type(token) ~= "string" or token == "" then return nil end
  local t = type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE[token]
  if type(t) == "string" then return t end
  return token:sub(1, 1) .. token:sub(2):lower()
end

local function onlineDetail(names)
  if #names > 2 then
    local list = {}
    for i, n in ipairs(names) do list[i] = ns.Util.safeText(tostring(n)) end
    return table.concat(list, ", ")
  end
  local m = ns.roster and ns.roster:get(names[1])
  if not m then return nil end
  local parts = {}
  if tonumber(m.level) then parts[#parts + 1] = "Level " .. math.floor(tonumber(m.level)) end
  local cls = className(m.class)
  if cls then parts[#parts + 1] = cls end
  local text = table.concat(parts, " ")
  if type(m.zone) == "string" and m.zone ~= "" then
    text = (text ~= "" and (text .. " in ") or "") .. ns.Util.safeText(m.zone)
  end
  if text == "" then return "Click to whisper them" end
  return text
end

local function show(p)
  local names = {}
  for i, n in ipairs(p.names) do names[i] = n end
  local extra = { zone = p.extra.zone and ns.Util.safeText(p.extra.zone),
    subzone = p.extra.subzone and ns.Util.safeText(p.extra.subzone),
    level = p.extra.level, maxLevel = p.extra.maxLevel }
  if p.kind == "online" then extra.detail = onlineDetail(names) end
  local text, sub = ns.PopupLogic.text(p.kind, names, extra, colorName)
  shownAt[p.kind] = shownAt[p.kind] or {}
  for _, n in ipairs(names) do if type(n) == "string" then shownAt[p.kind][n] = ns.now() end end
  offer(p, text, sub, SECONDS, WIDTH, EDGE[p.kind] or EDGE.death, ns.Icons.popup(p.kind),
    KIND_ICON[p.kind] or KIND_ICON.death)
end

local function differentNames()
  local out = {}
  if not ns.roster or not ns.Layer then return out end
  for _, name in ipairs(ns.roster:names()) do
    if ns.Layer.relationOf(name) == "different" then out[#out + 1] = name end
  end
  table.sort(out)
  return out
end

-- "Different" was already shown for them and they have not been on our layer since: nothing new to say.
local function alreadyAnnounced(name)
  return announced[name] == "different" and not sameSince[name]
end

local function relation(name)
  return ns.Layer and ns.Layer.relationOf(name) or "unknown"
end

-- Just before a layer pop-up shows: keep only the names it is still true for (their relation may have changed
-- while the pop-up waited) and that are news. Returns nil when nobody is left.
local WANT = { layer_diff = "different", layer_same = "same" }
local function stillTrue(p)
  if p.kind == "online" then -- only the ones still online
    local names = {}
    for _, name in ipairs(p.names) do
      local m = ns.roster and ns.roster:get(name)
      if m and m.online then names[#names + 1] = name end
    end
    if #names == 0 then return nil end
    return { kind = "online", names = names, extra = p.extra or {} }
  end
  local want = WANT[p.kind]
  if not want then return p end
  local names = {}
  for _, name in ipairs(p.names) do
    if relation(name) == want and not (want == "different" and alreadyAnnounced(name)) then
      names[#names + 1] = name
    end
  end
  if #names == 0 then return nil end
  for _, name in ipairs(names) do
    announced[name] = want
    if want == "different" then sameSince[name] = false end
  end
  local out = { kind = p.kind, names = names, extra = p.extra or {} }
  if p.invite then out.invite = names end
  return out
end

local function tick()
  if not logic then return end
  local now = ns.now()
  for _, f in ipairs(visibleFrames()) do
    if now >= f.tcExpires then close(f) end
  end
  local due = logic:due(now)
  if not quietDone and now >= quietUntil then
    quietDone = true
    if setting("layerDiff") then
      local summary = logic:endQuiet(differentNames())
      if summary then due[#due + 1] = summary end
    end
  end
  local shown, dings = 0, 0
  for _, p in ipairs(due) do
    p = stillTrue(p)
    if p then
      show(p)
      -- running off is silent (owner, 2026-11-08): only its flashing and the pop-up
      if p.kind == "levelup" then dings = dings + 1 elseif p.kind ~= "runaway" then shown = shown + 1 end
    end
  end
  layout()
  -- Only with Sounds on All. A ding plays only its own sound, so the two never stack.
  local loud = ns.Popups.soundOn("all")
  if shown > 0 and dings == 0 and loud and type(PlaySound) == "function" and SOUNDKIT then
    ns.Log.safe(FEATURE, PlaySound, SOUNDKIT.RAID_WARNING)
  end
  if dings > 0 and loud and type(PlaySound) == "function" then
    local kit = type(SOUNDKIT) == "table" and (SOUNDKIT.LEVELUP or SOUNDKIT.LEVEL_UP) or nil
    ns.Log.safe(FEATURE, PlaySound, kit or LEVEL_UP_SOUND)
  end
end

-- Test tools: a fake's pop-up shows only when a test button expects it (or for "My copy"), and then even in the
-- login quiet time. Returns whether to push, and whether to force it past the quiet time.
local function gate(kind, name)
  if not ns.isTestName(name) then return true, false end
  local wanted = ns.TestTools ~= nil and ns.TestTools.wants(kind, name) and true or false
  return wanted, wanted
end

local function push(kind, name, extra)
  local ok, force = gate(kind, name)
  if not ok then return end
  -- online, death and level-up pop-ups are only for people who are close, unless "Whose news I get" says everyone
  if ns.Panel and ns.Panel.noticeInScope and not ns.Panel.noticeInScope(kind, name) then return end
  -- The crew tab shows online, died, level-up and layer news instead (when that setting is on): no pop-up then.
  if ns.Panel and ns.Panel.suppressesPopup and ns.Panel.suppressesPopup(kind, name) then return end
  logic:push(kind, name, ns.now(), extra, force)
end

local function onRelation(name, old, new)
  if new == "different" and old ~= "different" then
    if setting("layerDiff") and not alreadyAnnounced(name) then push("layer_diff", name) end
  elseif new == "same" then
    local wasAway = old == "different" or announced[name] == "different"
    sameSince[name] = true
    if wasAway and setting("layerDiff") then push("layer_same", name) end
  end
end

local function onOffline(name)
  announced[name], sameSince[name] = nil, nil
  offlineAt[name] = ns.now()
  if logic then logic:cancel("online", name) end
end

-- A friend started playing (or came back after a while). Not for a quick /reload or relog.
local function onOnline(name)
  if not setting("online") then return end
  local gone = offlineAt[name]
  offlineAt[name] = nil
  if gone and ns.now() - gone < RELOG and not ns.isTestName(name) then return end -- (a test button asks for its own)
  push("online", name)
end

local function onDied(name, zone, subzone)
  if setting("death") then push("death", name, { zone = zone, subzone = subzone }) end
end

-- A friend went up one level while we both were online (Roster decides; never our own level-up).
local function onLevelUp(name, level)
  if setting("levelUp") then
    push("levelup", name, { level = level, maxLevel = ns.maxLevel() })
  end
end

local function hideAll()
  pending = {}
  for _, f in ipairs(pool) do
    f.tcShown, f.tcPopup = false, nil
    f:Hide()
  end
end

local function onEnable()
  if not quietUntil then quietUntil = ns.now() + ns.Config.LOGIN_QUIET end
  logic = ns.PopupLogic.new({ combineWindow = ns.Config.POPUP_COMBINE_WINDOW, quietUntil = quietUntil })
  ns.Bus.on(FEATURE, "LAYER_RELATION", onRelation)
  ns.Bus.on(FEATURE, "MEMBER_DIED", onDied)
  ns.Bus.on(FEATURE, "MEMBER_LEVELUP", onLevelUp)
  ns.Bus.on(FEATURE, "MEMBER_OFFLINE", onOffline)
  ns.Bus.on(FEATURE, "MEMBER_ONLINE", onOnline)
  if C_Timer and C_Timer.NewTicker then
    ticker = C_Timer.NewTicker(TICK, function() ns.Log.safe(FEATURE, tick) end)
  end
end

local function onDisable()
  if ticker and ticker.Cancel then ticker:Cancel() end
  ticker = nil
  logic = nil   -- pending pop-ups are dropped
  hideAll()
end

ns.Modules.register({
  id = FEATURE, name = "Pop-ups", tier = "module",
  info = "Small messages that slide out of the crew tab (or show at the top of the screen: Where alerts appear) when a "
    .. "friend comes online, changes layer, dies or reaches a new level. They are short and never pile up.",
  defaults = { online = true, layerDiff = true, death = true, levelUp = true, newMember = true, sounds = "shows" },
  settings = {
    { key = "online", label = "Friends coming online", kind = "toggle",
      info = "Shows a pop-up like \"Frostie is online: Level 12 Mage in Elwynn Forest\" when a friend starts "
        .. "playing. Several at once share one pop-up. Not when you log in yourself, and not when a friend just did "
        .. "a /reload. Click it to whisper them." },
    { key = "death", label = "Deaths", kind = "toggle",
      info = "Shows a pop-up with the place when a friend dies." },
    { key = "levelUp", label = "Level-ups", kind = "toggle",
      info = "Shows a pop-up like \"Frostie reached level 13!\" when a friend levels up while you are both "
        .. "online. Never for your own level-up (the game shows that), and never for levels gained while you "
        .. "were offline." },
    { key = "layerDiff", label = "Layer changes", kind = "toggle",
      info = "Shows a pop-up when a friend ends up on a different layer than you (click it to invite them), and "
        .. "another when they are back on yours." },
    { key = "newMember", label = "New guild members", kind = "toggle",
      info = "Shows a pop-up like \"Say hi to Sneakz\" when someone new joins the guild while you are online. Click "
        .. "it to say hello in guild chat. It shows even when \"Whose news I get\" is set to your party and pins, "
        .. "because someone brand new is in nobody's party or pins yet." },
    { key = "sounds", label = "Sounds", kind = "choice",
      choices = { { "off", "Off" }, { "shows", "Shows only" }, { "all", "All" } },
      info = select(2, ns.Help.tip("sounds")) },
  },
  onEnable = onEnable,
  onDisable = onDisable,
})

Popups.act = act

-- Was a pop-up of this kind about this friend shown at `since` or later?
function Popups.shownSince(kind, name, since)
  local at = shownAt[kind] and shownAt[kind][name]
  return at ~= nil and at >= (tonumber(since) or 0)
end

-- The one Sounds setting: "off", "shows" (the default: the mock laugh and the awards show) or "all" (also pop-ups,
-- level-ups and roasts). what: "show" (a mock or the awards show) or "all" (anything else). Works with pop-ups off.
function Popups.soundOn(what)
  local v = ns.Modules.setting(FEATURE, "sounds")
  if v == "all" then return true end
  if v == "off" then return false end
  return what == "show"
end

-- Shows one roast line (already safe plain text) for `seconds` plus the fade, whether or not this module is on.
-- Clicking it closes it.
function Popups.showRoast(text, seconds)
  if type(text) ~= "string" or text == "" then return end
  offer({ kind = "roast" }, text, nil, tonumber(seconds) or ns.Config.ROAST_SECONDS, ROAST_WIDTH,
    EDGE.roast, ns.Icons.popup("roast"), KIND_ICON.roast)
end

-- A friend asks you to share a quest: "<Name> asks you to share a quest", the title, click = share it. Shows whether
-- or not the pop-ups module is on (it's a direct request that needs your click), and closes itself.
function Popups.questRequest(name, title)
  if type(name) ~= "string" or type(title) ~= "string" then return end
  local text = colorName(name) .. " asks you to share a quest"
  offer({ kind = "qshare", names = { name }, title = title, extra = {} }, text,
    ns.Util.safeText(title) .. "  -  click to share it", QSHARE_SECONDS, ROAST_WIDTH, EDGE.qshare, nil, KIND_ICON.qshare)
  if ns.Modules.setting(FEATURE, "sounds") == "off" then return end -- Sounds: Off is silent
  if type(PlaySound) == "function" and type(SOUNDKIT) == "table" and SOUNDKIT.IG_QUEST_LIST_OPEN then
    pcall(PlaySound, SOUNDKIT.IG_QUEST_LIST_OPEN)
  end
end

-- A friend asks for several of my quests (Crew/QuestAsk.lua). kind "ask": "<Name> asks for 3 quests", click = say
-- yes and share the first; kind "next": "Share next quest (2 of 3)" with the quest's name, click = share it (when
-- the game wants a click for each share). Like questRequest: shows whether or not the pop-ups module is on, waits
-- QSHARE_SECONDS, then closes itself.
function Popups.questAsk(name, kind, total, index, title, onClick)
  if type(name) ~= "string" or type(onClick) ~= "function" then return end
  local n = tonumber(total) or 1
  local text, sub
  if kind == "next" then
    text = "Share next quest (" .. tostring(index) .. " of " .. n .. ")"
    sub = ns.Util.safeText(tostring(title or "")) .. " for " .. colorName(name) .. "  -  click to share it"
  else
    text = colorName(name) .. " asks for " .. (n == 1 and "1 quest" or (n .. " quests"))
    sub = n == 1 and "Click to share it" or "Click to share them, one at a time"
  end
  offer({ kind = "qmulti", names = { name }, extra = {}, onClick = onClick }, text, sub, QSHARE_SECONDS,
    ROAST_WIDTH, EDGE.qshare, nil, KIND_ICON.qshare)
  if ns.Modules.setting(FEATURE, "sounds") == "off" then return end -- Sounds: Off is silent
  if type(PlaySound) == "function" and type(SOUNDKIT) == "table" and SOUNDKIT.IG_QUEST_LIST_OPEN then
    pcall(PlaySound, SOUNDKIT.IG_QUEST_LIST_OPEN)
  end
end

-- A notice from one of our own tools (e.g. a stolen crown): icon, title, the line under it, what a
-- click does. Shows whether or not the pop-ups module is on, and closes itself after `seconds` (12).
-- atlasIcon (optional): TwizCrew's own icon for it ("crown_stolen", "new_member"); `icon` is then the fallback.
function Popups.notice(icon, title, sub, onClick, seconds, atlasIcon)
  if type(title) ~= "string" then return end
  offer({ kind = "notice", names = {}, extra = {}, onClick = onClick }, title, sub,
    tonumber(seconds) or 12, ROAST_WIDTH, EDGE.notice, atlasIcon, icon or KIND_ICON.levelup)
end

-- The tab's news as a card in "From the crew tab" mode (UI/PanelTab.lua decides): news only the tab knows (a calendar
-- note or an answer on mine, a mock or congrats aimed at me with no Mock button to answer), or news whose row the tab
-- had to drop before it showed (a fight, the panel hidden or opened, a full queue). e: the feed or news entry (its
-- line). A click does what the news line on the tab did: congratulate (a level-up), whisper (online), the calendar,
-- the big arrow (running off), else the recent activity list. Shows whether or not this module is on (the tab chose
-- to show it), and closes itself.
local NEWS_ICON = { calnote = "Interface\\Icons\\INV_Scroll_03", calreply = "Interface\\Icons\\INV_Scroll_03",
  mock = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01", congrats = "Interface\\Icons\\INV_Misc_Gift_01" }
function Popups.news(e)
  if type(e) ~= "table" or type(e.kind) ~= "string" then return end
  local text = ns.Feed and ns.Feed.coloredLine and ns.Feed.coloredLine(e) or tostring(e.line or "")
  if text == "" then return end
  offer({ kind = "news", names = {}, extra = {}, news = e.kind, who = ns.FeedLogic.keyOf(e) }, text,
    ns.PanelLogic.noticeClickText(e.kind), SECONDS, ROAST_WIDTH, EDGE.news, ns.Icons.news(e.kind),
    NEWS_ICON[e.kind] or KIND_ICON.levelup)
end

-- One step of a card (its OnUpdate, about 20 times a second, 100 while it slides). From the tab: the mouse on it keeps
-- it out (it goes HOLD_GRACE after the mouse leaves; the mouse on the tab or the panel behind a sliding card does not
-- count), it slides, and it closes when its time is over. At the top: the fade, and the cards that close themselves.
function Popups.step(self, now)
  if #pending > 0 then drain() end
  if not self.tcShown then return end
  if onTab() then
    if hovered(self) then self.tcExpires = math.max(self.tcExpires, now + HOLD_GRACE + slideTime()) end
    if now >= self.tcExpires then close(self); return end
    local _, moving = ns.PopupLogic.cardOut(self.tcShownAt, self.tcExpires, now, slideTime())
    local p = placeNow()
    if moving or rawget(self, "tcMoving") or keyOf(p) ~= placeKey then layout(now) end
    self.tcMoving = moving
    return
  end
  if self:GetParent() ~= UIParent then layout(now) end -- (just switched to "Top of the screen")
  local left = self.tcExpires - now
  local own = self.tcPopup and OWN[self.tcPopup.kind]
  if left <= 0 and own then close(self); return end
  self:SetAlpha(left >= FADE and 1 or math.max(0, left / FADE))
end

-- Is the mouse on a card beside the tab? (The panel stays out and a news row stays while it is: the cards hang from
-- them, so they must not move away under the mouse.)
function Popups.mouseOnCard()
  if not onTab() then return false end
  for _, f in ipairs(visibleFrames()) do if hovered(f) then return true end end
  return false
end

-- Is a card out beside the tab (or the panel, or the screen edge)? The tab stays solid meanwhile.
function Popups.cardsOut() return onTab() and #visibleFrames() > 0 end

-- A group member ran off (Find the crew): "<Name> is running off!", how far, click = the big arrow. Shown at the
-- next tick even in the login quiet time; needs this module on.
function Popups.runaway(name, distText)
  if not logic or type(name) ~= "string" then return end
  if ns.Panel and ns.Panel.suppressesPopup and ns.Panel.suppressesPopup("runaway", name) then return end
  logic:push("runaway", name, ns.now(), { zone = distText }, true)
end

-- A friend's meet-up (Find the crew): "<Name> wants to meet up", the place, click = the big arrow. Shown at the next
-- tick even in the login quiet time (a meet-up is worth it); needs this module on, like the other pop-ups.
function Popups.meet(name, place)
  if not logic or type(name) ~= "string" then return end
  logic:push("meet", name, ns.now(), { zone = type(place) == "string" and place or nil }, true)
end

local function plain(s)
  if not s or s == false then return nil end
  s = s:gsub("||", "\1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\1", "||")
  return s
end

-- Test hooks.
function Popups.visibleCount() return #visibleFrames() end

-- Runs every visible card's step now (the stub does not run OnUpdate by itself).
function Popups.stepForTest()
  local now = ns.now()
  for _, f in ipairs(visibleFrames()) do Popups.step(f, now) end
end

-- The visible cards, oldest first: their text, how far out (0 to 1), the frame and its first point.
function Popups.cardsForTest()
  local out, now = {}, ns.now()
  for i, f in ipairs(visibleFrames()) do
    local point, rel, relPoint, x, y = f:GetPoint(1)
    out[i] = { text = plain(f.tcText), frame = f, out = (ns.PopupLogic.cardOut(f.tcShownAt, f.tcExpires, now,
      slideTime())), point = point, rel = rel, relPoint = relPoint, x = x, y = y, expires = f.tcExpires }
  end
  return out
end

function Popups.pendingForTest() return #pending end

-- The clip frame the cards hang in beside the tab, and its first point.
function Popups.clipForTest() return clip end

function Popups.clickForTest(i)
  local f = visibleFrames()[i]
  if f then click(f) end
end

-- Texts of the last pop-ups shown (at most 20), oldest first, without colour codes.
function Popups.shownForTest() return history end

-- Visible pop-ups, oldest first, with the colour codes taken out.
function Popups.textsForTest()
  local out = {}
  for i, f in ipairs(visibleFrames()) do out[i] = { text = plain(f.tcText), subtext = plain(f.tcSub) } end
  return out
end
