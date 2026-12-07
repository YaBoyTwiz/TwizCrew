-- Macro maker, the pure part (no game calls: tests load it on its own). A macro "spec" is a plain table (saved in
-- TwizCrewDB by Tools/Macros.lua); from it come the macro's text, a plain-English explanation and its problems.
-- Pasted text is cleaned here, and a macro's text is read back into a spec (best effort, never lossy).
--
-- spec = { name, scope = "char" (default) | "account", tooltip = "auto" (default: a bare #showtooltip) | "text"
--   (#showtooltip <tooltipText>) | "none", tooltipText, lines = { line, ... }, recipe, values (Tools/MacroRecipes.lua) }
-- line kinds:
--   { kind = "cast", use = true|nil (/use instead of /cast), rules = { rule, ... } }
--       rule = { unit = UNITS id | nil (the normal way), conds = { cond, ... }, spell = "Frostbolt", rank = 3 | nil }
--       Following rules that cast the same spell share one name: /cast [rule][rule] Spell A; [rule] Spell B; Spell C
--       (a lone rule with no "who" and no conditions is written without brackets).
--   { kind = "castsequence", reset = { "target", "combat", "12", "shift", ... }, spells = { "Rake", "Claw" } }
--   { kind = one of SIMPLE (focus, clearfocus, target, assist, petattack, petfollow, stopcasting, startattack,
--     stopattack, cancelform, dismount, stopmacro), rules = { rule without spell, ... }, arg = text | nil }
--   { kind = "raw", text = "..." }   ("my own text": written exactly as typed)
--   cond = { id = CONDITIONS id, no = true|nil ("is not"), arg = "3" | "shift" | ... | nil, word = "form"|nil }
local _, ns = ...

local L = {}
ns.MacroLogic = L

L.MAX_BODY = 255       -- the game's limit for a macro's text (bytes)
L.MAX_NAME = 16        -- the game's limit for a macro's name (letters)
L.ICON = "INV_Misc_QuestionMark" -- the icon that follows #showtooltip

----------------------------------------------------------------------------------------------------------- tables
-- Who a rule is about. Adding one is one row.
L.UNITS = {
  { id = "target", label = "My target", phrase = "your target" },
  { id = "mouseover", label = "Under my mouse", phrase = "the one under your mouse" },
  { id = "focus", label = "My focus", phrase = "your focus" },
  { id = "targettarget", label = "My target's target", phrase = "your target's target" },
  { id = "player", label = "Me", phrase = "yourself" },
  { id = "pet", label = "My pet", phrase = "your pet" },
  { id = "pettarget", label = "My pet's target", phrase = "your pet's target" },
  { id = "focustarget", label = "My focus's target", phrase = "your focus's target" },
}
L.NORMAL_LABEL = "The normal way"
local UNIT = {}
for _, u in ipairs(L.UNITS) do UNIT[u.id] = u end
L.UNIT = UNIT

-- The keys "mod" can name.
L.KEYS = { { id = "shift", label = "Shift" }, { id = "ctrl", label = "Ctrl" }, { id = "alt", label = "Alt" } }
local KEY = {}
for _, k in ipairs(L.KEYS) do KEY[k.id] = k.label end

-- Item types for "wearing" (worn:<type>), the game's own words.
L.ITEM_TYPES = { "Shields", "Daggers", "One-Handed Swords", "Two-Handed Swords", "One-Handed Maces",
  "Two-Handed Maces", "One-Handed Axes", "Two-Handed Axes", "Staves", "Polearms", "Fist Weapons", "Bows", "Guns",
  "Crossbows", "Wands", "Thrown", "Fishing Poles" }

-- Conditions. unit = true: about the rule's "who" (else about you). arg: "form" (a form number), "key" (shift, ctrl,
-- alt), "text" (an item type); optional = the word also works alone. fixed: the word always carries this arg
-- (group:raid, btn:2). label / notLabel: the menu's words; is / isnot: the explanation's words (%s = the arg's words).
-- Every condition has an "is not" (the game takes "no" before any of them). Adding one is one row.
L.CONDITIONS = {
  { id = "harm", word = "harm", unit = true, label = "is an enemy", notLabel = "is not an enemy",
    is = "an enemy", isnot = "not an enemy" },
  { id = "help", word = "help", unit = true, label = "is friendly", notLabel = "is not friendly",
    is = "friendly", isnot = "not friendly" },
  { id = "dead", word = "dead", unit = true, label = "is dead", notLabel = "is alive", is = "dead", isnot = "alive" },
  { id = "exists", word = "exists", unit = true, label = "is there", notLabel = "is not there",
    is = "there", isnot = "not there" },
  { id = "combat", word = "combat", label = "I'm in a fight", notLabel = "I'm not in a fight",
    is = "you are in a fight", isnot = "you are not in a fight" },
  { id = "stealth", word = "stealth", label = "I'm stealthed", notLabel = "I'm not stealthed",
    is = "you are stealthed", isnot = "you are not stealthed" },
  { id = "stance", word = "stance", alias = "form", arg = "form", optional = true, label = "I'm in a form",
    notLabel = "I'm not in a form", is = "you are in %s", isnot = "you are not in %s" },
  { id = "mod", word = "mod", arg = "key", optional = true, label = "I hold a key", notLabel = "I hold no key",
    is = "you hold %s", isnot = "you don't hold %s" },
  { id = "btn", word = "btn", fixed = "2", label = "I right-click", notLabel = "I don't right-click",
    is = "you right-click the button", isnot = "you don't right-click the button" },
  { id = "swimming", word = "swimming", label = "I'm swimming", notLabel = "I'm not swimming",
    is = "you are swimming", isnot = "you are not swimming" },
  { id = "mounted", word = "mounted", label = "I'm mounted", notLabel = "I'm not mounted",
    is = "you are on a mount", isnot = "you are not on a mount" },
  { id = "indoors", word = "indoors", label = "I'm indoors", notLabel = "I'm not indoors",
    is = "you are indoors", isnot = "you are not indoors" },
  { id = "outdoors", word = "outdoors", label = "I'm outdoors", notLabel = "I'm not outdoors",
    is = "you are outdoors", isnot = "you are not outdoors" },
  { id = "group", word = "group", label = "I'm in a group", notLabel = "I'm not in a group",
    is = "you are in a group", isnot = "you are not in a group" },
  { id = "raid", word = "group", fixed = "raid", label = "I'm in a raid", notLabel = "I'm not in a raid",
    is = "you are in a raid", isnot = "you are not in a raid" },
  { id = "pet", word = "pet", label = "I have a pet out", notLabel = "I have no pet out",
    is = "you have a pet out", isnot = "you have no pet out" },
  { id = "channeling", word = "channeling", label = "I'm channeling", notLabel = "I'm not channeling",
    is = "you are channeling a spell", isnot = "you are not channeling a spell" },
  { id = "worn", word = "worn", arg = "text", label = "I'm wearing", notLabel = "I'm not wearing",
    is = "you have %s equipped", isnot = "you don't have %s equipped" },
}
local COND = {}
for _, c in ipairs(L.CONDITIONS) do COND[c.id] = c end
L.COND = COND

-- Line kinds besides cast, castsequence and raw: the command, the menu's words, whether it takes rules (conditions)
-- and a typed name after them, and its explanation (%s = who). Adding one is one row.
L.SIMPLE = {
  focus = { cmd = "/focus", label = "Set my focus", rules = true, who = true, arg = true },
  clearfocus = { cmd = "/clearfocus", label = "Clear my focus", rules = true },
  target = { cmd = "/target", label = "Target someone", rules = true, who = true, arg = true },
  assist = { cmd = "/assist", label = "Take their target", rules = true, who = true, arg = true },
  petattack = { cmd = "/petattack", label = "Pet: attack", rules = true, who = true },
  petfollow = { cmd = "/petfollow", label = "Pet: follow me", rules = true },
  stopcasting = { cmd = "/stopcasting", label = "Stop my cast", rules = true },
  startattack = { cmd = "/startattack", label = "Start attacking", rules = true, who = true },
  stopattack = { cmd = "/stopattack", label = "Stop attacking", rules = true },
  cancelform = { cmd = "/cancelform", label = "Leave my form", rules = true },
  dismount = { cmd = "/dismount", label = "Get off my mount", rules = true },
  stopmacro = { cmd = "/stopmacro", label = "Stop the macro if...", rules = true },
}
-- The order of the kind menu.
L.KINDS = { "cast", "use", "castsequence", "focus", "clearfocus", "target", "assist", "petattack", "petfollow",
  "stopcasting", "startattack", "stopattack", "cancelform", "dismount", "stopmacro", "raw" }
L.KIND_LABEL = { cast = "Cast a spell", use = "Use an item", castsequence = "A sequence (one per press)",
  raw = "My own text" }
for k, s in pairs(L.SIMPLE) do L.KIND_LABEL[k] = s.label end

local BY_CMD = { ["/cast"] = "cast", ["/use"] = "use", ["/castsequence"] = "castsequence" }
for k, s in pairs(L.SIMPLE) do BY_CMD[s.cmd] = k end

-- The "start over" choices of a sequence.
L.RESET = { { id = "target", label = "when I change target" }, { id = "combat", label = "when I leave a fight" },
  { id = "shift", label = "when I hold Shift" }, { id = "ctrl", label = "when I hold Ctrl" },
  { id = "alt", label = "when I hold Alt" } }

------------------------------------------------------------------------------------------------------------ helpers
local function letters(s)
  local n = 0
  for _ in tostring(s or ""):gmatch("[^\128-\191]") do n = n + 1 end
  return n
end
L.letters = letters

-- Splits on "\n", keeping empty pieces (a last empty piece too).
local function splitLines(s)
  local out, start = {}, 1
  while true do
    local i = s:find("\n", start, true)
    if not i then out[#out + 1] = s:sub(start); return out end
    out[#out + 1] = s:sub(start, i - 1)
    start = i + 1
  end
end

-- "Frostbolt(Rank 3)" -> "Frostbolt", 3; "Faerie Fire (Feral)()" -> "Faerie Fire (Feral)", nil (the empty "()" that
-- stops the game reading "(Feral)" as a rank); anything else -> itself, nil.
function L.splitRank(s)
  s = tostring(s or "")
  local name, rank = s:match("^(.-)%(Rank (%d+)%)$")
  if name and name ~= "" then return name, tonumber(rank) end
  local bare = s:match("^(.+%))%(%)$")
  if bare then return bare, nil end
  return s, nil
end

-- A spell as the macro writes it: "Frostbolt(Rank 3)"; a name ending in ")" without a rank gets "()" so the game
-- does not take its last brackets for a rank ("Faerie Fire (Feral)()").
function L.spellText(name, rank)
  name = tostring(name or "")
  if name == "" then return name end
  if rank then return name .. "(Rank " .. rank .. ")" end
  if name:sub(-1) == ")" then return name .. "()" end
  return name
end

-- A picked spell value ("Faerie Fire (Feral)", "Frostbolt(Rank 3)") as the macro writes it.
function L.spellName(s) return L.spellText(L.splitRank(s)) end

-- A name the game takes: anything but empty. Letters around spaces are trimmed; a name of only spaces (a common way
-- to hide the name on the bar) stays as it is.
function L.cleanName(name)
  name = tostring(name or "")
  if name:find("%S") then name = name:gsub("^%s+", ""):gsub("%s+$", "") end
  return name
end

-- A trinket slot ("13" or "14") or any equipment slot number.
function L.isSlot(s) return type(s) == "string" and s:match("^%d%d?$") ~= nil end

function L.newRule(unit, conds, spell)
  return { unit = unit, conds = conds or {}, spell = spell }
end

function L.cond(id, no, arg) return { id = id, no = no or nil, arg = arg } end

function L.copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = L.copy(x) end
  return out
end

------------------------------------------------------------------------------------------------------------- text
local function condText(c)
  local row = COND[c.id]
  if not row then return tostring(c.text or "") end
  local arg = row.fixed or c.arg
  return (c.no and "no" or "") .. (c.word or row.word) .. ((arg and arg ~= "") and (":" .. arg) or "")
end
L.condText = condText

local function ruleText(r)
  local parts = {}
  if r.unit then parts[1] = "@" .. r.unit end
  for _, c in ipairs(r.conds or {}) do parts[#parts + 1] = condText(c) end
  return "[" .. table.concat(parts, ",") .. "]"
end

local function emptyRule(r) return r.unit == nil and #(r.conds or {}) == 0 end
L.emptyRule = emptyRule

-- Following rules with the same spell (and rank) share one name.
local function castGroups(rules)
  local groups = {}
  for _, r in ipairs(rules or {}) do
    local s = L.spellText(r.spell, r.rank)
    local last = groups[#groups]
    if last and last.spell == s then last.rules[#last.rules + 1] = r
    else groups[#groups + 1] = { spell = s, rules = { r } } end
  end
  return groups
end
L.castGroups = castGroups

local function castArgs(rules)
  local out = {}
  for _, g in ipairs(castGroups(rules)) do
    local brackets = ""
    if not (#g.rules == 1 and emptyRule(g.rules[1])) then
      for _, r in ipairs(g.rules) do brackets = brackets .. ruleText(r) end
    end
    if brackets ~= "" and g.spell ~= "" then out[#out + 1] = brackets .. " " .. g.spell
    else out[#out + 1] = brackets .. g.spell end
  end
  return table.concat(out, "; ")
end

local function withArgs(cmd, args)
  if args == nil or args == "" then return cmd end
  return cmd .. " " .. args
end

-- One line's text.
function L.lineText(line)
  local k = line.kind
  if k == "raw" then return tostring(line.text or "") end
  if k == "cast" then return withArgs(line.use and "/use" or "/cast", castArgs(line.rules)) end
  if k == "castsequence" then
    local args = ""
    if line.reset and #line.reset > 0 then args = "reset=" .. table.concat(line.reset, "/") end
    local names = {}
    for i, sp in ipairs(line.spells or {}) do names[i] = L.spellName(sp) end
    local spells = table.concat(names, ", ")
    if spells ~= "" then args = args == "" and spells or (args .. " " .. spells) end
    return withArgs("/castsequence", args)
  end
  local s = L.SIMPLE[k]
  if not s then return "" end
  local args = ""
  for _, r in ipairs(line.rules or {}) do args = args .. ruleText(r) end
  if line.arg and line.arg ~= "" then args = args == "" and line.arg or (args .. " " .. line.arg) end
  return withArgs(s.cmd, args)
end

function L.tooltipLine(spec)
  local t = spec.tooltip or "auto"
  if t == "none" then return nil end
  if t == "text" and spec.tooltipText and spec.tooltipText ~= "" then
    local text = spec.tooltipText
    if not text:find("[%[;]") then text = L.spellName(text) end -- (a plain name: its "()" when it needs one)
    return "#showtooltip " .. text
  end
  return "#showtooltip"
end

-- The macro's text.
function L.text(spec)
  local out = {}
  local tip = L.tooltipLine(spec)
  if tip then out[1] = tip end
  for _, line in ipairs(spec.lines or {}) do out[#out + 1] = L.lineText(line) end
  return table.concat(out, "\n")
end

function L.length(spec) return #L.text(spec) end

---------------------------------------------------------------------------------------------------------- explain
local function joinOr(list)
  if #list <= 1 then return list[1] or "" end
  return table.concat(list, ", ", 1, #list - 1) .. " or " .. list[#list]
end

local function joinAnd(list)
  if #list <= 1 then return list[1] or "" end
  return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end

-- The words of a condition's arg: "Cat Form" / "form 3", "Shift or Ctrl", an item type.
local function argWords(row, arg, opts)
  if row.arg == "form" then
    if not arg or arg == "" then return "a form" end
    local names = {}
    for n in arg:gmatch("[^/]+") do
      if n == "0" then names[#names + 1] = "no form"
      else
        local name = opts and opts.formName and opts.formName(tonumber(n))
        names[#names + 1] = name or ("form " .. n)
      end
    end
    return joinOr(names)
  elseif row.arg == "key" then
    if not arg or arg == "" then return "a key (Shift, Ctrl or Alt)" end
    local names = {}
    for k in arg:gmatch("[^/]+") do names[#names + 1] = KEY[k:lower()] or k end
    return joinOr(names)
  end
  return tostring(arg or "")
end

-- "it is an enemy and alive and you are in a fight" (no "if").
local function condWords(conds, subject, opts)
  local unitParts, myParts = {}, {}
  for _, c in ipairs(conds or {}) do
    local row = COND[c.id]
    if row then
      local words = c.no and row.isnot or row.is
      if row.arg then words = words:format(argWords(row, c.arg, opts)) end
      if row.unit then unitParts[#unitParts + 1] = words else myParts[#myParts + 1] = words end
    end
  end
  local parts = {}
  if #unitParts > 0 then parts[1] = subject .. " is " .. joinAnd(unitParts) end
  for _, p in ipairs(myParts) do parts[#parts + 1] = p end
  return table.concat(parts, " and ")
end

local function hasUnitCond(conds)
  for _, c in ipairs(conds or {}) do if COND[c.id] and COND[c.id].unit then return true end end
  return false
end

local function spellWords(spell, rank)
  if spell == "13" then return "your top trinket" end
  if spell == "14" then return "your bottom trinket" end
  if L.isSlot(spell) then return "the item in slot " .. spell end
  if spell == nil or spell == "" then return "(no spell picked)" end
  spell = spell:gsub("^!", "") -- ("!Prowl": the "!" only stops a second press turning it off)
  if rank then return spell .. " (Rank " .. rank .. ")" end
  return spell
end

local function capital(s) return (s:gsub("^%l", string.upper)) end

local function explainCast(line, opts, verb)
  verb = verb or (line.use and "Uses " or "Casts ")
  local out, lastSpell, lastWhere, lastHadIf = "", nil, nil, false
  for i, r in ipairs(line.rules or {}) do
    local s = L.spellText(r.spell, r.rank)
    local conds = r.conds or {}
    local subject, where = "your target", ""
    if r.unit then
      where, subject = "on " .. UNIT[r.unit].phrase, "it"
    elseif hasUnitCond(conds) then
      where, subject = "on your target", "it"
    end
    local cw = condWords(conds, subject, opts)
    if i > 1 and s == lastSpell and where == lastWhere and cw ~= "" and lastHadIf then
      -- the same spell on the same one, another reason: "if you are stealthed or if you hold Shift"
      out = out .. " or if " .. cw
    else
      local words = {}
      if i == 1 then words[1] = verb .. spellWords(r.spell, r.rank)
      elseif s ~= lastSpell then words[1] = spellWords(r.spell, r.rank) end
      if where ~= "" then words[#words + 1] = where end
      if cw ~= "" then words[#words + 1] = "if " .. cw end
      if #words == 0 then words[1] = "the normal way" end
      out = out .. (i > 1 and "; if not, " or "") .. table.concat(words, " ")
    end
    lastSpell, lastWhere, lastHadIf = s, where, cw ~= ""
  end
  if out == "" then return (line.use and "Uses" or "Casts") .. " nothing yet (pick a spell)." end
  return out .. "."
end

local SIMPLE_WORDS = {
  focus = "Makes %s your focus", clearfocus = "Clears your focus", target = "Targets %s",
  assist = "Takes the target of %s", petattack = "Sends your pet to attack %s",
  petfollow = "Calls your pet back to follow you", stopcasting = "Stops the spell you are casting",
  startattack = "Starts attacking %s", stopattack = "Stops your attack", cancelform = "Leaves your form",
  dismount = "Gets you off your mount", stopmacro = "Stops the macro here",
}

local function explainSimple(line, opts)
  local s = L.SIMPLE[line.kind]
  local base = SIMPLE_WORDS[line.kind]
  -- the action's words, and how the conditions name the rule's "who" ("it" when the action just named them)
  local function action(unit)
    local phrase = unit and UNIT[unit] and UNIT[unit].phrase or "your target"
    if not s.who then return base, phrase end
    if line.arg and line.arg ~= "" then return base:format(line.arg), phrase end
    if line.kind == "focus" and unit == "focus" then return base:format("your target"), phrase end
    return base:format(phrase), "it"
  end
  local rules = line.rules or {}
  if #rules == 0 then
    if line.kind == "stopmacro" then return "Stops the macro here (the lines below never run)." end
    return (action(nil)) .. "."
  end
  local pieces, lastAction = {}, nil
  for _, r in ipairs(rules) do
    local a, subject = action(r.unit)
    local cw = condWords(r.conds, subject, opts)
    local words = {}
    if a ~= lastAction then words[1] = (lastAction and a:gsub("^%u", string.lower) or a) end
    lastAction = a
    if cw ~= "" then words[#words + 1] = "if " .. cw end
    if #words > 0 then pieces[#pieces + 1] = table.concat(words, " ") end
  end
  if #pieces == 0 then return (action(nil)) .. "." end
  return table.concat(pieces, "; or ") .. "."
end

local RESET_WORDS = { target = "you change target", combat = "you leave a fight", shift = "you hold Shift",
  ctrl = "you hold Ctrl", alt = "you hold Alt" }

local function explainSequence(line)
  local names = {}
  for _, sp in ipairs(line.spells or {}) do names[#names + 1] = spellWords(L.splitRank(sp)) end
  if #names == 0 then return "A sequence with no spells yet." end
  local text = "Casts " .. table.concat(names, ", then ") .. ", one per press"
  local resets = {}
  for _, r in ipairs(line.reset or {}) do
    if r:match("^%d+$") then resets[#resets + 1] = r .. " seconds pass without a press"
    else resets[#resets + 1] = RESET_WORDS[r] or r end
  end
  if #resets > 0 then text = text .. "; starts over when " .. joinOr(resets) end
  return text .. "."
end

-- One plain sentence for a line.
function L.explainLine(line, opts)
  local k = line.kind
  if k == "cast" then return explainCast(line, opts) end
  if k == "castsequence" then return explainSequence(line) end
  if L.SIMPLE[k] then return explainSimple(line, opts) end
  local t = tostring(line.text or "")
  if t == "" then return "An empty line (does nothing)." end
  if t:sub(1, 1) == "#" then return "Your own line for the game: " .. t end
  if t:sub(1, 1) ~= "/" then return "Your own line: " .. t .. " (no / at the start: the game would say it in chat)" end
  return "Your own line: " .. t
end

-- One short plain sentence per line (the tooltip first). opts.formName(n) -> the name of form n (else "form n").
function L.explain(spec, opts)
  local out = {}
  local t = spec.tooltip or "auto"
  if t == "auto" or (t == "text" and (spec.tooltipText or "") == "") then
    out[1] = "The button shows the picture and tooltip of what it will cast."
  elseif t == "text" then
    -- a tooltip with rules ("[combat] Intercept; Charge") reads like a cast line
    local tip = spec.tooltipText:find("[%[;]") and L.parseLine("/cast " .. spec.tooltipText)
    if tip and tip.kind == "cast" then out[1] = explainCast(tip, opts, "The button shows ")
    else out[1] = "The button shows " .. spellWords(L.splitRank(spec.tooltipText)) .. "." end
  end
  for _, line in ipairs(spec.lines or {}) do out[#out + 1] = capital(L.explainLine(line, opts)) end
  return out
end

------------------------------------------------------------------------------------------------------------ check
-- The problems, each { text, block = true when "Create" must wait }. Plain words; line numbers count the lines of the
-- text (the tooltip line is line 1 when there is one).
function L.check(spec)
  local out = {}
  local function add(text, block) out[#out + 1] = { text = text, block = block or nil } end
  local name = tostring(spec.name or "")
  if name == "" then add("Give it a name (a single space is fine too).", true)
  elseif letters(name) > L.MAX_NAME then
    add("The name is too long: " .. letters(name) .. " of " .. L.MAX_NAME .. " letters.", true)
  end
  for _, need in ipairs(spec.needs or {}) do add(need, true) end -- (a recipe's pick that is missing)
  local lines = spec.lines or {}
  if #lines == 0 then add("Add at least one line.", true) end
  local len = L.length(spec)
  if len > L.MAX_BODY then
    add("Too long: " .. len .. " of " .. L.MAX_BODY .. " letters. Take something out.", true)
  end
  local first = L.tooltipLine(spec) and 1 or 0
  for i, line in ipairs(lines) do
    local n = i + first
    local where = "Line " .. n
    if line.kind == "cast" then
      local rules = line.rules or {}
      if #rules == 0 then add(where .. " has no spell.") end
      local missing = false
      for j, r in ipairs(rules) do
        if (r.spell or "") == "" then missing = true end
        if j < #rules and emptyRule(r) and r.unit == nil then
          add(where .. ": a rule with no conditions comes before others, so the ones after it are never used.")
        elseif j < #rules and #(r.conds or {}) == 0 then
          add(where .. ": the rule \"" .. UNIT[r.unit].label .. "\" has no conditions, so the rules after it are "
            .. "never used.")
        end
      end
      if missing and #rules > 0 then add(where .. " has a rule with no spell.") end
    elseif line.kind == "castsequence" then
      if #(line.spells or {}) == 0 then add(where .. ": the sequence has no spells.") end
    elseif line.kind == "raw" then
      local t = tostring(line.text or "")
      if t:match("^[ \t]") then add(where .. " starts with a space: the game would say it in chat.")
      elseif t ~= "" and not t:match("^[/#]") then
        add(where .. " does not start with / or #: the game would say it in chat.")
      end
    end
  end
  return out
end

-- Does any problem stop "Create"?
function L.blocking(problems)
  for _, p in ipairs(problems or {}) do if p.block then return true end end
  return false
end

------------------------------------------------------------------------------------------------------------ clean
local COMMAND_WORDS = { "cast", "use", "castsequence", "focus", "clearfocus", "target", "assist", "petattack",
  "petfollow", "stopcasting", "startattack", "stopattack", "cancelform", "dismount", "stopmacro", "run", "script",
  "say", "yell", "p", "s", "y", "cleartarget", "equip", "click", "showtooltip", "show" }
local IS_COMMAND = {}
for _, w in ipairs(COMMAND_WORDS) do IS_COMMAND[w] = true end

-- Pasted text, tidied: line ends made plain, spaces and tabs taken off the start of each line (the game says such
-- a line in chat), empty lines at the start and end dropped. Returns the text, the list of fixes (plain sentences)
-- and the list of warnings (things it did not change).
function L.clean(text)
  text = tostring(text or "")
  local fixes, warnings = {}, {}
  local crlf = text:find("\r", 1, true) ~= nil
  text = text:gsub("\r\n", "\n"):gsub("\r", "\n")
  if crlf then fixes[#fixes + 1] = "Made the line ends plain." end
  local lines = splitLines(text)
  local spaced = 0
  for i, l in ipairs(lines) do
    local stripped = l:gsub("^[ \t]+", "")
    if stripped ~= l then spaced = spaced + 1; lines[i] = stripped end
  end
  if spaced > 0 then
    fixes[#fixes + 1] = "Took the spaces off the start of " .. (spaced == 1 and "1 line" or (spaced .. " lines"))
      .. " (the game would say those lines in chat)."
  end
  local dropped = 0
  while #lines > 0 and lines[1]:match("^%s*$") do table.remove(lines, 1); dropped = dropped + 1 end
  while #lines > 0 and lines[#lines]:match("^%s*$") do table.remove(lines); dropped = dropped + 1 end
  if dropped > 0 then
    fixes[#fixes + 1] = "Removed " .. (dropped == 1 and "an empty line" or (dropped .. " empty lines"))
      .. " at the start or end."
  end
  for i, l in ipairs(lines) do
    if l ~= "" and not l:match("^[/#]") then
      warnings[#warnings + 1] = "Line " .. i .. " does not start with / or #, so the game would say it in chat."
    end
    -- two lines run together ("/cast A /cast B"): a command word after a space, in the middle of the line
    for word in l:gmatch("%s/(%a+)") do
      if IS_COMMAND[word:lower()] then
        warnings[#warnings + 1] = "Line " .. i .. " seems to hold two lines in one (\"/" .. word
          .. "\" in the middle). Put each on its own line."
        break
      end
    end
  end
  return table.concat(lines, "\n"), fixes, warnings
end

------------------------------------------------------------------------------------------------------------ parse
local function findCond(word, arg)
  for _, row in ipairs(L.CONDITIONS) do
    if row.word == word or row.alias == word then
      if row.fixed then
        if arg == row.fixed then return row end
      elseif arg == nil then
        if row.arg == nil or row.optional then return row end
      elseif row.arg then
        return row
      end
    end
  end
end

local function parseCond(tok)
  local word, arg = tok:match("^(%a+):([^,%[%]]+)$")
  if not word then word = tok:match("^(%a+)$") end
  if not word then return nil end
  local no = false
  local row = findCond(word, arg)
  if not row and word:sub(1, 2) == "no" then
    row = findCond(word:sub(3), arg)
    if row then no, word = true, word:sub(3) end
  end
  if not row then return nil end
  local c = { id = row.id, no = no or nil }
  if not row.fixed and arg then c.arg = arg end
  if word ~= row.word then c.word = word end
  return c
end

local function parseRule(content)
  local r = { conds = {} }
  if content == "" then return r end
  local toks = {}
  for tok in (content .. ","):gmatch("([^,]*),") do toks[#toks + 1] = tok end
  for i, tok in ipairs(toks) do
    if i == 1 and tok:sub(1, 1) == "@" then
      local u = tok:sub(2)
      if not UNIT[u] then return nil end
      r.unit = u
    else
      local c = parseCond(tok)
      if not c then return nil end
      r.conds[#r.conds + 1] = c
    end
  end
  return r
end

-- "[a][b] rest" -> { rule, rule }, "rest" (the one space before rest dropped); nil when a bracket is not readable.
local function parseBrackets(s)
  local rules = {}
  while s:sub(1, 1) == "[" do
    local close = s:find("]", 2, true)
    if not close then return nil end
    local r = parseRule(s:sub(2, close - 1))
    if not r then return nil end
    rules[#rules + 1] = r
    s = s:sub(close + 1)
  end
  if #rules > 0 and s:sub(1, 1) == " " then s = s:sub(2) end
  return rules, s
end

local function parseCast(args, use)
  local line = { kind = "cast", use = use or nil, rules = {} }
  if args == "" then return line end
  for branch in (args .. ";"):gmatch("([^;]*);") do
    branch = branch:gsub("^ ", "")
    local rules, spell = parseBrackets(branch)
    if not rules then return nil end
    local name, rank = L.splitRank(spell)
    if #rules == 0 then rules = { { conds = {} } } end
    for _, r in ipairs(rules) do
      r.spell, r.rank = name, rank
      line.rules[#line.rules + 1] = r
    end
  end
  return line
end

local RESET_OK = { target = true, combat = true, shift = true, ctrl = true, alt = true }

local function parseSequence(args)
  local line = { kind = "castsequence", reset = {}, spells = {} }
  local reset, rest = args:match("^reset=(%S+) ?(.*)$")
  if reset then
    for r in reset:gmatch("[^/]+") do
      if not (RESET_OK[r] or r:match("^%d+$")) then return nil end
      line.reset[#line.reset + 1] = r
    end
    args = rest
  end
  if args:find("[%[%];]") then return nil end
  if args ~= "" then
    for sp in (args .. ","):gmatch("([^,]*),") do line.spells[#line.spells + 1] = (sp:gsub("^ ", "")) end
  end
  return line
end

local function parseSimple(kind, args)
  local line = { kind = kind, rules = {} }
  if args == "" then return line end
  local rules, rest = parseBrackets(args)
  if not rules then return nil end
  line.rules = rules
  if rest ~= "" then
    if not L.SIMPLE[kind].arg or rest:find("[%[%];]") then return nil end
    line.arg = rest
  end
  return line
end

-- One line of text -> a line of the spec (a "my own text" line when it is not one the builder could have written).
function L.parseLine(text)
  local cmd, rest = text:match("^(/%a+)(.*)$")
  local kind = cmd and BY_CMD[cmd:lower()]
  local line
  if kind and (rest == "" or rest:sub(1, 1) == " ") then
    local args = rest:sub(2)
    if kind == "cast" or kind == "use" then line = parseCast(args, kind == "use")
    elseif kind == "castsequence" then line = parseSequence(args)
    else line = parseSimple(kind, args) end
  end
  if line and L.lineText(line) == text then return line end
  return { kind = "raw", text = text }
end

-- A macro's text -> a spec (name and scope are the caller's). Best effort: any line it cannot read fully becomes a
-- "my own text" line, so text(parse(t)) == t always.
function L.parse(text, name, scope)
  text = tostring(text or "")
  local spec = { name = name, scope = scope or "char", tooltip = "none", lines = {} }
  if text == "" then return spec end
  local lines = splitLines(text)
  local first = 1
  if lines[1] == "#showtooltip" then
    spec.tooltip, first = "auto", 2
  else
    local tip = lines[1]:match("^#showtooltip (.+)$")
    if tip then
      spec.tooltip, spec.tooltipText, first = "text", tip, 2
      if L.tooltipLine(spec) ~= lines[1] then spec.tooltip, spec.tooltipText, first = "none", nil, 1 end
    end
  end
  for i = first, #lines do spec.lines[#spec.lines + 1] = L.parseLine(lines[i]) end
  return spec
end

-- Every spell (and item) name a spec casts: { name, ... } once each, ranks taken off, slots left out.
-- items = true: also the names on /use lines.
function L.spellsIn(spec, items)
  local out, seen = {}, {}
  local function add(s)
    local name = L.splitRank(s):gsub("^!", "")
    if name ~= "" and not L.isSlot(name) and not seen[name] then seen[name] = true; out[#out + 1] = name end
  end
  for _, line in ipairs(spec.lines or {}) do
    if line.kind == "cast" and (items or not line.use) then
      for _, r in ipairs(line.rules or {}) do add(L.spellText(r.spell, r.rank)) end
    elseif line.kind == "castsequence" then
      for _, sp in ipairs(line.spells or {}) do add(sp) end
    end
  end
  return out
end
