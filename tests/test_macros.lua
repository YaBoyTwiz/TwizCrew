-- The Macro maker: the pure logic (Tools/MacroLogic.lua: text, explain, check, clean, parse), the recipes
-- (Tools/MacroRecipes.lua, checked against the owner's own macros), the game side (Tools/Macros.lua) with a fake macro
-- list, the window (UI/MacroWindow.lua, UI/MacroForms.lua) and sending a macro to a friend (Crew/MacroShare.lua).

local function login(W)
  W:fire("ADDON_LOADED", "TwizCrew")
  W:fire("PLAYER_LOGIN")
  W:fire("PLAYER_ENTERING_WORLD")
end

local function start(ns, W)
  login(W)
  W:advance(ns.Config.SESSION_DECIDE_AFTER + 1)
end

local function receive(ns, W, sender, msgType, fields)
  for _, text in ipairs(ns.Codec.encode(msgType, fields or {})) do
    W:fire("CHAT_MSG_ADDON", "TwizCrew", text, "GUILD", sender)
  end
end

-- A fake of the game's macros: account macros at 1..120, character macros at 121..138, each list sorted by name like
-- the game. W.macros = { account = {...}, char = {...} } of { name, icon, body }. Also counts any call that would
-- touch the action bars (W.barCalls) and what PickupMacro picked (W.picked).
local function fakeMacros(W)
  local st = { account = {}, char = {} }
  W.macros, W.picked, W.barCalls, W.edits = st, {}, 0, 0
  local MAXA = 120
  local function sorted(l) table.sort(l, function(a, b) return a.name:lower() < b.name:lower() end) end
  local function at(i)
    if i >= 1 and i <= #st.account then return st.account[i] end
    if i > MAXA and i <= MAXA + #st.char then return st.char[i - MAXA] end
  end
  local function indexOf(m)
    for i, x in ipairs(st.account) do if x == m then return i end end
    for i, x in ipairs(st.char) do if x == m then return MAXA + i end end
  end
  local env = W.env
  rawset(env, "MAX_ACCOUNT_MACROS", MAXA)
  rawset(env, "MAX_CHARACTER_MACROS", 18)
  rawset(env, "GetNumMacros", function() return #st.account, #st.char end)
  -- like current clients: the icon given back is the one shown (the spell's, when the macro follows #showtooltip),
  -- not the one stored, so passing it back into EditMacro would fix it for good
  rawset(env, "GetMacroInfo", function(i)
    local m = at(i)
    if m then return m.name, m.icon == 134400 and 135846 or m.icon, m.body end
  end)
  rawset(env, "CreateMacro", function(name, icon, body, perChar)
    if W.state.combat then error("Interface action failed because of an AddOn") end
    if #body > 255 then error("body too long") end
    local m = { name = name, icon = icon == "INV_Misc_QuestionMark" and 134400 or icon, body = body }
    local l = perChar and st.char or st.account
    l[#l + 1] = m
    sorted(l)
    return indexOf(m)
  end)
  rawset(env, "EditMacro", function(i, name, icon, body)
    if W.state.combat then error("Interface action failed because of an AddOn") end
    local m = at(i)
    if not m then error("no macro " .. tostring(i)) end
    W.edits = W.edits + 1
    m.name, m.icon, m.body = name or m.name, icon or m.icon, body or m.body
    sorted(st.account); sorted(st.char)
    return indexOf(m)
  end)
  rawset(env, "DeleteMacro", function(i)
    if W.state.combat then error("Interface action failed because of an AddOn") end
    local m = at(i)
    for _, l in ipairs({ st.account, st.char }) do
      for k, x in ipairs(l) do if x == m then table.remove(l, k) end end
    end
  end)
  rawset(env, "PickupMacro", function(i) W.picked[#W.picked + 1] = at(i) and at(i).name end)
  for _, name in ipairs({ "PlaceAction", "PickupAction", "ClearAction", "SetAction", "PickupSpell" }) do
    rawset(env, name, function() W.barCalls = W.barCalls + 1 end)
  end
  return st
end

local function addMacro(W, scope, name, body)
  W.env.CreateMacro(name, "INV_Misc_QuestionMark", body, scope == "char" or nil)
end

-- A fake spellbook (the old API): spells = { { name, rank, id, passive } }; forms = { { spellID, name } }.
local function fakeBook(W, spells, forms)
  local env = W.env
  rawset(env, "GetNumSpellTabs", function() return 1 end)
  rawset(env, "GetSpellTabInfo", function() return "General", nil, 0, #spells end)
  rawset(env, "GetSpellBookItemInfo", function(i) local s = spells[i]; if s then return "SPELL", s.id end end)
  rawset(env, "GetSpellBookItemName", function(i)
    local s = spells[i]
    if s then return s.name, s.rank and ("Rank " .. s.rank) or "" end
  end)
  rawset(env, "IsPassiveSpell", function(id)
    for _, s in ipairs(spells) do if s.id == id then return s.passive or false end end
    return false
  end)
  forms = forms or {}
  rawset(env, "GetNumShapeshiftForms", function() return #forms end)
  rawset(env, "GetShapeshiftFormInfo", function(i)
    local f = forms[i]
    if f then return "Interface\\Icons\\Ability_Druid_CatForm", false, true, f.spellID end
  end)
  for _, f in ipairs(forms) do W.state.spellNames[f.spellID] = f.name end
end

local function popupWith(ns, text)
  for i, t in ipairs(ns.Popups.textsForTest()) do if t.text == text then return i, t end end
end

-- The owner's macros: recipe id, answers, the exact text.
local FIXTURES = {
  { "enemy", { spell = "Frostbolt" },
    "#showtooltip\n/cast [@target,harm,nodead][@targettarget,harm,nodead][] Frostbolt" },
  { "friend", { spell = "Healing Touch" },
    "#showtooltip\n/cast [@target,help][@targettarget,help][@player] Healing Touch" },
  { "friend", { spell = "Healing Touch", skipDead = true },
    "#showtooltip\n/cast [@target,help,nodead][@targettarget,help,nodead][@player] Healing Touch" },
  { "mouse", { spell = "Arcane Intellect", side = "friend" },
    "#showtooltip Arcane Intellect\n/cast [@mouseover,help,nodead][help,nodead][@player] Arcane Intellect" },
  { "mouse", { spell = "Counterspell", side = "enemy" },
    "#showtooltip Counterspell\n/cast [@mouseover,harm,nodead][] Counterspell" },
  { "either", { branches = { { cond = { id = "stealth" }, spell = "Pounce" } }, spell = "Rip" },
    "#showtooltip\n/cast [stealth] Pounce; Rip" },
  { "either", { branches = { { cond = { id = "swimming" }, spell = "Aquatic Form" } }, spell = "Travel Form" },
    "#showtooltip\n/cast [swimming] Aquatic Form; Travel Form" },
  { "form", { form = { index = 3, name = "Cat Form" }, spell = "Cower" },
    "#showtooltip Cower\n/cast [nostance:3] Cat Form\n/cast [stance:3] Cower" },
  { "form", { form = { index = 1, name = "Battle Stance" }, spell = "Charge", fight = true,
    fightForm = { index = 3, name = "Berserker Stance" }, fightSpell = "Intercept" },
    "#showtooltip [combat] Intercept; Charge\n/cast [nocombat,nostance:1] Battle Stance; [nocombat] Charge; "
      .. "[combat,nostance:3] Berserker Stance; [combat] Intercept" },
  { "focus", { spell = "Polymorph" },
    "#showtooltip Polymorph\n/focus [@target,harm,nodead]\n/cast [@focus,harm,nodead] Polymorph" },
  { "focus", { spell = "Polymorph", keep = true },
    "#showtooltip Polymorph\n/focus [@focus,noexists][@focus,dead]\n/cast [@focus,harm,nodead] Polymorph" },
  { "two", { first = "Nature's Swiftness", spell = "Healing Touch", who = "friend", stopcast = true },
    "#showtooltip Healing Touch\n/stopcasting\n/cast Nature's Swiftness\n"
      .. "/cast [@target,help,nodead][@targettarget,help,nodead][@player] Healing Touch" },
  { "sequence", { spells = { "Rake", "Claw", "Claw" }, resetTarget = true, resetCombat = true, startattack = true },
    "#showtooltip\n/startattack\n/castsequence reset=target/combat Rake, Claw, Claw" },
  { "interrupt", { spell = "Counterspell", stopcast = true },
    "#showtooltip Counterspell\n/stopcasting\n/cast [@mouseover,harm,nodead][] Counterspell" },
  { "leaveform", { spell = "Mark of the Wild", who = "friend", cancelform = true },
    "#showtooltip Mark of the Wild\n/cancelform\n/cast [@mouseover,help,nodead][help,nodead][@player] Mark of the Wild" },
  { "attack", { spell = "Maul", startattack = true }, "#showtooltip\n/startattack\n/cast Maul" },
  { "modkey", { spell = "Spell A", spell2 = "Spell B", key = "shift" }, "#showtooltip\n/cast [mod:shift] Spell B; Spell A" },
}

local function build(ns, id, values)
  local R = ns.MacroRecipes
  local recipe = R.get(id)
  local v = R.defaults(recipe)
  for k, x in pairs(values) do v[k] = x end
  return R.build(recipe, v)
end

local function texts(problems)
  local out = {}
  for _, p in ipairs(problems) do out[#out + 1] = p.text end
  return table.concat(out, "\n")
end

local LOGIC = { "Core/Init.lua", "Core/Util.lua", "Tools/MacroLogic.lua", "Tools/MacroRecipes.lua" }

return {
  files = "toc",
  tests = {
    ---------------------------------------------------------------------------------------------------- recipes
    every_recipe_makes_the_owners_macro_exactly = function(ns, A)
      local L = ns.MacroLogic
      for _, fx in ipairs(FIXTURES) do
        local spec = build(ns, fx[1], fx[2])
        A.eq(L.text(spec), fx[3], fx[1])
        A.eq(L.length(spec), #fx[3], fx[1] .. " length")
        A.eq(L.check(spec), {}, fx[1] .. ": no problems")
        A.eq(spec.recipe, fx[1])
        A.eq(spec.scope, "char", "for this character unless asked")
      end
      -- the default name is the main spell (no rank, at most 16 letters)
      A.eq(build(ns, "enemy", { spell = "Frostbolt(Rank 3)" }).name, "Frostbolt")
      A.eq(build(ns, "enemy", { spell = "Frostbolt(Rank 3)" }).lines[1].rules[1].rank, 3)
      A.eq(L.text(build(ns, "enemy", { spell = "Frostbolt(Rank 3)" })),
        "#showtooltip\n/cast [@target,harm,nodead][@targettarget,harm,nodead][] Frostbolt(Rank 3)")
      A.eq(build(ns, "attack", { spell = "Greater Heal of the Ancients" }).name, "Greater Heal of ")
      -- a trinket slot is used with /use
      local t = build(ns, "attack", { spell = "13", spellItem = true })
      A.eq(L.text(t), "#showtooltip\n/startattack\n/use 13")
      A.eq(t.name, "Trinket 1")
      -- the common choices: the tooltip, the lines first, in a fixed order
      local all = build(ns, "attack", { spell = "Maul", stopcast = true, dismount = true, cancelform = true,
        startattack = true, tip = "none" })
      A.eq(L.text(all), "/stopcasting\n/dismount\n/cancelform\n/startattack\n/cast Maul")
      A.eq(L.text(build(ns, "enemy", { spell = "Frostbolt", tip = "spell" })):sub(1, 24), "#showtooltip Frostbolt\n/")
      A.eq(L.text(build(ns, "enemy", { spell = "Frostbolt", tip = "spell", tipSpell = "Fireball" })):sub(1, 22),
        "#showtooltip Fireball\n")
      A.eq(L.text(build(ns, "mouse", { spell = "Counterspell", side = "enemy", tip = "auto" })):sub(1, 13),
        "#showtooltip\n")
      -- up to three "if" rows in One spell or another (4 spells)
      local four = build(ns, "either", { branches = { { cond = { id = "stealth" }, spell = "Pounce" },
        { cond = { id = "mod", arg = "shift" }, spell = "Shred" }, { cond = { id = "combat", no = true }, spell = "Prowl" } },
        spell = "Claw" })
      A.eq(L.text(four), "#showtooltip\n/cast [stealth] Pounce; [mod:shift] Shred; [nocombat] Prowl; Claw")
      -- every recipe has a label, a one-line description and fields the window knows
      local KNOWN = { spell = true, check = true, choice = true, form = true, branches = true, spells = true, seconds = true }
      for _, r in ipairs(ns.MacroRecipes.LIST) do
        A.ok(r.label ~= "" and r.desc ~= "", r.id)
        A.ok(#r.desc <= 110, r.id .. ": a short description")
        for _, f in ipairs(ns.MacroRecipes.fields(r, ns.MacroRecipes.defaults(r))) do A.ok(KNOWN[f.kind], f.key) end
      end
      A.eq(#ns.MacroRecipes.LIST, 14)
    end,

    explain_says_each_line_in_plain_words = function(ns, A)
      local L = ns.MacroLogic
      local function ex(id, v) return table.concat(L.explain(build(ns, id, v)), " ") end
      local e = ex("enemy", { spell = "Frostbolt" })
      A.contains(e, "Casts Frostbolt on your target if it is an enemy and alive; if not, on your target's target if it "
        .. "is an enemy and alive; if not, the normal way.")
      A.contains(ex("friend", { spell = "Healing Touch" }), "if not, on yourself.")
      A.contains(ex("either", { branches = { { cond = { id = "stealth" }, spell = "Pounce" } }, spell = "Rip" }),
        "Casts Pounce if you are stealthed; if not, Rip.")
      A.contains(ex("modkey", { spell = "A", spell2 = "B", key = "shift" }), "Casts B if you hold Shift; if not, A.")
      A.contains(ex("focus", { spell = "Polymorph" }), "Makes your target your focus if it is an enemy and alive.")
      A.contains(ex("focus", { spell = "Polymorph", keep = true }), "if your focus is not there; or if your focus is dead")
      A.contains(ex("sequence", { spells = { "Rake", "Claw" }, resetTarget = true, resetCombat = true }),
        "Casts Rake, then Claw, one per press; starts over when you change target or you leave a fight.")
      A.contains(ex("attack", { spell = "13", spellItem = true }), "Uses your top trinket.")
      A.contains(ex("form", { form = { index = 1, name = "Battle Stance" }, spell = "Charge", fight = true,
        fightForm = { index = 3, name = "Berserker Stance" }, fightSpell = "Intercept" }),
        "The button shows Intercept if you are in a fight; if not, Charge.")
      -- forms by name when the window knows them
      local spec = build(ns, "form", { form = { index = 3, name = "Cat Form" }, spell = "Cower" })
      local named = table.concat(L.explain(spec, { formName = function(n) return n == 3 and "Cat Form" or nil end }), " ")
      A.contains(named, "Casts Cat Form if you are not in Cat Form.")
      A.contains(table.concat(L.explain(spec), " "), "if you are not in form 3")
      -- every simple line has words, one sentence each, no macro words like "targettarget" or "harm"
      for _, k in ipairs(L.KINDS) do
        if L.SIMPLE[k] then
          local s = L.explainLine({ kind = k, rules = {} })
          A.ok(s:match("^%u") and s:match("%.$"), k .. ": " .. s)
        end
      end
      A.contains(L.explainLine({ kind = "stopmacro", rules = { L.newRule(nil, { L.cond("combat") }) } }),
        "Stops the macro here if you are in a fight.")
      A.contains(L.explainLine({ kind = "raw", text = "hello" }), "the game would say it in chat")
      for _, fx in ipairs(FIXTURES) do
        local words = table.concat(L.explain(build(ns, fx[1], fx[2])), " ")
        for _, jargon in ipairs({ "targettarget", "harm", "nodead", "mouseover", "@", "[" }) do
          if not words:find("The button shows [", 1, true) then
            A.no(words:find(jargon, 1, true), fx[1] .. " says " .. jargon .. ": " .. words)
          end
        end
      end
    end,

    check_finds_the_problems = function(ns, A)
      local L = ns.MacroLogic
      local long = build(ns, "enemy", { spell = string.rep("x", 200) })
      local p = L.check(long)
      A.contains(texts(p), "Too long: " .. L.length(long) .. " of 255 letters")
      A.ok(L.blocking(p), "too long stops Create")
      local unreachable = { name = "X", tooltip = "auto", lines = { { kind = "cast", rules = {
        L.newRule(nil, {}, "Frostbolt"), L.newRule("target", { L.cond("harm") }, "Fireball") } } } }
      A.contains(texts(L.check(unreachable)), "Line 2: a rule with no conditions comes before others")
      A.no(L.blocking(L.check(unreachable)), "only a warning")
      local player = { name = "X", tooltip = "none", lines = { { kind = "cast", rules = {
        L.newRule("player", {}, "Heal"), L.newRule("target", { L.cond("help") }, "Heal") } } } }
      A.contains(texts(L.check(player)), "Line 1: the rule \"Me\" has no conditions")
      local empty = { name = "", lines = {} }
      A.contains(texts(L.check(empty)), "Give it a name")
      A.contains(texts(L.check(empty)), "Add at least one line.")
      A.ok(L.blocking(L.check(empty)))
      A.contains(texts(L.check({ name = "Seventeen letters", lines = { { kind = "raw", text = "/sit" } } })),
        "The name is too long: 17 of 16 letters.")
      A.contains(texts(L.check({ name = "X", lines = { { kind = "cast", rules = { L.newRule(nil, {}, "") } } } })),
        "has a rule with no spell")
      A.contains(texts(L.check({ name = "X", lines = { { kind = "cast", rules = {} } } })), "Line 2 has no spell.")
      A.contains(texts(L.check({ name = "X", tooltip = "none", lines = { { kind = "raw", text = "hello" } } })),
        "Line 1 does not start with / or #")
      A.contains(texts(L.check({ name = "X", tooltip = "none", lines = { { kind = "raw", text = " /cast X" } } })),
        "Line 1 starts with a space")
      A.contains(texts(L.check({ name = "X", tooltip = "none", lines = { { kind = "castsequence", spells = {} } } })),
        "the sequence has no spells")
    end,

    clean_fixes_pasted_text = function(ns, A)
      local L = ns.MacroLogic
      local text, fixes, warnings = L.clean("\r\n  #showtooltip\r\n\t/cast Frostbolt\r\n   /startattack\r\n\r\n")
      A.eq(text, "#showtooltip\n/cast Frostbolt\n/startattack")
      A.contains(table.concat(fixes, " "), "Made the line ends plain.")
      A.contains(table.concat(fixes, " "), "Took the spaces off the start of 3 lines")
      A.contains(table.concat(fixes, " "), "Removed 3 empty lines")
      A.eq(warnings, {})
      -- two lines run together, and a line that would be said in chat: warned, not changed
      text, fixes, warnings = L.clean("/cast Faerie Fire /cast Claw\nhello there")
      A.eq(text, "/cast Faerie Fire /cast Claw\nhello there")
      A.eq(fixes, {})
      local all = table.concat(warnings, "\n")
      A.contains(all, "Line 1 seems to hold two lines in one (\"/cast\" in the middle)")
      A.contains(all, "Line 2 does not start with / or #")
      -- clean text is left alone
      text, fixes, warnings = L.clean("#showtooltip\n/cast Maul")
      A.eq({ text, #fixes, #warnings }, { "#showtooltip\n/cast Maul", 0, 0 })
      -- a "/" inside a spell name with no space before it is not two lines
      text, fixes, warnings = L.clean("/castsequence reset=target/combat Rake, Claw")
      A.eq(warnings, {})
    end,

    parse_reads_every_fixture_back = function(ns, A)
      local L = ns.MacroLogic
      for _, fx in ipairs(FIXTURES) do
        local spec = L.parse(fx[3], "Name", "account")
        A.eq(L.text(spec), fx[3], fx[1] .. ": round trip")
        A.eq({ spec.name, spec.scope }, { "Name", "account" })
        for i, line in ipairs(spec.lines) do A.ok(line.kind ~= "raw", fx[1] .. " line " .. i .. " was read") end
        -- the lines read back are the recipe's own
        A.eq(spec.lines, build(ns, fx[1], fx[2]).lines, fx[1] .. ": same lines")
      end
      local s = L.parse("#showtooltip\n/cast [@mouseover,harm,nodead][] Counterspell")
      A.eq(s.tooltip, "auto")
      A.eq(s.lines[1].rules[1].unit, "mouseover")
      A.eq(s.lines[1].rules[1].conds, { { id = "harm" }, { id = "dead", no = true } })
      A.eq(s.lines[1].rules[2].unit, nil)
      s = L.parse("/cast [form:1/2,mod:alt,worn:Shields,btn:2,group:raid] Shield Bash(Rank 2)")
      A.eq(L.text(s), "/cast [form:1/2,mod:alt,worn:Shields,btn:2,group:raid] Shield Bash(Rank 2)")
      A.eq(s.lines[1].rules[1].rank, 2)
      A.eq(s.lines[1].rules[1].conds[1], { id = "stance", arg = "1/2", word = "form" })
      A.eq(s.lines[1].rules[1].conds[5], { id = "raid" })
      A.eq(s.tooltip, "none")
      A.eq(L.spellsIn(L.parse(FIXTURES[13][3])), { "Rake", "Claw" })
      A.eq(L.spellsIn(L.parse("/use 13\n/cast Faerie Fire (Feral)()\n/use Hearthstone")),
        { "Faerie Fire (Feral)" })
    end,

    parse_keeps_what_it_cannot_read_word_for_word = function(ns, A)
      local L = ns.MacroLogic
      for _, t in ipairs({
        "/cast [target=focus] Polymorph",
        "/script UIErrorsFrame:Clear()",
        "  /cast Frostbolt",
        "/cast [stealth] Pounce; [] Rip",
        "/cast [@party1] Heal",
        "/cast [harm] [help] X",
        "#show Frostbolt",
        "#showtooltip ",
        "/castsequence reset=never A, B",
        "/stopcasting [] ",
        "/petfollow Fluffy",
        "/cast Frostbolt\n",
        "\n/cast X",
        "/CAST Frostbolt",
        "hello",
        "",
      }) do
        local spec = L.parse(t)
        A.eq(L.text(spec), t, "kept: " .. t)
      end
      local s = L.parse("#showtooltip\n/cast [target=focus] Polymorph\n/cast Frostbolt")
      A.eq(s.lines[1], { kind = "raw", text = "/cast [target=focus] Polymorph" })
      A.eq(s.lines[2].kind, "cast")
      A.eq(L.parse("/CAST Frostbolt").lines[1].kind, "raw", "a capital command is kept as typed")
    end,

    --------------------------------------------------------------------------------------------- the game side
    making_saving_and_deleting_a_macro = function(ns, A, W)
      local st = fakeMacros(W)
      start(ns, W)
      local M, L = ns.Macros, ns.MacroLogic
      local spec = build(ns, "enemy", { spell = "Frostbolt" })
      local ok, made = M.create(spec)
      A.ok(ok); A.eq({ made.index, made.name, made.scope }, { 121, "Frostbolt", "char" })
      A.eq(st.char[1].body, FIXTURES[1][3])
      A.eq(st.char[1].name, "Frostbolt")
      A.eq(st.char[1].icon, 134400, "the question mark: it follows #showtooltip")
      A.eq(ns.db.macros.chars[ns.DB.charId()].Frostbolt.text, FIXTURES[1][3], "the spec is kept")
      -- the same name again is refused
      local why
      ok, why = M.create(spec)
      A.no(ok); A.contains(why, "You already have a macro called Frostbolt here")
      -- opening it gives back the builder's spec, with its recipe
      local e = M.find("char", "Frostbolt")
      local back = M.specFor(e)
      A.eq(back.recipe, "enemy"); A.eq(back.values.spell, "Frostbolt")
      -- saved with EditMacro: the same macro (its slot), new text
      local macro = st.char[1]
      local changed = build(ns, "enemy", { spell = "Fireball", name = "Frostbolt" })
      local now
      ok, now = M.save(M.ref(e), changed)
      A.ok(ok)
      A.eq(st.char[1], macro, "the same macro, not a new one")
      A.eq(macro.body, L.text(changed))
      A.eq(macro.icon, 134400, "the icon still follows the spell (nil was passed, not the shown icon)")
      A.eq(macro.name, "Frostbolt")
      -- renamed: the spec moves with it
      -- the old ref (the old text) no longer fits: refused
      changed.name = "Fire"
      ok, why = M.save(M.ref(e), changed)
      A.no(ok); A.eq(why, "Your macro list changed. Look again.")
      A.ok(M.save(M.ref(now), changed))
      A.eq(macro.name, "Fire")
      A.eq(ns.db.macros.chars[ns.DB.charId()].Frostbolt, nil)
      A.ok(ns.db.macros.chars[ns.DB.charId()].Fire)
      -- changed outside TwizCrew: read back from its text instead
      macro.body = "#showtooltip\n/cast Fireball\n/say hi"
      back = M.specFor(M.find("char", "Fire"))
      A.eq(back.recipe, nil)
      A.eq(L.text(back), "#showtooltip\n/cast Fireball\n/say hi")
      -- scope can't move
      changed.scope = "account"
      ok, why = M.save(M.ref(M.find("char", "Fire")), changed)
      A.no(ok); A.contains(why, "can't move")
      -- account macros: their specs are account-wide
      local acc = build(ns, "attack", { spell = "Maul", startattack = true })
      acc.scope = "account"
      A.ok(M.create(acc))
      A.eq(st.account[1].name, "Maul")
      A.ok(ns.db.macros.account.Maul)
      -- delete: the macro and its spec go
      A.ok(M.delete(M.ref(M.find("account", "Maul"))))
      A.eq(#st.account, 0)
      A.eq(ns.db.macros.account.Maul, nil)
      A.eq(W.barCalls, 0, "nothing ever touched the bars")
      A.eq(ns.Log.errors(10), {})
    end,

    nothing_is_made_changed_or_deleted_in_a_fight = function(ns, A, W)
      local st = fakeMacros(W)
      start(ns, W)
      local M = ns.Macros
      addMacro(W, "char", "Old", "/sit")
      W.state.combat = true
      local spec = build(ns, "enemy", { spell = "Frostbolt" })
      A.eq({ M.create(spec) }, { false, M.FIGHT })
      local old = M.ref(M.find("char", "Old"))
      A.eq({ M.save(old, spec) }, { false, M.FIGHT })
      A.eq({ M.delete(old) }, { false, M.FIGHT })
      A.no((M.pickup(old)))
      A.eq(#st.char, 1)
      A.eq(st.char[1].body, "/sit")
      -- the window says so, and makes nothing by itself when the fight ends
      ns.MacroWindow.open()
      ns.MacroWindow.pickRecipe("enemy")
      ns.MacroWindow.setValue("spell", "Frostbolt")
      A.contains(ns.MacroWindow.previewForTest().status, "You are in a fight")
      A.no(ns.MacroWindow.press())
      A.eq(ns.MacroWindow.previewForTest().status, M.FIGHT)
      A.no(ns.MacroWindow.askDelete(old), "no delete question in a fight")
      W.state.combat = false
      W:fire("PLAYER_REGEN_ENABLED")
      W:advance(5)
      A.eq(#st.char, 1, "nothing was queued")
      A.ok(ns.MacroWindow.press(), "the click after the fight makes it")
      A.eq(#st.char, 2)
      A.eq(ns.Log.errors(10), {})
    end,

    full_slots_and_a_game_without_macros = function(ns, A, W)
      local st = fakeMacros(W)
      start(ns, W)
      for i = 1, 18 do addMacro(W, "char", "M" .. string.format("%02d", i), "/sit") end
      local ok, why = ns.Macros.create(build(ns, "attack", { spell = "Maul" }))
      A.no(ok); A.contains(why, "This character's macros are full (18 of 18)")
      local acc = build(ns, "attack", { spell = "Maul" })
      acc.scope = "account"
      A.ok(ns.Macros.create(acc), "the account still has room")
      -- no macro functions at all: a line, never an error
      for _, name in ipairs({ "CreateMacro", "GetNumMacros", "GetMacroInfo" }) do rawset(W.env, name, nil) end
      A.no(ns.Macros.available())
      ok, why = ns.Macros.create(build(ns, "attack", { spell = "Claw" }))
      A.no(ok); A.contains(why, "does not let addons make macros")
      ns.MacroWindow.open()
      A.contains(table.concat(ns.MacroWindow.listForTest(), "\n"), "does not let addons make macros")
      A.no(ns.MacroWindow.press())
      A.eq(ns.MacroWindow.previewForTest().status,
        "This game version does not let addons make macros (GetNumMacros is missing).")
      A.eq(#st.char, 18)
      A.eq(ns.Log.errors(10), {})
    end,

    spells_forms_and_unknown_spells = function(ns, A, W)
      fakeMacros(W)
      fakeBook(W, { { name = "Frostbolt", rank = 1, id = 116 }, { name = "Frostbolt", rank = 4, id = 8408 },
        { name = "Arcane Intellect", rank = 2, id = 1460 }, { name = "Frost Armor", rank = 1, id = 168, passive = true } },
        { { spellID = 768, name = "Cat Form" }, { spellID = 5487, name = "Bear Form" } })
      start(ns, W)
      local spells = ns.Macros.spells()
      A.eq(#spells, 2, "one per name, passive left out")
      A.eq({ spells[1].name, spells[2].name, spells[2].rank }, { "Arcane Intellect", "Frostbolt", 4 })
      local forms = ns.Macros.forms()
      A.eq({ forms[1].name, forms[2].index, forms[2].name }, { "Cat Form", 2, "Bear Form" })
      A.eq(ns.Macros.formName(1), "Cat Form")
      local spec = ns.MacroLogic.parse("/cast [nostance:1] Cat Form\n/cast Frostbolt\n/cast Pyroblast\n/use 13")
      A.eq(ns.Macros.unknownSpells(spec), { "Pyroblast" })
      A.eq(ns.Log.errors(10), {})
    end,

    ------------------------------------------------------------------------------------------------- the window
    the_window_makes_a_macro_from_a_recipe = function(ns, A, W)
      local st = fakeMacros(W)
      fakeBook(W, { { name = "Frostbolt", rank = 4, id = 8408 } })
      start(ns, W)
      W.env.SlashCmdList.TWIZCREW("macro")
      local MW = ns.MacroWindow
      A.ok(MW.isShown(), "/tc macro opens it")
      local found = false
      for _, f in ipairs(W.env.UISpecialFrames) do if f == "TwizCrewMacros" then found = true end end
      A.ok(found, "Escape closes it")
      local list = table.concat(MW.listForTest(), "\n")
      A.contains(list, "This character (0 of 18)")
      A.contains(list, "All my characters (0 of 120)")
      MW.pickRecipe("enemy")
      local form = MW.formForTest()
      A.eq(form[1], "Spell <Pick a spell...>")
      A.contains(table.concat(form, "\n"), "[ ] Stop my current cast first")
      local p = MW.previewForTest()
      A.no(p.enabled, "no spell, no name: Create waits")
      A.contains(p.problems, "Give it a name")
      A.contains(p.problems, "Pick a spell for \"Spell\".")
      -- pick the spell from the picker (the form's button)
      local row = MW.formRowForTest(1)
      row.buttons[1]._scripts.OnClick(row.buttons[1])
      A.ok(MW.pickerForTest():IsShown(), "the spell picker")
      MW.pickForTest("Frostbolt")
      A.no(MW.pickerForTest():IsShown())
      p = MW.previewForTest()
      A.eq(p.text, FIXTURES[1][3])
      A.eq(p.count, #FIXTURES[1][3] .. " of 255")
      A.eq(p.name, "Frostbolt", "named after the spell")
      A.contains(p.explain, "Casts Frostbolt on your target if it is an enemy and alive")
      A.eq(p.button, "Create macro")
      A.ok(p.enabled)
      A.eq(p.scope, "For this character")
      A.ok(MW.press())
      A.eq(st.char[1].body, FIXTURES[1][3])
      p = MW.previewForTest()
      A.eq(p.button, "Save changes", "now it is that macro")
      A.contains(p.status, "Made Frostbolt. Drag its icon")
      A.contains(table.concat(MW.listForTest(), "\n"), "This character (1 of 18)")
      -- the drag icon: the macro on the cursor, nothing on the bars
      local r
      for i = 1, 17 do
        local x = MW.listRowForTest(i)
        if x:IsShown() and x.tcEntry and x.tcEntry.kind == "macro" then r = x end
      end
      A.ok(r, "its row")
      r.drag._scripts.OnClick(r.drag)
      r.drag._scripts.OnDragStart(r.drag)
      A.eq(W.picked, { "Frostbolt", "Frostbolt" })
      A.eq(W.barCalls, 0)
      -- for all characters, a second macro
      MW.new()
      MW.pickRecipe("attack")
      MW.setValue("spell", "Maul")
      A.ok(MW.toggleScope())
      A.eq(MW.previewForTest().scope, "For all my characters")
      A.ok(MW.press())
      A.eq(st.account[1].body, "#showtooltip\n/startattack\n/cast Maul")
      A.no(MW.toggleScope(), "a made macro can't move")
      A.eq(ns.Log.errors(10), {})
    end,

    editing_reopens_the_recipe_and_keeps_the_slot = function(ns, A, W)
      local st = fakeMacros(W)
      start(ns, W)
      local MW = ns.MacroWindow
      ns.Macros.create(build(ns, "friend", { spell = "Healing Touch" }))
      addMacro(W, "char", "Mine", "/cast [nostealth] Faerie Fire (Feral)()\n/script UIErrorsFrame:Clear()")
      MW.open()
      A.ok(MW.edit(ns.Macros.find("char", "Healing Touch")))
      A.eq(MW.state.recipe, "friend", "the recipe it was made with")
      A.eq(MW.state.values.spell, "Healing Touch")
      A.eq(MW.previewForTest().button, "Save changes")
      local macro = st.char[1]
      MW.setValue("skipDead", true)
      A.ok(MW.press())
      A.eq(macro.body, FIXTURES[3][3])
      A.eq(W.edits, 1, "EditMacro, not a new macro")
      A.eq(#st.char, 2)
      -- a macro the builder didn't make opens in the line editor, read from its text, nothing lost
      A.ok(MW.edit(ns.Macros.find("char", "Mine")))
      A.ok(MW.state.custom)
      local form = table.concat(MW.formForTest(), "\n")
      A.contains(form, "<Cast a spell>")
      A.contains(form, "<I'm not stealthed>")
      A.eq(MW.previewForTest().text, "/cast [nostealth] Faerie Fire (Feral)()\n/script UIErrorsFrame:Clear()")
      A.ok(MW.press())
      A.eq(st.char[2].body, "/cast [nostealth] Faerie Fire (Feral)()\n/script UIErrorsFrame:Clear()", "unchanged")
      -- delete asks first
      A.ok(MW.askDelete(ns.Macros.find("char", "Mine")))
      A.ok(MW.confirmForTest():IsShown())
      A.eq(#st.char, 2, "not before the answer")
      A.ok(MW.confirmDelete())
      A.eq(#st.char, 1)
      A.eq(MW.state.mode, "new", "the window let go of the deleted macro")
      A.eq(ns.Log.errors(10), {})
    end,

    build_my_own_and_change_the_details = function(ns, A, W)
      fakeMacros(W)
      start(ns, W)
      local MW, E = ns.MacroWindow, ns.MacroWindow.editor
      MW.open()
      MW.pickRecipe("custom")
      MW.setName("Pounce")
      E.addLine("startattack")
      E.addLine("cast")
      E.setSpell(2, 1, "Pounce")
      E.addCond(2, 1, ns.MacroLogic.cond("stealth"))
      E.addRule(2)
      E.setSpell(2, 2, "Rip")
      A.eq(MW.previewForTest().text, "#showtooltip\n/startattack\n/cast [stealth] Pounce; Rip")
      E.setUnit(2, 1, "target")
      E.addCond(2, 1, ns.MacroLogic.cond("harm"))
      E.setCond(2, 1, 1, { id = "stealth", no = true })
      A.eq(MW.previewForTest().text, "#showtooltip\n/startattack\n/cast [@target,nostealth,harm] Pounce; Rip")
      E.setCond(2, 1, 1, nil)
      E.setUnit(2, 1, nil)
      E.moveLine(2, -1)
      A.eq(MW.previewForTest().text, "#showtooltip\n/cast [harm] Pounce; Rip\n/startattack")
      E.addLine("castsequence")
      E.addSequenceSpell(3, "Rake"); E.addSequenceSpell(3, "Claw")
      E.toggleReset(3, "combat"); E.toggleReset(3, "seconds")
      E.addLine("raw")
      E.setRaw(4, "/say Rawr")
      E.setTooltip("text", "Pounce")
      A.eq(MW.previewForTest().text, "#showtooltip Pounce\n/cast [harm] Pounce; Rip\n/startattack\n"
        .. "/castsequence reset=target/10 Rake, Claw\n/say Rawr")
      E.setKind(4, "cast")
      A.eq(MW.state.spec.lines[4].kind, "cast")
      E.setKind(1, "raw")
      A.eq(MW.state.spec.lines[1], { kind = "raw", text = "/cast [harm] Pounce; Rip" }, "the text is kept to type in")
      E.removeLine(4)
      E.removeRule(2, 1)
      local form = table.concat(MW.formForTest(), "\n")
      A.contains(form, "The button shows <Pounce>")
      A.contains(form, "Line 2 <My own text> <Up> <Down> <X>")
      -- a recipe opened in the editor: the same text, then anything can change
      MW.new()
      MW.pickRecipe("interrupt")
      MW.setValue("spell", "Counterspell")
      local before = MW.previewForTest().text
      MW.changeDetails()
      A.ok(MW.state.custom)
      A.eq(MW.previewForTest().text, before)
      A.eq(MW.previewForTest().name, "Counterspell")
      E.addRule(2)
      A.contains(MW.previewForTest().problems, "never used")
      A.eq(ns.Log.errors(10), {})
    end,

    paste_cleans_and_explains = function(ns, A, W)
      local st = fakeMacros(W)
      start(ns, W)
      local MW = ns.MacroWindow
      MW.open()
      MW.pickRecipe("paste")
      A.ok(MW.pasteBoxForTest():IsShown())
      MW.setPaste("  #showtooltip\r\n  /cast [@mouseover,help,nodead][] Renew\r\n")
      local p = MW.previewForTest()
      A.eq(p.text, "#showtooltip\n/cast [@mouseover,help,nodead][] Renew")
      A.contains(p.problems, "Fixed: Took the spaces off the start of 2 lines")
      A.contains(p.problems, "Fixed: Made the line ends plain.")
      A.contains(p.explain, "Casts Renew on the one under your mouse if it is friendly and alive")
      A.no(p.enabled, "it needs a name")
      MW.setName("Renew")
      A.ok(MW.press())
      A.eq(st.char[1].body, "#showtooltip\n/cast [@mouseover,help,nodead][] Renew")
      A.eq(ns.Log.errors(10), {})
    end,

    the_wrench_menu_settings_and_the_switch = function(ns, A, W)
      fakeMacros(W)
      start(ns, W)
      local labels = {}
      for _, it in ipairs(ns.Panel.toolItems()) do labels[it.label] = it end
      A.ok(labels["Macro maker"], "in the wrench menu")
      labels["Macro maker"].onClick()
      A.ok(ns.MacroWindow.isShown())
      ns.MacroWindow.close()
      W.env.SlashCmdList.TWIZCREW("macros")
      A.ok(ns.MacroWindow.isShown(), "/tc macros too")
      -- the settings: the module and its switch on the More page
      local seen = {}
      for _, pg in ipairs(ns.Settings.PAGES) do
        for _, it in ipairs(pg.items) do
          if it.module == "macros" or (it.id == "macros" and it.key == "receive") then seen[#seen + 1] = pg.id end
        end
      end
      A.eq(seen, { "more", "more" })
      A.ok(ns.Modules.isEnabled("macros"), "on by default")
      ns.Modules.setEnabled("macros", false)
      A.no(ns.MacroWindow.isShown(), "turning it off closes the window")
      labels = {}
      for _, it in ipairs(ns.Panel.toolItems()) do labels[it.label] = true end
      A.no(labels["Macro maker"], "off: not in the menu")
      local before = #W.printed
      W.env.SlashCmdList.TWIZCREW("macro")
      A.no(ns.MacroWindow.isShown())
      A.contains(W.printed[before + 1], "the Macro maker is turned off")
      A.eq(ns.Log.errors(10), {})
    end,

    every_row_draws_and_every_button_and_menu_entry_works = function(ns, A, W)
      local st = fakeMacros(W)
      fakeBook(W, { { name = "Frostbolt", rank = 4, id = 8408 }, { name = "Polymorph", rank = 1, id = 118 } },
        { { spellID = 768, name = "Cat Form" } })
      start(ns, W)
      addMacro(W, "char", "Old", "/sit")
      local menus = {}
      ns.Widgets.menu = function(_, items) menus[#menus + 1] = items end -- (records what a menu would offer)
      local MW = ns.MacroWindow
      MW.open()
      -- presses every visible button of the form (menus: every entry too, one level deep), scrolling through it all
      local function pressAll()
        for _ = 1, 30 do
          for i = 1, 7 do
            local r = MW.formRowForTest(i)
            if r:IsShown() then
              if r.check:IsShown() and r.check.tcFn then r.check.tcFn() end
              for _, b in ipairs(r.buttons) do
                if b:IsShown() and b.tcFn then
                  local n = #menus
                  b._scripts.OnClick(b)
                  if MW.pickerForTest() and MW.pickerForTest():IsShown() then MW.pickForTest("Frostbolt") end
                  for k = n + 1, #menus do
                    for _, it in ipairs(menus[k]) do
                      local before = #menus
                      it.onClick()
                      if it.checked then it.checked() end
                      for x = before + 1, #menus do for _, sub in ipairs(menus[x]) do sub.onClick() end end
                    end
                  end
                end
              end
              if r.edit:IsShown() and r.edit.tcFn then r.edit.tcFn("/say hi") end
            end
          end
          MW.formRowForTest(1)._scripts.OnMouseWheel(MW.formRowForTest(1), -1)
        end
      end
      for _, recipe in ipairs(ns.MacroRecipes.LIST) do
        MW.new()
        MW.pickRecipe(recipe.id)
        if recipe.id == "form" then MW.setValue("fight", true) end
        if recipe.id == "custom" then
          for _, k in ipairs(ns.MacroLogic.KINDS) do MW.editor.addLine(k) end
          MW.editor.addRule(1)
        end
        pressAll()
        local p = MW.previewForTest()
        A.ok(type(p.text) == "string" and p.explain ~= nil, recipe.id)
      end
      -- the list's buttons: Edit, Send (no friend online: a line), the drag icon, Delete (asks)
      for i = 1, 17 do
        local r = MW.listRowForTest(i)
        if r:IsShown() and r.tcEntry and r.tcEntry.kind == "macro" then
          r.edit._scripts.OnClick(r.edit)
          r.send._scripts.OnClick(r.send)
          r.drag._scripts.OnClick(r.drag)
          r.del._scripts.OnClick(r.del)
        end
      end
      A.ok(MW.confirmForTest():IsShown())
      A.eq(#st.char, 1, "only asked")
      -- the recipe list and the picker's own buttons
      local P = MW._
      P.openRecipes()
      local list = MW.recipeListForTest()
      A.ok(list:IsShown())
      list.rows[3]._scripts.OnClick(list.rows[3])
      A.eq(MW.state.recipe, "mouse")
      MW._.pickSpell(function() end)
      local picker = MW.pickerForTest()
      picker.search:SetText("frost")
      picker.search._scripts.OnTextChanged(picker.search)
      A.contains(picker.rows[1].text:GetText(), "Frostbolt")
      A.no(picker.rows[2]:IsShown(), "only what was searched")
      picker.rankBox._scripts.OnClick(picker.rankBox)
      local n = #menus
      picker.rows[1]._scripts.OnClick(picker.rows[1])
      A.eq(#menus, n + 1, "a rank menu")
      A.eq(menus[#menus][2].label, "Rank 4")
      A.eq(W.barCalls, 0)
      A.eq(ns.Log.errors(20), {})
    end,

    --------------------------------------------------------------------------------------------- review fixes
    macros_with_the_same_name_are_never_mixed_up = function(ns, A, W)
      local st = fakeMacros(W)
      start(ns, W)
      local M, MW = ns.Macros, ns.MacroWindow
      addMacro(W, "char", " ", "/cast Frostbolt")
      addMacro(W, "char", " ", "/cast Fireball")
      MW.open()
      -- the rows: two macros named " ", each row with its own slot and text
      local rows = {}
      for i = 1, 17 do
        local r = MW.listRowForTest(i)
        if r:IsShown() and r.tcEntry and r.tcEntry.kind == "macro" then rows[#rows + 1] = r end
      end
      A.eq(#rows, 2)
      local second = rows[2].tcEntry.entry
      local other = second.body == "/cast Fireball" and "/cast Frostbolt" or "/cast Fireball"
      -- Edit + Save changes the one clicked
      A.ok(MW.edit(second))
      MW.editor.setRaw(1, "/cast Pyroblast")
      if MW.state.spec.lines[1].kind ~= "raw" then MW.editor.setKind(1, "raw"); MW.editor.setRaw(1, "/cast Pyroblast") end
      A.ok(MW.press())
      local bodies = { st.char[1].body, st.char[2].body }
      table.sort(bodies)
      A.eq(bodies, { other, "/cast Pyroblast" }, "the other one is untouched")
      -- the drag icon and Send go by the row too; a stale row is refused
      local stale = M.ref(second) -- (its text changed: it is stale now)
      A.eq({ M.pickup(stale) }, { false, M.CHANGED })
      A.no(MW.pickup(stale))
      A.eq(MW.previewForTest().status, "Your macro list changed. Look again.")
      A.no(MW.send(stale, "Frostie"))
      -- Delete asks about one, deletes that one; a list that changed meanwhile is refused
      local first = M.ref(M.find("char", " "))
      A.ok(MW.askDelete(first))
      st.char[1].body, st.char[2].body = st.char[2].body, st.char[1].body -- (both slots now hold the other text)
      A.no(MW.confirmDelete())
      A.eq(#st.char, 2, "nothing deleted")
      A.eq(MW.previewForTest().status, "Your macro list changed. Look again.")
      local target = M.ref(M.find("char", " "))
      A.ok(MW.askDelete(target))
      A.ok(MW.confirmDelete())
      A.eq(#st.char, 1)
      A.ok(st.char[1].body ~= target.body, "the one asked about went")
      -- a name of spaces may be used again; other names are trimmed and may not
      local spec = build(ns, "attack", { spell = "Maul", name = " " })
      A.eq(ns.MacroLogic.check(spec), {})
      A.ok(M.create(spec))
      A.eq(#st.char, 2)
      A.eq(st.char[1].name, " ")
      local ok, made = M.create(build(ns, "attack", { spell = "Claw", name = "  Claw  " }))
      A.ok(ok); A.eq(made.name, "Claw")
      A.contains(ns.MacroLogic.check({ name = "", lines = { { kind = "raw", text = "/sit" } } })[1].text,
        "a single space is fine")
      A.eq(ns.Log.errors(10), {})
    end,

    create_uses_the_slot_the_game_gives = function(ns, A, W)
      local st = fakeMacros(W)
      start(ns, W)
      local real = W.env.CreateMacro
      -- the game answers nothing: the list is searched (and it is not a failure)
      rawset(W.env, "CreateMacro", function(...) real(...); return nil end)
      local ok, made = ns.Macros.create(build(ns, "attack", { spell = "Maul" }))
      A.ok(ok); A.eq(made.index, 121)
      -- the game gives the slot: used (a same-named macro elsewhere doesn't matter)
      rawset(W.env, "CreateMacro", real)
      addMacro(W, "char", "Bite", "/sit")
      ok, made = ns.Macros.create(build(ns, "attack", { spell = "Claw" }))
      A.ok(ok); A.eq({ made.name, made.body }, { "Claw", st.char[2].body })
      A.eq(st.char[2].name, "Claw")
      -- a game that makes nothing: a failure line
      rawset(W.env, "CreateMacro", function() return nil end)
      local why
      ok, why = ns.Macros.create(build(ns, "attack", { spell = "Rake" }))
      A.no(ok); A.contains(why, "did not make the macro")
    end,

    names_ending_in_brackets_get_an_empty_rank = function(ns, A, W)
      fakeMacros(W)
      fakeBook(W, { { name = "Faerie Fire (Feral)", rank = 2, id = 16857 } })
      start(ns, W)
      local L = ns.MacroLogic
      A.eq(L.spellText("Faerie Fire (Feral)"), "Faerie Fire (Feral)()")
      A.eq(L.spellText("Faerie Fire (Feral)", 2), "Faerie Fire (Feral)(Rank 2)")
      A.eq({ L.splitRank("Faerie Fire (Feral)()") }, { "Faerie Fire (Feral)" })
      local spec = build(ns, "interrupt", { spell = "Faerie Fire (Feral)" })
      local text = "#showtooltip Faerie Fire (Feral)()\n/stopcasting\n/cast [@mouseover,harm,nodead][] Faerie Fire (Feral)()"
      A.eq(L.text(spec), text)
      A.eq(L.text(L.parse(text)), text)
      A.eq(L.parse(text).lines[2].kind, "cast", "read, not kept as text")
      A.eq(L.spellsIn(L.parse(text)), { "Faerie Fire (Feral)" })
      A.eq(ns.Macros.unknownSpells(L.parse(text)), {}, "known")
      A.contains(table.concat(L.explain(spec), " "), "Casts Faerie Fire (Feral) on the one under your mouse")
      local seq = build(ns, "sequence", { spells = { "Faerie Fire (Feral)", "Claw" } })
      A.contains(L.text(seq), "/castsequence reset=target/combat Faerie Fire (Feral)(), Claw")
      local fight = build(ns, "form", { form = { index = 1, name = "Bear Form" }, spell = "Faerie Fire (Feral)",
        fight = true, fightForm = { index = 3, name = "Cat Form" }, fightSpell = "Claw" })
      A.eq(L.text(fight):match("^[^\n]*"), "#showtooltip [combat] Claw; Faerie Fire (Feral)()")
      -- what the builder never writes stays word for word
      for _, t in ipairs({ "#showtooltip Frostbolt()\n/cast Frostbolt()", "/cast Faerie Fire (Feral)",
        "/castsequence Faerie Fire (Feral), Claw" }) do
        A.eq(L.text(L.parse(t)), t)
      end
    end,

    recipes_wait_for_their_picks_and_leave_out_empty_rows = function(ns, A)
      local L, R = ns.MacroLogic, ns.MacroRecipes
      -- One spell or another with only the Otherwise spell: no "[stealth];" rule, and Create waits
      local spec = build(ns, "either", { spell = "Rip" })
      A.eq(L.text(spec), "#showtooltip\n/cast Rip")
      A.contains(texts(L.check(spec)), "Pick when and which spell for the first \"If\" row.")
      A.ok(L.blocking(L.check(spec)))
      spec = build(ns, "either", { branches = { { cond = { id = "stealth" }, spell = "Pounce" }, { cond = { id = "combat" } } } })
      A.eq(L.text(spec), "#showtooltip\n/cast [stealth] Pounce", "a row without a spell is left out; no otherwise is fine")
      A.eq(L.check(spec), {})
      -- Right form first with no form: Create waits, saying what to pick
      spec = build(ns, "form", { spell = "Cower" })
      A.contains(texts(L.check(spec)), "Pick a form for \"Form\".")
      A.ok(L.blocking(L.check(spec)))
      spec = build(ns, "form", { form = { index = 3, name = "Cat Form" }, spell = "Cower", fight = true })
      A.contains(texts(L.check(spec)), "Pick a form for \"Form in a fight\".")
      A.contains(texts(L.check(spec)), "Pick a spell for \"Spell in a fight\".")
      A.contains(texts(L.check(build(ns, "sequence", {}))), "Add at least one spell to the sequence.")
      A.contains(texts(L.check(build(ns, "two", { spell = "Heal" }))), "Pick a spell for \"First\".")
      A.eq(L.check(build(ns, "enemy", { spell = "Frostbolt", tip = "spell" })), {}, "the tooltip spell is optional")
      -- the line editor: a rule with no spell stays a warning
      local free = { name = "X", lines = { { kind = "cast", rules = { L.newRule(nil, {}, "") } } } }
      A.no(L.blocking(L.check(free)))
      -- "no tooltip" says what it does
      for _, f in ipairs(R.COMMON) do
        for _, c in ipairs(f.choices or {}) do A.no(c[2]:find("icon", 1, true), "no promise of a plain icon: " .. c[2]) end
      end
      -- the mouse-over recipe's description does not promise "you" for enemies
      A.no(R.get("mouse").desc:find("you%.$"))
    end,

    explanations_read_naturally = function(ns, A)
      local L = ns.MacroLogic
      local function ex(t) return table.concat(L.explain(L.parse(t)), " ") end
      A.eq(ex("/target [@mouseover] Bob"), "Targets Bob.")
      A.eq(ex("/cast [stealth][mod:shift] Ambush; Backstab"),
        "Casts Ambush if you are stealthed or if you hold Shift; if not, Backstab.")
      A.eq(ex("/cast !Prowl"), "Casts Prowl.")
      A.eq(L.spellsIn(L.parse("/cast !Prowl")), { "Prowl" })
      A.eq(ex("/stopmacro [@focus,noexists]"), "Stops the macro here if your focus is not there.")
      A.eq(ex("/startattack [@target]"), "Starts attacking your target.")
      -- different ones still read "if not"
      A.contains(ex(FIXTURES[1][3]), "; if not, on your target's target")
    end,

    the_line_editor_keeps_the_who_of_every_kind = function(ns, A, W)
      fakeMacros(W)
      start(ns, W)
      local MW, E = ns.MacroWindow, ns.MacroWindow.editor
      MW.open()
      MW.pickRecipe("custom")
      E.addLine("stopmacro")
      E.setUnit(1, 1, "focus")
      E.setCond(1, 1, 1, { id = "exists", no = true })
      A.eq(MW.previewForTest().text, "#showtooltip\n/stopmacro [@focus,noexists]")
      A.contains(table.concat(MW.formForTest(), "\n"), "If <My focus> <is not there>")
      E.setKind(1, "cancelform")
      E.setKind(1, "stopmacro")
      A.eq(MW.previewForTest().text, "#showtooltip\n/stopmacro [@focus,noexists]", "kept through a kind change")
      E.setKind(1, "cast")
      A.eq(MW.state.spec.lines[1].rules[1].unit, "focus")
    end,

    a_friends_macro_loses_its_text_codes = function(ns, A, W)
      local st = fakeMacros(W)
      start(ns, W)
      receive(ns, W, "Frostie", "STATE", { cl = "MAGE" })
      W:advance(1)
      local S = ns.MacroShare
      local body = "/say |cffff0000red|r |Hitem:6948|h[Hearthstone]|h |TInterface\\Icons\\Spell:16|t|n/cast X || Y"
      receive(ns, W, "Frostie", "MAC", S.parts("Twiz", "4x1", "|cff00ff00Ev|ril|T a:1|t", body)[1])
      local item = S.inbox()[1]
      A.eq(item.name, "Evil")
      A.eq(item.body, "/say red [Hearthstone]  /cast X  Y")
      A.no(item.body:find("|", 1, true)); A.no(item.name:find("|", 1, true))
      A.ok(popupWith(ns, "Frostie sent you a macro: Evil."))
      ns.MacroWindow.openIncoming(item.id)
      A.ok(ns.MacroWindow.press())
      A.eq(st.char[1].body, "/say red [Hearthstone]  /cast X  Y")
      A.eq(S.noCodes("a||b|cffffffffc"), "abc")
    end,

    paste_says_each_warning_once_and_old_specs_are_dropped = function(ns, A, W)
      local st = fakeMacros(W)
      start(ns, W)
      local MW = ns.MacroWindow
      MW.open()
      MW.pickRecipe("paste")
      MW.setPaste("/cast Maul\nhello")
      local p = MW.previewForTest().problems
      local n = 0
      for _ in p:gmatch("does not start with / or #") do n = n + 1 end
      A.eq(n, 1, p)
      -- specs of macros gone from their list are dropped when the window opens
      MW.close()
      ns.Macros.create(build(ns, "attack", { spell = "Maul" }))
      local acc = build(ns, "attack", { spell = "Claw" })
      acc.scope = "account"
      ns.Macros.create(acc)
      st.char[1].name = "Renamed"
      A.ok(ns.db.macros.chars[ns.DB.charId()].Maul)
      MW.open()
      A.eq(ns.db.macros.chars[ns.DB.charId()].Maul, nil, "renamed outside: dropped")
      A.ok(ns.db.macros.account.Claw, "still there: kept")
    end,

    escape_closes_the_small_window_first = function(ns, A, W)
      fakeMacros(W)
      start(ns, W)
      local MW = ns.MacroWindow
      -- the game's Escape: every shown frame named in UISpecialFrames is hidden (its OnHide runs)
      local function escape()
        local list = {}
        for _, name in ipairs(W.env.UISpecialFrames) do list[#list + 1] = name end
        for _, name in ipairs(list) do
          local f = W.env[name]
          if f and f:IsShown() then
            f:Hide()
            if f._scripts.OnHide then f._scripts.OnHide(f) end
          end
        end
        W:advance(0.1)
      end
      MW.open()
      MW._.pickSpell(function() end)
      A.ok(MW.pickerForTest():IsShown())
      escape()
      A.no(MW.pickerForTest():IsShown(), "the picker closed")
      A.ok(MW.isShown(), "the window stays")
      escape()
      A.no(MW.isShown(), "the next Escape closes the window")
      MW.open()
      MW._.openRecipes()
      escape()
      A.no(MW.recipeListForTest():IsShown()); A.ok(MW.isShown())
      ns.Macros.create(build(ns, "attack", { spell = "Maul" }))
      MW.refresh()
      A.ok(MW.askDelete(ns.Macros.find("char", "Maul")))
      escape()
      A.no(MW.confirmForTest():IsShown()); A.ok(MW.isShown())
      escape()
      A.no(MW.isShown())
      A.eq(ns.Log.errors(10), {})
    end,

    the_code_never_touches_the_action_bars = function(ns, A)
      for _, file in ipairs({ "Tools/MacroLogic.lua", "Tools/MacroRecipes.lua", "Tools/Macros.lua",
        "Crew/MacroShare.lua", "UI/MacroWindow.lua", "UI/MacroForms.lua" }) do
        local f = assert(io.open("TwizCrew/" .. file, "r"))
        local src = f:read("*a"):gsub("%-%-[^\n]*", "") -- (comments may name them)
        f:close()
        for _, name in ipairs({ "PlaceAction", "PickupAction", "ClearAction", "SetAction", "PickupSpell",
          "PickupPetAction", "ClearCursor", "SetBinding" }) do
          A.no(src:find(name, 1, true), file .. " uses " .. name)
        end
      end
    end,

    -------------------------------------------------------------------------------------------- sending a macro
    parts_fit_one_message_each_and_join_back = function(ns, A)
      local S = ns.MacroShare
      -- 255 bytes with every awkward thing: %, the codec's own ^ ~ =, line ends, letters of several bytes
      local body = ("#showtooltip\n/cast [mod:shift] 100%% ^~= Bøi\n"):rep(8)
      body = S.cutBytes(body, 255)
      A.ok(#body <= 255 and #body >= 250, "about 255: " .. #body)
      local parts = S.parts("Frostie", "123x1", "My macro", body)
      A.ok(#parts >= 2, "cut into parts")
      local joined = {}
      for i, f in ipairs(parts) do
        local encoded = ns.Codec.encode("MAC", f)
        A.eq(#encoded, 1, "part " .. i .. " is one message")
        A.ok(#encoded[1] <= ns.Config.MAX_MESSAGE, "part " .. i .. " fits")
        local back = ns.Codec.decode(encoded[1])
        A.eq(back.type, "MAC")
        A.eq(back.fields, f, "the codec gives it back")
        A.eq({ back.fields.p, back.fields.n }, { tostring(i), tostring(#parts) })
        joined[i] = back.fields.b
        if i == 1 then A.eq(back.fields.m, "My macro") else A.eq(back.fields.m, nil, "the name only once") end
      end
      A.eq(S.unpackText(table.concat(joined)), body)
      A.eq(S.unpackText(S.packText("50%0A%25\n")), "50%0A%25\n", "its own escapes never mix up")
      -- an empty macro is one part
      parts = S.parts("Frostie", "1x1", "Empty", "")
      A.eq(#parts, 1)
      A.eq(parts[1].b, "")
      -- cutBytes never cuts a letter in half
      A.eq(S.cutBytes("abø", 3), "ab")
      A.eq(S.cutBytes("abø", 4), "abø")
    end,

    a_friends_macro_comes_as_a_card_and_waits_for_the_click = function(ns, A, W)
      local st = fakeMacros(W)
      fakeBook(W, { { name = "Frostbolt", rank = 4, id = 8408 } })
      start(ns, W)
      receive(ns, W, "Frostie", "STATE", { cl = "MAGE" })
      W:advance(1)
      local body = "#showtooltip\n/cast [@mouseover,harm,nodead][] Pyroblast\n/cast Frostbolt"
      local parts = ns.MacroShare.parts("Twiz", "77x1", "Big\1 Boom", body)
      -- the parts come the wrong way round
      for i = #parts, 1, -1 do receive(ns, W, "Frostie", "MAC", parts[i]) end
      local i = popupWith(ns, "Frostie sent you a macro: Big Boom.")
      A.ok(i, "a card")
      A.eq(#st.char, 0, "nothing is made by itself")
      local inbox = ns.MacroShare.inbox()
      A.eq(#inbox, 1)
      A.eq({ inbox[1].from, inbox[1].name, inbox[1].body }, { "Frostie", "Big Boom", body })
      ns.Popups.clickForTest(i)
      local MW = ns.MacroWindow
      A.ok(MW.isShown())
      local p = MW.previewForTest()
      A.eq(p.title, "Macro maker: a macro from a friend")
      A.eq(p.button, "Add it")
      A.eq(p.text, body)
      A.contains(p.explain, "Casts Pyroblast on the one under your mouse")
      A.contains(p.problems, "This character doesn't know Pyroblast")
      A.no(p.problems:find("Frostbolt", 1, true), "known spells are not warned about")
      A.contains(table.concat(MW.listForTest(), "\n"), "From friends")
      -- in a fight: refused, then added on the click after it
      W.state.combat = true
      A.no(MW.press())
      A.eq(#st.char, 0)
      W.state.combat = false
      A.ok(MW.press())
      A.eq(st.char[1].name, "Big Boom")
      A.eq(st.char[1].body, body)
      A.eq(#ns.MacroShare.inbox(), 0)
      A.eq(MW.previewForTest().button, "Save changes")
      -- a second one, same name: No thanks makes nothing; an added one gets a free name
      receive(ns, W, "Frostie", "MAC", ns.MacroShare.parts("Twiz", "78x1", "Big Boom", "/cast Frostbolt")[1])
      A.ok(MW.openIncoming(ns.MacroShare.inbox()[1].id))
      MW.noThanks()
      A.eq(#ns.MacroShare.inbox(), 0)
      A.eq(#st.char, 1)
      receive(ns, W, "Frostie", "MAC", ns.MacroShare.parts("Twiz", "79x1", "Big Boom", "/cast Frostbolt")[1])
      A.ok(MW.openIncoming(ns.MacroShare.inbox()[1].id))
      A.ok(MW.press())
      A.eq(st.char[2].name, "Big Boom 2")
      A.eq(W.barCalls, 0)
      A.eq(ns.Log.errors(10), {})
    end,

    missing_parts_caps_and_who_may_send = function(ns, A, W)
      fakeMacros(W)
      start(ns, W)
      receive(ns, W, "Frostie", "STATE", { cl = "MAGE" })
      receive(ns, W, "Ginkan", "STATE", { cl = "MAGE" })
      W:advance(1)
      local S = ns.MacroShare
      -- a part never comes: nothing, and the rest is dropped after 30 s
      local parts = S.parts("Twiz", "1x1", "Long", ("/cast Frostbolt\n"):rep(15))
      A.ok(#parts >= 2)
      receive(ns, W, "Frostie", "MAC", parts[1])
      A.eq(#S.inbox(), 0)
      A.ok(next(S.buildingForTest()), "waiting for the rest")
      W:advance(36)
      A.eq(next(S.buildingForTest()), nil, "dropped")
      receive(ns, W, "Frostie", "MAC", parts[2])
      A.eq(#S.inbox(), 0, "a late part alone is not a macro")
      W:advance(36)
      -- more than 3 in a minute from one sender: the rest are ignored
      for k = 1, 5 do receive(ns, W, "Ginkan", "MAC", S.parts("Twiz", "9x" .. k, "M" .. k, "/sit")[1]) end
      A.eq(#S.inbox(), 3)
      W:advance(61)
      receive(ns, W, "Ginkan", "MAC", S.parts("Twiz", "9x9", "Later", "/sit")[1])
      A.eq(#S.inbox(), 4, "a minute later they may again")
      -- the same macro twice (a resend) is one
      receive(ns, W, "Ginkan", "MAC", S.parts("Twiz", "9x9", "Later", "/sit")[1])
      A.eq(#S.inbox(), 4)
      S.resetForTest()
      -- too long after joining: cut to 255 bytes; the name to 16 letters; control characters out
      local fields = { t = "Twiz", k = "5x1", p = "1", n = "2", m = "A very long macro name", b = S.packText(("x"):rep(200)) }
      receive(ns, W, "Frostie", "MAC", fields)
      receive(ns, W, "Frostie", "MAC", { t = "Twiz", k = "5x1", p = "2", n = "2", b = S.packText(("y"):rep(100) .. "\7") })
      local item = S.inbox()[1]
      A.eq(#item.body, 255)
      A.eq(item.name, "A very long macr")
      A.no(item.body:find("\7", 1, true))
      -- parts that don't agree, or are not for me, or from someone not on the crew list: nothing
      S.resetForTest()
      receive(ns, W, "Frostie", "MAC", { t = "Ginkan", k = "6x1", p = "1", n = "1", m = "X", b = "/sit" })
      receive(ns, W, "Frostie", "MAC", { t = "Twiz", k = "6x2", p = "3", n = "2", m = "X", b = "/sit" })
      receive(ns, W, "Frostie", "MAC", { t = "Twiz", k = "6x3", p = "1", n = "40", m = "X", b = "/sit" })
      receive(ns, W, "Lurabe", "MAC", { t = "Twiz", k = "6x4", p = "1", n = "1", m = "X", b = "/sit" })
      receive(ns, W, "Stranger", "MAC", { t = "Twiz", k = "6x5", p = "1", n = "1", m = "X", b = "/sit" })
      A.eq(#S.inbox(), 0)
      -- receiving switched off
      ns.Modules.set("macros", "receive", false)
      receive(ns, W, "Frostie", "MAC", { t = "Twiz", k = "7x1", p = "1", n = "1", m = "X", b = "/sit" })
      A.eq(#S.inbox(), 0, "off: ignored")
      A.eq(popupWith(ns, "Frostie sent you a macro: X."), nil, "no card")
      A.eq(ns.Log.errors(10), {})
    end,

    sending_is_rate_limited_and_whispered = function(ns, A, W)
      local st = fakeMacros(W)
      start(ns, W)
      receive(ns, W, "Frostie", "STATE", { cl = "MAGE" })
      W:advance(1)
      addMacro(W, "char", "Boom", "#showtooltip\n/cast Pyroblast")
      local S = ns.MacroShare
      A.eq(S.friends(), { "Frostie" })
      local before = #W.sent
      A.ok(S.send("Frostie", "Boom", st.char[1].body))
      W:advance(3)
      local sent = {}
      for k = before + 1, #W.sent do
        local m = ns.Codec.decode(W.sent[k].text)
        if m and m.type == "MAC" then sent[#sent + 1] = W.sent[k] end
      end
      A.eq(#sent, 1)
      A.eq(sent[1].chatType, "WHISPER", "only to them")
      local ok, why = S.send("Frostie", "Boom", st.char[1].body)
      A.no(ok); A.contains(why, "You just sent Frostie a macro")
      W:advance(5)
      A.ok(S.send("Frostie", "Boom", st.char[1].body), "after 5 seconds again")
      ok, why = S.send("Ginkan", "Boom", "/sit")
      A.no(ok); A.contains(why, "not online with TwizCrew")
      A.no(S.send("Frostie", "Long", ("x"):rep(256)))
      -- the window's Send: a menu of friends, then the line
      W:advance(6)
      ns.MacroWindow.open()
      A.ok(ns.MacroWindow.send(ns.Macros.find("char", "Boom"), "Frostie"))
      A.contains(ns.MacroWindow.previewForTest().status, "Sent Boom to Frostie")
      A.eq(ns.Log.errors(10), {})
    end,

    two_copies_send_and_add_a_macro = function(ns, A, W, H)
      local W1, ns1 = H.client("Twiz", { class = "MAGE" })
      local W2, ns2 = H.client("Frostie", { class = "MAGE" })
      local st1, st2 = fakeMacros(W1), fakeMacros(W2)
      H.link(W1, W2)
      login(W1); login(W2)
      H.advance(30)
      addMacro(W1, "char", "Boom", "#showtooltip\n/cast [@mouseover,harm,nodead][] Pyroblast")
      A.eq(ns1.MacroShare.friends(), { "Frostie" })
      A.ok(ns1.MacroShare.send("Frostie", "Boom", st1.char[1].body))
      H.advance(3)
      local i = popupWith(ns2, "Twiz sent you a macro: Boom.")
      A.ok(i, "Frostie gets the card")
      ns2.Popups.clickForTest(i)
      A.eq(ns2.MacroWindow.previewForTest().text, st1.char[1].body)
      A.ok(ns2.MacroWindow.press())
      A.eq(st2.char[1].body, st1.char[1].body)
      A.eq(ns1.Log.errors(10), {}); A.eq(ns2.Log.errors(10), {})
    end,

    older_copies_ignore_the_new_message = function(ns, A)
      -- an older copy's codec (without MAC) drops it; the messages it knows read the same as before
      local f = assert(io.open("TwizCrew/Comm/Codec.lua", "r"))
      local src = f:read("*a")
      f:close()
      local oldSrc = src:gsub("\n  MAC = true,[^\n]*", "")
      A.ok(oldSrc ~= src, "the MAC line was taken out")
      local old = { Config = ns.Config, Util = ns.Util }
      assert(loadstring(oldSrc))("TwizCrew", old)
      for _, text in ipairs(ns.Codec.encode("MAC", { t = "Frostie", k = "1x1", p = "1", n = "1", m = "X", b = "/sit" })) do
        local msg, why = old.Codec.decode(text)
        A.eq(msg, nil); A.eq(why, "unknown type")
      end
      for _, sample in ipairs({ { "QMR", { t = "Frostie", k = "1x1", q = "42,43" } }, { "STATE", { cl = "MAGE", lv = "12" } },
        { "MOCK", { t = "Frostie", w = "hi" } } }) do
        for _, text in ipairs(ns.Codec.encode(sample[1], sample[2])) do
          A.eq(old.Codec.decode(text), ns.Codec.decode(text), sample[1])
        end
      end
    end,
  },
}
