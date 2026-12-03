-- Pure rules of the activity feed (module "activity"): the words of every kind of event, which events are worth
-- recording (the same quiet time and "quick /reload is not news" rules the pop-ups use), the capped list, the
-- queue of news the crew tab slides out, the missed counter, and which events print a line in chat.
-- No frames and no game calls here (Feed.lua owns those).
local _, ns = ...

local FeedLogic = {}
ns.FeedLogic = FeedLogic

FeedLogic.MAX = 50       -- entries kept (newest)
FeedLogic.WORDS_MAX = 120 -- letters of someone's words kept in a line (congrats / mock text)
FeedLogic.RELOG = 120    -- seconds: back online sooner than this is a /reload or quick relog (same as the pop-ups)

-- Kinds, in the order the settings list them.
FeedLogic.KINDS = { "online", "offline", "died", "levelup", "congrats", "mock", "roast" }
local KNOWN = {}
for _, k in ipairs(FeedLogic.KINDS) do KNOWN[k] = true end
function FeedLogic.isKind(kind) return KNOWN[kind] == true end

-- "News in my chat" (setting chatNews of module "activity"): "off", "important" (the default: these kinds) or "all"
-- (every kind, also friends coming online, going offline and roasts).
FeedLogic.CHAT_IMPORTANT = { died = true, levelup = true, congrats = true, mock = true }

---------------------------------------------------------------------------------------------------------- text
local function secret(v) return ns.Util.isSecret(v) end

-- Plain text from anything: "" for a secret value or a non-string; control characters out; at most `max` letters.
-- Not yet escaped (see safe).
function FeedLogic.clean(v, max)
  if type(v) ~= "string" or secret(v) then return "" end
  v = ns.Util.trim((v:gsub("[%z\1-\31]", " ")))
  return ns.Util.truncateUTF8(v, max or FeedLogic.WORDS_MAX)
end

-- clean + the "|" doubled (the way every shown text in the addon is made safe).
function FeedLogic.safe(v, max)
  return ns.Util.safeText(FeedLogic.clean(v, max))
end

-- Text that was already made safe by someone else (a roast line): back to plain, then cleaned again.
function FeedLogic.resafe(v, max)
  if type(v) ~= "string" then return "" end
  return FeedLogic.safe((v:gsub("||", "|")), max)
end

local function identity(name) return name end

local function quoted(words)
  if type(words) ~= "string" or words == "" then return "" end
  return ': "' .. words .. '"'
end

-- The ready-to-show line. kind: one of KINDS. who: the friend it is about (for congrats and mocks: the other
-- person; me = "you"). extra: { zone, subzone, level, words, dir = "out" | "in" | "seen", other (the friend a "seen"
-- one is about), text (roasts: the whole line) }. colorName(name) wraps a name for display (default: as it is).
function FeedLogic.line(kind, who, extra, colorName)
  colorName = colorName or identity
  extra = extra or {}
  who = type(who) == "string" and who or "?"
  if kind == "online" then
    local zone = (type(extra.zone) == "string" and extra.zone ~= "") and extra.zone or nil
    return colorName(who) .. " came online" .. (zone and (" in " .. zone) or "")
  elseif kind == "offline" then
    return colorName(who) .. " went offline"
  elseif kind == "died" then
    local zone = (type(extra.zone) == "string" and extra.zone ~= "") and extra.zone or nil
    local sub = (type(extra.subzone) == "string" and extra.subzone ~= "") and extra.subzone or nil
    local place = zone and sub and (zone .. ", " .. sub) or zone or sub
    return colorName(who) .. " died" .. (place and (" in " .. place) or "")
  elseif kind == "levelup" then
    local lv = tonumber(extra.level)
    if not lv then return colorName(who) .. " leveled up" end
    return colorName(who) .. " reached level " .. math.floor(lv)
  elseif kind == "congrats" or kind == "mock" then
    local verb = kind == "congrats" and "congratulated" or "mocked"
    local words = quoted(extra.words)
    if extra.dir == "out" then return "You " .. verb .. " " .. colorName(who) .. words end
    if extra.dir == "in" then return colorName(who) .. " " .. verb .. " you" .. words end
    local other = type(extra.other) == "string" and extra.other ~= "" and extra.other or nil
    return colorName(who) .. " " .. verb .. " " .. (other and colorName(other) or "a friend") .. words
  elseif kind == "roast" then
    return type(extra.text) == "string" and extra.text or (colorName(who) .. " got roasted")
  elseif kind == "otherlayer" then
    return colorName(who) .. " is on another layer"
  elseif kind == "samelayer" then
    return colorName(who) .. " is back on your layer"
  elseif kind == "runaway" then
    local dist = (type(extra.zone) == "string" and extra.zone ~= "") and (" (" .. extra.zone .. ")") or ""
    return colorName(who) .. " is running off" .. dist
  elseif kind == "calnote" then
    return "New calendar note from " .. colorName(who)
  elseif kind == "calreply" then
    return colorName(who) .. " answered your calendar note"
  elseif kind == "fight" then
    return (tonumber(extra.count) or 0) .. " things happened in that fight"
  end
  return colorName(who)
end

-- The short form of a piece of news for the after-fight summary ("Frostie died", "Irek reached 28").
function FeedLogic.shortLine(e, colorName)
  colorName = colorName or identity
  local who = colorName(type(e.who) == "string" and e.who or "?")
  local k = e.kind
  if k == "died" then return who .. " died" end
  if k == "levelup" then
    local lv = tonumber(e.level)
    return lv and (who .. " reached " .. math.floor(lv)) or (who .. " leveled up")
  end
  if k == "online" then return who .. " came online" end
  if k == "mock" then return who .. " mocked you" end
  if k == "congrats" then return who .. " congratulated you" end
  if k == "otherlayer" then return who .. " changed layer" end
  if k == "samelayer" then return who .. " is back on your layer" end
  if k == "runaway" then return who .. " ran off" end
  if k == "calnote" then return "Calendar note from " .. who end
  if k == "calreply" then return who .. " answered your note" end
  return who
end

-- One saved / shown entry from the facts of an event. Everything in it is plain text or a number (it is saved).
-- at: wall-clock seconds. class: the friend's class token when known.
function FeedLogic.entry(kind, who, extra, at, class)
  if not KNOWN[kind] then return nil end
  extra = extra or {}
  local e = {
    kind = kind, who = FeedLogic.safe(who, 40), at = tonumber(at) or 0, dir = extra.dir,
    zone = extra.zone and FeedLogic.safe(extra.zone, 60) or nil,
    subzone = extra.subzone and FeedLogic.safe(extra.subzone, 60) or nil,
    level = tonumber(extra.level), words = extra.words and FeedLogic.safe(extra.words) or nil,
    other = extra.other and FeedLogic.safe(extra.other, 40) or nil,
    text = extra.text and FeedLogic.resafe(extra.text, 200) or nil,
    class = type(class) == "string" and class ~= "" and FeedLogic.clean(class, 20) or nil,
  }
  if e.dir ~= "out" and e.dir ~= "in" and e.dir ~= "seen" then e.dir = nil end
  e.line = FeedLogic.line(kind, e.who, e)
  return e
end

-- News only the crew tab shows (never recorded in the list, never in chat): a layer change, a group member running
-- off, a new calendar note or an answer on mine. Same shape as an entry. extra.zone: the distance of a run-off.
local NEWS_ONLY = { otherlayer = true, samelayer = true, runaway = true, calnote = true, calreply = true }
FeedLogic.NEWS_ONLY = NEWS_ONLY
function FeedLogic.newsEntry(kind, who, extra, at, class)
  if not NEWS_ONLY[kind] then return nil end
  extra = extra or {}
  local e = { kind = kind, who = FeedLogic.safe(who, 40), at = tonumber(at) or 0,
    zone = extra.zone and FeedLogic.safe(extra.zone, 60) or nil,
    class = type(class) == "string" and class ~= "" and FeedLogic.clean(class, 20) or nil, news = true }
  e.line = FeedLogic.line(kind, e.who, e)
  return e
end

-- The entry's line with the names coloured (for the tab's news line and chat).
function FeedLogic.coloredLine(e, colorName)
  return FeedLogic.line(e.kind, e.who, e, colorName)
end

-- Words for "when": a relative time, a bit older = "5m ago".
function FeedLogic.ago(at, nowWall)
  at, nowWall = tonumber(at), tonumber(nowWall)
  if not at or not nowWall then return "" end
  return ns.Util.ago(math.max(0, nowWall - at))
end

---------------------------------------------------------------------------------------------------------- list
-- Newest entries are last in the saved array. add() keeps the newest MAX. Returns the entry.
function FeedLogic.add(list, e)
  list[#list + 1] = e
  local extra = #list - FeedLogic.MAX
  if extra > 0 then
    for i = 1, #list - extra do list[i] = list[i + extra] end
    for i = #list, #list - extra + 1, -1 do list[i] = nil end
  end
  return e
end

-- Newest first, as a new array.
function FeedLogic.newestFirst(list)
  local out = {}
  for i = #list, 1, -1 do out[#out + 1] = list[i] end
  return out
end

-- Saved data from an old or broken file: only well-formed entries stay, at most MAX of them.
function FeedLogic.repair(list)
  if type(list) ~= "table" then return {} end
  local kept = {}
  for i = 1, table.maxn(list) do
    local e = list[i]
    if type(e) == "table" and KNOWN[e.kind] and type(e.line) == "string" and tonumber(e.at) and type(e.who) == "string" then
      kept[#kept + 1] = e
    end
  end
  for k in pairs(list) do list[k] = nil end
  for _, e in ipairs(kept) do FeedLogic.add(list, e) end
  return list
end

---------------------------------------------------------------------------------------------------------- gate
-- Which events are recorded: the same rules the pop-ups use. Quiet time after login (online, offline, died,
-- level-up are dropped), and a friend back online within RELOG s of going offline is a /reload, not news.
-- A test tools' fake ("(test)") counts only when a test button expects it, and then past both rules.
local Gate = {}
Gate.__index = Gate

function FeedLogic.newGate(quietUntil)
  return setmetatable({ quietUntil = tonumber(quietUntil) or 0, offlineAt = {} }, Gate)
end

local QUIET_KINDS = { online = true, offline = true, died = true, levelup = true }

function Gate:noteOffline(name, now) self.offlineAt[name] = now end

-- Would allow() say yes? (Changes nothing.)
function Gate:wouldAllow(kind, name, now, testWanted)
  if testWanted ~= nil then return testWanted == true end
  if QUIET_KINDS[kind] and now < self.quietUntil then return false end
  if kind == "online" then
    local gone = self.offlineAt[name]
    if gone and now - gone < FeedLogic.RELOG then return false end
  end
  return true
end

-- testWanted: nil = a real friend; true / false = a fake, and whether a test button expects this event.
function Gate:allow(kind, name, now, testWanted)
  if testWanted ~= nil then
    if kind == "online" then self.offlineAt[name] = nil end
    return testWanted == true
  end
  if kind == "online" then
    local gone = self.offlineAt[name]
    self.offlineAt[name] = nil
    if now < self.quietUntil then return false end
    if gone and now - gone < FeedLogic.RELOG then return false end
    return true
  end
  if QUIET_KINDS[kind] and now < self.quietUntil then return false end
  return true
end

---------------------------------------------------------------------------------------------------------- chat
-- Does this kind print a line in chat? settings: the activity module's settings. An unknown chatNews counts as
-- "important" (the default).
function FeedLogic.chatWanted(settings, kind)
  settings = settings or {}
  if not KNOWN[kind] then return false end
  local level = settings.chatNews
  if level == "off" then return false end
  if level == "all" then return true end
  return FeedLogic.CHAT_IMPORTANT[kind] == true
end

-- "TwizCrew: " then the coloured line. The prefix colour is a plain hex like "ffd100".
function FeedLogic.chatText(e, colorName, prefixHex)
  local prefix = prefixHex and ("|cff" .. prefixHex .. "TwizCrew:|r ") or "TwizCrew: "
  return prefix .. FeedLogic.coloredLine(e, colorName)
end

---------------------------------------------------------------------------------------------------------- scope
-- Notices about other people coming online, going offline, dying and leveling up (kind names of the feed and of the
-- pop-ups) are only for people who are close (my party, pinned) unless the player chose "everyone in the guild".
-- Mocks, congrats, roasts and the other pop-ups are not scoped.
local SCOPED = { online = true, offline = true, died = true, death = true, levelup = true }
function FeedLogic.inScope(kind, scope, close)
  if not SCOPED[kind] then return true end
  return scope == "guild" or close == true
end

-- The member key an entry is about: its `who` is escaped for display ("||" for "|").
function FeedLogic.keyOf(e)
  return (tostring(type(e) == "table" and e.who or ""):gsub("||", "|"))
end

---------------------------------------------------------------------------------------------------------- tab news
-- The recorded events the crew tab slides out: online, died, level-up, and congrats / mocks that came to ME (plus the
-- news-only kinds above, which the panel makes itself).
function FeedLogic.isNoticeKind(e)
  if type(e) ~= "table" then return false end
  local k = e.kind
  if k == "online" or k == "died" or k == "levelup" or NEWS_ONLY[k] then return true end
  return (k == "congrats" or k == "mock") and e.dir == "in"
end

-- Is the pop-up of this kind (the pop-ups module's own names) replaced by the crew tab right now? Only in "From the
-- crew tab" mode, and only for news the player can react to (a level-up with Congrats, a death with Mock): that news
-- slides out as the friend's row with its button instead (in a fight: after it), so it gets no card.
-- ctx: { tab ("Where alerts appear" is "From the crew tab"), tucked (the panel is tucked into its tab, not kept open),
-- tabShown (the tab is on screen and the whole panel is not out), takes (the tab will have this news: the activity
-- feed records it), reactable (its row would show a button, PanelLogic.newsReactable) }.
local POPUP_FEED = { online = "online", death = "died", levelup = "levelup" }
function FeedLogic.suppressesPopup(popupKind, ctx)
  ctx = ctx or {}
  if not POPUP_FEED[popupKind] then return false end
  return ctx.tab == true and ctx.tucked == true and ctx.tabShown == true and ctx.takes == true
    and ctx.reactable == true
end
FeedLogic.POPUP_FEED = POPUP_FEED

-- How a piece of the tab's news is shown (2026-12-03, "Alerts come out of the crew tab"). ctx: { tab ("From the crew
-- tab" mode), reactable (its row would show a button), popups (the pop-ups module is on) }.
-- "row": it slides out as the friend's row (always in "Top of the screen" mode, as before; in tab mode only news to
-- react to, or running off while the pop-ups module is off, which would show nothing else); "popup": the pop-ups
-- module shows its card (online, died, levelled up, layer changes, running off), so the tab shows nothing; "card": the
-- tab asks for a card itself (news no pop-up covers: a calendar note or answer, a mock or congrats aimed at me with no
-- Mock button).
local HAS_POPUP = { online = true, died = true, levelup = true, otherlayer = true, samelayer = true, runaway = true }
function FeedLogic.newsRoute(kind, ctx)
  ctx = ctx or {}
  if not ctx.tab or ctx.reactable then return "row" end
  if HAS_POPUP[kind] then return ctx.popups and "popup" or "row" end
  return "card"
end

-- The red number's tooltip: the last things missed in short form, newest first, at most `max`, then "+N more" for
-- the rest of `total`. list: the missed news, oldest first. short(e): the short line (FeedLogic.shortLine).
function FeedLogic.missedLines(list, total, max, short)
  list = type(list) == "table" and list or {}
  short = short or FeedLogic.shortLine
  max = tonumber(max) or 5
  local out = {}
  for i = #list, 1, -1 do
    if #out >= max then break end
    if type(list[i]) == "table" then out[#out + 1] = short(list[i]) end
  end
  local more = math.max(#list, tonumber(total) or 0) - #out
  if more > 0 then out[#out + 1] = "+" .. more .. " more" end
  return out
end

-- After a fight: what slides out of the crew tab for the news that came during it (in a fight it is only counted).
-- items: that news, oldest first, each with inScope (false: left out), popup (true: a pop-up already showed it in the
-- fight, left out) and reactable (its row would show a button). ctx: { inCombat (a new fight started before the
-- wait was over), sinceLogin (seconds) }.
-- Returns "wait" (keep the items for the end of the new fight), "none", or "push" and the entry to slide out: the one
-- piece of news as it is, or a summary (kind "fight": count, items, `summary` = up to two short lines and "+N more",
-- and `show` = the first item with a button, whose row is then shown with the count in the title line).
local DOT = "\194\183"
function FeedLogic.afterFight(items, ctx)
  ctx = ctx or {}
  if ctx.inCombat then return "wait" end
  if (tonumber(ctx.sinceLogin) or 0) < 3 then return "none" end
  local kept, show = {}, nil
  for _, e in ipairs(items or {}) do
    if type(e) == "table" and e.inScope ~= false and not e.popup then
      kept[#kept + 1] = e
      if e.reactable and not show then show = e end
    end
  end
  if #kept == 0 then return "none" end
  if #kept == 1 then return "push", kept[1] end
  local shorts = {}
  for i = 1, math.min(2, #kept) do shorts[i] = FeedLogic.shortLine(kept[i]) end
  local summary = table.concat(shorts, " " .. DOT .. " ") .. (#kept > 2 and (" +" .. (#kept - 2) .. " more") or "")
  local e = { kind = "fight", news = true, count = #kept, items = kept, show = show, summary = summary,
    who = show and show.who or "", class = show and show.class or nil, dir = show and show.dir or nil,
    at = kept[#kept].at }
  e.line = FeedLogic.line("fight", e.who, e)
  return "push", e
end

-- The news queue of the crew tab and its "missed" counter (with the last MISSED_KEEP missed entries, for the red
-- number's tooltip).
-- opts: seconds (a piece of news stays), short (it stays only this long when several wait behind it), max (waiting at
-- most; the oldest waiting one is dropped past that), lengths (optional fn(entry) -> len, busyLen: that entry's own
-- times, asked when it starts showing), onDrop (optional fn(entry): told about a waiting entry dropped that way).
local Bar = {}
Bar.__index = Bar

function FeedLogic.newBar(opts)
  opts = opts or {}
  return setmetatable({
    seconds = opts.seconds or 6, short = opts.short or 3, max = opts.max or 8, lengths = opts.lengths,
    onDrop = opts.onDrop,
    queue = {}, active = nil, missed = 0, missedList = {},
  }, Bar)
end

local function start(self, entry, now)
  local len, busy = self.seconds, math.min(self.seconds, self.short)
  if self.lengths then
    local l, b = self.lengths(entry)
    if tonumber(l) then len = tonumber(l); busy = tonumber(b) or math.min(len, self.short) end
  end
  self.active = { entry = entry, from = now, flashFrom = now, len = len, busy = busy }
end

function Bar:endsAt()
  local a = self.active
  if not a then return nil end
  return a.from + (#self.queue >= 2 and a.busy or a.len)
end

-- The mouse just left the slid-out news it was holding: it goes `seconds` from now.
function Bar:endAfter(now, seconds)
  local a = self.active
  if not a then return end
  a.from = a.from + ((tonumber(now) or 0) + (tonumber(seconds) or 0) - self:endsAt())
end

-- Is a waiting or shown entry of this kind already there? (A sync that brings many calendar notes says it once.)
function Bar:has(kind)
  if self.active and self.active.entry.kind == kind then return true end
  for _, e in ipairs(self.queue) do if e.kind == kind then return true end end
  return false
end

-- A new piece of news: shows at once when the queue is free, else waits its turn. Returns whether it started now, and the
-- waiting one that took over (if any) while the queue caught up with the clock first.
function Bar:push(entry, now)
  local took, moved = self:tick(now)
  local promoted = moved and took or nil
  if not self.active then
    start(self, entry, now)
    return true, promoted
  end
  self.queue[#self.queue + 1] = entry
  while #self.queue > self.max do
    local gone = table.remove(self.queue, 1)
    if self.onDrop then self.onDrop(gone) end
  end
  return false, promoted
end

-- Holds the shown notice for `seconds` (the mouse is on the peeked row): its time does not run out meanwhile.
function Bar:delay(seconds)
  if self.active then self.active.from = self.active.from + (tonumber(seconds) or 0) end
end

-- Moves on when the shown notice has had its time. Returns the notice now shown (an entry) or nil, and whether it
-- changed since the last call.
function Bar:tick(now)
  local changed = false
  while self.active and now >= self:endsAt() do
    changed = true
    local endAt = self:endsAt()
    local nextEntry = table.remove(self.queue, 1)
    -- the next one starts when the last one ended, not later (a late tick must not stretch the queue)
    if nextEntry then start(self, nextEntry, endAt) else self.active = nil end
  end
  return self.active and self.active.entry or nil, changed
end

-- A click on the shown notice: it is done with; the next one (if any) starts now. Returns the one shown now (or nil).
function Bar:dismiss(now)
  if not self.active then return nil end
  local nextEntry = table.remove(self.queue, 1)
  if nextEntry then start(self, nextEntry, now) else self.active = nil end
  return self.active and self.active.entry or nil
end

function Bar:current() return self.active and self.active.entry or nil end
function Bar:waiting() return #self.queue end
function Bar:flashAge(now) return self.active and (now - self.active.flashFrom) or nil end
local MISSED_KEEP = 20
-- One more missed; `e` (optional) is the news, kept (newest last, at most MISSED_KEEP) for the red number's tooltip.
function Bar:addMissed(e)
  self.missed = self.missed + 1
  if type(e) == "table" then
    self.missedList[#self.missedList + 1] = e
    if #self.missedList > MISSED_KEEP then table.remove(self.missedList, 1) end
  end
end
function Bar:clearMissed() self.missed, self.missedList = 0, {} end
function Bar:clear() self.queue, self.active = {}, nil end
