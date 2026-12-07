-- Sending a macro to a guild mate (the Send button in the Macro maker, UI/MacroWindow.lua) and receiving one.
--   MAC = one part of a macro: t (who it is for), k (the send's stamp), p (this part's number), n (how many parts),
--         m (the macro's name, in part 1 only), b (this part of the text, with "%" and line ends written as %25, %0A).
-- The text is cut into parts that each fit one addon message (Comm/Codec.lua, MAX_MESSAGE), whispered to that friend.
-- Older copies drop the unknown type (Codec.decode: "unknown type"), so nothing changes for them.
-- Sending: at most one macro per SEND_GAP seconds to the same friend. Receiving: only from a guild mate TwizCrew
-- already trusts (Comm drops anyone outside the guild; here also anyone not on the crew roster); while the Macro
-- maker and "Let guild mates send me macros" are on; at most RECV_MAX macros per RECV_WINDOW seconds from one sender
-- (more are ignored); parts missing after PART_WAIT seconds are dropped; the joined text is cut to 255 bytes and the
-- name to 16 letters, control characters taken out. A finished macro waits in the inbox (this session only) with a
-- pop-up "<Name> sent you a macro: <name>. Click to look."; nothing is made until the player clicks "Add it".
local _, ns = ...

local MacroShare = {}
ns.MacroShare = MacroShare

local FEATURE = "macros"
local TYPE = "MAC"
local SEND_GAP = 5
local RECV_MAX, RECV_WINDOW = 3, 60
local PART_WAIT = 30
local MAX_PARTS = 12
local INBOX_MAX = 5
local CARD_SECONDS = 20
MacroShare.SEND_GAP, MacroShare.RECV_MAX, MacroShare.RECV_WINDOW = SEND_GAP, RECV_MAX, RECV_WINDOW
MacroShare.PART_WAIT, MacroShare.MAX_PARTS = PART_WAIT, MAX_PARTS

local L = ns.MacroLogic
local lastSent = {}   -- friend -> when I last sent them a macro
local building = {}   -- sender .. "\0" .. stamp -> { from, key, n, parts, name, at }
local starts = {}     -- sender -> { times a macro from them began, in the last RECV_WINDOW }
local finished = {}   -- sender .. "\0" .. stamp -> when it was finished (a second copy is ignored)
local inbox = {}      -- { { id, from, name, body, at }, ... } oldest first
local nextId, stamps = 0, 0
local ticker

local function safe(s) return ns.Util.safeText(tostring(s or "")) end

---------------------------------------------------------------------------------------------------- the text
-- "%" and line ends written so the text fits one line (the codec escapes its own separators on top).
local function packText(s)
  return (s:gsub("%%", "%%25"):gsub("\n", "%%0A"))
end
local UNPACK = { ["0A"] = "\n", ["25"] = "%" }
local function unpackText(s)
  return (s:gsub("%%(%x%x)", UNPACK)) -- (one pass; an unknown %XY stays as it is)
end
MacroShare.packText, MacroShare.unpackText = packText, unpackText

-- The packed text as pieces that are never cut: a %XX or one whole letter each.
local function units(packed)
  local out, i, n = {}, 1, #packed
  while i <= n do
    local c = packed:sub(i, i)
    local len = 1
    if c == "%" then len = 3
    else
      local b = c:byte()
      if b >= 240 then len = 4 elseif b >= 224 then len = 3 elseif b >= 192 then len = 2 end
    end
    out[#out + 1] = packed:sub(i, i + len - 1)
    i = i + len
  end
  return out
end

-- Cuts to at most `max` bytes, never in the middle of a letter.
local function cutBytes(s, max)
  if #s <= max then return s end
  s = s:sub(1, max)
  local i = #s
  while i > 0 do
    local b = s:byte(i)
    if b < 128 then break end
    if b >= 192 then -- the start of a letter: is it whole?
      local len = b >= 240 and 4 or b >= 224 and 3 or 2
      if #s - i + 1 < len then s = s:sub(1, i - 1) end
      break
    end
    i = i - 1
  end
  return s
end
MacroShare.cutBytes = cutBytes

-- Control characters out (line ends stay in a text, not in a name).
local function clean(s, keepLines)
  s = tostring(s or ""):gsub("\r\n", "\n"):gsub("\r", "\n")
  if keepLines then return (s:gsub("[%z\1-\9\11-\31\127]", "")) end
  return (s:gsub("[%z\1-\31\127]", ""))
end

-- The fields of every part of one macro, each fitting one message. nil when it would take more than MAX_PARTS.
function MacroShare.parts(toWire, key, name, body)
  local max = ns.Config.MAX_MESSAGE
  local header = #(ns.Config.PROTOCOL .. "^" .. TYPE .. "^")
  local pieces = units(packText(body))
  local out, i = {}, 1
  repeat
    local fields = { t = toWire, k = key, p = "99", n = "99" } -- (two digits for the room count)
    if #out == 0 then fields.m = name end
    local used = header
    for k, v in pairs(fields) do used = used + ns.Codec.size(k) + 1 + ns.Codec.size(v) + 1 end
    local room = max - used - #"b="
    local chunk, size = {}, 0
    while i <= #pieces do
      local cost = ns.Codec.size(pieces[i])
      if size + cost > room then break end
      chunk[#chunk + 1] = pieces[i]
      size = size + cost
      i = i + 1
    end
    if #chunk == 0 and i <= #pieces then return nil end -- (nothing fits: a name far too long)
    fields.b = table.concat(chunk)
    out[#out + 1] = fields
    if #out > MAX_PARTS then return nil end
  until i > #pieces
  for p, f in ipairs(out) do f.p, f.n = tostring(p), tostring(#out) end
  return out
end

---------------------------------------------------------------------------------------------------------- sending
-- The guild mates I can send to now: online, on the crew roster (they have TwizCrew), A-Z, me and test fakes left out.
function MacroShare.friends()
  local out = {}
  local r = ns.roster
  if not r or type(r.byName) ~= "table" then return out end
  for name in pairs(r.byName) do
    local m = r:get(name)
    if m and m.online and not ns.isMe(name) and not ns.isTestName(name) then out[#out + 1] = name end
  end
  table.sort(out, function(a, b) return a:lower() < b:lower() end)
  return out
end

-- Sends one macro (name, text) to a guild mate. Returns true | false, the line to show.
function MacroShare.send(friend, name, body)
  if type(friend) ~= "string" or friend == "" then return false, "Pick who to send it to." end
  if type(name) ~= "string" or name == "" or type(body) ~= "string" then return false, "Nothing to send." end
  if #body > L.MAX_BODY then return false, "That macro is too long to send." end
  local m = ns.roster and ns.roster:get(friend)
  if not m or not m.online then return false, safe(friend) .. " is not online with TwizCrew." end
  local now = ns.now()
  if lastSent[friend] and now - lastSent[friend] < SEND_GAP and now >= lastSent[friend] then
    return false, "You just sent " .. safe(friend) .. " a macro. Wait a few seconds."
  end
  stamps = stamps + 1
  local key = (math.floor(now) % 100000) .. "x" .. stamps
  local parts = MacroShare.parts(ns.wireName(friend), key, ns.Util.truncateUTF8(name, L.MAX_NAME), body)
  if not parts then return false, "That macro can't be sent (too long)." end
  -- a whisper to them; in my group, the group message when the guild list can't whisper them
  local function out(fields)
    if ns.Comm.sendTo(friend, TYPE, fields) then return true end
    return ns.Comm.sendGroup(TYPE, fields)
  end
  for _, fields in ipairs(parts) do
    if not out(fields) then return false, "Can't reach " .. safe(friend) .. " right now. Try again in a moment." end
  end
  lastSent[friend] = now
  ns.Log.add("info", "macro %s sent to %s in %d parts", name, friend, #parts)
  return true
end

-------------------------------------------------------------------------------------------------------- receiving
local function receiving()
  return ns.Modules.isEnabled(FEATURE) and ns.Modules.setting(FEATURE, "receive") ~= false
end

local function startTicker()
  if ticker or not (C_Timer and C_Timer.NewTicker) then return end
  ticker = C_Timer.NewTicker(5, function() ns.Log.safe(FEATURE, MacroShare.tick) end)
end

-- One more macro from this sender begins: false when they sent RECV_MAX in the last RECV_WINDOW seconds.
local function allowStart(sender, now)
  local list, kept = starts[sender] or {}, {}
  for _, at in ipairs(list) do if now - at < RECV_WINDOW and now >= at then kept[#kept + 1] = at end end
  starts[sender] = kept
  if #kept >= RECV_MAX then return false end
  kept[#kept + 1] = now
  return true
end

-- The game's text codes ("|cff..", "|r", "|T..|t" pictures, "|H..|h" links, "|n", "|A..|a", "|K..|k") taken out of a
-- friend's text (a link keeps its words), then any "|" left: a received macro never carries one (a real "|" in a
-- macro is rare; it is the price of never showing or running someone's codes).
local function noCodes(s)
  s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|K.-|k", "")
    :gsub("|H.-|h(.-)|h", "%1"):gsub("|n", " ")
  return (s:gsub("|", ""))
end
MacroShare.noCodes = noCodes

local function deliver(a)
  local body = cutBytes(noCodes(clean(unpackText(table.concat(a.parts)), true)), L.MAX_BODY)
  local name = ns.Util.trim(noCodes(clean(unpackText(a.name or ""))))
  name = ns.Util.truncateUTF8(name, L.MAX_NAME)
  if name == "" then name = "From " .. ns.Util.truncateUTF8(a.from, L.MAX_NAME - 5) end
  nextId = nextId + 1
  local item = { id = nextId, from = a.from, name = name, body = body, at = ns.now() }
  inbox[#inbox + 1] = item
  while #inbox > INBOX_MAX do table.remove(inbox, 1) end
  ns.Log.add("info", "macro %s received from %s", name, a.from)
  if ns.Popups and ns.Popups.notice then
    ns.Popups.notice("Interface\\Icons\\INV_Misc_Note_01", safe(a.from) .. " sent you a macro: " .. safe(name) .. ".",
      "Click to look.", function()
        if ns.MacroWindow and ns.MacroWindow.openIncoming then ns.MacroWindow.openIncoming(item.id) end
      end, CARD_SECONDS)
  end
  if ns.MacroWindow and ns.MacroWindow.refresh then ns.MacroWindow.refresh() end
  return item
end

local function onPart(sender, f)
  if type(sender) ~= "string" or type(f) ~= "table" then return end
  if not ns.wireIsMe(f.t) or ns.isMe(sender) then return end
  if not (ns.roster and ns.roster:get(sender)) then return end -- crew only
  if not receiving() then return end
  if type(f.k) ~= "string" or f.k == "" or #f.k > 16 then return end
  local p, n = tonumber(f.p), tonumber(f.n)
  if not p or not n or p < 1 or n < 1 or n > MAX_PARTS or p > n or p ~= math.floor(p) or n ~= math.floor(n) then
    return
  end
  if type(f.b) ~= "string" or #f.b > ns.Config.MAX_MESSAGE then return end
  local key = sender .. "\0" .. f.k
  local now = ns.now()
  if finished[key] then return end -- (a second copy of one already here)
  local a = building[key]
  if not a then
    if not allowStart(sender, now) then
      ns.Log.count("macro from a busy sender ignored")
      return
    end
    a = { from = sender, key = f.k, n = n, parts = {}, have = 0, at = now }
    building[key] = a
    startTicker()
  end
  if a.n ~= n then building[key] = nil; return end -- (parts that don't agree: dropped)
  if a.parts[p] == nil then a.have = a.have + 1 end
  a.parts[p] = f.b
  if p == 1 and type(f.m) == "string" then a.name = f.m end
  if a.have < a.n then return end
  building[key] = nil
  finished[key] = now
  deliver(a)
end

-- Unfinished macros older than PART_WAIT go; old "finished" marks too.
function MacroShare.tick()
  local now = ns.now()
  for key, a in pairs(building) do
    if now - a.at > PART_WAIT or now < a.at then building[key] = nil end
  end
  for key, at in pairs(finished) do
    if now - at > RECV_WINDOW or now < at then finished[key] = nil end
  end
  if next(building) == nil and next(finished) == nil and ticker then
    ticker:Cancel()
    ticker = nil
  end
end

-- The inbox, oldest first (the window lists it); one item by id; dropping one ("No thanks", or added).
function MacroShare.inbox() return inbox end
function MacroShare.get(id)
  for _, item in ipairs(inbox) do if item.id == id then return item end end
end
function MacroShare.drop(id)
  for i, item in ipairs(inbox) do
    if item.id == id then table.remove(inbox, i); return true end
  end
  return false
end

ns.Comm.on(TYPE, function(sender, fields) ns.Log.safe(FEATURE, onPart, sender, fields) end)

-- Test hooks.
function MacroShare.buildingForTest() return building end
function MacroShare.resetForTest() lastSent, building, starts, finished, inbox = {}, {}, {}, {}, {} end
