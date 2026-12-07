-- Macro maker recipes (pure, no game calls): each recipe is a small form whose answers fill a spec
-- (Tools/MacroLogic.lua). The window (UI/MacroWindow.lua) draws a recipe's `fields` and calls MacroRecipes.build.
-- The texts each recipe must make are the owner's own macros (tests/test_macros.lua checks them exactly).
--
-- A field: { key, kind, label, ... }. kinds: "spell" (a spell or item picker; picking an item sets <key>Item = true),
-- "check" (a tick box), "choice" ({ value, label } list), "form" (one of the character's forms: { index, name }),
-- "branches" (up to MAX_BRANCHES "if <condition> cast <spell>" rows: { { cond = cond, spell = "..." }, ... }),
-- "spells" (a list of spells, for a sequence), "seconds" (a choice of seconds). when = function(values) -> show it?
-- Every recipe also gets the COMMON fields (stop my cast, get off my mount, leave my form, start attacking, and which
-- tooltip the button shows); a recipe's `defaults` set their starting values.
local _, ns = ...

local R = {}
ns.MacroRecipes = R

local L = ns.MacroLogic

R.MAX_BRANCHES = 3   -- "if" rows of "One spell or another" (plus the "otherwise" spell: 4 spells at most)
R.MAX_SEQUENCE = 8   -- spells in a sequence

local function cond(id, no, arg) return L.cond(id, no, arg) end
local function rule(unit, conds, spell) return L.newRule(unit, conds, spell) end

-- A spell value as the macro writes it ("Frostbolt(Rank 3)") -> a rule's spell and rank.
local function castRule(unit, conds, value)
  local r = rule(unit, conds)
  r.spell, r.rank = L.splitRank(value or "")
  return r
end

-- Does this spell field hold an item (a trinket slot, or a typed item name)?
local function isItem(v, key) return v[key .. "Item"] == true or L.isSlot(v[key]) end

local function castLine(v, key, rules)
  return { kind = "cast", use = isItem(v, key) or nil, rules = rules }
end

-- The smart rule lists the recipes share.
local function smartEnemy(s)
  return { castRule("target", { cond("harm"), cond("dead", true) }, s),
    castRule("targettarget", { cond("harm"), cond("dead", true) }, s), castRule(nil, {}, s) }
end
local function smartFriend(s, skipDead)
  local function c() return skipDead and { cond("help"), cond("dead", true) } or { cond("help") } end
  return { castRule("target", c(), s), castRule("targettarget", c(), s), castRule("player", {}, s) }
end
local function mouseFriend(s)
  return { castRule("mouseover", { cond("help"), cond("dead", true) }, s),
    castRule(nil, { cond("help"), cond("dead", true) }, s), castRule("player", {}, s) }
end
local function mouseEnemy(s)
  return { castRule("mouseover", { cond("harm"), cond("dead", true) }, s), castRule(nil, {}, s) }
end

R.COMMON = {
  { key = "stopcast", kind = "check", label = "Stop my current cast first" },
  { key = "dismount", kind = "check", label = "Get off my mount first" },
  { key = "cancelform", kind = "check", label = "Leave my form first" },
  { key = "startattack", kind = "check", label = "Start attacking too" },
  { key = "tip", kind = "choice", label = "The button shows", choices = { { "best", "The best fit" },
    { "auto", "What it will cast" }, { "spell", "One spell" }, { "none", "No tooltip line" } } },
  { key = "tipSpell", kind = "spell", label = "The spell it shows", optional = true,
    when = function(v) return v.tip == "spell" end },
}

-- The "who" choices of the second spell (Two things on one press) and of Leave form.
local WHO2 = { { "friend", "A friend (target, their target, me)" }, { "enemy", "An enemy (target, their target)" },
  { "normal", "The normal way" } }

R.LIST = {
  { id = "enemy", label = "Smart enemy spell",
    desc = "Hits your target if it's an enemy; if not, your friend's target; if not, the normal way.",
    fields = { { key = "spell", kind = "spell", label = "Spell" } },
    build = function(v) return { castLine(v, "spell", smartEnemy(v.spell)) } end },

  { id = "friend", label = "Smart friendly spell",
    desc = "Lands on your target if it's a friend; if not, on your target's target; if not, on you.",
    fields = { { key = "spell", kind = "spell", label = "Spell" },
      { key = "skipDead", kind = "check", label = "Skip dead friends" } },
    build = function(v) return { castLine(v, "spell", smartFriend(v.spell, v.skipDead)) } end },

  { id = "mouse", label = "Under my mouse first",
    desc = "Casts on whoever is under your mouse, without changing your target; if no one is, on your target.",
    fields = { { key = "spell", kind = "spell", label = "Spell" },
      { key = "side", kind = "choice", label = "For", choices = { { "friend", "Friends" }, { "enemy", "Enemies" } } } },
    defaults = { side = "friend" }, tip = "spell",
    build = function(v)
      return { castLine(v, "spell", v.side == "enemy" and mouseEnemy(v.spell) or mouseFriend(v.spell)) }
    end },

  { id = "either", label = "One spell or another",
    desc = "Casts one spell when something is true (stealthed, swimming...), another when it isn't.",
    fields = { { key = "branches", kind = "branches", label = "If" },
      { key = "spell", kind = "spell", label = "Otherwise", optional = true } },
    defaults = { branches = { { cond = cond("stealth") } } },
    build = function(v)
      local rules = {}
      for _, b in ipairs(v.branches or {}) do -- (a row without its condition or its spell is left out)
        if b.cond and (b.spell or "") ~= "" then rules[#rules + 1] = castRule(nil, { L.copy(b.cond) }, b.spell) end
      end
      if (v.spell or "") ~= "" then rules[#rules + 1] = castRule(nil, {}, v.spell) end
      return { castLine(v, "spell", rules) }
    end,
    needs = function(v)
      for _, b in ipairs(v.branches or {}) do if b.cond and (b.spell or "") ~= "" then return nil end end
      return "Pick when and which spell for the first \"If\" row."
    end,
    main = function(v)
      if (v.spell or "") ~= "" then return v.spell end
      for _, b in ipairs(v.branches or {}) do if (b.spell or "") ~= "" then return b.spell end end
    end },

  { id = "form", label = "Right form first, then cast",
    desc = "First press: changes to the form you need. Next press: casts the spell.",
    fields = { { key = "form", kind = "form", label = "Form" }, { key = "spell", kind = "spell", label = "Spell" },
      { key = "fight", kind = "check", label = "Something else in a fight" },
      { key = "fightForm", kind = "form", label = "Form in a fight", when = function(v) return v.fight end },
      { key = "fightSpell", kind = "spell", label = "Spell in a fight", when = function(v) return v.fight end } },
    tip = "spell",
    build = function(v)
      local f = type(v.form) == "table" and v.form or {}
      local n = tostring(f.index or 1)
      if not v.fight then
        return { { kind = "cast", rules = { castRule(nil, { cond("stance", true, n) }, f.name) } },
          castLine(v, "spell", { castRule(nil, { cond("stance", false, n) }, v.spell) }) }
      end
      local ff = type(v.fightForm) == "table" and v.fightForm or {}
      local fn = tostring(ff.index or 1)
      return { { kind = "cast", rules = {
        castRule(nil, { cond("combat", true), cond("stance", true, n) }, f.name),
        castRule(nil, { cond("combat", true) }, v.spell),
        castRule(nil, { cond("combat"), cond("stance", true, fn) }, ff.name),
        castRule(nil, { cond("combat") }, v.fightSpell) } } }
    end,
    -- in a fight it shows the fight spell, else the other one
    tipText = function(v)
      if v.fight then return "[combat] " .. L.spellName(v.fightSpell) .. "; " .. L.spellName(v.spell) end
      return v.spell
    end },

  { id = "focus", label = "Control on a focus",
    desc = "Makes your enemy target your focus, then casts on the focus, so you can fight something else.",
    fields = { { key = "spell", kind = "spell", label = "Spell" },
      { key = "keep", kind = "check", label = "Keep my focus until it is gone or dead" } },
    tip = "spell",
    build = function(v)
      local focus = v.keep and { kind = "focus", rules = { rule("focus", { cond("exists", true) }),
        rule("focus", { cond("dead") }) } }
        or { kind = "focus", rules = { rule("target", { cond("harm"), cond("dead", true) }) } }
      return { focus, castLine(v, "spell", { castRule("focus", { cond("harm"), cond("dead", true) }, v.spell) }) }
    end },

  { id = "two", label = "Two things on one press",
    desc = "Casts a quick spell (like Nature's Swiftness), then your main spell, on one press.",
    fields = { { key = "first", kind = "spell", label = "First" }, { key = "spell", kind = "spell", label = "Then" },
      { key = "who", kind = "choice", label = "Then on", choices = WHO2 } },
    defaults = { who = "friend", stopcast = true }, tip = "spell",
    build = function(v)
      local rules
      if v.who == "enemy" then rules = smartEnemy(v.spell)
      elseif v.who == "normal" then rules = { castRule(nil, {}, v.spell) }
      else rules = smartFriend(v.spell, true) end
      return { castLine(v, "first", { castRule(nil, {}, v.first) }), castLine(v, "spell", rules) }
    end },

  { id = "sequence", label = "A sequence",
    desc = "Each press casts the next spell in your list, and it starts over when you say.",
    fields = { { key = "spells", kind = "spells", label = "Spells" },
      { key = "resetTarget", kind = "check", label = "Start over when I change target" },
      { key = "resetCombat", kind = "check", label = "Start over when I leave a fight" },
      { key = "resetSeconds", kind = "seconds", label = "Start over after" },
      { key = "resetKey", kind = "choice", label = "Start over when I hold", choices = { { "none", "No key" },
        { "shift", "Shift" }, { "ctrl", "Ctrl" }, { "alt", "Alt" } } } },
    defaults = { resetTarget = true, resetCombat = true, resetSeconds = 0, resetKey = "none", startattack = true },
    build = function(v)
      local reset = {}
      if v.resetTarget then reset[#reset + 1] = "target" end
      if v.resetCombat then reset[#reset + 1] = "combat" end
      if (tonumber(v.resetSeconds) or 0) > 0 then reset[#reset + 1] = tostring(math.floor(v.resetSeconds)) end
      if v.resetKey and v.resetKey ~= "none" then reset[#reset + 1] = v.resetKey end
      local spells = {}
      for _, s in ipairs(v.spells or {}) do if s ~= "" then spells[#spells + 1] = s end end
      return { { kind = "castsequence", reset = reset, spells = spells } }
    end,
    main = function(v) return v.spells and v.spells[1] end },

  { id = "interrupt", label = "Interrupt",
    desc = "Stops your own cast and interrupts whoever is under your mouse, else your target.",
    fields = { { key = "spell", kind = "spell", label = "Spell" } },
    defaults = { stopcast = true }, tip = "spell",
    build = function(v) return { castLine(v, "spell", mouseEnemy(v.spell)) } end },

  { id = "leaveform", label = "Leave form, then cast",
    desc = "Drops your shapeshift form and casts in the same press (for buffs and heals as a druid).",
    fields = { { key = "spell", kind = "spell", label = "Spell" },
      { key = "who", kind = "choice", label = "On", choices = { { "friend", "Under my mouse, my target, or me" },
        { "normal", "The normal way" } } } },
    defaults = { who = "friend", cancelform = true }, tip = "spell",
    build = function(v)
      return { castLine(v, "spell", v.who == "normal" and { castRule(nil, {}, v.spell) } or mouseFriend(v.spell)) }
    end },

  { id = "attack", label = "Attack and cast",
    desc = "Starts your auto attack and casts a spell, so you never stand there doing nothing.",
    fields = { { key = "spell", kind = "spell", label = "Spell" } },
    defaults = { startattack = true },
    build = function(v) return { castLine(v, "spell", { castRule(nil, {}, v.spell) }) } end },

  { id = "modkey", label = "Hold a key for another spell",
    desc = "One button, two spells: hold Shift (or Ctrl, or Alt) for the second one.",
    fields = { { key = "spell", kind = "spell", label = "Normally" },
      { key = "spell2", kind = "spell", label = "Holding the key" },
      { key = "key", kind = "choice", label = "The key", choices = { { "shift", "Shift" }, { "ctrl", "Ctrl" },
        { "alt", "Alt" } } } },
    defaults = { key = "shift" },
    build = function(v)
      return { castLine(v, "spell", { castRule(nil, { cond("mod", false, v.key or "shift") }, v.spell2),
        castRule(nil, {}, v.spell) }) }
    end },

  { id = "paste", label = "Paste a macro",
    desc = "Paste a macro from a friend or a website. It gets cleaned up and explained.", paste = true },

  { id = "custom", label = "Build my own",
    desc = "Line by line, rule by rule, all from lists. For anything the recipes don't cover.", custom = true },
}

local BY_ID = {}
for _, r in ipairs(R.LIST) do BY_ID[r.id] = r end
function R.get(id) return BY_ID[id] end

-- The fields a form shows for these values (the recipe's own, then the common ones; `when` decides).
function R.fields(recipe, values)
  local out = {}
  if recipe.paste or recipe.custom then return out end
  for _, list in ipairs({ recipe.fields or {}, R.COMMON }) do
    for _, f in ipairs(list) do
      if not f.when or f.when(values or {}) then out[#out + 1] = f end
    end
  end
  return out
end

-- A recipe's starting values.
function R.defaults(recipe)
  local v = { tip = "best" }
  for k, x in pairs(recipe.defaults or {}) do v[k] = L.copy(x) end
  return v
end

-- The spell a recipe is about (its default name and "best fit" tooltip).
function R.main(recipe, v)
  if recipe.main then return recipe.main(v) end
  return v.spell
end

-- What the form still needs before Create: { "Pick a spell for \"Spell\".", ... } (plain lines that stop Create).
function R.needs(recipe, values)
  local v, out = values or {}, {}
  for _, f in ipairs(R.fields(recipe, v)) do
    if not f.optional then
      local x = v[f.key]
      if f.kind == "spell" and (x == nil or x == "") then
        out[#out + 1] = "Pick a spell for \"" .. f.label .. "\"."
      elseif f.kind == "form" and type(x) ~= "table" then
        out[#out + 1] = "Pick a form for \"" .. f.label .. "\"."
      elseif f.kind == "spells" and (type(x) ~= "table" or #x == 0) then
        out[#out + 1] = "Add at least one spell to the sequence."
      end
    end
  end
  local more = recipe.needs and recipe.needs(v)
  if more then out[#out + 1] = more end
  return out
end

-- A recipe's answers -> a spec. The name: v.name, else the main spell (cut to the name limit, rank taken off).
function R.build(recipe, values)
  local v = values or {}
  local lines = {}
  local function add(kind) lines[#lines + 1] = { kind = kind, rules = {} } end
  if v.stopcast then add("stopcasting") end
  if v.dismount then add("dismount") end
  if v.cancelform then add("cancelform") end
  if v.startattack then add("startattack") end
  for _, line in ipairs(recipe.build(v)) do lines[#lines + 1] = line end
  local spec = { lines = lines, scope = v.scope or "char", recipe = recipe.id, values = L.copy(v) }
  local needs = R.needs(recipe, v)
  if #needs > 0 then spec.needs = needs end
  local main = R.main(recipe, v)
  local tip = v.tip or "best"
  if tip == "best" then
    if recipe.tipText then
      local t = recipe.tipText(v)
      spec.tooltip, spec.tooltipText = (t and t ~= "") and "text" or "auto", t
    elseif recipe.tip == "spell" and main and main ~= "" then
      spec.tooltip, spec.tooltipText = "text", main
    else
      spec.tooltip = "auto"
    end
  elseif tip == "spell" then
    local t = v.tipSpell or main
    spec.tooltip, spec.tooltipText = (t and t ~= "") and "text" or "auto", t
  else
    spec.tooltip = tip == "none" and "none" or "auto"
  end
  if spec.tooltip ~= "text" then spec.tooltipText = nil end
  local name = v.name
  if not name or name == "" then
    name = L.splitRank(main or "")
    if L.isSlot(name) then name = "Trinket " .. (name == "13" and "1" or name == "14" and "2" or name) end
    name = ns.Util.truncateUTF8(name, L.MAX_NAME)
  end
  spec.name = name
  return spec
end
